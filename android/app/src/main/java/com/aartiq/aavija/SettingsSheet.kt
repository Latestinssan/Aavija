package com.aartiq.aavija

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.text.format.Formatter
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.Bolt
import androidx.compose.material.icons.filled.CameraAlt
import androidx.compose.material.icons.filled.CleaningServices
import androidx.compose.material.icons.filled.DeleteOutline
import androidx.compose.material.icons.filled.Info
import androidx.compose.material.icons.filled.Key
import androidx.compose.material.icons.automirrored.filled.MenuBook
import androidx.compose.material.icons.filled.Movie
import androidx.compose.material.icons.filled.Palette
import androidx.compose.material.icons.filled.Policy
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Security
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.Wifi
import androidx.compose.material3.Icon
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import java.io.File

private const val PRIVACY_POLICY_URL = "https://aavija.ponsrischool.in/privacy"
private const val ACCOUNT_DELETION_URL = "https://aavija.ponsrischool.in/account-deletion"

/**
 * Searchable Settings Sheet for Aavija.
 *
 * Persists all preferences in [AavijaSettingsStore] and applies changes
 * immediately to [AavijaRuntime], [GestureCameraController], [AavijaSounds],
 * and [GestureShareService].
 */
@Composable
fun SettingsSheet(
    runtime: AavijaRuntime,
    themeMode: AppThemeMode,
    onThemeSelect: (AppThemeMode) -> Unit,
    onOpenGuide: () -> Unit,
    onEnterBlackout: () -> Unit,
    onResetPairing: () -> Unit,
    onDismiss: () -> Unit,
    pairedMacName: String? = null,
    pairedPhoneName: String? = null,
    onUnpairDevice: ((String?) -> Unit)? = null,
    onOpenGemini: (() -> Unit)? = null,
    authManager: AavijaAuthManager? = null,
    onSignInGoogle: (() -> Unit)? = null,
    modifier: Modifier = Modifier,
) {
    val colors = LocalAavijaColors.current
    val isDark = colors.isDark
    val context = LocalContext.current

    val settings by runtime.settingsStore.state.collectAsState()
    val authUser = authManager?.user?.collectAsState()?.value
    val authStatus = authManager?.statusMessage?.collectAsState()?.value
    val authLoading = authManager?.isLoading?.collectAsState()?.value ?: false

    var searchQuery by remember { mutableStateOf("") }
    var showDeleteAccountDialog by remember { mutableStateOf(false) }
    var showResetPairingDialog by remember { mutableStateOf(false) }
    var showHelp by remember { mutableStateOf(false) }
    var cacheBytes by remember { mutableLongStateOf(computeTempCacheSize(context)) }
    var cacheClearedBanner by remember { mutableStateOf<String?>(null) }

    val glassBg = if (isDark) Color(0xEE090D1A) else Color(0xF2FFFFFF)
    val glassBorder = if (isDark) Color.White.copy(alpha = 0.15f) else Color(0x330284C7)

    fun updateSettings(block: () -> Unit) {
        block()
        runtime.applySettingsChange(runtime.settingsStore.state.value)
    }

    val matchAuthCard = matchesQuery(
        searchQuery,
        "google", "account", "firebase", "sign in", "sign out", "delete account", "profile",
    )
    val matchPrivacyPolicy = matchesQuery(
        searchQuery,
        "privacy", "policy", "data", "permissions", "compliance",
    )
    val matchAccountDeletionLink = matchesQuery(
        searchQuery,
        "account deletion", "delete data", "remove account", "erase", "privacy",
    )
    val matchUsageAnalytics = matchesQuery(
        searchQuery,
        "usage analytics", "analytics", "firebase analytics", "telemetry", "tracking", "opt out", "privacy", "data",
    )

    val matchAutoStop = matchesQuery(
        searchQuery,
        "auto stop", "minimize", "close", "background", "camera", "screen recording", "capture", "battery",
    )
    val matchScreenCapture = matchesQuery(
        searchQuery,
        "screen capture", "screen recording", "screenshot", "projection", "mediaprojection",
    )
    val matchCameraLens = matchesQuery(
        searchQuery,
        "camera", "lens", "front", "back", "rear", "selfie",
    )
    val matchSensitivity = matchesQuery(
        searchQuery,
        "gesture", "sensitivity", "speed", "fast", "balanced", "precise", "grab", "release", "hold",
    )

    val matchAutoDiscovery = matchesQuery(
        searchQuery,
        "discovery", "wifi", "wi-fi", "mdns", "bonjour", "network", "radar", "mac", "windows",
    )
    val matchAutoOpenPhotos = matchesQuery(
        searchQuery,
        "auto open", "photo", "image", "viewer", "received", "transfer",
    )
    val matchMaxFileSize = matchesQuery(
        searchQuery,
        "file size", "limit", "max", "mb", "gb", "unlimited", "transfer",
    )

    val matchTheme = matchesQuery(
        searchQuery,
        "theme", "appearance", "dark", "light", "system", "color",
    )
    val matchSounds = matchesQuery(
        searchQuery,
        "sound", "audio", "chime", "shutter", "mute", "volume",
    )
    val matchHaptics = matchesQuery(
        searchQuery,
        "haptic", "vibrate", "vibration", "feedback", "tactile",
    )
    val matchKeepAwake = matchesQuery(
        searchQuery,
        "keep screen awake", "screen on", "sleep", "display", "timeout",
    )

    val matchBlackout = matchesQuery(
        searchQuery,
        "blackout", "magic", "screen off", "stealth", "widget",
    )
    val matchGuide = matchesQuery(
        searchQuery,
        "guide", "walkthrough", "tutorial", "help", "how to", "replay", "intro", "onboarding",
    )
    val matchHelp = matchesQuery(
        searchQuery,
        "help", "setup", "install", "platform", "tips", "mac", "windows", "android", "vpn", "blackout",
    )
    val matchAssistant = matchesQuery(
        searchQuery,
        "assistant", "gemini", "diagnostics", "help", "offline",
    )

    val matchPairedDevices = (pairedMacName != null || pairedPhoneName != null) && matchesQuery(
        searchQuery,
        "paired", "device", "unpair", "mac", "windows", "phone", "tls",
        pairedMacName ?: "", pairedPhoneName ?: "",
    )
    val matchClearCache = matchesQuery(
        searchQuery,
        "clear cache", "storage", "temp", "screenshots", "space", "cleanup",
    )
    val matchResetPairing = matchesQuery(
        searchQuery,
        "reset", "unpair", "certificates", "pin", "pairing", "trust", "security",
    )

    val matchAbout = matchesQuery(
        searchQuery,
        "about", "version", "credits", "instagram", "website", "preet", "legal",
    )

    val anyVisible = matchAuthCard || matchPrivacyPolicy || matchAccountDeletionLink || matchUsageAnalytics ||
        matchAutoStop || matchScreenCapture || matchCameraLens || matchSensitivity ||
        matchAutoDiscovery || matchAutoOpenPhotos || matchMaxFileSize ||
        matchTheme || matchSounds || matchHaptics || matchKeepAwake ||
        matchBlackout || matchGuide || matchHelp || (onOpenGemini != null && matchAssistant) ||
        matchPairedDevices || matchClearCache || matchResetPairing || matchAbout

    androidx.activity.compose.BackHandler(onBack = onDismiss)

    Box(
        modifier = modifier
            .fillMaxSize()
            .background(Color.Black.copy(alpha = 0.65f))
            .clickable(onClick = onDismiss),
        contentAlignment = Alignment.Center,
    ) {
        Surface(
            modifier = Modifier
                .fillMaxWidth(0.92f)
                .fillMaxSize(0.88f)
                .clickable(enabled = false) {}
                .shadow(32.dp, RoundedCornerShape(32.dp)),
            shape = RoundedCornerShape(32.dp),
            color = glassBg,
            border = BorderStroke(1.2.dp, glassBorder),
        ) {
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(24.dp),
            ) {
                // Header Bar: Settings Title & Close Button
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(
                            imageVector = Icons.Filled.Settings,
                            contentDescription = null,
                            tint = colors.primary,
                            modifier = Modifier.size(22.dp),
                        )
                        Spacer(Modifier.width(10.dp))
                        Text(
                            text = "Settings",
                            fontSize = 18.sp,
                            fontWeight = FontWeight.Bold,
                            color = colors.textPrimary,
                        )
                    }

                    Surface(
                        shape = CircleShape,
                        color = if (isDark) Color(0x1AFFFFFF) else Color(0x0D000000),
                        modifier = Modifier
                            .size(32.dp)
                            .clickable(onClick = onDismiss),
                    ) {
                        Box(contentAlignment = Alignment.Center) {
                            Text("✕", fontSize = 14.sp, color = colors.textSecondary)
                        }
                    }
                }

                Spacer(Modifier.height(14.dp))

                // Search Bar
                OutlinedTextField(
                    value = searchQuery,
                    onValueChange = { searchQuery = it },
                    singleLine = true,
                    placeholder = {
                        Text(
                            text = "Search settings (camera, privacy, delete, theme…)",
                            fontSize = 12.sp,
                            color = colors.textTertiary,
                        )
                    },
                    leadingIcon = {
                        Icon(
                            imageVector = Icons.Filled.Search,
                            contentDescription = null,
                            tint = colors.textTertiary,
                            modifier = Modifier.size(18.dp),
                        )
                    },
                    trailingIcon = {
                        if (searchQuery.isNotEmpty()) {
                            Text(
                                text = "✕",
                                fontSize = 13.sp,
                                color = colors.textSecondary,
                                modifier = Modifier
                                    .clickable { searchQuery = "" }
                                    .padding(6.dp),
                            )
                        }
                    },
                    shape = RoundedCornerShape(14.dp),
                    colors = OutlinedTextFieldDefaults.colors(
                        focusedBorderColor = Color(0xFF00E5FF).copy(alpha = 0.7f),
                        unfocusedBorderColor = if (isDark) Color.White.copy(alpha = 0.14f) else Color.Black.copy(alpha = 0.12f),
                        focusedContainerColor = if (isDark) Color(0xFF0D1424) else Color(0xFFF8FAFC),
                        unfocusedContainerColor = if (isDark) Color(0xFF0D1424) else Color(0xFFF8FAFC),
                        focusedTextColor = colors.textPrimary,
                        unfocusedTextColor = colors.textPrimary,
                    ),
                    modifier = Modifier.fillMaxWidth(),
                )

                Spacer(Modifier.height(14.dp))

                // Scrollable Settings Content
                Column(
                    modifier = Modifier
                        .fillMaxSize()
                        .verticalScroll(rememberScrollState()),
                    verticalArrangement = Arrangement.spacedBy(16.dp),
                ) {
                    if (!anyVisible) {
                        Surface(
                            shape = RoundedCornerShape(20.dp),
                            color = if (isDark) Color(0xFF0D1424) else Color(0xFFF8FAFC),
                            border = BorderStroke(1.dp, glassBorder),
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Column(
                                modifier = Modifier.padding(24.dp),
                                horizontalAlignment = Alignment.CenterHorizontally,
                            ) {
                                Text("🔎", fontSize = 26.sp)
                                Spacer(Modifier.height(8.dp))
                                Text(
                                    text = "No settings match \"$searchQuery\"",
                                    fontSize = 14.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    color = colors.textPrimary,
                                )
                                Spacer(Modifier.height(6.dp))
                                TextButton(onClick = { searchQuery = "" }) {
                                    Text("Clear search", color = Color(0xFF00E5FF))
                                }
                            }
                        }
                    }

                    // Section 0: Google Account, Privacy & Data Deletion
                    if (matchAuthCard || matchPrivacyPolicy || matchAccountDeletionLink || matchUsageAnalytics) {
                        SettingsSection(icon = Icons.Filled.Security, title = "Account, Privacy & Data", isDark = isDark) {
                            if (matchAuthCard) {
                                if (authUser != null) {
                                    Surface(
                                        shape = RoundedCornerShape(16.dp),
                                        color = if (isDark) Color(0xFF131D33) else Color(0xFFF1F5F9),
                                        border = BorderStroke(1.dp, Color(0xFF10B981).copy(alpha = 0.4f)),
                                        modifier = Modifier.fillMaxWidth(),
                                    ) {
                                        Column(modifier = Modifier.padding(14.dp)) {
                                            Row(
                                                modifier = Modifier.fillMaxWidth(),
                                                verticalAlignment = Alignment.CenterVertically,
                                                horizontalArrangement = Arrangement.SpaceBetween,
                                            ) {
                                                Row(
                                                    verticalAlignment = Alignment.CenterVertically,
                                                    modifier = Modifier.weight(1f),
                                                ) {
                                                    Surface(
                                                        shape = CircleShape,
                                                        color = Color(0xFF00E5FF).copy(alpha = 0.2f),
                                                        modifier = Modifier.size(44.dp),
                                                    ) {
                                                        Box(contentAlignment = Alignment.Center) {
                                                            val avatarModel = authUser.cachedPhotoPath ?: authUser.photoUrl
                                                            if (!avatarModel.isNullOrBlank()) {
                                                                AsyncImage(
                                                                    model = avatarModel,
                                                                    contentDescription = authUser.displayName,
                                                                    contentScale = ContentScale.Crop,
                                                                    modifier = Modifier
                                                                        .fillMaxSize()
                                                                        .clip(CircleShape),
                                                                )
                                                            } else {
                                                                Text(
                                                                    text = (authUser.displayName?.firstOrNull() ?: authUser.email?.firstOrNull() ?: 'U').uppercase(),
                                                                    fontSize = 18.sp,
                                                                    fontWeight = FontWeight.Bold,
                                                                    color = colors.textPrimary,
                                                                )
                                                            }
                                                        }
                                                    }

                                                    Spacer(Modifier.width(12.dp))

                                                    Column(modifier = Modifier.weight(1f)) {
                                                        Text(
                                                            text = authUser.displayName ?: "Google User",
                                                            fontSize = 14.sp,
                                                            fontWeight = FontWeight.Bold,
                                                            color = colors.textPrimary,
                                                            maxLines = 1,
                                                        )
                                                        Spacer(Modifier.height(2.dp))
                                                        Text(
                                                            text = authUser.email ?: "Firebase Authenticated",
                                                            fontSize = 12.sp,
                                                            color = colors.textSecondary,
                                                            maxLines = 1,
                                                        )
                                                    }
                                                }

                                                Surface(
                                                    shape = RoundedCornerShape(10.dp),
                                                    color = Color(0xFFEF4444).copy(alpha = 0.15f),
                                                    border = BorderStroke(1.dp, Color(0xFFEF4444).copy(alpha = 0.4f)),
                                                    modifier = Modifier.clickable(enabled = !authLoading) {
                                                        authManager?.signOut()
                                                    },
                                                ) {
                                                    Text(
                                                        text = "Sign Out",
                                                        fontSize = 12.sp,
                                                        fontWeight = FontWeight.Bold,
                                                        color = Color(0xFFEF4444),
                                                        modifier = Modifier.padding(horizontal = 10.dp, vertical = 6.dp),
                                                    )
                                                }
                                            }

                                            Spacer(Modifier.height(10.dp))
                                            Row(
                                                modifier = Modifier.fillMaxWidth(),
                                                horizontalArrangement = Arrangement.SpaceBetween,
                                                verticalAlignment = Alignment.CenterVertically,
                                            ) {
                                                Row(verticalAlignment = Alignment.CenterVertically) {
                                                    Box(
                                                        modifier = Modifier
                                                            .size(6.dp)
                                                            .clip(CircleShape)
                                                            .background(Color(0xFF10B981)),
                                                    )
                                                    Spacer(Modifier.width(6.dp))
                                                    Text(
                                                        text = "Firebase Auth Active",
                                                        fontSize = 11.sp,
                                                        fontWeight = FontWeight.Medium,
                                                        color = Color(0xFF10B981),
                                                    )
                                                }

                                                Text(
                                                    text = "Delete Account & Data",
                                                    fontSize = 11.5.sp,
                                                    fontWeight = FontWeight.SemiBold,
                                                    color = Color(0xFFEF4444),
                                                    modifier = Modifier
                                                        .clickable(enabled = !authLoading) {
                                                            showDeleteAccountDialog = true
                                                        }
                                                        .padding(vertical = 2.dp),
                                                )
                                            }
                                        }
                                    }
                                } else {
                                    Surface(
                                        shape = RoundedCornerShape(16.dp),
                                        color = if (isDark) Color(0xFF131D33) else Color(0xFFF1F5F9),
                                        border = BorderStroke(1.dp, if (isDark) Color.White.copy(alpha = 0.1f) else Color.Black.copy(alpha = 0.1f)),
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .clickable { onSignInGoogle?.invoke() },
                                    ) {
                                        Row(
                                            modifier = Modifier
                                                .fillMaxWidth()
                                                .padding(14.dp),
                                            verticalAlignment = Alignment.CenterVertically,
                                            horizontalArrangement = Arrangement.SpaceBetween,
                                        ) {
                                            Row(
                                                verticalAlignment = Alignment.CenterVertically,
                                                modifier = Modifier.weight(1f),
                                            ) {
                                                Surface(
                                                    shape = CircleShape,
                                                    color = if (isDark) Color.Black else Color.White,
                                                    border = if (isDark) BorderStroke(1.dp, Color(0xFF2D3748)) else null,
                                                    modifier = Modifier.size(40.dp),
                                                    shadowElevation = if (isDark) 0.dp else 2.dp,
                                                ) {
                                                    Box(contentAlignment = Alignment.Center, modifier = Modifier.padding(8.dp)) {
                                                        Image(
                                                            painter = painterResource(id = R.drawable.ic_google_logo),
                                                            contentDescription = "Google Logo",
                                                            modifier = Modifier.size(24.dp),
                                                            contentScale = ContentScale.Fit,
                                                        )
                                                    }
                                                }
                                                Spacer(Modifier.width(12.dp))
                                                Column {
                                                    Text(
                                                        text = "Sign in with Google",
                                                        fontSize = 14.sp,
                                                        fontWeight = FontWeight.Bold,
                                                        color = colors.textPrimary,
                                                    )
                                                    Spacer(Modifier.height(2.dp))
                                                    Text(
                                                        text = "Optional identity verification via Firebase",
                                                        fontSize = 11.sp,
                                                        color = colors.textSecondary,
                                                    )
                                                }
                                            }

                                            Surface(
                                                shape = RoundedCornerShape(10.dp),
                                                color = colors.primary.copy(alpha = 0.15f),
                                                border = BorderStroke(1.dp, colors.primary.copy(alpha = 0.4f)),
                                            ) {
                                                Text(
                                                    text = "Sign In",
                                                    fontSize = 12.sp,
                                                    fontWeight = FontWeight.Bold,
                                                    color = colors.primary,
                                                    modifier = Modifier.padding(horizontal = 12.dp, vertical = 7.dp),
                                                )
                                            }
                                        }
                                    }
                                }

                                if (!authStatus.isNullOrBlank()) {
                                    Spacer(Modifier.height(6.dp))
                                    Text(
                                        text = authStatus,
                                        fontSize = 11.sp,
                                        color = colors.textSecondary,
                                        modifier = Modifier.padding(horizontal = 4.dp),
                                    )
                                }
                            }

                            if (matchPrivacyPolicy) {
                                if (matchAuthCard) Spacer(Modifier.height(10.dp))
                                SettingsActionRow(
                                    icon = Icons.Filled.Policy,
                                    title = "Privacy Policy",
                                    desc = "How Aavija handles local Wi-Fi, camera & optional Google Sign-In.",
                                    onClick = { openExternalUrl(context, PRIVACY_POLICY_URL) },
                                    isDark = isDark,
                                )
                            }

                            if (matchUsageAnalytics) {
                                if (matchAuthCard || matchPrivacyPolicy) Spacer(Modifier.height(10.dp))
                                SettingsToggleRow(
                                    title = "Usage Analytics",
                                    subtitle = "Share pseudonymous app usage events (launches, session length, transfer outcomes and offline status) with Firebase. No file names, contents, contacts or account data are sent. Local Wi-Fi transfers work either way.",
                                    checked = settings.analyticsEnabled,
                                    onCheckedChange = { enabled ->
                                        updateSettings { runtime.settingsStore.setAnalyticsEnabled(enabled) }
                                    },
                                    isDark = isDark,
                                )
                            }

                            if (matchAccountDeletionLink) {
                                if (matchAuthCard || matchPrivacyPolicy || matchUsageAnalytics) Spacer(Modifier.height(10.dp))
                                SettingsActionRow(
                                    icon = Icons.Filled.DeleteOutline,
                                    title = "Account & Data Deletion Guide",
                                    desc = "View steps to delete your Firebase account or request data removal.",
                                    onClick = { openExternalUrl(context, ACCOUNT_DELETION_URL) },
                                    isDark = isDark,
                                )
                            }
                        }
                    }

                    // Section 1: Camera, Screen Capture & Background Lifecycle
                    if (matchAutoStop || matchScreenCapture || matchCameraLens || matchSensitivity) {
                        SettingsSection(icon = Icons.Filled.CameraAlt, title = "Camera, Capture & Background", isDark = isDark) {
                            var needsSpacer = false
                            if (matchAutoStop) {
                                SettingsToggleRow(
                                    title = "Auto-Stop Camera & Capture on Minimize/Close",
                                    subtitle = "Automatically turns off camera and screen recording when you minimize or close Aavija. Turn off to keep Gesture Mode active in the background.",
                                    checked = settings.autoStopOnBackground,
                                    onCheckedChange = { enabled ->
                                        updateSettings { runtime.settingsStore.setAutoStopOnBackground(enabled) }
                                    },
                                    isDark = isDark,
                                )
                                needsSpacer = true
                            }

                            if (matchScreenCapture) {
                                if (needsSpacer) Spacer(Modifier.height(12.dp))
                                SettingsToggleRow(
                                    title = "Screen Capture for Screenshots",
                                    subtitle = "Allow one-shot MediaProjection screenshots when you GRAB in Gesture Mode.",
                                    checked = settings.screenCaptureEnabled,
                                    onCheckedChange = { enabled ->
                                        updateSettings { runtime.settingsStore.setScreenCaptureEnabled(enabled) }
                                    },
                                    isDark = isDark,
                                )
                                needsSpacer = true
                            }

                            if (matchCameraLens) {
                                if (needsSpacer) Spacer(Modifier.height(14.dp))
                                SettingsSegmentedRow(
                                    title = "Preferred Camera Lens",
                                    subtitle = "Choose which camera detects GRAB and RELEASE gestures.",
                                    options = CameraLensPreference.entries,
                                    selected = settings.cameraLens,
                                    labelOf = { it.label },
                                    onSelect = { lens ->
                                        updateSettings { runtime.settingsStore.setCameraLens(lens) }
                                    },
                                    isDark = isDark,
                                )
                                needsSpacer = true
                            }

                            if (matchSensitivity) {
                                if (needsSpacer) Spacer(Modifier.height(14.dp))
                                SettingsSegmentedRow(
                                    title = "Gesture Sensitivity",
                                    subtitle = "Fast reacts quicker; Precise reduces accidental triggers.",
                                    options = GestureSensitivity.entries,
                                    selected = settings.gestureSensitivity,
                                    labelOf = { it.label },
                                    onSelect = { sens ->
                                        updateSettings { runtime.settingsStore.setGestureSensitivity(sens) }
                                    },
                                    isDark = isDark,
                                )
                            }
                        }
                    }

                    // Section 2: Network & Transfers
                    if (matchAutoDiscovery || matchAutoOpenPhotos || matchMaxFileSize) {
                        SettingsSection(icon = Icons.Filled.Wifi, title = "Network & Transfers", isDark = isDark) {
                            var needsSpacer = false
                            if (matchAutoDiscovery) {
                                SettingsToggleRow(
                                    title = "Automatic Wi-Fi mDNS Discovery",
                                    subtitle = "Scan local Wi-Fi automatically for Mac, Windows & Android peers.",
                                    checked = settings.autoDiscoveryEnabled,
                                    onCheckedChange = { enabled ->
                                        updateSettings { runtime.settingsStore.setAutoDiscoveryEnabled(enabled) }
                                    },
                                    isDark = isDark,
                                )
                                needsSpacer = true
                            }

                            if (matchAutoOpenPhotos) {
                                if (needsSpacer) Spacer(Modifier.height(12.dp))
                                SettingsToggleRow(
                                    title = "Auto-Open Received Photos",
                                    subtitle = "Open incoming images automatically in the edge-to-edge viewer.",
                                    checked = settings.autoOpenReceivedPhotos,
                                    onCheckedChange = { enabled ->
                                        updateSettings { runtime.settingsStore.setAutoOpenReceivedPhotos(enabled) }
                                    },
                                    isDark = isDark,
                                )
                                needsSpacer = true
                            }

                            if (matchMaxFileSize) {
                                if (needsSpacer) Spacer(Modifier.height(12.dp))
                                val sizeOptions = listOf(50, 200, 500, 1024, 0)
                                val currentLimit = if (settings.maxFileSizeMb in sizeOptions) settings.maxFileSizeMb else 200
                                SettingsSegmentedRow(
                                    title = "Max File Size Limit",
                                    subtitle = "Maximum size allowed per shared or received file.",
                                    options = sizeOptions,
                                    selected = currentLimit,
                                    labelOf = { mb ->
                                        when (mb) {
                                            0 -> "Unlimited"
                                            1024 -> "1 GB"
                                            else -> "$mb MB"
                                        }
                                    },
                                    onSelect = { mb ->
                                        updateSettings { runtime.settingsStore.setMaxFileSizeMb(mb) }
                                    },
                                    isDark = isDark,
                                )
                            }
                        }
                    }

                    // Section 3: Appearance & Feedback
                    if (matchTheme || matchSounds || matchHaptics || matchKeepAwake) {
                        SettingsSection(icon = Icons.Filled.Palette, title = "Appearance & Feedback", isDark = isDark) {
                            var needsSpacer = false
                            if (matchTheme) {
                                SettingsSegmentedRow(
                                    title = "Theme Mode",
                                    subtitle = "Switch between System, Dark, or Light appearance.",
                                    options = AppThemeMode.entries,
                                    selected = themeMode,
                                    labelOf = { mode ->
                                        when (mode) {
                                            AppThemeMode.SYSTEM -> "System"
                                            AppThemeMode.DARK -> "Dark"
                                            AppThemeMode.LIGHT -> "Light"
                                        }
                                    },
                                    onSelect = onThemeSelect,
                                    isDark = isDark,
                                )
                                needsSpacer = true
                            }

                            if (matchSounds) {
                                if (needsSpacer) Spacer(Modifier.height(12.dp))
                                SettingsToggleRow(
                                    title = "Sound Effects",
                                    subtitle = "Play subtle capture, transfer start, and completion chimes.",
                                    checked = settings.soundEffectsEnabled,
                                    onCheckedChange = { enabled ->
                                        updateSettings { runtime.settingsStore.setSoundEffectsEnabled(enabled) }
                                    },
                                    isDark = isDark,
                                )
                                needsSpacer = true
                            }

                            if (matchHaptics) {
                                if (needsSpacer) Spacer(Modifier.height(12.dp))
                                SettingsToggleRow(
                                    title = "Haptic Feedback",
                                    subtitle = "Vibrate on PIN entry actions and pairing alerts.",
                                    checked = settings.hapticsEnabled,
                                    onCheckedChange = { enabled ->
                                        updateSettings { runtime.settingsStore.setHapticsEnabled(enabled) }
                                    },
                                    isDark = isDark,
                                )
                                needsSpacer = true
                            }

                            if (matchKeepAwake) {
                                if (needsSpacer) Spacer(Modifier.height(12.dp))
                                SettingsToggleRow(
                                    title = "Keep Screen Awake in App",
                                    subtitle = "Prevent the display from sleeping while Aavija is open.",
                                    checked = settings.keepScreenAwake,
                                    onCheckedChange = { enabled ->
                                        updateSettings { runtime.settingsStore.setKeepScreenAwake(enabled) }
                                    },
                                    isDark = isDark,
                                )
                            }
                        }
                    }

                    // Section 4: Quick Actions & Tools
                    if (matchBlackout || matchGuide || matchHelp || (onOpenGemini != null && matchAssistant)) {
                        SettingsSection(icon = Icons.Filled.Bolt, title = "Quick Actions", isDark = isDark) {
                            var needsSpacer = false
                            if (matchBlackout) {
                                SettingsActionRow(
                                    icon = Icons.Filled.Bolt,
                                    title = "Enter Magic Blackout Mode",
                                    desc = "Pitch-black screen with active gesture camera.",
                                    onClick = {
                                        onDismiss()
                                        onEnterBlackout()
                                    },
                                    isDark = isDark,
                                )
                                needsSpacer = true
                            }

                            if (matchGuide) {
                                if (needsSpacer) Spacer(Modifier.height(10.dp))
                                SettingsActionRow(
                                    icon = Icons.Filled.Movie,
                                    title = "Replay Intro",
                                    desc = "Watch the seven-scene first-launch walkthrough again.",
                                    onClick = {
                                        onDismiss()
                                        onOpenGuide()
                                    },
                                    isDark = isDark,
                                )
                                needsSpacer = true
                            }

                            if (matchHelp) {
                                if (needsSpacer) Spacer(Modifier.height(10.dp))
                                SettingsActionRow(
                                    icon = Icons.AutoMirrored.Filled.MenuBook,
                                    title = "Help & Setup",
                                    desc = "Install Aavija on macOS or Windows, plus pro tips.",
                                    onClick = {
                                        showHelp = true
                                    },
                                    isDark = isDark,
                                )
                                needsSpacer = true
                            }

                            if (onOpenGemini != null && matchAssistant) {
                                if (needsSpacer) Spacer(Modifier.height(10.dp))
                                SettingsActionRow(
                                    icon = Icons.Filled.AutoAwesome,
                                    title = "Open On-Device Assistant",
                                    desc = "Check connected devices, unpair peers & review gesture help offline.",
                                    onClick = {
                                        onDismiss()
                                        onOpenGemini()
                                    },
                                    isDark = isDark,
                                )
                            }
                        }
                    }

                    // Section 5: Security & Storage
                    if (matchPairedDevices || matchClearCache || matchResetPairing) {
                        SettingsSection(icon = Icons.Filled.Security, title = "Security & Storage", isDark = isDark) {
                            if (matchPairedDevices && pairedMacName != null) {
                                val isWin = pairedMacName.contains("Windows", ignoreCase = true) ||
                                    pairedMacName.contains("PC", ignoreCase = true)
                                Row(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .padding(vertical = 4.dp),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Row(verticalAlignment = Alignment.CenterVertically) {
                                        if (isWin) {
                                            Image(
                                                painter = painterResource(id = R.drawable.ic_windows_logo),
                                                contentDescription = "Windows PC",
                                                modifier = Modifier.size(18.dp),
                                            )
                                        } else {
                                            Image(
                                                painter = painterResource(id = R.drawable.ic_apple_logo_clean),
                                                contentDescription = "macOS",
                                                modifier = Modifier.size(18.dp),
                                                colorFilter = ColorFilter.tint(if (isDark) Color.White else Color.Black),
                                            )
                                        }
                                        Spacer(Modifier.width(10.dp))
                                        Column {
                                            Text(
                                                text = pairedMacName,
                                                fontSize = 13.sp,
                                                fontWeight = FontWeight.Bold,
                                                color = colors.textPrimary,
                                            )
                                            Text(
                                                text = if (isWin) "Windows PC • TLS 1.3" else "macOS • TLS 1.3",
                                                fontSize = 11.sp,
                                                color = colors.textSecondary,
                                            )
                                        }
                                    }

                                    Surface(
                                        shape = RoundedCornerShape(10.dp),
                                        color = Color(0xFFEF4444).copy(alpha = 0.15f),
                                        border = BorderStroke(1.dp, Color(0xFFEF4444).copy(alpha = 0.4f)),
                                        modifier = Modifier.clickable {
                                            onUnpairDevice?.invoke(pairedMacName)
                                        },
                                    ) {
                                        Text(
                                            text = "Unpair ✕",
                                            fontSize = 11.sp,
                                            fontWeight = FontWeight.Bold,
                                            color = Color(0xFFFF5252),
                                            modifier = Modifier.padding(horizontal = 10.dp, vertical = 6.dp),
                                        )
                                    }
                                }
                                Spacer(Modifier.height(8.dp))
                            }

                            if (matchPairedDevices && pairedPhoneName != null) {
                                Row(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .padding(vertical = 4.dp),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Row(verticalAlignment = Alignment.CenterVertically) {
                                        Text("📱", fontSize = 16.sp)
                                        Spacer(Modifier.width(10.dp))
                                        Column {
                                            Text(
                                                text = pairedPhoneName,
                                                fontSize = 13.sp,
                                                fontWeight = FontWeight.Bold,
                                                color = colors.textPrimary,
                                            )
                                            Text(
                                                text = "Android Phone • Paired",
                                                fontSize = 11.sp,
                                                color = colors.textSecondary,
                                            )
                                        }
                                    }

                                    Surface(
                                        shape = RoundedCornerShape(10.dp),
                                        color = Color(0xFFEF4444).copy(alpha = 0.15f),
                                        border = BorderStroke(1.dp, Color(0xFFEF4444).copy(alpha = 0.4f)),
                                        modifier = Modifier.clickable {
                                            onUnpairDevice?.invoke(pairedPhoneName)
                                        },
                                    ) {
                                        Text(
                                            text = "Unpair ✕",
                                            fontSize = 11.sp,
                                            fontWeight = FontWeight.Bold,
                                            color = Color(0xFFFF5252),
                                            modifier = Modifier.padding(horizontal = 10.dp, vertical = 6.dp),
                                        )
                                    }
                                }
                                Spacer(Modifier.height(8.dp))
                            }

                            if (matchClearCache) {
                                val sizeLabel = Formatter.formatShortFileSize(context, cacheBytes)
                                SettingsActionRow(
                                    icon = Icons.Filled.CleaningServices,
                                    title = "Clear Temporary Cache ($sizeLabel)",
                                    desc = cacheClearedBanner ?: "Remove cached screenshots and staged outgoing temp files.",
                                    onClick = {
                                        val freed = runtime.clearTemporaryCache()
                                        cacheBytes = computeTempCacheSize(context)
                                        cacheClearedBanner = "Freed ${Formatter.formatShortFileSize(context, freed)}"
                                    },
                                    isDark = isDark,
                                )
                                if (matchResetPairing) Spacer(Modifier.height(8.dp))
                            }

                            if (matchResetPairing) {
                                SettingsActionRow(
                                    icon = Icons.Filled.Key,
                                    title = "Reset All Paired Devices",
                                    desc = "Clear all pinned TLS 1.3 certificates and pairing tokens.",
                                    onClick = { showResetPairingDialog = true },
                                    isDark = isDark,
                                    isDestructive = true,
                                )
                            }
                        }
                    }

                    // Section 6: About & Developer Credits
                    if (matchAbout) {
                        SettingsSection(icon = Icons.Filled.Info, title = "About Aavija", isDark = isDark) {
                            val versionText = remember(context) {
                                runCatching {
                                    val pInfo = if (android.os.Build.VERSION.SDK_INT >= 33) {
                                        context.packageManager.getPackageInfo(
                                            context.packageName,
                                            android.content.pm.PackageManager.PackageInfoFlags.of(0)
                                        )
                                    } else {
                                        @Suppress("DEPRECATION")
                                        context.packageManager.getPackageInfo(context.packageName, 0)
                                    }
                                    val vCode = if (android.os.Build.VERSION.SDK_INT >= 28) {
                                        pInfo.longVersionCode
                                    } else {
                                        @Suppress("DEPRECATION")
                                        pInfo.versionCode.toLong()
                                    }
                                    "v${pInfo.versionName ?: "1.2.0"} ($vCode)"
                                }.getOrDefault("v1.2.0")
                            }
                            Column(modifier = Modifier.padding(vertical = 4.dp)) {
                                Text(
                                    text = "Aavija (આવી જા) $versionText",
                                    fontSize = 14.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = colors.textPrimary,
                                )
                                Spacer(Modifier.height(4.dp))
                                Text(
                                    text = "Native hand-gesture file & screenshot sharing over local Wi-Fi without cloud servers.",
                                    fontSize = 12.sp,
                                    color = colors.textSecondary,
                                    lineHeight = 16.sp,
                                )
                                Spacer(Modifier.height(12.dp))

                                Row(
                                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Surface(
                                        shape = RoundedCornerShape(10.dp),
                                        color = if (isDark) Color(0xFF19233C) else Color(0xFFE2E8F0),
                                        modifier = Modifier.clickable {
                                            openExternalUrl(context, "https://www.instagram.com/latestinssan/")
                                        },
                                    ) {
                                        Text(
                                            text = "📸 @latestinssan",
                                            fontSize = 11.5.sp,
                                            fontWeight = FontWeight.SemiBold,
                                            color = Color(0xFFFF4081),
                                            modifier = Modifier.padding(horizontal = 10.dp, vertical = 6.dp),
                                        )
                                    }

                                    Surface(
                                        shape = RoundedCornerShape(10.dp),
                                        color = if (isDark) Color(0xFF19233C) else Color(0xFFE2E8F0),
                                        modifier = Modifier.clickable {
                                            openExternalUrl(context, "https://aavija.ponsrischool.in")
                                        },
                                    ) {
                                        Text(
                                            text = "🌐 aavija.ponsrischool.in",
                                            fontSize = 11.5.sp,
                                            fontWeight = FontWeight.SemiBold,
                                            color = Color(0xFF00E5FF),
                                            modifier = Modifier.padding(horizontal = 10.dp, vertical = 6.dp),
                                        )
                                    }
                                }
                            }
                        }
                    }

                    Spacer(Modifier.height(8.dp))
                }
            }
        }
    }

    if (showHelp) {
        HelpSheet(onDismiss = { showHelp = false })
    }

    if (showDeleteAccountDialog) {
        AlertDialog(
            onDismissRequest = { showDeleteAccountDialog = false },
            containerColor = if (isDark) Color(0xFF0F172A) else Color.White,
            title = {
                Text(
                    text = "Delete Account & Data?",
                    fontWeight = FontWeight.Bold,
                    color = colors.textPrimary,
                )
            },
            text = {
                Text(
                    text = "This permanently deletes your Firebase Authentication account, revokes Google Sign-In access for Aavija, and removes your cached profile avatar and email from this device.",
                    fontSize = 13.sp,
                    color = colors.textSecondary,
                )
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        showDeleteAccountDialog = false
                        authManager?.deleteAccount { _, _ -> }
                    },
                ) {
                    Text("Delete Permanently", color = Color(0xFFEF4444), fontWeight = FontWeight.Bold)
                }
            },
            dismissButton = {
                TextButton(onClick = { showDeleteAccountDialog = false }) {
                    Text("Cancel", color = colors.textSecondary)
                }
            },
        )
    }

    if (showResetPairingDialog) {
        AlertDialog(
            onDismissRequest = { showResetPairingDialog = false },
            containerColor = if (isDark) Color(0xFF0F172A) else Color.White,
            title = {
                Text(
                    text = "Reset All Paired Devices?",
                    fontWeight = FontWeight.Bold,
                    color = colors.textPrimary,
                )
            },
            text = {
                Text(
                    text = "All pinned TLS 1.3 device certificates and session tokens will be removed. You will need a 6-digit PIN to pair again.",
                    fontSize = 13.sp,
                    color = colors.textSecondary,
                )
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        showResetPairingDialog = false
                        onResetPairing()
                    },
                ) {
                    Text("Reset All", color = Color(0xFFEF4444), fontWeight = FontWeight.Bold)
                }
            },
            dismissButton = {
                TextButton(onClick = { showResetPairingDialog = false }) {
                    Text("Cancel", color = colors.textSecondary)
                }
            },
        )
    }
}

