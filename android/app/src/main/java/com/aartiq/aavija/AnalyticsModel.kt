package com.aartiq.aavija

import java.util.Locale
import java.util.UUID

/**
 * Pure, Android-free helpers for the analytics taxonomy.
 *
 * Keeping the bucketing and the transfer/session state machines here means they
 * can be unit tested on the JVM without Firebase, SharedPreferences or a device.
 * Nothing in this file collects a filename, path, file content, contact detail
 * or precise location.
 */
object AnalyticsModel {

    const val PLATFORM_ANDROID = "android"
    const val METHOD_LOCAL_WIFI_TLS = "local_wifi_tls"

    /** Firebase event names. Keep these stable: dashboards depend on them. */
    object Event {
        const val APP_OPEN = "aavija_app_open"
        const val TRANSFER_STARTED = "aavija_transfer_started"
        const val TRANSFER_SUCCESS = "aavija_transfer_success"
        const val TRANSFER_FAILED = "aavija_transfer_failed"
        const val TRANSFER_CANCELLED = "aavija_transfer_cancelled"
        const val SESSION_STARTED = "aavija_session_started"
        const val SESSION_ENDED = "aavija_session_ended"
    }

    /** Shared and event-specific parameter names (all <= 40 chars). */
    object Param {
        const val EVENT_ID = "event_id"
        const val APP_VERSION = "app_version"
        const val PLATFORM = "platform"

        /**
         * Custom, registrable dimension used to group all three platforms.
         * GA4's built-in `platform` is reserved, so reports use this one.
         */
        const val APP_PLATFORM = "app_platform"
        const val OS_VERSION = "os_version"
        const val INTERNET_AVAILABLE = "internet_available"
        const val LOCAL_WIFI_AVAILABLE = "local_wifi_available"
        const val LAUNCH_TYPE = "launch_type"

        const val TRANSFER_DIRECTION = "transfer_direction"
        const val SOURCE_PLATFORM = "source_platform"
        const val DESTINATION_PLATFORM = "destination_platform"
        const val FILE_CATEGORY = "file_category"
        const val FILE_SIZE_BUCKET = "file_size_bucket"
        const val TRANSFER_DURATION_BUCKET = "transfer_duration_bucket"
        const val TRANSFER_METHOD = "transfer_method"
        const val TRANSFER_ID = "transfer_id"
        const val CONFIRMATION = "confirmation"

        const val SESSION_DURATION_BUCKET = "session_duration_bucket"
        const val SESSION_DURATION_SECONDS = "session_duration_seconds"
        const val HAD_SUCCESSFUL_TRANSFER = "had_successful_transfer"
        const val SESSION_INTERNET_STATE = "session_internet_state"
        const val SESSION_END_REASON = "session_end_reason"
    }

    /** Values are short strings; Firebase accepts up to 100 characters per value. */
    fun newEventId(): String = UUID.randomUUID().toString()

    fun flag(value: Boolean): String = if (value) "true" else "false"

    /**
     * Broad buckets only — never exact sizes. The boundaries are chosen so that
     * a bucket cannot identify a particular file.
     */
    fun sizeBucket(bytes: Long): String = when {
        bytes <= 0L -> "unknown"
        bytes < 1L * MB -> "lt_1mb"
        bytes < 10L * MB -> "1_10mb"
        bytes < 100L * MB -> "10_100mb"
        else -> "ge_100mb"
    }

    /** Duration buckets for a single file transfer. */
    fun transferDurationBucket(durationMs: Long): String = when {
        durationMs < 0L -> "unknown"
        durationMs < 5_000L -> "lt_5s"
        durationMs < 30_000L -> "5_30s"
        durationMs < 2 * 60_000L -> "30_120s"
        else -> "ge_120s"
    }

    /** Active foreground time buckets for a session (not wall-clock time). */
    fun sessionDurationBucket(activeMs: Long): String = when {
        activeMs < 0L -> "unknown"
        activeMs < 10_000L -> "lt_10s"
        activeMs < 60_000L -> "10_60s"
        activeMs < 5 * 60_000L -> "1_5m"
        activeMs < 15 * 60_000L -> "5_15m"
        else -> "ge_15m"
    }

