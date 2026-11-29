package com.mu.workbench

import com.mu.workbench.domain.AppMetrics
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class AppMetricsTest {

    @Test
    fun endpoints_pointToWeijianServer() {
        assertEquals("https://59.110.42.2/api/workbench/ping", AppMetrics.PING_URL)
        assertEquals("https://59.110.42.2/api/workbench/stats", AppMetrics.STATS_URL)
    }

    @Test
    fun buildPayload_andShouldPing_workCorrectly() {
        val obj = JSONObject(AppMetrics.buildPayload("abc12345-6789", " 2.34.2 "))
        assertEquals("abc12345-6789", obj.getString("install_id"))
        assertEquals("2.34.2", obj.getString("version"))

        assertTrue(AppMetrics.shouldPing(null, null, "2026-11-29", "2.34.2"))
        assertTrue(AppMetrics.shouldPing("2026-11-28", "2.34.2", "2026-11-29", "2.34.2"))
        assertTrue(AppMetrics.shouldPing("2026-11-29", "2.34.1", "2026-11-29", "2.34.2"))
        assertFalse(AppMetrics.shouldPing("2026-11-29", "2.34.2", "2026-11-29", "2.34.2"))
    }
}
