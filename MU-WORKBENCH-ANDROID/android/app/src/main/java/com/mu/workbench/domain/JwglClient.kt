package com.mu.workbench.domain

import com.mu.workbench.data.JwCandidateCourse
import com.mu.workbench.data.JwExamItem
import com.mu.workbench.data.JwGradeItem
import com.mu.workbench.data.JwSelectRound
import com.mu.workbench.data.JwSelectedCourse
import com.mu.workbench.data.JwStudentProfile
import org.json.JSONArray
import org.json.JSONObject
import java.net.URLEncoder

/**
 * 强智教务系统（jwgl.bupt.edu.cn）微教务客户端：
 * - 学籍信息 (/jsxsd/grxx/xsxx)
 * - 考试安排 (/jsxsd/xsks/xsksap_query, /jsxsd/xsks/xsksap_list)
 * - 成绩查询 (/jsxsd/kscj/cjcx_query, /jsxsd/kscj/cjcx_list)
 * - 选课中心/退补选 (/jsxsd/xsxk/xklc_list, /jsxsd/xsxkjg/comeXsxkjg, /jsxsd/xsxkkc/xsxk*)
 * - 已选课程结果 (/jsxsd/xkgl/xsxkjgcx, /jsxsd/xkgl/loadXsxkjgList)
 */
object JwglClient {

    private const val JW_BASE = "https://jwgl.bupt.edu.cn"

    class Session {
        val jar: MutableMap<String, String> = LinkedHashMap()

        fun login(user: String, pwd: String) {
            val u = user.trim()
            require(u.isNotEmpty() && pwd.isNotEmpty()) { "请填写教务系统账号和密码" }
            val trace = mutableListOf<String>()
            NativeClients.jwLoginToSession(u, pwd, jar, trace)
        }

        fun get(pathOrUrl: String): String {
            val url = if (pathOrUrl.startsWith("http", true)) pathOrUrl else "$JW_BASE$pathOrUrl"
            val r = NativeClients.jwHttpFollow(url, "GET", jar)
            if (r.code != 200) throw IllegalStateException("教务接口返回 HTTP ${r.code}")
            if (isLoginPage(r.body)) throw IllegalStateException("教务登录状态已失效，请重新同步")
            return r.body
        }

        fun post(pathOrUrl: String, params: Map<String, String>): String {
            val url = if (pathOrUrl.startsWith("http", true)) pathOrUrl else "$JW_BASE$pathOrUrl"
            val r = NativeClients.jwHttpFollow(url, "POST", jar, NativeClients.formEncode(params))
            if (r.code != 200) throw IllegalStateException("教务接口返回 HTTP ${r.code}")
            if (isLoginPage(r.body)) throw IllegalStateException("教务登录状态已失效，请重新同步")
            return r.body
        }
    }

    data class ExamQueryResult(
        val terms: List<String>,
        val selectedTerm: String,
        val items: List<JwExamItem>
    )

    data class GradeQueryResult(
        val terms: List<String>,
        val selectedTerm: String,
        val items: List<JwGradeItem>
    )

    data class GradeSummary(
        val count: Int,
        val totalCredits: Double,
        val weightedAvgScore: Double,
        val weightedGpa: Double
    )

    data class RoundQueryResult(
        val rounds: List<JwSelectRound>,
        val statusMsg: String
    )

    data class SelectedCourseResult(
        val terms: List<String>,
        val selectedTerm: String,
        val items: List<JwSelectedCourse>
    )

    data class SyncAllResult(
        val profile: JwStudentProfile,
        val terms: List<String>,
        val examTerm: String,
        val exams: List<JwExamItem>,
        val gradeTerm: String,
        val grades: List<JwGradeItem>,
        val courseTerm: String,
        val selectedCourses: List<JwSelectedCourse>,
        val rounds: List<JwSelectRound>,
        val roundStatusMsg: String
    )

