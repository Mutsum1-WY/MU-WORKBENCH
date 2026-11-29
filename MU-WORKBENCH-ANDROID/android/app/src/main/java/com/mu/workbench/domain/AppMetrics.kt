package com.mu.workbench.domain

import android.content.Context
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.time.LocalDate
import java.util.UUID
import java.util.concurrent.atomic.AtomicBoolean

object AppMetrics {

    const val PING_URL = "https://59.110.42.2/api/workbench/ping"
    const val STATS_URL = "https://59.110.42.2/api/workbench/stats"

    @Volatile
    private var lastCheckedDay: String = ""

    @Volatile
    private var lastCheckedVersion: String = ""

    private val inFlight = AtomicBoolean(false)

    fun buildPayload(installId: String, versionName: String): String =
        JSONObject()
            .put("install_id", installId)
            .put("version", versionName.trim())
            .toString()

    fun shouldPing(lastDay: String?, lastVer: String?, today: String, versionName: String): Boolean =
        lastDay != today || (versionName.isNotBlank() && lastVer != versionName)

    fun ping(ctx: Context, versionName: String = "") {
        val today = LocalDate.now().toString()
        val ver = versionName.trim()
        if (lastCheckedDay == today && (ver.isEmpty() || lastCheckedVersion == ver)) return
        if (!inFlight.compareAndSet(false, true)) return
        try {
            val prefs = ctx.getSharedPreferences("mu_metrics_v1", Context.MODE_PRIVATE)
            var installId = prefs.getString("install_id", null).orEmpty()
            if (installId.isEmpty()) {
                installId = UUID.randomUUID().toString()
                prefs.edit().putString("install_id", installId).apply()
            }
            val prefsDay = prefs.getString("last_active_day", null)
            val prefsVer = prefs.getString("last_reported_ver", null)
            if (shouldPing(prefsDay, prefsVer, today, ver)) {
                if (postJson(PING_URL, buildPayload(installId, ver))) {
                    prefs.edit()
                        .putString("last_active_day", today)
                        .putString("last_reported_ver", ver)
                        .apply()
                    lastCheckedDay = today
                    lastCheckedVersion = ver
                }
            } else {
                lastCheckedDay = today
                lastCheckedVersion = ver
            }
        } catch (_: Throwable) {
        } finally {
            inFlight.set(false)
        }
    }

    private fun postJson(urlStr: String, body: String): Boolean {
        var conn: HttpURLConnection? = null
        return try {
            val bytes = body.toByteArray(Charsets.UTF_8)
            conn = (URL(urlStr).openConnection() as HttpURLConnection).apply {
                requestMethod = "POST"
                connectTimeout = 6_000
                readTimeout = 6_000
                doOutput = true
                setFixedLengthStreamingMode(bytes.size)
                setRequestProperty("Content-Type", "application/json; charset=utf-8")
                setRequestProperty("Accept", "application/json")
            }
            conn.outputStream.use { it.write(bytes) }
            conn.responseCode in 200..299
        } catch (_: Throwable) {
            false
        } finally {
            try {
                conn?.disconnect()
            } catch (_: Throwable) {
            }
        }
    }
}
