package com.aartiq.aavija

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * JVM tests for the privacy-safe analytics taxonomy. No Android classes and no
 * Firebase are needed here, so these run in seconds alongside the protocol tests.
 */
class AnalyticsModelTest {

    @Test
    fun `size buckets never expose exact bytes`() {
        assertEquals("unknown", AnalyticsModel.sizeBucket(0L))
        assertEquals("lt_1mb", AnalyticsModel.sizeBucket(512L))
        assertEquals("1_10mb", AnalyticsModel.sizeBucket(2L * 1024 * 1024))
        assertEquals("10_100mb", AnalyticsModel.sizeBucket(20L * 1024 * 1024))
        assertEquals("ge_100mb", AnalyticsModel.sizeBucket(150L * 1024 * 1024))
    }

    @Test
    fun `transfer and session duration buckets are coarse`() {
        assertEquals("lt_5s", AnalyticsModel.transferDurationBucket(2_000L))
        assertEquals("5_30s", AnalyticsModel.transferDurationBucket(12_000L))
        assertEquals("30_120s", AnalyticsModel.transferDurationBucket(60_000L))
        assertEquals("ge_120s", AnalyticsModel.transferDurationBucket(180_000L))
        assertEquals("unknown", AnalyticsModel.transferDurationBucket(-1L))

        assertEquals("lt_10s", AnalyticsModel.sessionDurationBucket(5_000L))
        assertEquals("10_60s", AnalyticsModel.sessionDurationBucket(40_000L))
        assertEquals("1_5m", AnalyticsModel.sessionDurationBucket(120_000L))
        assertEquals("5_15m", AnalyticsModel.sessionDurationBucket(8 * 60_000L))
        assertEquals("ge_15m", AnalyticsModel.sessionDurationBucket(30 * 60_000L))
        assertEquals(42L, AnalyticsModel.activeSeconds(42_999L))
        assertEquals(0L, AnalyticsModel.activeSeconds(-5L))
    }

    @Test
    fun `file categories come from type only`() {
        assertEquals("photo", AnalyticsModel.fileCategory("image/jpeg"))
        assertEquals("video", AnalyticsModel.fileCategory("video/mp4"))
        assertEquals("document", AnalyticsModel.fileCategory("application/pdf"))
        assertEquals("document", AnalyticsModel.fileCategory("text/plain"))
        assertEquals("other", AnalyticsModel.fileCategory(null))
        assertEquals("other", AnalyticsModel.fileCategory("application/octet-stream"))

        assertEquals("photo", AnalyticsModel.fileCategoryFromExtension("holiday.jpg"))
        assertEquals("video", AnalyticsModel.fileCategoryFromExtension("clip.MOV"))
        assertEquals("document", AnalyticsModel.fileCategoryFromExtension("notes.docx"))
        assertEquals("other", AnalyticsModel.fileCategoryFromExtension("binary.bin"))
        assertEquals("other", AnalyticsModel.fileCategoryFromExtension(null))
    }

    @Test
    fun `session internet state distinguishes offline from local-only wifi`() {
        assertEquals("offline_only", AnalyticsModel.sessionInternetState(true, false))
        assertEquals("online_only", AnalyticsModel.sessionInternetState(false, true))
        assertEquals("offline_to_online", AnalyticsModel.sessionInternetState(true, true))
        assertEquals("unknown", AnalyticsModel.sessionInternetState(false, false))
    }

    @Test
    fun `session clock counts foreground time only`() {
        var now = 1_000L
        val clock = AnalyticsModel.SessionClock { now }

        clock.onForeground()
        now += 10_000L
        assertEquals(10_000L, clock.activeMs)

        now += 5_000L
        clock.onBackground()
        assertEquals(15_000L, clock.activeMs)

        // Five minutes in the background must not become active time.
        now += 300_000L
        assertEquals(15_000L, clock.activeMs)

        clock.onForeground()
        now += 2_000L
        assertEquals(17_000L, clock.activeMs)
        clock.onBackground()
        assertEquals(17_000L, clock.activeMs)
    }

    @Test
    fun `restored session keeps only accumulated foreground time`() {
        var now = 9_000L
        val clock = AnalyticsModel.SessionClock { now }
        clock.restore(7_000L)
        assertEquals(7_000L, clock.activeMs)
        clock.onForeground()
        now += 3_000L
        assertEquals(10_000L, clock.activeMs)
    }

    @Test
    fun `dedup emits each terminal event once per transfer`() {
        val dedup = AnalyticsModel.TransferDedup(maxEntries = 3)
        assertTrue(dedup.isNew("t1", "aavija_transfer_success"))
        assertFalse(dedup.isNew("t1", "aavija_transfer_success"))
        assertTrue(dedup.isNew("t1", "aavija_transfer_failed"))
        assertTrue(dedup.isNew("t2", "aavija_transfer_success"))
    }

    @Test
    fun `dedup survives a restart and evicts oldest keys`() {
        val restored = setOf(
            AnalyticsModel.TransferDedup().key("t1", "aavija_transfer_success"),
        )
        val dedup = AnalyticsModel.TransferDedup(maxEntries = 2)
        dedup.restore(restored)
        assertFalse(dedup.isNew("t1", "aavija_transfer_success"))
        assertTrue(dedup.isNew("t2", "aavija_transfer_started"))
        assertTrue(dedup.isNew("t3", "aavija_transfer_started"))
        // t1 was the oldest entry and must have been evicted.
        assertTrue(dedup.isNew("t1", "aavija_transfer_success"))
        assertEquals(2, dedup.keys().size)
    }
}
