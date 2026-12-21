package com.aartiq.aavija

import android.content.Context
import android.content.SharedPreferences
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

enum class CameraLensPreference(val label: String) {
    FRONT("Front"),
    BACK("Back"),
}

enum class GestureSensitivity(
    val label: String,
    val windowSize: Int,
    val minStableFrames: Int,
    val minHoldMs: Long,
) {
    FAST("Fast", windowSize = 4, minStableFrames = 3, minHoldMs = 250L),
    BALANCED("Balanced", windowSize = 5, minStableFrames = 4, minHoldMs = 500L),
    PRECISE("Precise", windowSize = 6, minStableFrames = 5, minHoldMs = 750L),
}

data class AavijaSettings(
    val themeMode: AppThemeMode = AppThemeMode.SYSTEM,
    val autoStopOnBackground: Boolean = true,
    val screenCaptureEnabled: Boolean = true,
    val autoDiscoveryEnabled: Boolean = true,
    val cameraLens: CameraLensPreference = CameraLensPreference.FRONT,
    val gestureSensitivity: GestureSensitivity = GestureSensitivity.BALANCED,
    val soundEffectsEnabled: Boolean = true,
    val hapticsEnabled: Boolean = true,
    val autoOpenReceivedPhotos: Boolean = true,
    val keepScreenAwake: Boolean = false,
    val maxFileSizeMb: Int = 200,
    val analyticsEnabled: Boolean = true,
) {
    val maxFileBytes: Long
        get() = if (maxFileSizeMb <= 0) Long.MAX_VALUE else maxFileSizeMb.toLong() * 1024L * 1024L
}

/**
 * Persisted settings store for Aavija, backed by SharedPreferences and exposed
 * via [StateFlow] so the UI, foreground service, and camera stay synchronized.
 */
class AavijaSettingsStore private constructor(context: Context) {

    companion object {
        private const val PREFS_NAME = "aavija_settings"

        private const val KEY_THEME_MODE = "theme_mode"
        private const val KEY_AUTO_STOP_BG = "auto_stop_on_background"
        private const val KEY_SCREEN_CAPTURE = "screen_capture_enabled"
        private const val KEY_AUTO_DISCOVERY = "auto_discovery_enabled"
        private const val KEY_CAMERA_LENS = "camera_lens"
        private const val KEY_GESTURE_SENSITIVITY = "gesture_sensitivity"
        private const val KEY_SOUND_EFFECTS = "sound_effects_enabled"
        private const val KEY_HAPTICS = "haptics_enabled"
        private const val KEY_AUTO_OPEN_PHOTOS = "auto_open_received_photos"
        private const val KEY_KEEP_SCREEN_AWAKE = "keep_screen_awake"
        private const val KEY_MAX_FILE_SIZE_MB = "max_file_size_mb"
        private const val KEY_ANALYTICS_ENABLED = "analytics_enabled"

        @Volatile
        private var instance: AavijaSettingsStore? = null

        fun get(context: Context): AavijaSettingsStore =
            instance ?: synchronized(this) {
                instance ?: AavijaSettingsStore(context.applicationContext).also { instance = it }
            }
    }

    private val prefs: SharedPreferences =
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    private val _state = MutableStateFlow(load())
    val state: StateFlow<AavijaSettings> = _state.asStateFlow()