    private fun isLoginPage(html: String): Boolean {
        return html.contains("id=\"userAccount\"") ||
            html.contains("name=\"encoded\"") ||
            html.contains("请先登录系统")
    }

    internal fun parseSelectOptions(html: String, selectName: String): Pair<List<String>, String> {
        val selRe = Regex(
            """<select[^>]*name\s*=\s*["']$selectName["'][^>]*>([\s\S]*?)</select>""",
            RegexOption.IGNORE_CASE
        )
        val inner = selRe.find(html)?.groupValues?.get(1) ?: return emptyList<String>() to ""
        val optRe = Regex("""<option([^>]*)>([\s\S]*?)</option>""", RegexOption.IGNORE_CASE)
        val valRe = Regex("""value\s*=\s*["']([^"']*)["']""", RegexOption.IGNORE_CASE)
        val list = mutableListOf<String>()
        var selected = ""
        for (m in optRe.findAll(inner)) {
            val attrs = m.groupValues[1]
            val value = valRe.find(attrs)?.groupValues?.get(1)?.trim() ?: NativeClients.stripHtml(m.groupValues[2])
            if (value.isNotEmpty()) {
                list += value
                if (attrs.contains("selected", ignoreCase = true) && selected.isEmpty()) {
                    selected = value
                }
            }
        }
        return list to selected
    }

    private data class RawTable(val headers: List<String>, val rows: List<List<String>>, val rowHtmls: List<String>)

    private fun extractTable(html: String, tableId: String? = null): RawTable {
        val tbl = if (!tableId.isNullOrEmpty()) {
            Regex("""<table[^>]*id\s*=\s*["']$tableId["'][^>]*>([\s\S]*?)</table>""", RegexOption.IGNORE_CASE)
                .find(html)?.groupValues?.get(1)
        } else {
            null
        } ?: Regex("""<table[^>]*id\s*=\s*["']dataList["'][^>]*>([\s\S]*?)</table>""", RegexOption.IGNORE_CASE)
            .find(html)?.groupValues?.get(1)
            ?: Regex("""<table[^>]*class\s*=\s*["'][^"']*Nsb_r_list[^"']*["'][^>]*>([\s\S]*?)</table>""", RegexOption.IGNORE_CASE)
                .find(html)?.groupValues?.get(1)
            ?: ""
        if (tbl.isEmpty()) return RawTable(emptyList(), emptyList(), emptyList())

        val trRe = Regex("""<tr[^>]*>([\s\S]*?)</tr>""", RegexOption.IGNORE_CASE)
        val cellRe = Regex("""<(t[hd])[^>]*>([\s\S]*?)</\1>""", RegexOption.IGNORE_CASE)

        val trs = trRe.findAll(tbl).toList()
        if (trs.isEmpty()) return RawTable(emptyList(), emptyList(), emptyList())

        val headers = cellRe.findAll(trs[0].groupValues[1]).map { NativeClients.stripHtml(it.groupValues[2]) }.toList()
        val rows = mutableListOf<List<String>>()
        val rowHtmls = mutableListOf<String>()

        for (i in 1 until trs.size) {
            val rawRow = trs[i].groupValues[1]
            val cells = cellRe.findAll(rawRow).map { NativeClients.stripHtml(it.groupValues[2]) }.toList()
            if (cells.isEmpty()) continue
            val joined = cells.joinToString("")
            if (joined.contains("未查询到数据") || joined.contains("没有找到")) continue
            if (cells.size == 1 && headers.size > 1) continue
            rows += cells
            rowHtmls += rawRow
        }
        return RawTable(headers, rows, rowHtmls)
    }

    private fun colIndex(headers: List<String>, vararg keys: String): Int {
        for (k in keys) {
            val exact = headers.indexOfFirst { it.equals(k, true) }
            if (exact >= 0) return exact
        }
        for (k in keys) {
            val partial = headers.indexOfFirst { it.contains(k, true) }
            if (partial >= 0) return partial
        }
        return -1
    }

