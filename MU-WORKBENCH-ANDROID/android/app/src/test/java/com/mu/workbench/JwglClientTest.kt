package com.mu.workbench

import com.mu.workbench.domain.JwglClient
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Assume
import org.junit.Test

class JwglClientTest {

    @Test
    fun parseExamHtml_extractsScheduledAndUntimedRows() {
        val html = """
            <table id="dataList">
              <tr>
                <th>序号</th><th>是否缓考</th><th>课程编号</th><th>课程名称</th>
                <th>开课编号</th><th>课序号</th><th>授课教师</th><th>考试时间</th>
                <th>考场所在校区</th><th>考场所在教学楼</th><th>排考属性</th><th>考试地点</th>
                <th>座位号</th><th>准考证号</th><th>成绩标识</th><th>补考负责老师</th>
                <th>考试方式</th><th>联系方式</th><th>考试平台</th><th>备注</th><th>操作</th>
              </tr>
              <tr>
                <td>1</td><td>否</td><td>3312110078</td><td>基础综合英语</td>
                <td>202620271008737</td><td>017</td><td>蔡红霞</td><td>2027-01-11 08:00~2027-01-11 10:00</td>
                <td>沙河校区</td><td>教学实验综合楼</td><td>统一排</td><td>教学实验综合楼-S112</td>
                <td>15</td><td>zk123</td><td></td><td></td><td>闭卷</td><td></td><td></td><td></td><td>备注</td>
              </tr>
              <tr>
                <td>2</td><td>否</td><td>3132112210</td><td>信息通信概论</td>
                <td>202620271007488</td><td>005</td><td>孙其博</td><td>由教师自行安排</td>
                <td></td><td></td><td>无需排</td><td>由教师自行安排</td>
                <td></td><td></td><td></td><td></td><td></td><td></td><td></td><td></td><td>备注</td>
              </tr>
            </table>
        """.trimIndent()

        val exams = JwglClient.parseExamHtml(html)
        assertEquals(2, exams.size)

        val e1 = exams[0]
        assertEquals("基础综合英语", e1.courseName)
        assertEquals("2027-01-11", e1.startDate)
        assertEquals("08:00", e1.startTime)
        assertEquals("10:00", e1.endTime)
        assertEquals("沙河校区", e1.campus)
        assertEquals("教学实验综合楼-S112", e1.room)
        assertEquals("15", e1.seatNo)

        val e2 = exams[1]
        assertEquals("信息通信概论", e2.courseName)
        assertEquals("", e2.startDate)
        assertEquals("无需排", e2.arrangeType)
    }

    @Test
    fun parseGradesHtml_andComputeSummary_handlesBothColumnLayoutsAndEmpty() {
        val emptyHtml = """
            <table id="dataList">
              <tr><th>序号</th><th>开课学期</th><th>课程编号</th><th>课程名称</th><th>成绩</th><th>学分</th><th>绩点</th></tr>
              <tr><td colspan="7">未查询到数据</td></tr>
            </table>
        """.trimIndent()
        assertTrue(JwglClient.parseGradesHtml(emptyHtml).isEmpty())

        val html = """
            <table id="dataList">
              <tr>
                <th>序号</th><th>开课学期</th><th>课程编号</th><th>课程名称</th><th>分组名</th>
                <th>成绩</th><th>成绩标识</th><th>学分</th><th>总学时</th><th>绩点</th>
                <th>补重学期</th><th>考核方式</th><th>课程属性</th><th>课程性质</th><th>通选课类别</th><th>通选课课组</th>
              </tr>
              <tr>
                <td>1</td><td>2026-2027-1</td><td>3412110051</td><td>数学分析(上)</td><td></td>
                <td>92</td><td></td><td>6.0</td><td>96</td><td>4.0</td>
                <td></td><td>考试</td><td>必修</td><td>公共课</td><td></td><td></td>
              </tr>
              <tr>
                <td>2</td><td>2026-2027-1</td><td>3132112220</td><td>智能软件系统工程导论</td><td></td>
                <td>84</td><td></td><td>2.0</td><td>32</td><td>3.3</td>
                <td></td><td>考试</td><td>必修</td><td>专业课</td><td></td><td></td>
              </tr>
              <tr>
                <td>3</td><td>2026-2027-1</td><td>2122100100</td><td>国家安全教育</td><td></td>
                <td>通过</td><td></td><td>0.5</td><td>8</td><td></td>
                <td></td><td>考查</td><td>必修</td><td>公共课</td><td></td><td></td>
              </tr>
            </table>
        """.trimIndent()

        val grades = JwglClient.parseGradesHtml(html)
        assertEquals(3, grades.size)
        assertEquals(92.0, grades[0].scoreNum!!, 0.001)
        assertEquals(null, grades[2].scoreNum)

        val summary = JwglClient.computeGradeSummary(grades)
        assertEquals(3, summary.count)
        assertEquals(8.5, summary.totalCredits, 0.001)
        // Weighted average across numeric scored courses: (92*6 + 84*2) / 8 = 90.0
        assertEquals(90.0, summary.weightedAvgScore, 0.001)
        // Weighted GPA across GPA courses: (4.0*6 + 3.3*2) / 8 = 3.825
        assertEquals(3.825, summary.weightedGpa, 0.001)
    }

