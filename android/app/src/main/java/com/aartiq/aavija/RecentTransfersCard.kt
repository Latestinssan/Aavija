package com.aartiq.aavija

import android.content.Intent
import android.net.Uri
import android.widget.Toast
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

@Composable
fun RecentTransfersCard(
    records: List<TransferHistoryStore.Record>,
    queuedItems: List<PendingOutbox.PendingTransfer>,
    historyStore: TransferHistoryStore,
    onClearHistory: () -> Unit,
) {
    if (records.isEmpty() && queuedItems.isEmpty()) return
    val colors = LocalAavijaColors.current
    val context = LocalContext.current
    val timeFmt = remember { SimpleDateFormat("MMM d, h:mm a", Locale.getDefault()) }

    Surface(
        modifier = Modifier.fillMaxWidth(),
        shape = RoundedCornerShape(22.dp),
        color = colors.surface.copy(alpha = 0.72f),
        border = BorderStroke(1.dp, colors.surfaceBorder),
    ) {
        Column(modifier = Modifier.padding(16.dp)) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    text = "Recent Transfers",
                    color = colors.textPrimary,
                    fontWeight = FontWeight.SemiBold,
                    fontSize = 15.sp,
                )
                if (records.isNotEmpty()) {
                    TextButton(onClick = onClearHistory) {
                        Text("Clear", color = colors.textSecondary, fontSize = 12.sp)
                    }
                }
            }

            queuedItems.forEach { q ->
                Spacer(Modifier.height(6.dp))
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(12.dp))
                        .background(colors.statusWarning.copy(alpha = 0.10f))
                        .padding(horizontal = 12.dp, vertical = 9.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text("⏳", fontSize = 15.sp)
                    Spacer(Modifier.width(10.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = q.fileName,
                            color = colors.textPrimary,
                            fontSize = 13.sp,
                            fontWeight = FontWeight.Medium,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                        )
                        Text(
                            text = "Queued for ${q.targetName} (offline)",
                            color = colors.statusWarning,
                            fontSize = 11.sp,
                        )
                    }
                }
            }

            records.take(6).forEach { rec ->
                Spacer(Modifier.height(6.dp))
                val fileStatus = remember(rec.id, rec.timestampMs) { historyStore.resolveStatus(rec) }
                val statusColor = when (fileStatus) {
                    TransferHistoryStore.FileStatus.AVAILABLE -> colors.statusSuccess
                    TransferHistoryStore.FileStatus.MOVED_OR_DELETED -> colors.statusWarning
                    TransferHistoryStore.FileStatus.FAILED -> colors.statusError
                }
                val arrow = if (rec.direction == TransferHistoryStore.Direction.SENT) "↑" else "↓"

                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(12.dp))
                        .background(colors.surfaceElevated.copy(alpha = 0.65f))
                        .clickable {
                            if (fileStatus == TransferHistoryStore.FileStatus.AVAILABLE && !rec.uriString.isNullOrBlank()) {
                                runCatching {
                                    val openIntent = Intent(Intent.ACTION_VIEW).apply {
                                        data = Uri.parse(rec.uriString)
                                        flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_GRANT_READ_URI_PERMISSION
                                    }
                                    context.startActivity(openIntent)
                                }.onFailure {
                                    Toast.makeText(context, "No app available to open ${rec.fileName}", Toast.LENGTH_SHORT).show()
                                }
                            } else {
                                Toast.makeText(context, "${rec.fileName} is ${fileStatus.label.lowercase()}.", Toast.LENGTH_SHORT).show()
                            }
                        }
                        .padding(horizontal = 12.dp, vertical = 9.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Box(
                        modifier = Modifier
                            .size(28.dp)
                            .clip(RoundedCornerShape(8.dp))
                            .background(colors.primary.copy(alpha = 0.14f)),
                        contentAlignment = Alignment.Center,
                    ) {
                        Text(arrow, color = colors.primary, fontWeight = FontWeight.Bold, fontSize = 14.sp)
                    }
                    Spacer(Modifier.width(10.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = rec.fileName,
                            color = colors.textPrimary,
                            fontSize = 13.sp,
                            fontWeight = FontWeight.Medium,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                        )
                        Text(
                            text = "${if (rec.direction == TransferHistoryStore.Direction.SENT) "To" else "From"} ${rec.peerName} • ${timeFmt.format(Date(rec.timestampMs))}",
                            color = colors.textSecondary,
                            fontSize = 11.sp,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                        )
                    }
                    Spacer(Modifier.width(8.dp))
                    Surface(
                        shape = RoundedCornerShape(999.dp),
                        color = statusColor.copy(alpha = 0.15f),
                    ) {
                        Text(
                            text = fileStatus.label,
                            color = statusColor,
                            fontSize = 10.sp,
                            fontWeight = FontWeight.SemiBold,
                            modifier = Modifier.padding(horizontal = 8.dp, vertical = 3.dp),
                        )
                    }
                }
            }
        }
    }
}