    private fun List<String>.at(idx: Int): String = if (idx in indices) this[idx].trim() else ""

    // ===================== 1. 学籍信息 =====================

    internal fun parseProfileHtml(html: String): JwStudentProfile {
        val trRe = Regex("""<tr[^>]*>([\s\S]*?)</tr>""", RegexOption.IGNORE_CASE)
        val cellRe = Regex("""<(?:td|th)[^>]*>([\s\S]*?)</(?:td|th)>""", RegexOption.IGNORE_CASE)
        val pairs = LinkedHashMap<String, String>()
        for (tr in trRe.findAll(html)) {
            val cells = cellRe.findAll(tr.groupValues[1]).map { NativeClients.stripHtml(it.groupValues[1]) }.toList()
            var i = 0
            while (i + 1 < cells.size) {
                val k = cells[i].trimEnd('：', ':').trim()
                val v = cells[i + 1].trim()
                if (k.isNotEmpty() && v.isNotEmpty()) {
                    pairs.putIfAbsent(k, v)
                }
                i += 2
            }
        }
        return JwStudentProfile(
            name = pairs["姓名"].orEmpty(),
            studentId = pairs["学号"].orEmpty(),
            college = pairs["学院"].orEmpty().ifEmpty { pairs["院系"].orEmpty() },
            major = pairs["校内专业"].orEmpty().ifEmpty { pairs["部颁专业名称"].orEmpty() },
            className = pairs["班级"].orEmpty()
        )
    }

    fun fetchProfile(session: Session): JwStudentProfile {
        return try {
            parseProfileHtml(session.get("/jsxsd/grxx/xsxx"))
        } catch (_: Throwable) {
            JwStudentProfile()
        }
    }

    // ===================== 2. 考试安排 =====================

    internal fun extractExamDateTime(timeText: String): Triple<String, String, String> {
        val m = Regex("""(\d{4}-\d{2}-\d{2})\s+(\d{2}:\d{2})\s*[~至-]\s*(?:\d{4}-\d{2}-\d{2}\s+)?(\d{2}:\d{2})""").find(timeText)
        if (m != null) {
            return Triple(m.groupValues[1], m.groupValues[2], m.groupValues[3])
        }
        val dOnly = Regex("""(\d{4}-\d{2}-\d{2})""").find(timeText)?.groupValues?.get(1).orEmpty()
        return Triple(dOnly, "", "")
    }

    internal fun parseExamHtml(html: String): List<JwExamItem> {
        val tbl = extractTable(html, "dataList")
        if (tbl.headers.isEmpty()) return emptyList()
        val iCode = colIndex(tbl.headers, "课程编号")
        val iName = colIndex(tbl.headers, "课程名称")
        val iClassNo = colIndex(tbl.headers, "课序号")
        val iTeacher = colIndex(tbl.headers, "授课教师", "教师")
        val iTime = colIndex(tbl.headers, "考试时间")
        val iCampus = colIndex(tbl.headers, "考场所在校区", "校区")
        val iBuilding = colIndex(tbl.headers, "考场所在教学楼", "教学楼")
        val iAttr = colIndex(tbl.headers, "排考属性")
        val iRoom = colIndex(tbl.headers, "考试地点", "考场")
        val iSeat = colIndex(tbl.headers, "座位号")
        val iTicket = colIndex(tbl.headers, "准考证号")
        val iMethod = colIndex(tbl.headers, "考试方式")
        val iDeferred = colIndex(tbl.headers, "是否缓考")
        val iRemark = colIndex(tbl.headers, "备注")

        return tbl.rows.mapIndexedNotNull { idx, row ->
            val name = row.at(iName)
            if (name.isEmpty()) return@mapIndexedNotNull null
            val code = row.at(iCode)
            val timeTxt = row.at(iTime)
            val (sDate, sTime, eTime) = extractExamDateTime(timeTxt)
            JwExamItem(
                id = "${code}_${row.at(iClassNo)}_$idx",
                courseCode = code,
                courseName = name,
                classNo = row.at(iClassNo),
                teacher = row.at(iTeacher),
                timeText = timeTxt,
                startDate = sDate,
                startTime = sTime,
                endTime = eTime,
                campus = row.at(iCampus),
                building = row.at(iBuilding),
                room = row.at(iRoom),
                seatNo = row.at(iSeat),
                ticketNo = row.at(iTicket),
                arrangeType = row.at(iAttr),
                examMethod = row.at(iMethod),
                deferred = row.at(iDeferred),
                remark = row.at(iRemark)
            )
        }
    }

