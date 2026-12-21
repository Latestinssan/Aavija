package com.aartiq.aavija

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.widget.Toast
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * Floating popup activity shown when the user chooses "Aavija" from the
 * Android system Share Sheet (Gallery, Files, Photos, etc.).
 *
 * Copies shared URIs into the persistent [PendingOutbox] immediately while
 * read permissions are valid, lets the user pick a target device, and either
 * sends right away or queues for automatic delivery on reconnection.
 */
class ShareActivity : ComponentActivity() {

    private data class ShareTargetDevice(
        val id: String,
        val name: String,
        val kind: PendingOutbox.TargetKind,
        val online: Boolean,
        val paired: Boolean,
    )

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val runtime = AavijaRuntime.get(this)
        AavijaAnalytics.logAppOpen()
        runtime.ensureNetworkStarted()
        runtime.startDiscovery()

        val uris = extractUris(intent)
        if (uris.isEmpty()) {
            Toast.makeText(this, "No shareable file found.", Toast.LENGTH_SHORT).show()
            finish()
            return
        }

        setContent {
            val settings by runtime.settingsStore.state.collectAsState()
            AavijaAppTheme(themeMode = settings.themeMode) {
                SharePopupScreen(
                    runtime = runtime,
                    uris = uris,
                    onDismiss = { finish() },
                    onDeviceSelected = { prepared, device ->
                        val online = runtime.enqueueSharedFiles(
                            files = prepared,
                            targetId = device.id,
                            targetName = device.name,
                            targetKind = device.kind,
                        )
                        if (online) {
                            AavijaSounds.transferStart()
                            Toast.makeText(
                                this,
                                "Sending ${preparedSummary(prepared)} to ${device.name}…",
                                Toast.LENGTH_SHORT,
                            ).show()
                        } else {
                            AavijaSounds.grab()
                            Toast.makeText(
                                this,
                                "${device.name} is offline — queued to send automatically when connected.",
                                Toast.LENGTH_LONG,
                            ).show()
                        }
                        finish()
                    },
                )
            }
        }
    }

    override fun onStart() {
        super.onStart()
        AavijaAnalytics.onActivityStarted()
    }

    override fun onStop() {
        AavijaAnalytics.onActivityStopped()
        super.onStop()
    }

    private fun preparedSummary(files: List<PendingOutbox.PreparedFile>): String =
        if (files.size == 1) files.first().fileName else "${files.size} files"

    private fun extractUris(intent: Intent?): List<Uri> {
        if (intent == null) return emptyList()
        val result = mutableListOf<Uri>()
        when (intent.action) {
            Intent.ACTION_SEND -> {
                val uri = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
                } else {
                    @Suppress("DEPRECATION")
                    intent.getParcelableExtra(Intent.EXTRA_STREAM)
                }
                if (uri != null) result.add(uri)
            }
            Intent.ACTION_SEND_MULTIPLE -> {
                val list = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java)
                } else {
                    @Suppress("DEPRECATION")
                    intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM)
                }
                if (list != null) result.addAll(list)
            }
        }
        if (result.isEmpty() && intent.clipData != null) {
            val clip = intent.clipData!!
            for (i in 0 until clip.itemCount) {
                clip.getItemAt(i).uri?.let { result.add(it) }
            }
        }
        return result.distinct()
    }

    @Composable
    private fun SharePopupScreen(
        runtime: AavijaRuntime,
        uris: List<Uri>,
        onDismiss: () -> Unit,
        onDeviceSelected: (List<PendingOutbox.PreparedFile>, ShareTargetDevice) -> Unit,
    ) {
        val colors = LocalAavijaColors.current
        val context = this@ShareActivity
        val macs by runtime.macDiscovery.macs.collectAsState()
        val peers by runtime.peerDiscovery.peers.collectAsState()
        val adState by runtime.advertiser.state.collectAsState()
        var prepared by remember { mutableStateOf<List<PendingOutbox.PreparedFile>?>(null) }
        var prepareError by remember { mutableStateOf<String?>(null) }

        LaunchedEffect(uris) {
            val copied = withContext(Dispatchers.IO) {
                uris.mapNotNull { runtime.pendingOutbox.copyUriToOutbox(it) }
            }
            if (copied.isEmpty()) {
                prepareError = "Could not read selected file(s) or file exceeds 200 MB."
            } else {
                prepared = copied
            }
        }

        val devices = remember(macs, peers, adState) {
            val list = mutableListOf<ShareTargetDevice>()
            val seenNames = mutableSetOf<String>()

            // 1. Online paired desktop (Mac / Windows)
            macs.forEach { mac ->
                val paired = adState.pairedMacName?.equals(mac.name, ignoreCase = true) == true
                if (!paired) return@forEach
                list.add(
                    ShareTargetDevice(
                        id = mac.name,
                        name = mac.name,
                        kind = PendingOutbox.TargetKind.DESKTOP,
                        online = true,
                        paired = true,
                    ),
                )
                seenNames.add(mac.name.lowercase())
            }

            // 2. Paired desktop if currently offline
            val pairedMac = adState.pairedMacName
            if (!pairedMac.isNullOrBlank() && pairedMac.lowercase() !in seenNames) {
                val polling = runtime.advertiser.isMacRecentlyPolling()
                list.add(
                    ShareTargetDevice(
                        id = pairedMac,
                        name = pairedMac,
                        kind = PendingOutbox.TargetKind.DESKTOP,
                        online = polling,
                        paired = true,
                    ),
                )
                seenNames.add(pairedMac.lowercase())
            }

            // 3. Online paired Android peers
            val seenPeerIds = mutableSetOf<String>()
            val pairedPeers = runtime.peerConnector.getPairedPeers()
            peers.forEach { peer ->
                val paired = pairedPeers.any { it.id == peer.id }
                if (!paired) return@forEach
                list.add(
                    ShareTargetDevice(
                        id = peer.id,
                        name = peer.name,
                        kind = PendingOutbox.TargetKind.ANDROID_PEER,
                        online = true,
                        paired = true,
                    ),
                )
                seenPeerIds.add(peer.id)
            }

            // 4. Paired Android peers currently offline
            pairedPeers.forEach { paired ->
                if (paired.id !in seenPeerIds) {
                    list.add(
                        ShareTargetDevice(
                            id = paired.id,
                            name = paired.name,
                            kind = PendingOutbox.TargetKind.ANDROID_PEER,
                            online = false,
                            paired = true,
                        ),
                    )
                }
            }

            list.sortedWith(compareByDescending<ShareTargetDevice> { it.online }.thenByDescending { it.paired })
        }

        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(Color.Black.copy(alpha = 0.55f))
                .clickable(
                    interactionSource = remember { MutableInteractionSource() },
                    indication = null,
                    onClick = onDismiss,
                ),
            contentAlignment = Alignment.Center,
        ) {
            Surface(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp)
                    .clickable(
                        interactionSource = remember { MutableInteractionSource() },
                        indication = null,
                        onClick = {},
                    ),
                shape = RoundedCornerShape(24.dp),
                color = colors.surfaceElevated,
                tonalElevation = 8.dp,
                shadowElevation = 16.dp,
            ) {
                Column(
                    modifier = Modifier
                        .border(1.dp, colors.surfaceBorder, RoundedCornerShape(24.dp))
                        .padding(20.dp),
                ) {
                    Text(
                        text = "Send with Aavija",
                        style = MaterialTheme.typography.titleLarge,
                        fontWeight = FontWeight.Bold,
                        color = colors.textPrimary,
                    )
                    Spacer(Modifier.height(4.dp))

                    val files = prepared
                    if (prepareError != null) {
                        Text(
                            text = prepareError!!,
                            color = colors.statusError,
                            fontSize = 13.sp,
                        )
                    } else if (files == null) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            modifier = Modifier.padding(vertical = 12.dp),
                        ) {
                            CircularProgressIndicator(modifier = Modifier.size(18.dp), strokeWidth = 2.dp)
                            Spacer(Modifier.width(10.dp))
                            Text("Preparing file(s)…", color = colors.textSecondary, fontSize = 13.sp)
                        }
                    } else {
                        val totalBytes = files.sumOf { it.size }
                        val summary = if (files.size == 1) {
                            "${files.first().fileName} (${formatBytes(totalBytes)})"
                        } else {
                            "${files.size} files (${formatBytes(totalBytes)})"
                        }
                        Text(
                            text = summary,
                            color = colors.textSecondary,
                            fontSize = 13.sp,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                        )
                        Spacer(Modifier.height(14.dp))
                        Text(
                            text = "Select a device",
                            color = colors.textTertiary,
                            fontSize = 12.sp,
                            fontWeight = FontWeight.SemiBold,
                        )
                        Spacer(Modifier.height(8.dp))

                        val hasPairedDevice = devices.any { it.paired }
                        if (!hasPairedDevice) {
                            Column(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(vertical = 18.dp),
                                horizontalAlignment = Alignment.CenterHorizontally,
                            ) {
                                Text(
                                    text = "Pair a device first",
                                    color = colors.textPrimary,
                                    fontSize = 14.sp,
                                    fontWeight = FontWeight.SemiBold,
                                )
                                Spacer(Modifier.height(6.dp))
                                Text(
                                    text = "Aavija needs a paired Mac/PC or Android device before sharing from other apps. Open Aavija, pair once, then share again.",
                                    color = colors.textSecondary,
                                    fontSize = 13.sp,
                                )
                                if (devices.isNotEmpty()) {
                                    Spacer(Modifier.height(8.dp))
                                    Text(
                                        text = "Devices were found nearby, but this phone isn't paired with them yet.",
                                        color = colors.textTertiary,
                                        fontSize = 12.sp,
                                    )
                                }
                                Spacer(Modifier.height(12.dp))
                                TextButton(onClick = {
                                    val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
                                    if (launch != null) {
                                        launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                                        context.startActivity(launch)
                                    }
                                    onDismiss()
                                }) {
                                    Text("Open Aavija to pair", color = colors.statusWarning)
                                }
                            }
                        } else {
                            LazyColumn(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .heightIn(max = 280.dp),
                                verticalArrangement = Arrangement.spacedBy(8.dp),
                            ) {
                                items(devices, key = { "${it.kind}_${it.id}" }) { device ->
                                    Row(
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .clip(RoundedCornerShape(14.dp))
                                            .background(colors.surface)
                                            .border(1.dp, colors.surfaceBorder, RoundedCornerShape(14.dp))
                                            .clickable { onDeviceSelected(files, device) }
                                            .padding(horizontal = 14.dp, vertical = 12.dp),
                                        verticalAlignment = Alignment.CenterVertically,
                                    ) {
                                        Box(
                                            modifier = Modifier
                                                .size(10.dp)
                                                .clip(CircleShape)
                                                .background(if (device.online) colors.statusSuccess else colors.statusWarning),
                                        )
                                        Spacer(Modifier.width(12.dp))
                                        Column(modifier = Modifier.weight(1f)) {
                                            Text(
                                                text = device.name,
                                                color = colors.textPrimary,
                                                fontWeight = FontWeight.SemiBold,
                                                fontSize = 15.sp,
                                                maxLines = 1,
                                                overflow = TextOverflow.Ellipsis,
                                            )
                                            val subtitle = when {
                                                device.online && device.paired -> "Online • Tap to send"
                                                device.online -> "Online • Tap to send"
                                                else -> "Offline • Sends automatically when online"
                                            }
                                            Text(
                                                text = subtitle,
                                                color = if (device.online) colors.statusSuccess else colors.statusWarning,
                                                fontSize = 12.sp,
                                            )
                                        }
                                        Text(
                                            text = if (device.kind == PendingOutbox.TargetKind.DESKTOP) "💻" else "📱",
                                            fontSize = 18.sp,
                                        )
                                    }
                                }
                            }
                        }
                    }

                    Spacer(Modifier.height(10.dp))
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.End,
                    ) {
                        TextButton(onClick = onDismiss) {
                            Text("Cancel", color = colors.textSecondary)
                        }
                    }
                }
            }
        }
    }

    private fun formatBytes(bytes: Long): String {
        if (bytes < 1024) return "$bytes B"
        val kb = bytes / 1024.0
        if (kb < 1024) return String.format("%.1f KB", kb)
        val mb = kb / 1024.0
        return String.format("%.1f MB", mb)
    }
}