    @Test
    fun parseRoundsSelectedAndCandidates_parsesAllStructures() {
        val roundsHtml = """
            <table id="tbKxkc">
              <tr><th>学年学期</th><th>选课名称</th><th>选课时间</th><th>操作</th></tr>
              <tr>
                <td>2026-2027-2</td>
                <td>2026-2027-2学期正选补退选</td>
                <td>2027-02-20 09:00 ~ 2027-02-25 17:00</td>
                <td><a href="javascript:jrxk('R12345')">进入选课</a></td>
              </tr>
            </table>
        """.trimIndent()
        val rounds = JwglClient.parseRoundsHtml(roundsHtml)
        assertEquals(1, rounds.size)
        assertEquals("R12345", rounds[0].id)
        assertEquals("2026-2027-2", rounds[0].term)

        val selectedHtml = """
            <table id="dataList">
              <tr><th>序号</th><th>课程名称</th><th>课程编号</th><th>上课老师</th><th>总学时</th><th>学分</th><th>课程属性</th><th>课程性质</th><th>操作</th></tr>
              <tr>
                <td>1</td><td>线性代数</td><td>3412110073</td><td>邓雯</td><td>48</td><td>3</td><td>必修</td><td>公共课</td>
                <td><a onclick="xstkOper('JX9988')">退选</a></td>
              </tr>
            </table>
        """.trimIndent()
        val selected = JwglClient.parseSelectedCoursesHtml(selectedHtml, "2026-2027-1")
        assertEquals(1, selected.size)
        assertEquals("线性代数", selected[0].courseName)
        assertEquals("JX9988", selected[0].jx0404id)
        assertEquals(3.0, selected[0].credit, 0.001)

        val candJson = """
            {"aaData":[{"jx0404id":"CAND01","kch":"3212114572","kcmc":"人机交互：用户体验设计","skls":"刘娜","xf":2.0,"zxs":32,"sksj":"星期三 3-4节","skdd":"沙河S201","syrs":12,"ctsm":""}]}
        """.trimIndent()
        val cands = JwglClient.parseCandidatesJson(candJson, "xx")
        assertEquals(1, cands.size)
        assertEquals("CAND01", cands[0].jx0404id)
        assertEquals(12, cands[0].remainCount)
    }

    @Test
    fun liveVerifyWithEnvCredentials() {
        val user = System.getenv("JWGL_TEST_USER").orEmpty()
        val pwd = System.getenv("JWGL_TEST_PWD").orEmpty()
        Assume.assumeTrue("JWGL_TEST_USER / JWGL_TEST_PWD not set; skipping live check", user.isNotBlank() && pwd.isNotBlank())

        val res = JwglClient.syncAll(user = user, pwd = pwd)
        println("LIVE PROFILE: name=${res.profile.name}, id=${res.profile.studentId}, college=${res.profile.college}, major=${res.profile.major}, class=${res.profile.className}")
        println("LIVE EXAMS (${res.examTerm}): count=${res.exams.size}")
        println("LIVE GRADES: count=${res.grades.size}")
        println("LIVE SELECTED COURSES (${res.courseTerm}): count=${res.selectedCourses.size}, credits=${res.selectedCourses.sumOf { it.credit }}")
        println("LIVE ROUNDS: count=${res.rounds.size}, status=${res.roundStatusMsg}")

        assertEquals(user.trim(), res.profile.studentId)
        assertTrue(res.profile.name.isNotEmpty())
        assertTrue("Expected scheduled exams for current semester", res.exams.isNotEmpty())
        val englishExam = res.exams.firstOrNull { it.courseName.contains("英语") || it.startDate.isNotEmpty() }
        assertNotNull(englishExam)
        assertTrue("Expected selected courses", res.selectedCourses.isNotEmpty())
        assertTrue("Expected positive total credits", res.selectedCourses.sumOf { it.credit } > 0.0)
    }
}