    fun fetchExams(session: Session, term: String = "", examType: String = ""): ExamQueryResult {
        val qHtml = session.get("/jsxsd/xsks/xsksap_query")
        val (terms, defaultTerm) = parseSelectOptions(qHtml, "xnxqid")
        val useTerm = term.ifEmpty { defaultTerm }.ifEmpty { terms.firstOrNull().orEmpty() }
        if (useTerm.isEmpty()) return ExamQueryResult(terms, "", emptyList())
        val lHtml = session.post("/jsxsd/xsks/xsksap_list", mapOf("xnxqid" to useTerm, "xqlb" to examType))
        return ExamQueryResult(terms, useTerm, parseExamHtml(lHtml))
    }

    // ===================== 3. 成绩查询 =====================

    internal fun parseGradesHtml(html: String): List<JwGradeItem> {
        val tbl = extractTable(html, "dataList")
        if (tbl.headers.isEmpty()) return emptyList()
        val iTerm = colIndex(tbl.headers, "开课学期")
        val iCode = colIndex(tbl.headers, "课程编号")
        val iName = colIndex(tbl.headers, "课程名称")
        val iGroup = colIndex(tbl.headers, "分组名")
        val iScore = colIndex(tbl.headers, "成绩")
        val iFlag = colIndex(tbl.headers, "成绩标识")
        val iCredit = colIndex(tbl.headers, "学分")
        val iHours = colIndex(tbl.headers, "总学时", "学时")
        val iGpa = colIndex(tbl.headers, "绩点")
        val iRetake = colIndex(tbl.headers, "补重学期")
        val iMode = colIndex(tbl.headers, "考核方式")
        val iAttr = colIndex(tbl.headers, "课程属性")
        val iNature = colIndex(tbl.headers, "课程性质")

        return tbl.rows.mapIndexedNotNull { idx, row ->
            val name = row.at(iName)
            if (name.isEmpty()) return@mapIndexedNotNull null
            val code = row.at(iCode)
            val term = row.at(iTerm)
            val sTxt = row.at(iScore)
            val sNum = sTxt.toDoubleOrNull()
            val credit = row.at(iCredit).toDoubleOrNull() ?: 0.0
            val hours = row.at(iHours).toDoubleOrNull() ?: 0.0
            val gpa = row.at(iGpa).toDoubleOrNull()
            JwGradeItem(
                id = "${term}_${code}_$idx",
                term = term,
                courseCode = code,
                courseName = name,
                groupName = row.at(iGroup),
                scoreText = sTxt,
                scoreNum = sNum,
                scoreFlag = row.at(iFlag),
                credit = credit,
                hours = hours,
                gpa = gpa,
                retakeTerm = row.at(iRetake),
                examMode = row.at(iMode),
                courseAttr = row.at(iAttr),
                courseNature = row.at(iNature)
            )
        }
    }

