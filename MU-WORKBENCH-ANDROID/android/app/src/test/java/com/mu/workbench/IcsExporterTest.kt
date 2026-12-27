package com.mu.workbench

import com.mu.workbench.data.AssetsLoader
import com.mu.workbench.data.CourseScheduleItem
import com.mu.workbench.data.CourseSegment
import com.mu.workbench.data.HolidayEntry
import com.mu.workbench.data.JwExamItem
import com.mu.workbench.data.JwglCacheState
import com.mu.workbench.data.PeriodSlot
import com.mu.workbench.data.ProjectCard
import com.mu.workbench.data.SkillItem
import com.mu.workbench.data.SubStep
import com.mu.workbench.data.TimetableData
import com.mu.workbench.data.TodoItem
import com.mu.workbench.data.TodoPriority
import com.mu.workbench.data.TodoType
import com.mu.workbench.data.UcloudConfig
import com.mu.workbench.data.UcloudTodoItem
import com.mu.workbench.data.WorkbenchState
import com.mu.workbench.domain.IcsExporter
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import java.time.Instant
import java.time.LocalDate

class IcsExporterTest {

    private fun assetFile(name: String): File {
        val candidates = listOf(
            File("src/main/assets/data/$name"),
            File("app/src/main/assets/data/$name"),
            File("android/app/src/main/assets/data/$name")
        )
        return candidates.firstOrNull { it.exists() }
            ?: error("Asset file not found: $name")
    }

    private fun unfold(ics: String): String =
        ics.replace("\r\n ", "")

    @Test
    fun escapeAndFoldLine_respectsRfc5545AndUtf8Boundaries() {
        assertEquals(
            "a\\\\b\\;c\\,d\\ne\\nf",
            IcsExporter.escapeText("a\\b;c,d\r\ne\nf")
        )

        val longLine = "SUMMARY:" + "北邮人机交互课程实验报告提交与最终答辩准备".repeat(3)
        val folded = IcsExporter.foldLine(longLine)
        assertTrue(folded.contains("\r\n "))
        folded.split("\r\n").forEach { seg ->
            assertTrue("折行片段超过 75 UTF-8 字节: ${seg.toByteArray(Charsets.UTF_8).size}",
                seg.toByteArray(Charsets.UTF_8).size <= 75)
        }
        assertEquals(longLine, unfold(folded))
    }

