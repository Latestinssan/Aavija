package com.aartiq.aavija

import android.content.Context
import android.content.SharedPreferences
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import com.google.firebase.analytics.FirebaseAnalytics

/**
 * Single thin wrapper around the Firebase Analytics SDK that is already part of
 * the app. There is deliberately no second upload queue: Firebase persists
 * events locally, batches them and retries when connectivity returns.
 *
 * Privacy rules enforced here:
 *  - no filenames, paths, contents, contacts, email, account IDs or location;
 *  - no user properties tied to optional Google Sign-In;
 *  - one app-open event per process, one terminal event per local transfer id;
 *  - collection is off until the persisted consent setting enables it.
 */
object AavijaAnalytics {

    data class TransferScope(
        val transferId: String,
        val startedAtMs: Long,
        val direction: String,
        val sourcePlatform: String,
        val destinationPlatform: String,
        val fileCategory: String,
        val sizeBytes: Long,
    )

    private const val PREFS_NAME = "aavija_analytics"
    private const val KEY_SESSION_ACTIVE = "session_active"
    private const val KEY_SESSION_ACCUMULATED_MS = "session_accumulated_ms"
    private const val KEY_SESSION_HAD_TRANSFER = "session_had_transfer"
    private const val KEY_SESSION_SAW_OFFLINE = "session_saw_offline"
    private const val KEY_SESSION_SAW_ONLINE = "session_saw_online"
    private const val KEY_DEDUP_KEYS = "dedup_keys"

    private val lock = Any()
    private val sessionClock = AnalyticsModel.SessionClock()
    private val dedup = AnalyticsModel.TransferDedup()

    private lateinit var appContext: Context
    private lateinit var prefs: SharedPreferences
    private var firebase: FirebaseAnalytics? = null
    private var connectivityWatcher: AutoCloseable? = null
    private var initialized = false
    private var appVersion = "unknown"

    @Volatile
    private var enabled = false

    /** Process-scoped: a fresh process logs exactly one app open. */
    private var appOpenLogged = false

    /** Number of started-but-not-stopped activities; > 0 means foreground. */
    private var visibleActivities = 0

    /**
     * A rotation produces onStop(old) then onStart(new). Delaying the session
     * end by a fraction of a second keeps one continuous foreground session.
     */
    private val mainHandler = Handler(Looper.getMainLooper())
    private var pendingSessionEnd: Runnable? = null
    private var sessionActive = false
    private var hadSuccessfulTransfer = false
    private var sawOffline = false
    private var sawOnline = false

    /** Initialise once, using the existing FirebaseApp. Never re-initialise Firebase. */
    fun init(context: Context, analyticsEnabled: Boolean) {
        synchronized(lock) {
            if (initialized) {
                setEnabled(analyticsEnabled)
                return
            }
            appContext = context.applicationContext
            prefs = appContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            appVersion = runCatching {
                @Suppress("DEPRECATION")
                appContext.packageManager.getPackageInfo(appContext.packageName, 0).versionName
            }.getOrNull() ?: "unknown"
            restoreDedupLocked()
            firebase = runCatching { FirebaseAnalytics.getInstance(appContext) }.getOrNull()
            // Internet changes are recorded only to classify a session as
            // offline / online / offline_to_online. They never gate transfers.
            connectivityWatcher = AavijaConnectivity.watch(appContext) { online ->
                synchronized(lock) {
                    if (sessionActive) {
                        if (online) sawOnline = true else sawOffline = true
                        saveSessionLocked()
                    }
                }
            }
            initialized = true
        }
        setEnabled(analyticsEnabled)
        recoverPreviousSession()
    }

    fun setEnabled(value: Boolean) {
        synchronized(lock) {
            val wasEnabled = enabled
            enabled = value
            runCatching { firebase?.setAnalyticsCollectionEnabled(value) }
            if (wasEnabled && !value) {
                // Consent withdrawn: finish/forget the session locally without
                // emitting an event, and stop accepting further events.
                pendingSessionEnd?.let { mainHandler.removeCallbacks(it) }
                pendingSessionEnd = null
                if (sessionActive) sessionClock.onBackground()
                clearSessionLocked()
            } else if (!wasEnabled && value && initialized && visibleActivities > 0 && !sessionActive) {
                // Consent restored while the app is already foregrounded.
                startSessionLocked()
                sessionClock.onForeground()
            }
        }
    }