    fun computeGradeSummary(items: List<JwGradeItem>): GradeSummary {
        var totalCredits = 0.0
        var weightedScoreCredits = 0.0
        var weightedScoreSum = 0.0
        var weightedGpaCredits = 0.0
        var weightedGpaSum = 0.0

        for (item in items) {
            val c = item.credit
            if (c > 0.0) {
                totalCredits += c
                if (item.scoreNum != null) {
                    weightedScoreCredits += c
                    weightedScoreSum += item.scoreNum * c
                }
                if (item.gpa != null) {
                    weightedGpaCredits += c
                    weightedGpaSum += item.gpa * c
                }
            }
        }
        return GradeSummary(
            count = items.size,
            totalCredits = totalCredits,
            weightedAvgScore = if (weightedScoreCredits > 0.0) weightedScoreSum / weightedScoreCredits else 0.0,
            weightedGpa = if (weightedGpaCredits > 0.0) weightedGpaSum / weightedGpaCredits else 0.0
        )
    }

    fun fetchGrades(session: Session, term: String = "", showMode: String = "max"): GradeQueryResult {
        val qHtml = session.get("/jsxsd/kscj/cjcx_query")
        val (terms, defaultTerm) = parseSelectOptions(qHtml, "kksj")
        val useTerm = term // empty string means 全部学期
        val lHtml = session.post(
            "/jsxsd/kscj/cjcx_list",
            mapOf(
                "kksj" to useTerm,
                "kcxz" to "",
                "kcmc" to "",
                "xsfs" to showMode.ifEmpty { "max" },
                "sfxsbcxq" to "1"
            )
        )
        return GradeQueryResult(terms, defaultTerm, parseGradesHtml(lHtml))
    }

    // ===================== 4. 选课轮次 & 退补选 =====================

    internal fun parseRoundsHtml(html: String): List<JwSelectRound> {
        val tbl = extractTable(html, "tbKxkc")
        if (tbl.headers.isEmpty()) return emptyList()
        val idRe = Regex("""(?:jx0502zbid\s*=|jrxk\s*\(\s*['"]|comeInXkIndx\s*\(\s*['"])([^'"&)\s]+)""", RegexOption.IGNORE_CASE)
        val out = mutableListOf<JwSelectRound>()
        tbl.rows.forEachIndexed { idx, row ->
            val raw = tbl.rowHtmls.getOrNull(idx).orEmpty()
            val id = idRe.find(raw)?.groupValues?.get(1).orEmpty()
            val term = row.at(0)
            val name = row.at(1)
            val timeRange = row.at(2)
            if (id.isNotEmpty() || name.isNotEmpty()) {
                out += JwSelectRound(
                    id = id.ifEmpty { "round_$idx" },
                    term = term,
                    name = name,
                    timeRange = timeRange,
                    enterUrl = if (id.isNotEmpty()) "/jsxsd/xsxk/xsxk_index?jx0502zbid=$id" else ""
                )
            }
        }
        return out
    }

    fun fetchSelectRounds(session: Session): RoundQueryResult {
        val html = session.get("/jsxsd/xsxk/xklc_list")
        val rounds = parseRoundsHtml(html)
        var statusMsg = ""
        if (rounds.isEmpty()) {
            try {
                val idxHtml = session.get("/jsxsd/xsxk/xsxk_index")
                val plain = NativeClients.stripHtml(idxHtml)
                if (plain.contains("未开放选课") || plain.contains("不在选课")) {
                    statusMsg = "当前未开放选课（教务系统提示）"
                }
            } catch (_: Throwable) {
            }
            if (statusMsg.isEmpty()) statusMsg = "当前暂无开放的选课 / 退补选轮次"
        }
        return RoundQueryResult(rounds, statusMsg)
    }

