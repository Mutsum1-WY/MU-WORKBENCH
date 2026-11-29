package com.mu.workbench

import com.mu.workbench.domain.AppMetrics
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class AppMetricsTest {

    @Test
    fun urls_matchExpectedAbacusEndpoints() {
        assertEquals(
            "https://abacus.jasoncameron.dev/hit/mu-workbench-bupt-app/users_total",
            AppMetrics.totalHitUrl()
        )
        assertEquals(
            "https://abacus.jasoncameron.dev/hit/mu-workbench-bupt-app/dau_2026-11-29",
            AppMetrics.dailyHitUrl("2026-11-29")
        )
        assertEquals(
            "https://abacus.jasoncameron.dev/get/mu-workbench-bupt-app/users_total",
            AppMetrics.totalGetUrl()
        )
        assertEquals(
            "https://abacus.jasoncameron.dev/get/mu-workbench-bupt-app/dau_2026-11-29",
            AppMetrics.dailyGetUrl("2026-11-29")
        )
    }

    @Test
    fun shouldReportDaily_deduplicatesSameDay() {
        assertTrue(AppMetrics.shouldReportDaily(null, "2026-11-29"))
        assertTrue(AppMetrics.shouldReportDaily("2026-11-28", "2026-11-29"))
        assertFalse(AppMetrics.shouldReportDaily("2026-11-29", "2026-11-29"))
    }
}
