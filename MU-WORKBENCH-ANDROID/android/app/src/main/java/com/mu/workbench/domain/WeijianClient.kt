package com.mu.workbench.domain

import androidx.compose.runtime.Immutable
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.util.UUID

/**
 * 柏油味鉴（https://59.110.42.2）校园美食点评接口客户端。
 * 所有请求均为纯 HTTPS REST 调用，阻塞执行，需在 IO 线程中调用。
 */
object WeijianClient {

    const val BASE_URL = "https://59.110.42.2"

    @Immutable
    data class Meta(
        val campuses: List<String>,
        val areaTypes: List<String>,
        val categories: List<String>,
        val totalCount: Int,
        val campusCounts: Map<String, Int>
    )

    @Immutable
    data class FoodItem(
        val id: Int,
        val name: String,
        val campus: String,
        val areaType: String,
        val location: String,
        val category: String,
        val avgPrice: Int?,
        val rating: Int,
        val openHours: String,
        val recommendedDishes: String,
        val tags: List<String>,
        val description: String,
        val images: List<String>,
        val lat: Double?,
        val lng: Double?,
        val submitterName: String,
        val likesCount: Int,
        val createdAt: String
    )

    @Immutable
    data class FoodsPage(
        val total: Int,
        val page: Int,
        val pageSize: Int,
        val items: List<FoodItem>
    )

    data class SubmitRequest(
        val name: String,
        val campus: String,
        val areaType: String,
        val category: String,
        val location: String,
        val avgPrice: String = "",
        val rating: Int = 5,
        val openHours: String = "",
        val submitterName: String = "",
        val recommendedDishes: String = "",
        val tags: String = "",
        val description: String = ""
    )

    enum class SortOption(val key: String, val label: String) {
        LATEST("latest", "最新收录"),
        LIKES("likes", "点赞最多"),
        RATING("rating", "评分最高"),
        PRICE_ASC("price_asc", "人均从低到高"),
        PRICE_DESC("price_desc", "人均从高到低")
    }

    fun resolveUrl(pathOrUrl: String): String {
        val s = pathOrUrl.trim()
        if (s.isEmpty()) return BASE_URL
        if (s.startsWith("http://") || s.startsWith("https://")) return s
        return if (s.startsWith("/")) "$BASE_URL$s" else "$BASE_URL/$s"
    }

    fun webUrl(foodId: Int? = null): String =
        if (foodId != null && foodId > 0) "$BASE_URL/?food=$foodId" else BASE_URL

    fun fetchMeta(): Meta {
        val raw = get("$BASE_URL/api/meta")
        return parseMeta(raw)
    }

    fun fetchFoods(
        campus: String = "",
        areaType: String = "",
        category: String = "",
        query: String = "",
        sort: String = "latest",
        page: Int = 1,
        pageSize: Int = 24
    ): FoodsPage {
        val qs = buildQuery(
            "campus" to campus,
            "area_type" to areaType,
            "category" to category,
            "q" to query.trim(),
            "sort" to sort,
            "page" to page.toString(),
            "page_size" to pageSize.toString()
        )
        val raw = get("$BASE_URL/api/foods?$qs")
        return parseFoodsPage(raw)
    }

    fun fetchFoodDetail(id: Int): FoodItem {
        val raw = get("$BASE_URL/api/foods/$id")
        return parseFoodItem(JSONObject(raw))
    }

    fun fetchRandom(
        campus: String = "",
        areaType: String = "",
        category: String = "",
        query: String = ""
    ): FoodItem? {
        val qs = buildQuery(
            "campus" to campus,
            "area_type" to areaType,
            "category" to category,
            "q" to query.trim()
        )
        val raw = get("$BASE_URL/api/foods/random?$qs")
        val arr = JSONObject(raw).optJSONArray("items") ?: return null
        if (arr.length() == 0) return null
        return parseFoodItem(arr.getJSONObject(0))
    }

    fun likeFood(id: Int): Int {
        val raw = postEmpty("$BASE_URL/api/foods/$id/like")
        return JSONObject(raw).optInt("likes_count", 0)
    }

    fun submitFood(req: SubmitRequest): Int {
        val fields = linkedMapOf(
            "name" to req.name.trim(),
            "campus" to req.campus.trim(),
            "area_type" to req.areaType.trim(),
            "category" to req.category.trim(),
            "location" to req.location.trim(),
            "rating" to req.rating.coerceIn(1, 5).toString()
        )
        req.avgPrice.trim().takeIf { it.isNotEmpty() }?.let { fields["avg_price"] = it }
        req.openHours.trim().takeIf { it.isNotEmpty() }?.let { fields["open_hours"] = it }
        req.submitterName.trim().takeIf { it.isNotEmpty() }?.let { fields["submitter_name"] = it }
        req.recommendedDishes.trim().takeIf { it.isNotEmpty() }?.let { fields["recommended_dishes"] = it }
        req.tags.trim().takeIf { it.isNotEmpty() }?.let { fields["tags"] = it }
        req.description.trim().takeIf { it.isNotEmpty() }?.let { fields["description"] = it }

        val raw = postMultipart("$BASE_URL/api/submissions", fields)
        return JSONObject(raw).optInt("id", 0)
    }