    @Test
    fun generate_exportsCoursesTodosExamsUcloudAndProjects() {
        val today = LocalDate.of(2026, 10, 8) // Thursday
        val fixedNow = Instant.parse("2026-10-08T01:00:00Z")
        val tt = TimetableData(
            semester = "2026-2027-1",
            semesterLabel = "2026-2027 秋",
            startMonday = "2026-08-31",
            totalWeeks = 4,
            periods = listOf(
                PeriodSlot(1, "08:00-08:45"),
                PeriodSlot(2, "08:50-09:35"),
                PeriodSlot(3, "09:50-10:35"),
                PeriodSlot(4, "10:40-11:25")
            ),
            courses = listOf(
                CourseScheduleItem(
                    name = "数据结构",
                    teacher = "张老师",
                    weekdays = listOf(1),
                    start = 1,
                    end = 2,
                    weeks = "1-3(周)(单)",
                    room = "S101",
                    segments = listOf(
                        CourseSegment("1(周)", "S101"),
                        CourseSegment("3(周)", "S303")
                    )
                )
            )
        )

        val holidays = mapOf(
            "2026-10-09" to HolidayEntry(off = true, name = "测试放假"),
            "2026-10-10" to HolidayEntry(off = false, name = "测试调休")
        )

        val state = WorkbenchState(
            todos = listOf(
                TodoItem(
                    id = "once_timed",
                    title = "交实验报告,含逗号",
                    type = TodoType.ONCE,
                    date = "2026-10-08",
                    postponedUntil = "2026-10-09",
                    remindTime = "14:30",
                    priority = TodoPriority.HIGH,
                    tag = "学习",
                    note = "第一行\n第二行",
                    subSteps = listOf(SubStep("s1", "检查排版", done = true))
                ),
                TodoItem(
                    id = "once_done",
                    title = "已完成任务",
                    type = TodoType.ONCE,
                    date = "2026-10-08",
                    doneDates = setOf("2026-10-08")
                ),
                TodoItem(
                    id = "once_inbox",
                    title = "收集箱任务",
                    type = TodoType.ONCE,
                    date = ""
                ),
                TodoItem(
                    id = "span_1",
                    title = "期末复习周",
                    type = TodoType.SPAN,
                    date = "2026-10-10",
                    endDate = "2026-10-12",
                    tag = "学习"
                ),
                TodoItem(
                    id = "wd_1",
                    title = "英语角",
                    type = TodoType.WEEKDAYS,
                    weekdays = listOf(0, 3), // Sun, Wed
                    remindTime = "19:00"
                ),
                TodoItem(
                    id = "mon_1",
                    title = "月度总结",
                    type = TodoType.MONTHLY_DAYS,
                    monthDays = listOf(1, 15)
                ),
                TodoItem(
                    id = "intv_1",
                    title = "每3天背词",
                    type = TodoType.INTERVAL_DAYS,
                    date = "2026-10-08",
                    interval = 3
                ),
                TodoItem(
                    id = "daily_1",
                    title = "每日喝水",
                    type = TodoType.DAILY
                ),
                TodoItem(
                    id = "work_1",
                    title = "工作日晨读",
                    type = TodoType.WORKDAY
                )
            ),
            projects = listOf(
                ProjectCard(
                    id = "p1",
                    title = "课程大作业",
                    emoji = "🚀",
                    deadline = "2026-10-20",
                    items = listOf(SkillItem("k1", "原型设计", 80))
                )
            ),
            ucloud = UcloudConfig(
                on = true,
                items = listOf(
                    UcloudTodoItem("u1", "作业一", endTime = "2026-10-15 23:59:00", siteName = "操作系统", type = 1),
                    UcloudTodoItem("u2", "已做测验", endTime = "2026-10-16 12:00:00", type = 2)
                ),
                done = setOf("u2")
            ),
            jwgl = JwglCacheState(
                exams = listOf(
                    JwExamItem(
                        id = "e1",
                        courseCode = "CS101",
                        courseName = "数学分析(上)",
                        startDate = "2027-01-12",
                        startTime = "08:30",
                        endTime = "10:30",
                        campus = "沙河",
                        building = "教学楼",
                        room = "S114",
                        seatNo = "12"
                    )
                )
            )
        )

        val opts = IcsExporter.Options(
            includeCourses = true,
            includeTodos = true,
            includeExams = true,
            includeUcloud = true,
            includeProjects = true,
            includeCompletedTodos = false,
            includeAlarms = true,
            courseAlarmMinutes = 15,
            recurringHorizonDays = 4, // Oct 8 (Thu), Oct 9 (off), Oct 10 (work), Oct 11 (Sun) -> 2 workday hits
            rruleHorizonDays = 30
        )

        val res = IcsExporter.generate(state, tt, holidays, opts, today, fixedNow)
        val raw = res.icsContent
        val text = unfold(raw)

        // Strict CRLF & calendar envelope
        assertTrue(raw.startsWith("BEGIN:VCALENDAR\r\n"))
        assertTrue(raw.endsWith("END:VCALENDAR\r\n"))
        assertTrue(text.contains("TZID:Asia/Shanghai"))

        // Stats breakdown
        assertEquals(2, res.stats.courses)   // weeks 1 & 3 (odd)
        assertEquals(1, res.stats.exams)
        assertEquals(1, res.stats.ucloud)    // u2 skipped (done)
        assertEquals(1, res.stats.projects)
        // Todos: once_timed (1) + span_1 (1) + wd_1 (1) + mon_1 (1) + intv_1 (1) + daily_1 (1) + work_1 (2 hits: Oct 8 & Oct 10)
        assertEquals(8, res.stats.todos)
        assertEquals(13, res.stats.total)

        // Course Week 1 Monday = 2026-08-31 (S101), Week 3 Monday = 2026-09-14 (S303)
        assertTrue(text.contains("DTSTART;TZID=Asia/Shanghai:20260831T080000"))
        assertTrue(text.contains("LOCATION:S101"))
        assertTrue(text.contains("DTSTART;TZID=Asia/Shanghai:20260914T080000"))
        assertTrue(text.contains("LOCATION:S303"))
        assertTrue(text.contains("TRIGGER:-PT15M"))

        // Once postponed timed todo with escaped comma and newline
        assertTrue(text.contains("DTSTART;TZID=Asia/Shanghai:20261009T143000"))
        assertTrue(text.contains("SUMMARY:交实验报告\\,含逗号"))
        assertTrue(text.contains("第一行\\n第二行"))
        assertFalse(text.contains("已完成任务"))
        assertFalse(text.contains("收集箱任务"))

        // Span exclusive DTEND = 2026-10-13
        assertTrue(text.contains("SUMMARY:[跨度] 期末复习周"))
        assertTrue(text.contains("DTSTART;VALUE=DATE:20261010"))
        assertTrue(text.contains("DTEND;VALUE=DATE:20261013"))

        // RRULE checks
        assertTrue(text.contains("RRULE:FREQ=WEEKLY;BYDAY=SU,WE;UNTIL=20261107T235959Z"))
        assertTrue(text.contains("RRULE:FREQ=MONTHLY;BYMONTHDAY=1,15;UNTIL=20261107T235959Z"))
        assertTrue(text.contains("RRULE:FREQ=DAILY;INTERVAL=3;UNTIL=20261107T235959Z"))
        assertTrue(text.contains("RRULE:FREQ=DAILY;UNTIL=20261107T235959Z"))

        // Workday respects holiday (Oct 9 skipped) and makeup workday (Oct 10 included)
        assertTrue(text.contains("SUMMARY:工作日晨读"))
        assertFalse(text.contains("DTSTART;VALUE=DATE:20261009\r\nDTEND;VALUE=DATE:20261010\r\nSUMMARY:工作日晨读"))

        // Exam, Ucloud, Project
        assertTrue(text.contains("SUMMARY:[考试] 数学分析(上)"))
        assertTrue(text.contains("LOCATION:沙河 教学楼 S114 座号 12"))
        assertTrue(text.contains("SUMMARY:[云邮作业] 作业一"))
        assertTrue(text.contains("TRIGGER:-PT60M"))
        assertTrue(text.contains("SUMMARY:[项目截止] 🚀 课程大作业"))
        assertTrue(text.contains("DTSTART;VALUE=DATE:20261020"))
        assertTrue(text.contains("DTEND;VALUE=DATE:20261021"))

        // Filtering toggles & includeCompletedTodos
        val noCourse = IcsExporter.generate(
            state, tt, holidays,
            opts.copy(includeCourses = false, includeCompletedTodos = true, includeAlarms = false),
            today, fixedNow
        )
        assertEquals(0, noCourse.stats.courses)
        assertEquals(2, noCourse.stats.ucloud)
        assertEquals(9, noCourse.stats.todos)
        assertFalse(unfold(noCourse.icsContent).contains("BEGIN:VALARM"))
    }