private fun matchesQuery(query: String, vararg terms: String): Boolean {
    val q = query.trim().lowercase()
    if (q.isEmpty()) return true
    return terms.any { it.lowercase().contains(q) }
}

private fun openExternalUrl(context: Context, url: String) {
    runCatching {
        context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
    }
}

private fun computeTempCacheSize(context: Context): Long {
    val dirs = listOf(
        File(context.cacheDir, "screenshots"),
        File(context.filesDir, "outgoing"),
    )
    return dirs.sumOf { dir ->
        if (!dir.exists()) 0L
        else dir.walkBottomUp().filter { it.isFile }.sumOf { it.length() }
    }
}

@Composable
private fun SettingsSection(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    title: String,
    isDark: Boolean,
    content: @Composable () -> Unit,
) {
    Surface(
        shape = RoundedCornerShape(20.dp),
        color = if (isDark) Color(0xFF0D1424) else Color(0xFFF8FAFC),
        border = BorderStroke(1.dp, if (isDark) Color.White.copy(alpha = 0.08f) else Color.Black.copy(alpha = 0.08f)),
        modifier = Modifier.fillMaxWidth(),
    ) {
        Column(modifier = Modifier.padding(16.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Icon(
                    imageVector = icon,
                    contentDescription = null,
                    tint = if (isDark) Color(0xFF6FE0F2) else Color(0xFF0284C7),
                    modifier = Modifier.size(18.dp),
                )
                Spacer(Modifier.width(9.dp))
                Text(
                    text = title,
                    fontSize = 13.sp,
                    fontWeight = FontWeight.Bold,
                    color = if (isDark) Color(0xFFCBD5E1) else Color(0xFF334155),
                )
            }
            Spacer(Modifier.height(12.dp))
            content()
        }
    }
}

