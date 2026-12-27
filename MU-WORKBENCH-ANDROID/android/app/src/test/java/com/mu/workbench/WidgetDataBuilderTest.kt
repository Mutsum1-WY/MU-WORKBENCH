package com.mu.workbench

import com.mu.workbench.data.CourseScheduleItem
import com.mu.workbench.data.PeriodSlot
import com.mu.workbench.data.TimetableData
import com.mu.workbench.data.TodoItem
import com.mu.workbench.data.TodoPriority
import com.mu.workbench.data.TodoType
import com.mu.workbench.data.UcloudConfig
import com.mu.workbench.data.UcloudTodoItem
import com.mu.workbench.data.WorkbenchState
import com.mu.workbench.widget.WidgetDataBuilder
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.LocalDate
import java.time.LocalTime

class WidgetDataBuilderTest {

    private val accent = 0xFF007AFF.toInt()
    private val classCol = 0xFF38BDF8.toInt()

    private fun sampleTimetable(): TimetableData = TimetableData(
        semester = "2026-2027-1",
        semesterLabel = "2026-2027 秋",
        startMonday = "2026-08-31", // Monday week 1
        totalWeeks = 18,
        fetched = "2026-09-01",
        source = "test",
        periods = listOf(
            PeriodSlot(1, "08:00-08:45"),
            PeriodSlot(2, "08:50-09:35"),
            PeriodSlot(3, "09:50-10:35"),
            PeriodSlot(4, "10:40-11:25"),
            PeriodSlot(6, "13:00-13:45"),
            PeriodSlot(7, "13:50-14:35")
        ),
        courses = listOf(
            CourseScheduleItem(
                name = "数学分析",
                teacher = "张老师",
                weekdays = listOf(1),
                start = 1,
                end = 2,
                weeks = "1-16(周)",
                room = "S101"
            ),
            CourseScheduleItem(
                name = "数据结构",
                teacher = "李老师",
                weekdays = listOf(1),
                start = 3,
                end = 4,
                weeks = "1-16(周)",
                room = "S202"
            ),
            CourseScheduleItem(
                name = "离散数学",
                teacher = "王老师",
                weekdays = listOf(1),
                start = 6,
                end = 7,
                weeks = "1-16(周)",
                room = "N303"
            ),
            CourseScheduleItem(
                name = "操作系统",
                teacher = "赵老师",
                weekdays = listOf(2),
                start = 1,
                end = 2,
                weeks = "1-16(周)",
                room = "S404"
            ),
            CourseScheduleItem(
                name = "软件工程",
                teacher = "陈老师",
                weekdays = listOf(4),
                start = 3,
                end = 4,
                weeks = "1-16(周)",
                room = "N505"
            )
        )
    )

    private fun sampleState(today: LocalDate): WorkbenchState {
        val tk = today.toString()
        val tomorrowKey = today.plusDays(1).toString()
        return WorkbenchState(
            todos = listOf(
                TodoItem(id = "t1", title = "今日高优", type = TodoType.ONCE, date = tk, priority = TodoPriority.HIGH),
                TodoItem(id = "t2", title = "今日已完成", type = TodoType.ONCE, date = tk, doneDates = setOf(tk)),
                TodoItem(id = "t3", title = "明日计划", type = TodoType.ONCE, date = tomorrowKey, priority = TodoPriority.MID)
            ),
            ucloud = UcloudConfig(
                on = true,
                items = listOf(
                    UcloudTodoItem(id = "u1", title = "实验报告1", siteName = "操作系统", endTime = "2026-09-10 23:59"),
                    UcloudTodoItem(id = "u2", title = "已完成测验", siteName = "数据结构", endTime = "2026-09-05 23:59")
                ),
                done = setOf("u2")
            )
        )
    }

