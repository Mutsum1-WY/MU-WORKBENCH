package com.mu.workbench

import com.mu.workbench.data.TimetableConfig
import com.mu.workbench.data.TimetableData
import com.mu.workbench.data.WorkbenchRepository
import com.mu.workbench.data.WorkbenchState
import com.mu.workbench.domain.NativeClients
import com.mu.workbench.domain.ScheduleEngine
import com.mu.workbench.widget.CompactWidgetProvider
import com.mu.workbench.widget.ScheduleWidgetProvider
import com.mu.workbench.widget.TodoWidgetProvider
import com.mu.workbench.widget.WidgetPinHelper
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.DayOfWeek
import java.time.LocalDate

class WidgetPinAndWeekOffsetTest {

    @Test
    fun widgetPinHelper_kindsAndOutcomes() {
        val kinds = WidgetPinHelper.WidgetKind.entries
        assertEquals(3, kinds.size)
        assertEquals(TodoWidgetProvider::class.java, WidgetPinHelper.WidgetKind.TODO_FULL.providerClass)
        assertEquals(CompactWidgetProvider::class.java, WidgetPinHelper.WidgetKind.COMPACT.providerClass)
        assertEquals(ScheduleWidgetProvider::class.java, WidgetPinHelper.WidgetKind.SCHEDULE.providerClass)

        val total = WidgetPinHelper.totalInstalledCount(
            mapOf(
                WidgetPinHelper.WidgetKind.TODO_FULL to 1,
                WidgetPinHelper.WidgetKind.COMPACT to 0,
                WidgetPinHelper.WidgetKind.SCHEDULE to 2
            )
        )
        assertEquals(3, total)

        val apiOld = WidgetPinHelper.evaluatePinOutcome(
            sdkInt = 25,
            launcherSupported = true,
            requestAccepted = true,
            widget = WidgetPinHelper.WidgetKind.TODO_FULL
        )
        assertEquals(WidgetPinHelper.PinOutcome.UNSUPPORTED_API, apiOld.outcome)
        assertTrue(apiOld.needsManualGuide)

        val launcherOff = WidgetPinHelper.evaluatePinOutcome(
            sdkInt = 34,
            launcherSupported = false,
            requestAccepted = false,
            widget = WidgetPinHelper.WidgetKind.COMPACT
        )
        assertEquals(WidgetPinHelper.PinOutcome.UNSUPPORTED_LAUNCHER, launcherOff.outcome)
        assertTrue(launcherOff.needsManualGuide)

        val rejected = WidgetPinHelper.evaluatePinOutcome(
            sdkInt = 34,
            launcherSupported = true,
            requestAccepted = false,
            widget = WidgetPinHelper.WidgetKind.SCHEDULE
        )
        assertEquals(WidgetPinHelper.PinOutcome.LAUNCHER_REJECTED, rejected.outcome)
        assertTrue(rejected.needsManualGuide)

        val accepted = WidgetPinHelper.evaluatePinOutcome(
            sdkInt = 34,
            launcherSupported = true,
            requestAccepted = true,
            widget = WidgetPinHelper.WidgetKind.SCHEDULE
        )
        assertEquals(WidgetPinHelper.PinOutcome.REQUESTED, accepted.outcome)
        assertFalse(accepted.needsManualGuide)
    }

    @Test
    fun parseJwWeeksPage_handlesBuptBareRowIndexAndExplicitLabels() {
        val buptHtml = """
            <table id="kbtable">
              <tr><th></th><th>星期一</th><th>星期二</th></tr>
              <tr><td>1</td><td title='2026年08月24'>24</td><td title='2026年08月25'>25</td></tr>
              <tr><td>2</td><td title='2026年08月31'>31</td><td title='2026年09月01'>01</td></tr>
              <tr><td>3</td><td title='2026年09月07'>07</td><td title='2026年09月08'>08</td></tr>
              <tr><td>23</td><td title='2027年01月25'>25</td><td title='2027年01月26'>26</td></tr>
            </table>
        """.trimIndent()
        val (buptStart, buptTotal, _) = NativeClients.parseJwWeeksPage(buptHtml)
        assertEquals("2026-08-31", buptStart)
        assertEquals(22, buptTotal)

        val zeroLabeledHtml = """
            <table id="kbtable">
              <tr><th>第0周</th><td title="2026年08月24日">8.24</td></tr>
              <tr><th>第1周</th><td title="2026年08月31日">8.31</td></tr>
              <tr><th>第22周</th><td title="2027年01月25日">1.25</td></tr>
            </table>
        """.trimIndent()
        val (zeroStart, zeroTotal, _) = NativeClients.parseJwWeeksPage(zeroLabeledHtml)
        assertEquals("2026-08-31", zeroStart)
        assertEquals(22, zeroTotal)

        val week1OnlyHtml = """
            <div>2026-2027学年 第1学期 教学周历</div>
            <table id="kbtable">
              <tr><th>第1周</th><td title="2026年09月02日">9.2</td></tr>
              <tr><th>第19周</th><td title="2027年01月10日">1.10</td></tr>
            </table>
        """.trimIndent()
        val (w1Start, w1Total, w1Sem) = NativeClients.parseJwWeeksPage(week1OnlyHtml)
        assertEquals("2026-08-31", w1Start)
        assertEquals(19, w1Total)
        assertEquals("2026-2027 学年 第 1 学期", w1Sem)
    }