    @Test
    fun generate_builtinTimetableProducesValidCalendar() {
        val kbObj = JSONObject(assetFile("kb_builtin.json").readText(Charsets.UTF_8))
        val tt = AssetsLoader.parseTimetableJson(kbObj)
        val res = IcsExporter.generate(
            state = WorkbenchState(),
            timetable = tt,
            builtinHolidays = emptyMap(),
            options = IcsExporter.Options(),
            today = LocalDate.of(2026, 12, 27)
        )
        assertTrue("内置课表应导出课程事件", res.stats.courses > 50)
        assertEquals(res.stats.courses, res.stats.total)
        assertTrue(res.icsContent.contains("BEGIN:VEVENT\r\n"))
        assertTrue(res.icsContent.contains("END:VCALENDAR\r\n"))
    }

    @Test
    fun generate_excludesIgnoredUcloudEvenWhenIncludeCompletedIsTrue() {
        val u1 = UcloudTodoItem("u_keep", "保留作业", endTime = "2026-10-15 23:59:00", type = 1)
        val u2 = UcloudTodoItem("u_ign", "忽略作业", endTime = "2026-10-16 23:59:00", type = 1)
        val stateIgnored = WorkbenchState(
            ucloud = UcloudConfig(
                on = true,
                items = listOf(u1, u2),
                ignored = setOf("u_ign")
            )
        )
        val opts = IcsExporter.Options(
            includeCourses = false,
            includeTodos = false,
            includeExams = false,
            includeUcloud = true,
            includeProjects = false,
            includeCompletedTodos = true
        )
        val resIgnored = IcsExporter.generate(stateIgnored, TimetableData(), emptyMap(), opts, LocalDate.of(2026, 10, 8))
        assertEquals(1, resIgnored.stats.ucloud)
        assertTrue(resIgnored.icsContent.contains("保留作业"))
        assertFalse(resIgnored.icsContent.contains("忽略作业"))

        val stateRestored = stateIgnored.copy(ucloud = stateIgnored.ucloud.copy(ignored = emptySet()))
        val resRestored = IcsExporter.generate(stateRestored, TimetableData(), emptyMap(), opts, LocalDate.of(2026, 10, 8))
        assertEquals(2, resRestored.stats.ucloud)
        assertTrue(resRestored.icsContent.contains("忽略作业"))
    }
}