    @Test
    fun switchAcrossAllViews_repeatedly_neverLosesRows() {
        val today = LocalDate.of(2026, 9, 7) // Monday week 2
        val now = LocalTime.of(10, 0)
        val state = sampleState(today)
        val tt = sampleTimetable()

        val seq = listOf("today", "course", "all", "ucloud", "today", "course", "ucloud", "all", "today")
        for (mode in seq) {
            val rows = WidgetDataBuilder.buildTodoWidgetRows(state, emptyMap(), tt, today, now, mode, accent, classCol)
            assertTrue("Expected non-empty rows for mode=$mode", rows.isNotEmpty())
            val ids = rows.map { it.stableId }.toSet()
            assertEquals("Expected unique stableIds for mode=$mode", rows.size, ids.size)
            when (mode) {
                "today" -> assertEquals(listOf("t1", "t2", "u1"), rows.map { it.id })
                "course" -> {
                    assertTrue(rows.all { it.kind == "course" })
                    assertEquals(4, rows.size) // 3 today + 1 tomorrow
                }
                "all" -> assertEquals(listOf("t1", "t3", "u1", "t2"), rows.map { it.id })
                "ucloud" -> assertEquals(listOf("u1", "u2"), rows.map { it.id })
            }
        }
    }

    @Test
    fun courseMode_rendersPastLiveUpcomingAndTomorrow() {
        val today = LocalDate.of(2026, 9, 7) // Monday week 2
        val now = LocalTime.of(10, 0) // 数学分析 PAST, 数据结构 LIVE, 离散数学 UPCOMING
        val state = sampleState(today)
        val tt = sampleTimetable()

        val rows = WidgetDataBuilder.buildTodoWidgetRows(state, emptyMap(), tt, today, now, "course", accent, classCol)
        assertEquals(4, rows.size)

        val past = rows[0]
        assertEquals("数学分析", past.title)
        assertEquals("✓", past.checkSymbol)
        assertEquals("已下课", past.badge)
        assertTrue(past.dimmed)
        assertFalse(past.strikeThrough)

        val live = rows[1]
        assertEquals("数据结构", live.title)
        assertEquals("▶", live.checkSymbol)
        assertEquals("上课中", live.badge)
        assertFalse(live.dimmed)
        assertFalse(live.strikeThrough)

        val upcoming = rows[2]
        assertEquals("离散数学", upcoming.title)
        assertEquals("●", upcoming.checkSymbol)
        assertEquals("6-7节", upcoming.badge)
        assertFalse(upcoming.dimmed)

        val tomorrow = rows[3]
        assertEquals("操作系统", tomorrow.title)
        assertEquals("明日 1-2节", tomorrow.badge)
        assertTrue(tomorrow.meta.startsWith("明天 "))
    }

    @Test
    fun courseMode_fallsBackToUpcomingWeekWhenTodayAndTomorrowEmpty() {
        val saturday = LocalDate.of(2026, 9, 12) // Saturday week 2 (no Sat/Sun classes)
        val tt = sampleTimetable()
        val state = WorkbenchState()

        val rows = WidgetDataBuilder.buildTodoWidgetRows(state, emptyMap(), tt, saturday, LocalTime.of(12, 0), "course", accent, classCol)
        assertEquals(3, rows.size) // Next Monday has 3 classes
        assertEquals("数学分析", rows[0].title)
        assertTrue(rows[0].badge.startsWith("周一 "))
        assertTrue(rows[0].meta.contains("9/14 周一"))
    }

    @Test
    fun scheduleWidgetRows_todayTomorrowAndWeek() {
        val monday = LocalDate.of(2026, 9, 7)
        val tt = sampleTimetable()
        val now = LocalTime.of(10, 0)

        val todayRows = WidgetDataBuilder.buildScheduleWidgetRows(tt, monday, now, "today", accent, classCol)
        assertEquals(listOf("数学分析", "数据结构", "离散数学"), todayRows.map { it.title })

        val tomorrowRows = WidgetDataBuilder.buildScheduleWidgetRows(tt, monday, now, "tomorrow", accent, classCol)
        assertEquals(listOf("操作系统"), tomorrowRows.map { it.title })

        // "week" (next 7 days): skips Monday's PAST 数学分析, keeps Monday LIVE+UPCOMING, Tuesday 操作系统, Thursday 软件工程
        val weekRows = WidgetDataBuilder.buildScheduleWidgetRows(tt, monday, now, "week", accent, classCol)
        assertEquals(listOf("数据结构", "离散数学", "操作系统", "软件工程"), weekRows.map { it.title })
    }