    fun activeSeconds(activeMs: Long): Long =
        if (activeMs <= 0L) 0L else activeMs / 1000L

    /**
     * Coarse category derived from a MIME type or extension. The caller may pass
     * a MIME type, but must never pass a filename or path — only the extracted
     * type is used here.
     */
    fun fileCategory(mimeType: String?): String {
        val value = mimeType?.trim()?.lowercase(Locale.ROOT).orEmpty()
        return when {
            value.startsWith("image/") -> "photo"
            value.startsWith("video/") -> "video"
            value.startsWith("application/pdf") ||
                value.startsWith("application/msword") ||
                value.startsWith("application/vnd.openxmlformats-officedocument") ||
                value.startsWith("application/vnd.ms-") ||
                value.startsWith("application/rtf") ||
                value.startsWith("text/") -> "document"
            else -> "other"
        }
    }

    /** Extension-only version used where a MIME type was never resolved. */
    fun fileCategoryFromExtension(name: String?): String {
        val ext = name?.substringAfterLast('.', "")?.lowercase(Locale.ROOT) ?: ""
        return when (ext) {
            "jpg", "jpeg", "png", "heic", "heif", "webp", "gif", "bmp" -> "photo"
            "mp4", "mov", "m4v", "mkv", "avi", "webm" -> "video"
            "pdf", "doc", "docx", "xls", "xlsx", "ppt", "pptx", "txt", "rtf", "csv" -> "document"
            else -> "other"
        }
    }

    /** Describes internet availability across a session without storing a history. */
    fun sessionInternetState(sawOffline: Boolean, sawOnline: Boolean): String = when {
        sawOffline && sawOnline -> "offline_to_online"
        sawOffline -> "offline_only"
        sawOnline -> "online_only"
        else -> "unknown"
    }

    const val CONFIRMATION_RECEIVER_COMMIT = "receiver_commit"
    const val CONFIRMATION_RECEIVER_VERDICT = "receiver_verdict"

    /**
     * Foreground-only session clock. Time spent in the background is never
     * accumulated, and only one boolean state is kept per foreground/background
     * transition — no continuous interaction history.
     */
    class SessionClock(private val now: () -> Long = { System.currentTimeMillis() }) {
        private var foregroundSinceMs: Long? = null
        private var accumulatedMs = 0L

        val activeMs: Long get() = accumulatedMs + (foregroundSinceMs?.let { now() - it } ?: 0L)
        val isForeground: Boolean get() = foregroundSinceMs != null

        fun onForeground(): Long {
            if (foregroundSinceMs == null) foregroundSinceMs = now()
            return activeMs
        }

        fun onBackground(): Long {
            val started = foregroundSinceMs ?: return activeMs
            accumulatedMs += maxOf(0L, now() - started)
            foregroundSinceMs = null
            return activeMs
        }

        /** Restores accumulated active time from persisted state. */
        fun restore(accumulatedMs: Long) {
            this.accumulatedMs = maxOf(0L, accumulatedMs)
            foregroundSinceMs = null
        }
    }

    /**
     * Bounded, restart-safe dedup for transfer lifecycle events.
     *
     * A stable local transfer id is generated once per transfer; each terminal
     * event is emitted at most once even if a callback is retried or the app is
     * restarted mid-transfer.
     */
    class TransferDedup(private val maxEntries: Int = DEFAULT_MAX_ENTRIES) {
        private val seen = LinkedHashMap<String, Unit>(maxEntries, 0.75f, true)

        fun isNew(transferId: String, eventName: String): Boolean {
            val key = "$transferId\u0000$eventName"
            if (seen.containsKey(key)) return false
            seen[key] = Unit
            trimLocked()
            return true
        }

        fun restore(keys: Collection<String>) {
            keys.forEach { seen[it] = Unit }
            trimLocked()
        }

        private fun trimLocked() {
            val iterator = seen.keys.iterator()
            while (seen.size > maxEntries && iterator.hasNext()) {
                seen.remove(iterator.next())
            }
        }

        fun keys(): Set<String> = seen.keys.toSet()

        fun key(transferId: String, eventName: String): String = "$transferId\u0000$eventName"

        private companion object {
            const val DEFAULT_MAX_ENTRIES = 200
        }
    }

    private const val MB = 1024L * 1024L
}
