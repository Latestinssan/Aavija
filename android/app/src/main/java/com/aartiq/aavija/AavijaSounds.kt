package com.aartiq.aavija

import android.content.Context
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.SoundPool

/**
 * Aavija's short UI sounds.
 *
 * The grab/release whoosh is a bundled `res/raw/aavija_whoosh.mp3`; the three
 * WAVs in `res/raw` are synthesized offline. Everything is bundled, so there is
 * no network fetch, no third-party sound library, and no playback file on disk
 * at runtime. SoundPool is the right tool for short, overlapping effects.
 *
 * Sounds are best-effort: if audio is unavailable, transfers still work.
 */
object AavijaSounds {

    @Volatile
    var enabled: Boolean = true

    private var pool: SoundPool? = null
    private var ambient: MediaPlayer? = null
    private var captureId = 0
    private var startId = 0
    private var completeId = 0
    private var whooshId = 0

    /** Call once from the activity, before any transfer can happen. */
    @Synchronized
    fun init(context: Context) {
        if (pool != null) return

        val soundPool = SoundPool.Builder()
            .setMaxStreams(4)
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
            )
            .build()

        val app = context.applicationContext
        captureId = soundPool.load(app, R.raw.capture, 1)
        startId = soundPool.load(app, R.raw.transfer_start, 1)
        completeId = soundPool.load(app, R.raw.transfer_complete, 1)
        whooshId = soundPool.load(app, R.raw.aavija_whoosh, 1)
        pool = soundPool
    }

    /** A screenshot or hand-grab gesture was captured. */
    // Keep this cue soft so it reads as feedback without startling people.
    fun screenshot() = play(captureId, 0.24f)

    /** A fist closed: the "grab" half of the gesture, lower and shorter. */
    fun grab() = play(whooshId, 0.55f, rate = 0.92f)

    /** A palm opened: the "release" half, a touch brighter and faster. */
    fun release() = play(whooshId, 0.62f, rate = 1.18f)

    /** Bytes are about to move. */
    fun transferStart() = play(startId, 0.55f)

    /** A transfer finished successfully. */
    fun transferComplete() = play(completeId, 0.70f)

    /**
     * Very low background music for the first-launch setup flow only.
     *
     * MediaPlayer (not SoundPool) because this is a multi-minute ambient loop,
     * not a short effect. Kept intentionally quiet so it sits under the voice
     * prompts and never competes with them.
     */
    @Synchronized
    fun startAmbient(context: Context) {
        if (!enabled) return
        val existing = ambient
        if (existing != null) {
            runCatching { if (!existing.isPlaying) existing.start() }
            return
        }
        runCatching {
            ambient = MediaPlayer.create(
                context.applicationContext,
                R.raw.aavija_onboarding_ambient,
            )?.apply {
                isLooping = true
                setVolume(AMBIENT_VOLUME, AMBIENT_VOLUME)
                start()
            }
        }
    }

    /** Pause while the setup screen is backgrounded; resumes where it left off. */
    fun pauseAmbient() {
        runCatching { if (ambient?.isPlaying == true) ambient?.pause() }
    }

    @Synchronized
    fun stopAmbient() {
        runCatching { ambient?.stop() }
        runCatching { ambient?.release() }
        ambient = null
    }

    private fun play(id: Int, volume: Float, rate: Float = 1f) {
        if (!enabled || id == 0) return
        runCatching {
            pool?.play(id, volume, volume, 1, 0, rate)
        }
    }

    private const val AMBIENT_VOLUME = 0.14f
}
