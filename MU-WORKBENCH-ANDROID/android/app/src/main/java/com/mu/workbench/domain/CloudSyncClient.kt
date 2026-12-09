package com.mu.workbench.domain

import com.mu.workbench.data.CloudSyncConfig
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import java.util.zip.GZIPInputStream
import java.util.zip.GZIPOutputStream

object CloudSyncClient {

    data class PullResult(
        val exists: Boolean,
        val revision: Int,
        val updatedAt: Long,
        val data: JSONObject?
    )

    data class PushResult(
        val ok: Boolean,
        val conflict: Boolean,
        val revision: Int,
        val updatedAt: Long,
        val remoteData: JSONObject? = null
    )

    fun deriveCredentials(passphrase: String): Pair<String, String> {
        val clean = passphrase.trim()
        require(clean.length >= 4) { "同步口令至少 4 个字符" }
        val slotId = sha256Hex("slot:$clean").take(32)
        val authHash = sha256Hex("auth:$clean")
        return slotId to authHash
    }

    private fun sha256Hex(input: String): String {
        val md = MessageDigest.getInstance("SHA-256")
        val bytes = md.digest(input.toByteArray(Charsets.UTF_8))
        return bytes.joinToString("") { "%02x".format(it) }
    }

    private fun baseUrl(cfg: CloudSyncConfig): String =
        cfg.serverUrl.trim().ifEmpty { "https://59.110.42.2/api/workbench/sync" }.trimEnd('/')

    fun healthCheck(serverUrl: String): Boolean {
        val u = serverUrl.trim().ifEmpty { "https://59.110.42.2/api/workbench/sync" }.trimEnd('/') + "/health"
        val (code, body) = request("GET", u, null, null)
        return code in 200..299 && body.contains("\"ok\":true")
    }

    fun pull(cfg: CloudSyncConfig): PullResult {
        val (slotId, authHash) = deriveCredentials(cfg.passphrase)
        val url = "${baseUrl(cfg)}/$slotId"
        val (code, body) = request("GET", url, authHash, null)
        if (code == 403) throw IllegalStateException("同步口令校验失败（HTTP 403）")
        if (code !in 200..299) throw IllegalStateException("拉取失败（HTTP $code）")
        val jo = JSONObject(body)
        return PullResult(
            exists = jo.optBoolean("exists", false),
            revision = jo.optInt("revision", 0),
            updatedAt = jo.optLong("updatedAt", 0L),
            data = jo.optJSONObject("data")
        )
    }

    fun push(
        cfg: CloudSyncConfig,
        payload: JSONObject,
        baseRevision: Int,
        force: Boolean = false
    ): PushResult {
        val (slotId, authHash) = deriveCredentials(cfg.passphrase)
        val url = "${baseUrl(cfg)}/$slotId"
        val bodyObj = JSONObject().apply {
            put("baseRevision", baseRevision)
            put("force", force)
            put("deviceId", cfg.deviceId.ifEmpty { "android" })
            put("updatedAt", System.currentTimeMillis())
            put("data", payload)
        }
        val (code, respBody) = request("PUT", url, authHash, bodyObj.toString())
        if (code == 403) throw IllegalStateException("同步口令校验失败（HTTP 403）")
        if (code == 409) {
            val jo = JSONObject(respBody)
            return PushResult(
                ok = false,
                conflict = true,
                revision = jo.optInt("revision", baseRevision),
                updatedAt = jo.optLong("updatedAt", 0L),
                remoteData = jo.optJSONObject("data")
            )
        }
        if (code !in 200..299) throw IllegalStateException("上传失败（HTTP $code）")
        val jo = JSONObject(respBody)
        return PushResult(
            ok = true,
            conflict = false,
            revision = jo.optInt("revision", baseRevision + 1),
            updatedAt = jo.optLong("updatedAt", System.currentTimeMillis())
        )
    }

    private fun request(method: String, urlStr: String, authHash: String?, jsonBody: String?): Pair<Int, String> {
        var conn: HttpURLConnection? = null
        try {
            conn = (URL(urlStr).openConnection() as HttpURLConnection).apply {
                requestMethod = method
                connectTimeout = 10_000
                readTimeout = 15_000
                setRequestProperty("Accept", "application/json")
                setRequestProperty("Accept-Encoding", "gzip")
                if (!authHash.isNullOrEmpty()) {
                    setRequestProperty("Authorization", "Bearer $authHash")
                }
                if (jsonBody != null) {
                    doOutput = true
                    val rawBytes = jsonBody.toByteArray(Charsets.UTF_8)
                    val outBytes = if (rawBytes.size > 1024) {
                        setRequestProperty("Content-Encoding", "gzip")
                        ByteArrayOutputStream().use { bos ->
                            GZIPOutputStream(bos).use { it.write(rawBytes) }
                            bos.toByteArray()
                        }
                    } else rawBytes
                    setRequestProperty("Content-Type", "application/json; charset=utf-8")
                    setFixedLengthStreamingMode(outBytes.size)
                    outputStream.use { it.write(outBytes) }
                }
            }
            val code = conn.responseCode
            val stream = if (code in 200..399) conn.inputStream else (conn.errorStream ?: conn.inputStream)
            val txt = if (stream != null) {
                val isGzip = conn.contentEncoding?.contains("gzip", ignoreCase = true) == true
                val realStream = if (isGzip) GZIPInputStream(stream) else stream
                realStream.bufferedReader(Charsets.UTF_8).use { it.readText() }
            } else ""
            return code to txt
        } finally {
            try { conn?.disconnect() } catch (_: Throwable) {}
        }
    }
}