    private fun load(): AavijaSettings {
        val theme = runCatching {
            AppThemeMode.valueOf(prefs.getString(KEY_THEME_MODE, AppThemeMode.SYSTEM.name)!!)
        }.getOrDefault(AppThemeMode.SYSTEM)

        val lens = runCatching {
            CameraLensPreference.valueOf(prefs.getString(KEY_CAMERA_LENS, CameraLensPreference.FRONT.name)!!)
        }.getOrDefault(CameraLensPreference.FRONT)

        val sensitivity = runCatching {
            GestureSensitivity.valueOf(prefs.getString(KEY_GESTURE_SENSITIVITY, GestureSensitivity.BALANCED.name)!!)
        }.getOrDefault(GestureSensitivity.BALANCED)

        return AavijaSettings(
            themeMode = theme,
            autoStopOnBackground = prefs.getBoolean(KEY_AUTO_STOP_BG, true),
            screenCaptureEnabled = prefs.getBoolean(KEY_SCREEN_CAPTURE, true),
            autoDiscoveryEnabled = prefs.getBoolean(KEY_AUTO_DISCOVERY, true),
            cameraLens = lens,
            gestureSensitivity = sensitivity,
            soundEffectsEnabled = prefs.getBoolean(KEY_SOUND_EFFECTS, true),
            hapticsEnabled = prefs.getBoolean(KEY_HAPTICS, true),
            autoOpenReceivedPhotos = prefs.getBoolean(KEY_AUTO_OPEN_PHOTOS, true),
            keepScreenAwake = prefs.getBoolean(KEY_KEEP_SCREEN_AWAKE, false),
            maxFileSizeMb = prefs.getInt(KEY_MAX_FILE_SIZE_MB, 200),
            analyticsEnabled = prefs.getBoolean(KEY_ANALYTICS_ENABLED, true),
        )
    }

    private inline fun update(transform: (AavijaSettings) -> AavijaSettings) {
        val updated = transform(_state.value)
        _state.value = updated
        prefs.edit()
            .putString(KEY_THEME_MODE, updated.themeMode.name)
            .putBoolean(KEY_AUTO_STOP_BG, updated.autoStopOnBackground)
            .putBoolean(KEY_SCREEN_CAPTURE, updated.screenCaptureEnabled)
            .putBoolean(KEY_AUTO_DISCOVERY, updated.autoDiscoveryEnabled)
            .putString(KEY_CAMERA_LENS, updated.cameraLens.name)
            .putString(KEY_GESTURE_SENSITIVITY, updated.gestureSensitivity.name)
            .putBoolean(KEY_SOUND_EFFECTS, updated.soundEffectsEnabled)
            .putBoolean(KEY_HAPTICS, updated.hapticsEnabled)
            .putBoolean(KEY_AUTO_OPEN_PHOTOS, updated.autoOpenReceivedPhotos)
            .putBoolean(KEY_KEEP_SCREEN_AWAKE, updated.keepScreenAwake)
            .putInt(KEY_MAX_FILE_SIZE_MB, updated.maxFileSizeMb)
            .putBoolean(KEY_ANALYTICS_ENABLED, updated.analyticsEnabled)
            .apply()
    }

    fun setThemeMode(mode: AppThemeMode) = update { it.copy(themeMode = mode) }
    fun setAutoStopOnBackground(enabled: Boolean) = update { it.copy(autoStopOnBackground = enabled) }
    fun setScreenCaptureEnabled(enabled: Boolean) = update { it.copy(screenCaptureEnabled = enabled) }
    fun setAutoDiscoveryEnabled(enabled: Boolean) = update { it.copy(autoDiscoveryEnabled = enabled) }
    fun setMaxFileSizeMb(mb: Int) = update { it.copy(maxFileSizeMb = mb) }
    fun setCameraLens(lens: CameraLensPreference) = update { it.copy(cameraLens = lens) }
    fun setGestureSensitivity(sensitivity: GestureSensitivity) = update { it.copy(gestureSensitivity = sensitivity) }
    fun setSoundEffectsEnabled(enabled: Boolean) = update { it.copy(soundEffectsEnabled = enabled) }
    fun setHapticsEnabled(enabled: Boolean) = update { it.copy(hapticsEnabled = enabled) }
    fun setAutoOpenReceivedPhotos(enabled: Boolean) = update { it.copy(autoOpenReceivedPhotos = enabled) }
    fun setKeepScreenAwake(enabled: Boolean) = update { it.copy(keepScreenAwake = enabled) }
    fun setAnalyticsEnabled(enabled: Boolean) = update { it.copy(analyticsEnabled = enabled) }
}