    @Test
    fun parseJwMainWeekInfo_andLoadKbWeek() {
        val mainHtml = """
            <div class="pr5 middletopleftzc" id="li_showWeek">
              <span class="main_text main_color">第17周</span>/22周
            </div>
            <div class="middletopleftdqrq">
              <input type="text" id="rq" value="2026-12-25" readonly class="form-control">
            </div>
        """.trimIndent()
        val (start1, total1, cur1) = NativeClients.parseJwMainWeekInfo(mainHtml)
        assertEquals("2026-08-31", start1)
        assertEquals(22, total1)
        assertEquals(17, cur1)

        val week0Html = """
            <div id="li_showWeek"><span>第0周</span>/22周</div>
            <input type="text" value="2026-08-26" id="rq">
        """.trimIndent()
        val (start0, total0, cur0) = NativeClients.parseJwMainWeekInfo(week0Html)
        assertEquals("2026-08-31", start0)
        assertEquals(22, total0)
        assertEquals(0, cur0)

        assertEquals(0, NativeClients.parseJwLoadKbWeek("上课时间：第0周 星期一"))
        assertEquals(1, NativeClients.parseJwLoadKbWeek("第1周"))
        assertEquals(17, NativeClients.parseJwLoadKbWeek("<span>第17周</span>"))
        assertNull(NativeClients.parseJwLoadKbWeek("暂无课表信息"))
    }

    @Test
    fun migrateJwWeek0State_shiftsOnceAndIsIdempotent() {
        val oldState = WorkbenchState(
            timetable = TimetableConfig(
                user = "test_user",
                pwd = "test_password",
                startMonday = "2026-08-24",
                totalWeeks = 23,
                lastOk = 123456L,
                data = TimetableData(
                    semester = "在线同步",
                    startMonday = "2026-08-24",
                    totalWeeks = 23,
                    source = "教务系统（jwgl.bupt.edu.cn）"
                )
            )
        )
        val (migrated, changed) = WorkbenchRepository.migrateJwWeek0State(oldState)
        assertTrue(changed)
        assertEquals("2026-08-31", migrated.timetable.startMonday)
        assertEquals(22, migrated.timetable.totalWeeks)
        assertEquals("2026-08-31", migrated.timetable.data?.startMonday)
        assertEquals(22, migrated.timetable.data?.totalWeeks)
        assertEquals(0L, migrated.timetable.lastOk)

        // Running migration again on already-fixed state must be a no-op
        val (again, changedAgain) = WorkbenchRepository.migrateJwWeek0State(migrated)
        assertFalse(changedAgain)
        assertEquals("2026-08-31", again.timetable.startMonday)
        assertEquals(22, again.timetable.totalWeeks)
    }

    @Test
    fun scheduleEngine_weekStatusMatchesJwgl() {
        val tt = TimetableData(
            semester = "2026-2027-1",
            startMonday = "2026-08-31",
            totalWeeks = 22
        )
        val ws0 = ScheduleEngine.weekStatus(tt, LocalDate.of(2026, 8, 24))
        assertEquals(0, ws0.week)
        assertFalse(ws0.inRange)
        assertEquals(7L, ws0.daysBeforeStart)

        val ws1 = ScheduleEngine.weekStatus(tt, LocalDate.of(2026, 8, 31))
        assertEquals(1, ws1.week)
        assertTrue(ws1.inRange)

        val ws17 = ScheduleEngine.weekStatus(tt, LocalDate.of(2026, 12, 25))
        assertEquals(17, ws17.week)
        assertTrue(ws17.inRange)
    }

    @Test
    fun weekdayDisplayHelpers_neverProduceStarAndMatchCalendarGrid() {
        assertEquals(
            listOf("日", "一", "二", "三", "四", "五", "六"),
            ScheduleEngine.WD_SHORT_CHARS_SUN_FIRST
        )
        ScheduleEngine.WD_SHORT_CHARS_SUN_FIRST.forEach { ch ->
            assertFalse("星期表头不应出现「星」: $ch", ch.contains("星"))
        }

        val expected = listOf("周一", "周二", "周三", "周四", "周五", "周六", "周日")
        assertEquals(expected, ScheduleEngine.WD_NAMES)
        DayOfWeek.entries.forEachIndexed { idx, dow ->
            val name = ScheduleEngine.weekdayName(dow)
            assertEquals(expected[idx], name)
            assertEquals(expected[idx], ScheduleEngine.weekdayName(dow.value))
            assertFalse("星期名不应出现「星」: $name", name.contains("星"))
        }
        assertEquals("周六", ScheduleEngine.weekdayName(LocalDate.of(2026, 12, 26)))

        assertEquals(0, ScheduleEngine.sundayFirstOffset(LocalDate.of(2026, 11, 1))) // Sunday
        assertEquals(1, ScheduleEngine.sundayFirstOffset(LocalDate.of(2026, 8, 31))) // Monday
        assertEquals(2, ScheduleEngine.sundayFirstOffset(LocalDate.of(2026, 12, 1))) // Tuesday
        assertEquals(6, ScheduleEngine.sundayFirstOffset(LocalDate.of(2026, 8, 1)))  // Saturday
    }
}
