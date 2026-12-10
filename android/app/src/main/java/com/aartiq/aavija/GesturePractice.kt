package com.aartiq.aavija

/**
 * The onboarding's hand-pose state machine.
 *
 * This is intentionally a pure Kotlin class: it receives already-settled
 * [HandPose] values from [GestureCameraController] (which in practice mode is
 * tuned to the walkthrough's 4-frame / 3-agreement rule) and it has no access
 * to frames, files, sockets, or screen capture. It can only say "the hand is
 * holding" or "the hand opened".
 *
 * ### Rules
 *  - GRAB counts only after the fist has been settled for [grabConfirmMs].
 *    A fist that was already held when practice began counts: there is no
 *    "open first" requirement.
 *  - RELEASE requires a confirmed grab and an open palm within
 *    [releaseWindowMs]. If the window expires we ask the user to close their
 *    hand and try again.
 *  - A timeout requires the hand to leave the fist before a new grab can
 *    start, so the same unbroken fist cannot silently retry forever.
 */
class GesturePractice(
    private val grabConfirmMs: Long = 400L,
    private val releaseWindowMs: Long = 10_000L,
) {
    enum class Step { GRAB, RELEASE }

    data class State(
        val held: Boolean = false,
        val opened: Boolean = false,
        val holdProgress: Float = 0f,
        val timedOut: Boolean = false,
        val releaseRemainingMs: Long? = null,
    )

    private var fistSinceMs: Long? = null
    private var heldAtMs: Long? = null
    private var held = false
    private var opened = false
    private var timedOut = false
    private var requireReGrab = false

    fun reset() {
        fistSinceMs = null
        heldAtMs = null
        held = false
        opened = false
        timedOut = false
        requireReGrab = false
    }

    /** Feed the latest settled pose. Safe to call at any rate; timestamps decide. */
    fun tick(pose: HandPose, nowMs: Long): State {
        if (opened) {
            return State(
                held = true,
                opened = true,
                holdProgress = 1f,
                timedOut = false,
                releaseRemainingMs = 0L,
            )
        }

        if (held) {
            val heldAt = heldAtMs ?: nowMs
            val elapsed = (nowMs - heldAt).coerceAtLeast(0L)
            if (pose == HandPose.OPEN) {
                opened = true
                return State(
                    held = true,
                    opened = true,
                    holdProgress = 1f,
                    timedOut = false,
                    releaseRemainingMs = 0L,
                )
            }
            if (elapsed >= releaseWindowMs) {
                held = false
                heldAtMs = null
                fistSinceMs = null
                timedOut = true
                requireReGrab = true
                return State(timedOut = true)
            }
            return State(
                held = true,
                holdProgress = 1f,
                timedOut = false,
                releaseRemainingMs = (releaseWindowMs - elapsed).coerceAtLeast(0L),
            )
        }

        if (requireReGrab) {
            // The user must open/release the failed fist before trying again.
            if (pose != HandPose.FIST) requireReGrab = false
            fistSinceMs = null
            return State(timedOut = timedOut)
        }

        if (pose == HandPose.FIST) {
            val since = fistSinceMs ?: nowMs.also { fistSinceMs = it }
            val elapsed = (nowMs - since).coerceAtLeast(0L)
            val progress = (elapsed.toFloat() / grabConfirmMs.coerceAtLeast(1L))
                .coerceIn(0f, 1f)
            timedOut = false
            if (elapsed >= grabConfirmMs) {
                held = true
                heldAtMs = nowMs
                return State(
                    held = true,
                    holdProgress = 1f,
                    timedOut = false,
                    releaseRemainingMs = releaseWindowMs,
                )
            }
            return State(holdProgress = progress)
        }

        fistSinceMs = null
        return State(timedOut = timedOut)
    }
}