    fun isEnabled(): Boolean = synchronized(lock) { enabled }

    /** An anonymous local id used only to deduplicate lifecycle events. */
    fun newLocalTransferId(): String = AnalyticsModel.newEventId()

    /** One app open per fresh process; activity recreation never counts. */
    fun logAppOpen(launchType: String = "fresh_process") {
        synchronized(lock) {
            if (appOpenLogged) return
            appOpenLogged = true
            val net = AavijaConnectivity.snapshot(appContext)
            logLocked(
                AnalyticsModel.Event.APP_OPEN,
                AnalyticsModel.Param.LAUNCH_TYPE to launchType,
                AnalyticsModel.Param.INTERNET_AVAILABLE to AnalyticsModel.flag(net.internetAvailable),
                AnalyticsModel.Param.LOCAL_WIFI_AVAILABLE to AnalyticsModel.flag(net.localWifiAvailable),
            )
        }
    }

    /**
     * Begin tracking a real file transfer (bytes are about to move). The caller
     * must pass the returned scope to exactly one terminal event.
     */
    fun beginTransfer(
        direction: String,
        sourcePlatform: String,
        destinationPlatform: String,
        fileCategory: String,
        sizeBytes: Long,
        transferId: String = newLocalTransferId(),
    ): TransferScope {
        val scope = TransferScope(
            transferId = transferId,
            startedAtMs = System.currentTimeMillis(),
            direction = direction,
            sourcePlatform = sourcePlatform,
            destinationPlatform = destinationPlatform,
            fileCategory = fileCategory,
            sizeBytes = sizeBytes,
        )
        logTransferLocked(AnalyticsModel.Event.TRANSFER_STARTED, scope, null)
        return scope
    }

    fun transferStarted(
        transferId: String,
        direction: String,
        sourcePlatform: String,
        destinationPlatform: String,
        fileCategory: String,
        sizeBytes: Long,
    ): TransferScope = beginTransfer(
        direction = direction,
        sourcePlatform = sourcePlatform,
        destinationPlatform = destinationPlatform,
        fileCategory = fileCategory,
        sizeBytes = sizeBytes,
        transferId = transferId,
    )

    /**
     * Emit success only after the receiver committed a hash-verified file, or
     * (for phone->phone sends) after the receiver's "received" verdict.
     */
    fun transferSucceeded(scope: TransferScope, confirmation: String) {
        logTransferLocked(AnalyticsModel.Event.TRANSFER_SUCCESS, scope, confirmation)
        synchronized(lock) {
            hadSuccessfulTransfer = true
            saveSessionLocked()
        }
    }

    fun transferFailed(scope: TransferScope?) {
        logTransferLocked(AnalyticsModel.Event.TRANSFER_FAILED, scope, null)
    }

    /** A failure that happened before a transfer scope existed. */
    fun transferFailedStandalone(
        direction: String,
        sourcePlatform: String,
        destinationPlatform: String,
        fileCategory: String,
        sizeBytes: Long,
    ) {
        val scope = TransferScope(
            transferId = newLocalTransferId(),
            startedAtMs = System.currentTimeMillis(),
            direction = direction,
            sourcePlatform = sourcePlatform,
            destinationPlatform = destinationPlatform,
            fileCategory = fileCategory,
            sizeBytes = sizeBytes,
        )
        transferFailed(scope)
    }

    fun transferCancelled(
        transferId: String,
        direction: String,
        sourcePlatform: String,
        destinationPlatform: String,
        fileCategory: String,
        sizeBytes: Long,
    ) {
        val scope = TransferScope(
            transferId = transferId,
            startedAtMs = System.currentTimeMillis(),
            direction = direction,
            sourcePlatform = sourcePlatform,
            destinationPlatform = destinationPlatform,
            fileCategory = fileCategory,
            sizeBytes = sizeBytes,
        )
        logTransferLocked(AnalyticsModel.Event.TRANSFER_CANCELLED, scope, null)
    }

