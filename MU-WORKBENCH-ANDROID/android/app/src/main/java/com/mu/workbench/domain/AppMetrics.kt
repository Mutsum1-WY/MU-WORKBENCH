package com.mu.workbench.domain

import android.content.Context
import java.net.HttpURLConnection
import java.net.URL
import java.time.LocalDate
import java.util.UUID
import java.util.concurrent.atomic.AtomicBoolean

object AppMetrics {

    const val BASE_URL = "https://abacus.jasoncameron.dev"
    const val NAMESPACE = "mu-workbench-bupt-app"
    const val KEY_TOTAL = "users_total"

    @Volatile
    private var lastCheckedDay: String = ""

    @Volatile
    private var installConfirmed: Boolean = false

    private val inFlight = AtomicBoolean(false)

    fun totalHitUrl(): String = "$BASE_URL/hit/$NAMESPACE/$KEY_TOTAL"

    fun dailyHitUrl(dateKey: String): String = "$BASE_URL/hit/$NAMESPACE/dau_$dateKey"

    fun totalGetUrl(): String = "$BASE_URL/get/$NAMESPACE/$KEY_TOTAL"

    fun dailyGetUrl(dateKey: String): String = "$BASE_URL/get/$NAMESPACE/dau_$dateKey"

    fun shouldReportDaily(lastReportedDay: String?, todayKey: String): Boolean =
        lastReportedDay != todayKey

    fun ping(ctx: Context) {
        val today = LocalDate.now().toString()
        if (installConfirmed && lastCheckedDay == today) return
        if (!inFlight.compareAndSet(false, true)) return
        try {
            val prefs = ctx.getSharedPreferences("mu_metrics_v1", Context.MODE_PRIVATE)
            if (prefs.getString("install_id", null).isNullOrEmpty()) {
                prefs.edit().putString("install_id", UUID.randomUUID().toString()).apply()
            }
            if (!prefs.getBoolean("reported_install", false)) {
                if (hit(totalHitUrl())) {
                    prefs.edit().putBoolean("reported_install", true).apply()
                }
            }
            installConfirmed = prefs.getBoolean("reported_install", false)

            val lastDay = prefs.getString("last_active_day", null)
            if (shouldReportDaily(lastDay, today)) {
                if (hit(dailyHitUrl(today))) {
                    prefs.edit().putString("last_active_day", today).apply()
                    lastCheckedDay = today
                }
            } else {
                lastCheckedDay = today
            }
        } catch (_: Throwable) {
        } finally {
            inFlight.set(false)
        }
    }

    private fun hit(urlStr: String): Boolean {
        var conn: HttpURLConnection? = null
        return try {
            conn = (URL(urlStr).openConnection() as HttpURLConnection).apply {
                requestMethod = "GET"
                connectTimeout = 6_000
                readTimeout = 6_000
            }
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