    @Test
    fun nextCourseBanner_handlesLiveUpcomingTomorrowAndFuture() {
        val tt = sampleTimetable()
        val monday = LocalDate.of(2026, 9, 7)

        val live = WidgetDataBuilder.nextCourseBanner(tt, monday, LocalTime.of(10, 0))
        assertNotNull(live)
        assertTrue(live!!.startsWith("上课中 · 数据结构"))

        val upcoming = WidgetDataBuilder.nextCourseBanner(tt, monday, LocalTime.of(12, 0))
        assertNotNull(upcoming)
        assertTrue(upcoming!!.startsWith("下节 · 离散数学"))

        val tomorrow = WidgetDataBuilder.nextCourseBanner(tt, monday, LocalTime.of(18, 0))
        assertNotNull(tomorrow)
        assertTrue(tomorrow!!.startsWith("明日 · 操作系统"))

        val saturday = LocalDate.of(2026, 9, 12)
        val future = WidgetDataBuilder.nextCourseBanner(tt, saturday, LocalTime.of(10, 0))
        assertNotNull(future)
        assertTrue(future!!.startsWith("周一 · 数学分析"))

        val outOfTerm = WidgetDataBuilder.nextCourseBanner(tt, LocalDate.of(2027, 3, 1), LocalTime.of(10, 0))
        assertNull(outOfTerm)
    }

    @Test
    fun ucloudTab_showsSyncedItemsEvenWhenTodayToggleIsOff() {
        val today = LocalDate.of(2026, 9, 7)
        val state = sampleState(today).let { it.copy(ucloud = it.ucloud.copy(on = false)) }
        val rows = WidgetDataBuilder.buildTodoWidgetRows(state, emptyMap(), sampleTimetable(), today, LocalTime.of(10, 0), "ucloud", accent, classCol)
        assertEquals(listOf("u1", "u2"), rows.map { it.id })
    }