    internal fun parseMeta(raw: String): Meta {
        val o = JSONObject(raw)
        val campuses = jsonStrList(o.optJSONArray("campuses"))
        val areaTypes = jsonStrList(o.optJSONArray("area_types"))
        val categories = jsonStrList(o.optJSONArray("categories"))
        val countsObj = o.optJSONObject("counts")
        val total = countsObj?.optInt("total", 0) ?: 0
        val campusCounts = linkedMapOf<String, Int>()
        campuses.forEach { c ->
            if (countsObj != null && countsObj.has(c)) {
                campusCounts[c] = countsObj.optInt(c, 0)
            }
        }
        return Meta(
            campuses = campuses,
            areaTypes = areaTypes,
            categories = categories,
            totalCount = total,
            campusCounts = campusCounts
        )
    }

    internal fun parseFoodsPage(raw: String): FoodsPage {
        val o = JSONObject(raw)
        val arr = o.optJSONArray("items") ?: JSONArray()
        val list = ArrayList<FoodItem>(arr.length())
        for (i in 0 until arr.length()) {
            arr.optJSONObject(i)?.let { list.add(parseFoodItem(it)) }
        }
        return FoodsPage(
            total = o.optInt("total", list.size),
            page = o.optInt("page", 1),
            pageSize = o.optInt("page_size", 24),
            items = list
        )
    }

    internal fun parseFoodItem(o: JSONObject): FoodItem {
        val avgPrice = if (o.isNull("avg_price") || !o.has("avg_price")) null else o.optInt("avg_price", 0)
        val lat = if (o.isNull("lat") || !o.has("lat")) null else o.optDouble("lat").takeIf { !it.isNaN() }
        val lng = if (o.isNull("lng") || !o.has("lng")) null else o.optDouble("lng").takeIf { !it.isNaN() }
        val tagsArr = jsonStrList(o.optJSONArray("tags"))
        val tags = if (tagsArr.isNotEmpty()) {
            tagsArr
        } else {
            o.optString("tags_text", "")
                .split(',', '，', ' ')
                .map { it.trim() }
                .filter { it.isNotEmpty() }
        }
        return FoodItem(
            id = o.optInt("id", 0),
            name = o.optString("name", ""),
            campus = o.optString("campus", ""),
            areaType = o.optString("area_type", ""),
            location = o.optString("location", ""),
            category = o.optString("category", ""),
            avgPrice = avgPrice,
            rating = o.optInt("rating", 5).coerceIn(1, 5),
            openHours = o.optString("open_hours", ""),
            recommendedDishes = o.optString("recommended_dishes", ""),
            tags = tags,
            description = o.optString("description", ""),
            images = jsonStrList(o.optJSONArray("images")).map(::resolveUrl),
            lat = lat,
            lng = lng,
            submitterName = o.optString("submitter_name", ""),
            likesCount = o.optInt("likes_count", 0),
            createdAt = o.optString("created_at", "")
        )
    }

    private fun jsonStrList(arr: JSONArray?): List<String> {
        if (arr == null || arr.length() == 0) return emptyList()
        return List(arr.length()) { i -> arr.optString(i, "") }.filter { it.isNotBlank() }
    }

    private fun buildQuery(vararg pairs: Pair<String, String>): String =
        pairs.joinToString("&") { (k, v) ->
            "${URLEncoder.encode(k, "UTF-8")}=${URLEncoder.encode(v, "UTF-8")}"
        }

    private fun get(urlStr: String): String {
        val conn = (URL(urlStr).openConnection() as HttpURLConnection).apply {
            requestMethod = "GET"
            connectTimeout = 10_000
            readTimeout = 10_000
            setRequestProperty("Accept", "application/json")
        }
        return readResponse(conn)
    }

    private fun postEmpty(urlStr: String): String {
        val conn = (URL(urlStr).openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            connectTimeout = 10_000
            readTimeout = 10_000
            doOutput = true
            setFixedLengthStreamingMode(0)
            setRequestProperty("Accept", "application/json")
        }
        return readResponse(conn)
    }

    private fun postMultipart(urlStr: String, fields: Map<String, String>): String {
        val boundary = "----MuWorkbenchBoundary${UUID.randomUUID().toString().replace("-", "")}"
        val bodyBytes = ByteArrayOutputStream().apply {
            fields.forEach { (k, v) ->
                write("--$boundary\r\n".toByteArray(Charsets.UTF_8))
                write("Content-Disposition: form-data; name=\"$k\"\r\n\r\n".toByteArray(Charsets.UTF_8))
                write(v.toByteArray(Charsets.UTF_8))
                write("\r\n".toByteArray(Charsets.UTF_8))
            }
            write("--$boundary--\r\n".toByteArray(Charsets.UTF_8))
        }.toByteArray()

        val conn = (URL(urlStr).openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            connectTimeout = 12_000
            readTimeout = 12_000
            doOutput = true
            setFixedLengthStreamingMode(bodyBytes.size)
            setRequestProperty("Content-Type", "multipart/form-data; boundary=$boundary")
            setRequestProperty("Accept", "application/json")
        }
        conn.outputStream.use { it.write(bodyBytes) }
        return readResponse(conn)
    }

    private fun readResponse(conn: HttpURLConnection): String {
        return try {
            val code = conn.responseCode
            val stream = if (code in 200..299) conn.inputStream else conn.errorStream
            val text = stream?.bufferedReader(Charsets.UTF_8)?.use { it.readText() }.orEmpty()
            if (code !in 200..299) {
                val detail = try {
                    JSONObject(text).optString("detail", "")
                } catch (_: Throwable) {
                    ""
                }
                throw IllegalStateException(if (detail.isNotEmpty()) detail else "HTTP $code")
            }
            text
        } finally {
            conn.disconnect()
        }
    }
}
