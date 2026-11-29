package com.mu.workbench

import com.mu.workbench.domain.WeijianClient
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class WeijianClientTest {

    @Test
    fun parseMeta_readsCampusesCategoriesAndCounts() {
        val json = """
            {"campuses":["西土城","沙河"],"area_types":["校内食堂","校外周边"],"categories":["正餐馆子","小吃夜宵"],"counts":{"total":12,"西土城":5,"沙河":7}}
        """.trimIndent()
        val meta = WeijianClient.parseMeta(json)
        assertEquals(listOf("西土城", "沙河"), meta.campuses)
        assertEquals(listOf("校内食堂", "校外周边"), meta.areaTypes)
        assertEquals(listOf("正餐馆子", "小吃夜宵"), meta.categories)
        assertEquals(12, meta.totalCount)
        assertEquals(5, meta.campusCounts["西土城"])
        assertEquals(7, meta.campusCounts["沙河"])
    }

    @Test
    fun parseFoodsPage_handlesNullableFieldsAndUrls() {
        val json = """
            {
              "total": 1,
              "page": 1,
              "page_size": 24,
              "items": [
                {
                  "id": 1,
                  "name": "醉面",
                  "campus": "沙河",
                  "area_type": "校内食堂",
                  "location": "蜜雪冰城旁边",
                  "category": "正餐馆子",
                  "avg_price": 20,
                  "rating": 5,
                  "open_hours": "",
                  "recommended_dishes": "肉酱面",
                  "tags": ["好吃"],
                  "description": "点瓶北冰洋",
                  "images": ["/uploads/a.jpg"],
                  "lat": null,
                  "lng": 116.289876,
                  "submitter_name": "sakura",
                  "likes_count": 3,
                  "created_at": "2026-11-29 00:33:38"
                }
              ]
            }
        """.trimIndent()
        val page = WeijianClient.parseFoodsPage(json)
        assertEquals(1, page.total)
        assertEquals(1, page.items.size)
        val item = page.items[0]
        assertEquals("醉面", item.name)
        assertEquals(20, item.avgPrice)
        assertEquals(listOf("https://59.110.42.2/uploads/a.jpg"), item.images)
        assertNull(item.lat)
        assertEquals(3, item.likesCount)
    }

    @Test
    fun webUrl_formatsRootAndDetailLinks() {
        assertEquals("https://59.110.42.2", WeijianClient.webUrl())
        assertEquals("https://59.110.42.2/?food=9", WeijianClient.webUrl(9))
    }
}