@Composable
private fun <T> SettingsSegmentedRow(
    title: String,
    subtitle: String,
    options: List<T>,
    selected: T,
    labelOf: (T) -> String,
    onSelect: (T) -> Unit,
    isDark: Boolean,
) {
    val colors = LocalAavijaColors.current
    Column(modifier = Modifier.fillMaxWidth()) {
        Text(
            text = title,
            fontSize = 13.sp,
            fontWeight = FontWeight.SemiBold,
            color = if (isDark) Color.White else Color(0xFF0F172A),
        )
        Text(
            text = subtitle,
            fontSize = 11.sp,
            color = if (isDark) Color(0xFF94A3B8) else Color(0xFF64748B),
            lineHeight = 15.sp,
        )
        Spacer(Modifier.height(8.dp))
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(14.dp))
                .background(if (isDark) Color(0xFF131D33) else Color(0xFFF1F5F9))
                .padding(4.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
        ) {
            options.forEach { item ->
                val isSelected = selected == item
                Surface(
                    shape = RoundedCornerShape(10.dp),
                    color = if (isSelected) Color(0xFF00E5FF) else Color.Transparent,
                    modifier = Modifier
                        .weight(1f)
                        .clickable { onSelect(item) },
                ) {
                    Box(
                        modifier = Modifier.padding(vertical = 8.dp),
                        contentAlignment = Alignment.Center,
                    ) {
                        Text(
                            text = labelOf(item),
                            fontSize = 12.sp,
                            fontWeight = if (isSelected) FontWeight.Bold else FontWeight.Medium,
                            color = if (isSelected) Color(0xFF060911) else colors.textSecondary,
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun SettingsToggleRow(
    title: String,
    subtitle: String,
    checked: Boolean,
    onCheckedChange: (Boolean) -> Unit,
    isDark: Boolean,
) {
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(modifier = Modifier.weight(1f).padding(end = 12.dp)) {
            Text(
                text = title,
                fontSize = 13.sp,
                fontWeight = FontWeight.SemiBold,
                color = if (isDark) Color.White else Color(0xFF0F172A),
            )
            Text(
                text = subtitle,
                fontSize = 11.sp,
                color = if (isDark) Color(0xFF94A3B8) else Color(0xFF64748B),
                lineHeight = 15.sp,
            )
        }

        Switch(
            checked = checked,
            onCheckedChange = onCheckedChange,
            colors = SwitchDefaults.colors(
                checkedThumbColor = Color(0xFF060911),
                checkedTrackColor = Color(0xFF00E5FF),
                uncheckedThumbColor = Color(0xFF94A3B8),
                uncheckedTrackColor = if (isDark) Color(0xFF1E293B) else Color(0xFFE2E8F0),
            ),
        )
    }
}

@Composable
private fun SettingsActionRow(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    title: String,
    desc: String,
    onClick: () -> Unit,
    isDark: Boolean,
    isDestructive: Boolean = false,
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(12.dp))
            .clickable(onClick = onClick)
            .padding(vertical = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(
            imageVector = icon,
            contentDescription = null,
            tint = if (isDestructive) Color(0xFFEF4444) else if (isDark) Color(0xFF6FE0F2) else Color(0xFF0284C7),
            modifier = Modifier.size(22.dp),
        )
        Spacer(Modifier.width(12.dp))
        Column(modifier = Modifier.weight(1f)) {
            Text(
                text = title,
                fontSize = 13.sp,
                fontWeight = FontWeight.Bold,
                color = if (isDestructive) Color(0xFFEF4444) else (if (isDark) Color.White else Color(0xFF0F172A)),
            )
            Text(
                text = desc,
                fontSize = 11.sp,
                color = if (isDark) Color(0xFF94A3B8) else Color(0xFF64748B),
            )
        }
        Text(
            text = "→",
            fontSize = 14.sp,
            fontWeight = FontWeight.Bold,
            color = if (isDestructive) Color(0xFFEF4444) else Color(0xFF00E5FF),
        )
    }
}