    internal fun parseSelectedCoursesHtml(html: String, term: String): List<JwSelectedCourse> {
        val tbl = extractTable(html, "dataList")
        if (tbl.headers.isEmpty()) return emptyList()
        val iName = colIndex(tbl.headers, "课程名称")
        val iCode = colIndex(tbl.headers, "课程编号", "课程号")
        val iTeacher = colIndex(tbl.headers, "上课老师", "授课教师", "教师")
        val iHours = colIndex(tbl.headers, "总学时", "学时")
        val iCredit = colIndex(tbl.headers, "学分")
        val iAttr = colIndex(tbl.headers, "课程属性")
        val iNature = colIndex(tbl.headers, "课程性质")
        val iExempt = colIndex(tbl.headers, "是否免听")
        val iStudy = colIndex(tbl.headers, "修读类型")
        val jxIdRe = Regex("""(?:xstkOper|tkOper)\s*\(\s*['"]([^'"]+)['"]|jx0404id\s*=\s*['"]?([^'"&\s]+)""", RegexOption.IGNORE_CASE)

        return tbl.rows.mapIndexedNotNull { idx, row ->
            val name = row.at(iName)
            if (name.isEmpty()) return@mapIndexedNotNull null
            val code = row.at(iCode)
            val raw = tbl.rowHtmls.getOrNull(idx).orEmpty()
            val m = jxIdRe.find(raw)
            val jx0404id = (m?.groupValues?.getOrNull(1).orEmpty()).ifEmpty { m?.groupValues?.getOrNull(2).orEmpty() }
            JwSelectedCourse(
                id = "${term}_${code}_$idx",
                term = term,
                courseCode = code,
                courseName = name,
                teacher = row.at(iTeacher),
                hours = row.at(iHours).toDoubleOrNull() ?: 0.0,
                credit = row.at(iCredit).toDoubleOrNull() ?: 0.0,
                attr = row.at(iAttr),
                nature = row.at(iNature),
                exemptListen = row.at(iExempt),
                studyType = row.at(iStudy),
                jx0404id = jx0404id
            )
        }
    }

    fun fetchSelectedCourses(session: Session, term: String = ""): SelectedCourseResult {
        val qHtml = session.get("/jsxsd/xkgl/xsxkjgcx")
        val (terms, defaultTerm) = parseSelectOptions(qHtml, "xnxqid")
        val useTerm = term.ifEmpty { defaultTerm }.ifEmpty { terms.firstOrNull().orEmpty() }
        if (useTerm.isEmpty()) return SelectedCourseResult(terms, "", emptyList())
        val lHtml = session.post("/jsxsd/xkgl/loadXsxkjgList", mapOf("xnxqid" to useTerm))
        return SelectedCourseResult(terms, useTerm, parseSelectedCoursesHtml(lHtml, useTerm))
    }

    fun enterRoundAndFetchDroppable(session: Session, roundId: String): List<JwSelectedCourse> {
        session.get("/jsxsd/xsxk/xklc_view?jx0502zbid=${URLEncoder.encode(roundId, "UTF-8")}")
        session.get("/jsxsd/xsxk/xsxk_index?jx0502zbid=${URLEncoder.encode(roundId, "UTF-8")}")
        val html = session.get("/jsxsd/xsxkjg/comeXsxkjg")
        return parseSelectedCoursesHtml(html, roundId)
    }

    internal fun parseCandidatesJson(jsonStr: String, categoryKey: String): List<JwCandidateCourse> {
        val root = JSONObject(jsonStr)
        val arr = root.optJSONArray("aaData") ?: JSONArray()
        val out = mutableListOf<JwCandidateCourse>()
        for (i in 0 until arr.length()) {
            val o = arr.optJSONObject(i) ?: continue
            val jx0404id = o.optString("jx0404id").trim()
            val name = NativeClients.stripHtml(o.optString("kcmc"))
            if (jx0404id.isEmpty() || name.isEmpty()) continue
            out += JwCandidateCourse(
                jx0404id = jx0404id,
                courseCode = o.optString("kch").trim(),
                courseName = name,
                teacher = NativeClients.stripHtml(o.optString("skls")),
                credit = o.optDouble("xf", 0.0),
                hours = o.optDouble("zxs", 0.0),
                timeText = NativeClients.stripHtml(o.optString("sksj")),
                room = NativeClients.stripHtml(o.optString("skdd")),
                remainCount = o.optInt("syrs", 0),
                conflictText = NativeClients.stripHtml(o.optString("ctsm")),
                categoryKey = categoryKey
            )
        }
        return out
    }