    // MARK: - sessions

    /** Call from Activity.onStart(). */
    fun onActivityStarted() {
        synchronized(lock) {
            // A new activity starting means this was a rotation or navigation,
            // not a real trip to the background.
            pendingSessionEnd?.let { mainHandler.removeCallbacks(it) }
            pendingSessionEnd = null
            val becomingForeground = visibleActivities == 0
            visibleActivities++
            if (!becomingForeground || !initialized) return
            if (!sessionActive) startSessionLocked()
            sessionClock.onForeground()
        }
    }

    /** Call from Activity.onStop(). */
    fun onActivityStopped() {
        synchronized(lock) {
            if (visibleActivities == 0) return
            visibleActivities--
            if (visibleActivities != 0 || !sessionActive) return
            val finish = Runnable {
                synchronized(lock) {
                    if (visibleActivities != 0 || !sessionActive) return@Runnable
                    pendingSessionEnd = null
                    val activeMs = sessionClock.onBackground()
                    logSessionEndedLocked(activeMs, "backgrounded")
                    clearSessionLocked()
                }
            }
            pendingSessionEnd = finish
            mainHandler.postDelayed(finish, 350L)
        }
    }

    private fun startSessionLocked() {
        sessionActive = true
        hadSuccessfulTransfer = false
        sawOffline = false
        sawOnline = false
        sessionClock.restore(0L)
        observeConnectivityLocked()
        saveSessionLocked()
        logLocked(AnalyticsModel.Event.SESSION_STARTED)
    }

    /** Call when the process is killed for good, if a hook is available. */
    fun onProcessTerminated() {
        synchronized(lock) {
            pendingSessionEnd?.let { mainHandler.removeCallbacks(it) }
            pendingSessionEnd = null
            if (!sessionActive) return
            val activeMs = sessionClock.onBackground()
            logSessionEndedLocked(activeMs, "process_terminated")
            clearSessionLocked()
        }
    }

    // MARK: - internals

    private fun recoverPreviousSession() {
        synchronized(lock) {
            if (!prefs.getBoolean(KEY_SESSION_ACTIVE, false)) return
            // The previous process died without an onStop. Only accumulated
            // foreground time is used, so background time is never counted.
            sessionClock.restore(prefs.getLong(KEY_SESSION_ACCUMULATED_MS, 0L))
            hadSuccessfulTransfer = prefs.getBoolean(KEY_SESSION_HAD_TRANSFER, false)
            sawOffline = prefs.getBoolean(KEY_SESSION_SAW_OFFLINE, false)
            sawOnline = prefs.getBoolean(KEY_SESSION_SAW_ONLINE, false)
            sessionActive = true
            val activeMs = sessionClock.activeMs
            logSessionEndedLocked(activeMs, "process_terminated")
            clearSessionLocked()
        }
    }

    private fun observeConnectivityLocked() {
        val net = AavijaConnectivity.snapshot(appContext)
        if (!net.internetAvailable) sawOffline = true else sawOnline = true
        saveSessionLocked()
    }

    private fun logTransferLocked(eventName: String, scope: TransferScope?, confirmation: String?) {
        synchronized(lock) {
            if (scope == null) return
            if (!dedup.isNew(scope.transferId, eventName)) return
            val net = AavijaConnectivity.snapshot(appContext)
            if (!net.internetAvailable) sawOffline = true else sawOnline = true
            saveSessionLocked()
            persistDedupLocked()
            val durationMs = System.currentTimeMillis() - scope.startedAtMs
            val params = mutableListOf<Pair<String, String>>(
                AnalyticsModel.Param.TRANSFER_DIRECTION to scope.direction,
                AnalyticsModel.Param.SOURCE_PLATFORM to scope.sourcePlatform,
                AnalyticsModel.Param.DESTINATION_PLATFORM to scope.destinationPlatform,
                AnalyticsModel.Param.FILE_CATEGORY to scope.fileCategory,
                AnalyticsModel.Param.FILE_SIZE_BUCKET to AnalyticsModel.sizeBucket(scope.sizeBytes),
                AnalyticsModel.Param.TRANSFER_DURATION_BUCKET to AnalyticsModel.transferDurationBucket(durationMs),
                AnalyticsModel.Param.INTERNET_AVAILABLE to AnalyticsModel.flag(net.internetAvailable),
                AnalyticsModel.Param.LOCAL_WIFI_AVAILABLE to AnalyticsModel.flag(net.localWifiAvailable),
                AnalyticsModel.Param.TRANSFER_METHOD to AnalyticsModel.METHOD_LOCAL_WIFI_TLS,
                AnalyticsModel.Param.TRANSFER_ID to scope.transferId,
            )
            if (confirmation != null) {
                params += AnalyticsModel.Param.CONFIRMATION to confirmation
            }
            logLocked(eventName, *params.toTypedArray())
        }
    }