    @Test
    fun spanTodo_hitsOnDate_todayItems_completionSubStepsAndOverdue() {
        val span = TodoItem(
            id = "s1",
            title = "撰写课程报告",
            type = TodoType.SPAN,
            date = "2026-09-05",
            endDate = "2026-09-10",
            priority = TodoPriority.MID,
            tag = "学习",
            subSteps = listOf(com.mu.workbench.data.SubStep("st1", "整理数据", false))
        )
        val baseState = WorkbenchState(todos = listOf(span))
        val tt = sampleTimetable()

        val before = LocalDate.of(2026, 9, 4)
        assertFalse(com.mu.workbench.domain.TodoEngine.hitsOnDate(span, before.toString(), baseState, emptyMap()))
        assertTrue(com.mu.workbench.domain.TodoEngine.todayItems(baseState, emptyMap(), before).isEmpty())
        val allBefore = WidgetDataBuilder.buildTodoWidgetRows(baseState, emptyMap(), tt, before, LocalTime.of(10, 0), "all", accent, classCol)
        assertEquals(1, allBefore.size)
        assertEquals("1天后起", allBefore[0].badge)
        assertTrue(allBefore[0].meta.contains("9/5-9/10"))

        val inside = LocalDate.of(2026, 9, 7)
        assertTrue(com.mu.workbench.domain.TodoEngine.hitsOnDate(span, inside.toString(), baseState, emptyMap()))
        val todayInside = com.mu.workbench.domain.TodoEngine.todayItems(baseState, emptyMap(), inside)
        assertEquals(1, todayInside.size)
        assertEquals(0L, todayInside[0].overdueDays)
        val wToday = WidgetDataBuilder.buildTodoWidgetRows(baseState, emptyMap(), tt, inside, LocalTime.of(10, 0), "today", accent, classCol)
        assertEquals("剩3天", wToday[0].badge)
        assertTrue(wToday[0].meta.contains("9/5-9/10"))

        val deadline = LocalDate.of(2026, 9, 10)
        assertEquals("今日截止", com.mu.workbench.domain.TodoEngine.spanShortCountdown(span, deadline))

        // Sub-step persists across days for SPAN
        val withStepDone = com.mu.workbench.domain.TodoEngine.toggleSubStepOnDate(span, "st1", inside.toString())
        assertTrue(com.mu.workbench.domain.TodoEngine.isSubStepDoneOnDate(withStepDone, withStepDone.subSteps[0], "2026-09-08"))

        // Completed on 9/7: visible as done on 9/7, disappears from today on 9/8
        val doneState = WorkbenchState(todos = listOf(span.copy(doneDates = setOf("2026-09-07"))))
        val doneOn97 = com.mu.workbench.domain.TodoEngine.todayItems(doneState, emptyMap(), inside)
        assertEquals(1, doneOn97.size)
        assertTrue(doneOn97[0].isDone)
        assertTrue(com.mu.workbench.domain.TodoEngine.todayItems(doneState, emptyMap(), LocalDate.of(2026, 9, 8)).isEmpty())

        // Overdue on 9/12 when unfinished
        val overdueDay = LocalDate.of(2026, 9, 12)
        val overdueItems = com.mu.workbench.domain.TodoEngine.todayItems(baseState, emptyMap(), overdueDay)
        assertEquals(1, overdueItems.size)
        assertEquals(2L, overdueItems[0].overdueDays)
        val wOverdue = WidgetDataBuilder.buildTodoWidgetRows(baseState, emptyMap(), tt, overdueDay, LocalTime.of(10, 0), "today", accent, classCol)
        assertEquals("逾期2天", wOverdue[0].badge)

        // Inverted endDate < date is clamped to start
        val inverted = span.copy(date = "2026-09-10", endDate = "2026-09-05")
        val bounds = com.mu.workbench.domain.TodoEngine.spanBounds(inverted)!!
        assertEquals(LocalDate.of(2026, 9, 10), bounds.first)
        assertEquals(LocalDate.of(2026, 9, 10), bounds.second)
    }

    @Test
    fun widgetRows_excludeIgnoredUcloudAcrossTabsAndRestoreCorrectly() {
        val tt = sampleTimetable()
        val day = LocalDate.of(2026, 9, 7)
        val uKeep = UcloudTodoItem("u_keep", "正常云邮作业", endTime = "2026-09-10 23:59")
        val uIgn = UcloudTodoItem("u_ign", "已忽略云邮作业", endTime = "2026-09-11 23:59")
        val stateIgnored = WorkbenchState(
            ucloud = UcloudConfig(on = true, items = listOf(uKeep, uIgn), ignored = setOf("u_ign"))
        )
        for (tab in listOf("today", "all", "ucloud")) {
            val rows = WidgetDataBuilder.buildTodoWidgetRows(
                state = stateIgnored,
                holidays = emptyMap(),
                timetable = tt,
                today = day,
                nowTime = LocalTime.of(10, 0),
                filter = tab,
                accentColor = accent,
                classColor = classCol
            )
            assertEquals("tab=$tab 应只含未忽略项", listOf("u_keep"), rows.map { it.id })
        }

        val stateRestored = stateIgnored.copy(ucloud = stateIgnored.ucloud.copy(ignored = emptySet()))
        val restoredRows = WidgetDataBuilder.buildTodoWidgetRows(
            state = stateRestored,
            holidays = emptyMap(),
            timetable = tt,
            today = day,
            nowTime = LocalTime.of(10, 0),
            filter = "ucloud",
            accentColor = accent,
            classColor = classCol
        )
        assertEquals(listOf("u_keep", "u_ign"), restoredRows.map { it.id })
    }
}