    fun searchCandidateCourses(
        session: Session,
        roundId: String,
        categoryKey: String,
        keyword: String
    ): List<JwCandidateCourse> {
        session.get("/jsxsd/xsxk/xsxk_index?jx0502zbid=${URLEncoder.encode(roundId, "UTF-8")}")
        val endpoint = when (categoryKey) {
            "bx" -> "xsxkBxxk"
            "gg" -> "xsxkGgxxkxk"
            "kzy" -> "xsxkKzyxk"
            else -> "xsxkXxxk"
        }
        val encKw = URLEncoder.encode(keyword.trim(), "UTF-8")
        val url = "/jsxsd/xsxkkc/$endpoint?kcxx=$encKw&skls=&skxq=&skjc=&sfym=false&sfct=false"
        val body = session.post(url, mapOf("sEcho" to "1", "iDisplayStart" to "0", "iDisplayLength" to "40"))
        return parseCandidatesJson(body, categoryKey)
    }

    fun dropCourse(session: Session, roundId: String, jx0404id: String): Pair<Boolean, String> {
        session.get("/jsxsd/xsxk/xsxk_index?jx0502zbid=${URLEncoder.encode(roundId, "UTF-8")}")
        val resp = session.get("/jsxsd/xsxkjg/xstkOper?jx0404id=${URLEncoder.encode(jx0404id, "UTF-8")}")
        return parseOperResult(resp, "退选")
    }

    fun addCourse(session: Session, roundId: String, categoryKey: String, jx0404id: String): Pair<Boolean, String> {
        session.get("/jsxsd/xsxk/xsxk_index?jx0502zbid=${URLEncoder.encode(roundId, "UTF-8")}")
        val oper = when (categoryKey) {
            "bx" -> "bxxkOper"
            "gg" -> "ggxxkxkOper"
            "kzy" -> "kzyxkOper"
            else -> "xxxkOper"
        }
        val resp = session.get("/jsxsd/xsxkkc/$oper?jx0404id=${URLEncoder.encode(jx0404id, "UTF-8")}")
        return parseOperResult(resp, "选课")
    }

    private fun parseOperResult(resp: String, actionName: String): Pair<Boolean, String> {
        return try {
            val o = JSONObject(resp)
            val ok = o.optBoolean("success", false)
            val msg = o.optString("message").ifEmpty { if (ok) "${actionName}成功" else "${actionName}未通过" }
            ok to msg
        } catch (_: Throwable) {
            false to NativeClients.stripHtml(resp).ifEmpty { "${actionName}响应异常" }
        }
    }

    // ===================== 5. 一键综合同步 =====================

    fun syncAll(
        user: String,
        pwd: String,
        examTerm: String = "",
        examType: String = "",
        gradeTerm: String = "",
        gradeMode: String = "max",
        courseTerm: String = ""
    ): SyncAllResult {
        val session = Session()
        session.login(user, pwd)
        val profile = fetchProfile(session)
        val ex = fetchExams(session, examTerm, examType)
        val gr = fetchGrades(session, gradeTerm, gradeMode)
        val sc = fetchSelectedCourses(session, courseTerm)
        val rd = fetchSelectRounds(session)
        val mergedTerms = (ex.terms + sc.terms + gr.terms).distinct()
        return SyncAllResult(
            profile = profile,
            terms = mergedTerms,
            examTerm = ex.selectedTerm,
            exams = ex.items,
            gradeTerm = gradeTerm,
            grades = gr.items,
            courseTerm = sc.selectedTerm,
            selectedCourses = sc.items,
            rounds = rd.rounds,
            roundStatusMsg = rd.statusMsg
        )
    }
}