    private fun logSessionEndedLocked(activeMs: Long, reason: String) {
        observeConnectivityLocked()
        val internetState = AnalyticsModel.sessionInternetState(sawOffline, sawOnline)
        logLocked(
            AnalyticsModel.Event.SESSION_ENDED,
            AnalyticsModel.Param.SESSION_DURATION_SECONDS to AnalyticsModel.activeSeconds(activeMs).toString(),
            AnalyticsModel.Param.SESSION_DURATION_BUCKET to AnalyticsModel.sessionDurationBucket(activeMs),
            AnalyticsModel.Param.HAD_SUCCESSFUL_TRANSFER to AnalyticsModel.flag(hadSuccessfulTransfer),
            AnalyticsModel.Param.SESSION_INTERNET_STATE to internetState,
            "primarily_offline" to AnalyticsModel.flag(sawOffline && !sawOnline),
            AnalyticsModel.Param.SESSION_END_REASON to reason,
        )
    }

    private fun logLocked(eventName: String, vararg params: Pair<String, String>) {
        if (!enabled) return
        val analytics = firebase ?: return
        val bundle = Bundle().apply {
            putString(AnalyticsModel.Param.EVENT_ID, AnalyticsModel.newEventId())
            putString(AnalyticsModel.Param.APP_VERSION, appVersion)
            putString(AnalyticsModel.Param.PLATFORM, AnalyticsModel.PLATFORM_ANDROID)
            putString(AnalyticsModel.Param.APP_PLATFORM, AnalyticsModel.PLATFORM_ANDROID)
            putString(AnalyticsModel.Param.OS_VERSION, "Android ${Build.VERSION.RELEASE}")
            params.forEach { (key, value) -> putString(key, value.take(100)) }
        }
        runCatching { analytics.logEvent(eventName, bundle) }
    }

    private fun saveSessionLocked() {
        prefs.edit()
            .putBoolean(KEY_SESSION_ACTIVE, sessionActive)
            .putLong(KEY_SESSION_ACCUMULATED_MS, sessionClock.activeMs)
            .putBoolean(KEY_SESSION_HAD_TRANSFER, hadSuccessfulTransfer)
            .putBoolean(KEY_SESSION_SAW_OFFLINE, sawOffline)
            .putBoolean(KEY_SESSION_SAW_ONLINE, sawOnline)
            .apply()
    }

    private fun clearSessionLocked() {
        sessionActive = false
        hadSuccessfulTransfer = false
        sawOffline = false
        sawOnline = false
        sessionClock.restore(0L)
        prefs.edit()
            .putBoolean(KEY_SESSION_ACTIVE, false)
            .putLong(KEY_SESSION_ACCUMULATED_MS, 0L)
            .putBoolean(KEY_SESSION_HAD_TRANSFER, false)
            .putBoolean(KEY_SESSION_SAW_OFFLINE, false)
            .putBoolean(KEY_SESSION_SAW_ONLINE, false)
            .apply()
    }

    private fun restoreDedupLocked() {
        val stored = runCatching {
            prefs.getStringSet(KEY_DEDUP_KEYS, emptySet()).orEmpty()
        }.getOrDefault(emptySet())
        dedup.restore(stored)
    }

    private fun persistDedupLocked() {
        prefs.edit().putStringSet(KEY_DEDUP_KEYS, dedup.keys()).apply()
    }
}
