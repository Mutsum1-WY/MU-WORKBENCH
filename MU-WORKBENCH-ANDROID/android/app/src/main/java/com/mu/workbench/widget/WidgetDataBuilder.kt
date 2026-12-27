package com.mu.workbench.widget

import android.content.Context
import android.content.Intent
import android.graphics.Paint
import android.view.View
import android.widget.RemoteViews
import com.mu.workbench.R
import com.mu.workbench.data.HolidayEntry
import com.mu.workbench.data.TimetableData
import com.mu.workbench.data.TodoItem
import com.mu.workbench.data.TodoPriority
import com.mu.workbench.data.TodoType
import com.mu.workbench.data.WorkbenchState
import com.mu.workbench.domain.ScheduleEngine
import com.mu.workbench.domain.TodoEngine
import java.time.LocalDate
import java.time.LocalTime
import java.time.temporal.ChronoUnit

object WidgetDataBuilder {

    const val MAX_INLINE_ITEMS = 80

    private const val COLOR_DONE_GREEN = 0xFF22C55E.toInt()
    private const val COLOR_OVERDUE_RED = 0xFFE4002B.toInt()
    private const val COLOR_PRIORITY_HIGH = 0xFFFF5D6C.toInt()
    private const val COLOR_PRIORITY_MID = 0xFFFF9F2E.toInt()
    private const val COLOR_PRIORITY_LOW = 0xFF12B981.toInt()
    private const val COLOR_UCLOUD_AMBER = 0xFFF59E0B.toInt()
    private const val COLOR_COURSE_PAST = 0xFF64748B.toInt()
    private const val COLOR_COURSE_FUTURE = 0xFF8B5CF6.toInt()
    private const val COLOR_SPAN_VIOLET = 0xFF7C3AED.toInt()
    private const val COLOR_FALLBACK_WHITE = 0xFFFFFFFF.toInt()
    private const val COLOR_FALLBACK_DIM = 0xFF7A8499.toInt()

    data class WidgetRowItem(
        val stableId: Long,
        val kind: String, // "todo" | "ucloud" | "course"
        val id: String,
        val title: String,
        val meta: String,
        val badge: String,
        val checkSymbol: String,
        val dimmed: Boolean,
        val strikeThrough: Boolean,
        val stripeColor: Int,
        val badgeColorOverride: Int? = null
    )

    internal fun fnv1a64(key: String): Long {
        var hash = -3750763034362895579L // 0xcbf29ce484222325UL
        val prime = 1099511628211L       // 0x100000001b3UL
        for (b in key.toByteArray(Charsets.UTF_8)) {
            hash = hash xor (b.toLong() and 0xFFL)
            hash *= prime
        }
        return hash
    }

    private fun makeRow(
        scope: String,
        kind: String,
        id: String,
        title: String,
        meta: String,
        badge: String,
        checkSymbol: String,
        dimmed: Boolean,
        strikeThrough: Boolean,
        stripeColor: Int,
        badgeColorOverride: Int? = null
    ): WidgetRowItem = WidgetRowItem(
        stableId = fnv1a64("$scope|$kind|$id"),
        kind = kind,
        id = id,
        title = title,
        meta = meta,
        badge = badge,
        checkSymbol = checkSymbol,
        dimmed = dimmed,
        strikeThrough = strikeThrough,
        stripeColor = stripeColor,
        badgeColorOverride = badgeColorOverride
    )

    private fun todoStripe(t: TodoItem, done: Boolean, overdueDays: Long, today: LocalDate): Int = when {
        done -> COLOR_DONE_GREEN
        overdueDays > 0 -> COLOR_OVERDUE_RED
        t.type == TodoType.SPAN -> {
            val end = TodoEngine.spanBounds(t)?.second
            when {
                end != null && today.isEqual(end) -> COLOR_PRIORITY_HIGH
                t.priority == TodoPriority.HIGH -> COLOR_PRIORITY_HIGH
                else -> COLOR_SPAN_VIOLET
            }
        }
        t.priority == TodoPriority.HIGH -> COLOR_PRIORITY_HIGH
        t.priority == TodoPriority.MID -> COLOR_PRIORITY_MID
        else -> COLOR_PRIORITY_LOW
    }

    private fun dateLabelOf(t: TodoItem, today: LocalDate, todayKey: String, tomorrowKey: String): String = when {
        t.type == TodoType.SPAN -> TodoEngine.spanStatusLabel(t, today).ifEmpty { "跨度" }
        t.type != TodoType.ONCE -> t.type.label
        t.date.isBlank() && t.postponedUntil.isBlank() -> "收集箱"
        else -> {
            val dk = t.postponedUntil.ifEmpty { t.date }
            when (dk) {
                todayKey -> "今天"
                tomorrowKey -> "明天"
                else -> {
                    val d = TodoEngine.parseDate(dk)
                    if (d != null && d.isBefore(today)) {
                        "逾期${ChronoUnit.DAYS.between(d, today)}天"
                    } else dk.drop(5)
                }
            }
        }
    }

    private fun courseRowToday(
        scope: String,
        dayPrefix: String,
        c: ScheduleEngine.TodayClassInfo,
        accentColor: Int,
        classColor: Int
    ): WidgetRowItem {
        val room = c.room.ifEmpty { "待定" }
        val meta = buildList {
            add("${c.startTime}-${c.endTime}")
            add(room)
            if (c.status == ScheduleEngine.ClassStatus.PAST) {
                if (c.teacherShort.isNotEmpty()) add(c.teacherShort) else add("已下课")
            } else {
                add(c.hintText)
            }
        }.joinToString(" · ")
        val id = "${dayPrefix}_${c.item.start}_${c.item.end}_${c.item.name}"
        return when (c.status) {
            ScheduleEngine.ClassStatus.LIVE -> makeRow(
                scope = scope,
                kind = "course",
                id = id,
                title = c.item.name,
                meta = meta,
                badge = "上课中",
                checkSymbol = "▶",
                dimmed = false,
                strikeThrough = false,
                stripeColor = accentColor,
                badgeColorOverride = accentColor
            )
            ScheduleEngine.ClassStatus.UPCOMING -> makeRow(
                scope = scope,
                kind = "course",
                id = id,
                title = c.item.name,
                meta = meta,
                badge = "${c.item.start}-${c.item.end}节",
                checkSymbol = "●",
                dimmed = false,
                strikeThrough = false,
                stripeColor = classColor,
                badgeColorOverride = classColor
            )
            ScheduleEngine.ClassStatus.PAST -> makeRow(
                scope = scope,
                kind = "course",
                id = id,
                title = c.item.name,
                meta = meta,
                badge = "已下课",
                checkSymbol = "✓",
                dimmed = true,
                strikeThrough = false,
                stripeColor = COLOR_COURSE_PAST,
                badgeColorOverride = COLOR_COURSE_PAST
            )
        }
    }

    private fun courseRowFuture(
        scope: String,
        dayOffset: Int,
        date: LocalDate,
        dayLabel: String,
        c: ScheduleEngine.TodayClassInfo
    ): WidgetRowItem {
        val room = c.room.ifEmpty { "待定" }
        val meta = buildList {
            if (dayOffset == 1) {
                add("明天 ${c.startTime}-${c.endTime}")
            } else {
                add("${date.monthValue}/${date.dayOfMonth} $dayLabel ${c.startTime}-${c.endTime}")
            }
            add(room)
            if (c.teacherShort.isNotEmpty()) add(c.teacherShort)
        }.joinToString(" · ")
        val badge = if (dayOffset == 1) {
            "明日 ${c.item.start}-${c.item.end}节"
        } else {
            "$dayLabel ${c.item.start}-${c.item.end}节"
        }
        return makeRow(
            scope = scope,
            kind = "course",
            id = "d${dayOffset}_${c.item.start}_${c.item.end}_${c.item.name}",
            title = c.item.name,
            meta = meta,
            badge = badge,
            checkSymbol = "●",
            dimmed = false,
            strikeThrough = false,
            stripeColor = COLOR_COURSE_FUTURE,
            badgeColorOverride = COLOR_COURSE_FUTURE
        )
    }

    fun buildTodoWidgetRows(
        state: WorkbenchState,
        holidays: Map<String, HolidayEntry>,
        timetable: TimetableData,
        today: LocalDate,
        nowTime: LocalTime,
        filter: String,
        accentColor: Int,
        classColor: Int
    ): List<WidgetRowItem> {
        val todayKey = TodoEngine.formatDate(today)
        val tomorrowKey = TodoEngine.formatDate(today.plusDays(1))
        val out = mutableListOf<WidgetRowItem>()

        when (filter) {
            "course" -> {
                val wkStatus = ScheduleEngine.weekStatus(timetable, today)
                val todayClasses = if (wkStatus.inRange) {
                    ScheduleEngine.classesForDay(timetable, wkStatus.week, today.dayOfWeek.value, nowTime)
                } else emptyList()
                for (c in todayClasses) {
                    out += courseRowToday("course", "d0", c, accentColor, classColor)
                }

                val tomorrow = today.plusDays(1)
                val tmStatus = ScheduleEngine.weekStatus(timetable, tomorrow)
                val tomorrowClasses = if (tmStatus.inRange) {
                    ScheduleEngine.classesForDay(timetable, tmStatus.week, tomorrow.dayOfWeek.value, LocalTime.MIDNIGHT)
                } else emptyList()
                for (c in tomorrowClasses) {
                    out += courseRowFuture("course", 1, tomorrow, "明日", c)
                }

                if (todayClasses.isEmpty() && tomorrowClasses.isEmpty()) {
                    for (d in 2..14) {
                        val day = today.plusDays(d.toLong())
                        val ds = ScheduleEngine.weekStatus(timetable, day)
                        if (!ds.inRange) continue
                        val list = ScheduleEngine.classesForDay(timetable, ds.week, day.dayOfWeek.value, LocalTime.MIDNIGHT)
                        if (list.isNotEmpty()) {
                            val wdName = ScheduleEngine.WD_NAMES[day.dayOfWeek.value - 1]
                            for (c in list) {
                                out += courseRowFuture("course", d, day, wdName, c)
                            }
                            break
                        }
                    }
                }
            }
            "ucloud" -> {
                val visibleUc = state.ucloud.items.filter { it.id !in state.ucloud.ignored }
                if (visibleUc.isNotEmpty()) {
                    val pending = visibleUc.filter { it.id !in state.ucloud.done }
                    val doneList = visibleUc.filter { it.id in state.ucloud.done }
                    for (u in pending + doneList) {
                        val isDone = u.id in state.ucloud.done
                        val meta = buildList {
                            if (u.siteName.isNotEmpty()) add(u.siteName)
                            if (u.endTime.isNotEmpty()) add("截止 ${u.endTime.take(16).drop(5)}")
                        }.joinToString(" · ")
                        out += makeRow(
                            scope = "ucloud",
                            kind = "ucloud",
                            id = u.id,
                            title = u.title,
                            meta = meta.ifEmpty { "云邮待办" },
                            badge = "云邮",
                            checkSymbol = if (isDone) "✓" else "○",
                            dimmed = isDone,
                            strikeThrough = isDone,
                            stripeColor = if (isDone) COLOR_DONE_GREEN else COLOR_UCLOUD_AMBER,
                            badgeColorOverride = COLOR_UCLOUD_AMBER
                        )
                    }
                }
            }
            "all" -> {
                val pendingAll = state.todos
                    .filter { !TodoEngine.isDoneOnDate(it, todayKey) }
                    .sortedWith(
                        compareByDescending<TodoItem> { it.starred }
                            .thenBy {
                                when (it.type) {
                                    TodoType.ONCE -> it.postponedUntil.ifEmpty { it.date }.ifEmpty { "9999-99-99" }
                                    TodoType.SPAN -> TodoEngine.spanBounds(it)?.second?.let { d -> TodoEngine.formatDate(d) } ?: todayKey
                                    else -> todayKey
                                }
                            }
                            .thenBy { it.priority.ordinal }
                            .thenBy { it.remindTime.ifEmpty { "99:99" } }
                    )
                for (t in pendingAll) {
                    val overdue = when (t.type) {
                        TodoType.ONCE -> {
                            val dk = t.postponedUntil.ifEmpty { t.date }
                            val d = if (dk.isNotEmpty()) TodoEngine.parseDate(dk) else null
                            if (d != null && d.isBefore(today)) ChronoUnit.DAYS.between(d, today) else 0L
                        }
                        TodoType.SPAN -> {
                            val end = TodoEngine.spanBounds(t)?.second
                            if (end != null && today.isAfter(end)) ChronoUnit.DAYS.between(end, today) else 0L
                        }
                        else -> 0L
                    }
                    val meta = buildList {
                        if (t.starred) add("★")
                        if (t.type == TodoType.SPAN) {
                            val bounds = TodoEngine.spanBounds(t)
                            if (bounds != null && overdue > 0) {
                                add("${bounds.first.monthValue}/${bounds.first.dayOfMonth}-${bounds.second.monthValue}/${bounds.second.dayOfMonth}")
                            } else {
                                add(dateLabelOf(t, today, todayKey, tomorrowKey))
                            }
                        } else {
                            add(dateLabelOf(t, today, todayKey, tomorrowKey))
                        }
                        if (t.remindTime.isNotEmpty()) add(t.remindTime)
                        if (t.subSteps.isNotEmpty()) {
                            val subDone = t.subSteps.count { TodoEngine.isSubStepDoneOnDate(t, it, todayKey) }
                            add("步骤 $subDone/${t.subSteps.size}")
                        }
                    }.joinToString(" · ")
                    val badge = if (t.type == TodoType.SPAN) {
                        TodoEngine.spanShortCountdown(t, today).ifEmpty { t.tag }
                    } else t.tag
                    val badgeColor = if (t.type == TodoType.SPAN) {
                        if (overdue > 0) COLOR_OVERDUE_RED else COLOR_SPAN_VIOLET
                    } else null
                    out += makeRow(
                        scope = "all",
                        kind = "todo",
                        id = t.id,
                        title = t.title,
                        meta = meta,
                        badge = badge,
                        checkSymbol = "○",
                        dimmed = false,
                        strikeThrough = false,
                        stripeColor = todoStripe(t, false, overdue, today),
                        badgeColorOverride = badgeColor
                    )
                }
                if (state.ucloud.on) {
                    for (u in state.ucloud.items.filter { it.id !in state.ucloud.ignored && it.id !in state.ucloud.done }) {
                        val meta = buildList {
                            if (u.siteName.isNotEmpty()) add(u.siteName)
                            if (u.endTime.isNotEmpty()) add("截止 ${u.endTime.take(16).drop(5)}")
                        }.joinToString(" · ")
                        out += makeRow(
                            scope = "all",
                            kind = "ucloud",
                            id = u.id,
                            title = u.title,
                            meta = meta.ifEmpty { "云邮作业" },
                            badge = "云邮",
                            checkSymbol = "○",
                            dimmed = false,
                            strikeThrough = false,
                            stripeColor = COLOR_UCLOUD_AMBER,
                            badgeColorOverride = COLOR_UCLOUD_AMBER
                        )
                    }
                }
                val doneToday = state.todos.filter {
                    TodoEngine.isDoneOnDate(it, todayKey) &&
                        ((it.type == TodoType.SPAN && todayKey in it.doneDates) || TodoEngine.hitsOnDate(it, todayKey, state, holidays))
                }
                for (t in doneToday) {
                    out += makeRow(
                        scope = "all",
                        kind = "todo",
                        id = t.id,
                        title = t.title,
                        meta = "今日已完成",
                        badge = t.tag,
                        checkSymbol = "✓",
                        dimmed = true,
                        strikeThrough = true,
                        stripeColor = COLOR_DONE_GREEN
                    )
                }
            }
            else -> {
                val todos = TodoEngine.todayItems(state, holidays, today)
                for (occ in todos) {
                    val t = occ.todo
                    val meta = buildList {
                        if (t.starred) add("★ 重要")
                        if (t.type == TodoType.SPAN) {
                            val bounds = TodoEngine.spanBounds(t)
                            if (occ.overdueDays > 0 && !occ.isDone) {
                                add("逾期${occ.overdueDays}天")
                                if (bounds != null) {
                                    add("${bounds.first.monthValue}/${bounds.first.dayOfMonth}-${bounds.second.monthValue}/${bounds.second.dayOfMonth}")
                                }
                            } else if (bounds != null) {
                                add(TodoEngine.spanStatusLabel(t, today))
                            }
                        } else {
                            if (occ.overdueDays > 0 && !occ.isDone) add("逾期${occ.overdueDays}天")
                            if (t.type != TodoType.ONCE) add(t.type.label)
                        }
                        if (t.remindTime.isNotEmpty()) add(t.remindTime)
                        if (t.subSteps.isNotEmpty()) {
                            val subDone = t.subSteps.count { TodoEngine.isSubStepDoneOnDate(t, it, todayKey) }
                            add("步骤 $subDone/${t.subSteps.size}")
                        }
                    }.joinToString(" · ")
                    val badge = if (t.type == TodoType.SPAN && !occ.isDone) {
                        TodoEngine.spanShortCountdown(t, today).ifEmpty { t.tag }
                    } else t.tag
                    val badgeColor = if (t.type == TodoType.SPAN && !occ.isDone) {
                        if (occ.overdueDays > 0) COLOR_OVERDUE_RED else COLOR_SPAN_VIOLET
                    } else null
                    out += makeRow(
                        scope = "today",
                        kind = "todo",
                        id = t.id,
                        title = t.title,
                        meta = meta.ifEmpty { t.priority.label + "优先级" },
                        badge = badge,
                        checkSymbol = if (occ.isDone) "✓" else "○",
                        dimmed = occ.isDone,
                        strikeThrough = occ.isDone,
                        stripeColor = todoStripe(t, occ.isDone, occ.overdueDays, today),
                        badgeColorOverride = badgeColor
                    )
                }
                if (state.ucloud.on) {
                    for (u in state.ucloud.items.filter { it.id !in state.ucloud.ignored && it.id !in state.ucloud.done }) {
                        val meta = buildList {
                            if (u.siteName.isNotEmpty()) add(u.siteName)
                            if (u.endTime.isNotEmpty()) add("截止 ${u.endTime.take(16).drop(5)}")
                        }.joinToString(" · ")
                        out += makeRow(
                            scope = "today",
                            kind = "ucloud",
                            id = u.id,
                            title = u.title,
                            meta = meta.ifEmpty { "云邮作业" },
                            badge = "云邮",
                            checkSymbol = "○",
                            dimmed = false,
                            strikeThrough = false,
                            stripeColor = COLOR_UCLOUD_AMBER,
                            badgeColorOverride = COLOR_UCLOUD_AMBER
                        )
                    }
                }
            }
        }
        return out
    }

    fun buildScheduleWidgetRows(
        timetable: TimetableData,
        today: LocalDate,
        nowTime: LocalTime,
        mode: String, // "today" | "tomorrow" | "week"
        accentColor: Int,
        classColor: Int
    ): List<WidgetRowItem> {
        val out = mutableListOf<WidgetRowItem>()
        when (mode) {
            "tomorrow" -> {
                val tomorrow = today.plusDays(1)
                val status = ScheduleEngine.weekStatus(timetable, tomorrow)
                if (status.inRange) {
                    val list = ScheduleEngine.classesForDay(timetable, status.week, tomorrow.dayOfWeek.value, LocalTime.MIDNIGHT)
                    for (c in list) {
                        out += courseRowFuture("sched_tomorrow", 1, tomorrow, "明日", c)
                    }
                }
            }
            "week" -> {
                for (d in 0..6) {
                    val day = today.plusDays(d.toLong())
                    val status = ScheduleEngine.weekStatus(timetable, day)
                    if (!status.inRange) continue
                    val refTime = if (d == 0) nowTime else LocalTime.MIDNIGHT
                    val list = ScheduleEngine.classesForDay(timetable, status.week, day.dayOfWeek.value, refTime)
                    val wdName = ScheduleEngine.WD_NAMES[day.dayOfWeek.value - 1]
                    for (c in list) {
                        if (d == 0 && c.status == ScheduleEngine.ClassStatus.PAST) continue
                        out += if (d == 0) {
                            courseRowToday("sched_week", "d0", c, accentColor, classColor)
                        } else {
                            courseRowFuture("sched_week", d, day, wdName, c)
                        }
                    }
                }
            }
            else -> {
                val status = ScheduleEngine.weekStatus(timetable, today)
                if (status.inRange) {
                    val list = ScheduleEngine.classesForDay(timetable, status.week, today.dayOfWeek.value, nowTime)
                    for (c in list) {
                        out += courseRowToday("sched_today", "d0", c, accentColor, classColor)
                    }
                }
            }
        }
        return out
    }

    fun nextCourseBanner(
        timetable: TimetableData,
        today: LocalDate,
        nowTime: LocalTime
    ): String? {
        val wkStatus = ScheduleEngine.weekStatus(timetable, today)
        val todayClasses = if (wkStatus.inRange) {
            ScheduleEngine.classesForDay(timetable, wkStatus.week, today.dayOfWeek.value, nowTime)
        } else emptyList()
        val liveOrNext = todayClasses.firstOrNull { it.status == ScheduleEngine.ClassStatus.LIVE }
            ?: todayClasses.firstOrNull { it.status == ScheduleEngine.ClassStatus.UPCOMING }
        if (liveOrNext != null) {
            val prefix = if (liveOrNext.status == ScheduleEngine.ClassStatus.LIVE) "上课中" else "下节"
            val room = liveOrNext.room.ifEmpty { "待定" }
            return "$prefix · ${liveOrNext.item.name} · ${liveOrNext.startTime} @ $room"
        }
        val hint = ScheduleEngine.nextCourseWithin14Days(timetable, today, nowTime) ?: return null
        val room = hint.room.ifEmpty { "待定" }
        val prefix = if (hint.inDays == 1) "明日" else ScheduleEngine.WD_NAMES[hint.weekday - 1]
        return "$prefix · ${hint.courseName} · ${hint.startTime} @ $room"
    }

    fun emptyHintForTodoFilter(filter: String): String = when (filter) {
        "course" -> "近期没有排课\n点击顶部 ↻ 刷新或打开 App 同步课表"
        "ucloud" -> "当前没有云邮待办\n可在 App 设置中登录并同步云邮"
        "all" -> "暂时没有待办事项 🎉\n点击右上角 ＋ 快速添加"
        else -> "今日没有待办 🎉\n可切换「课程」或「全部」查看"
    }

    fun emptyHintForScheduleMode(mode: String): String = when (mode) {
        "tomorrow" -> "明天没有课程安排 🎉"
        "week" -> "未来 7 天暂无待上课程"
        else -> "今日没有课程安排 🎉\n可切换「明日」或「近7天」查看"
    }

    fun bindRowView(
        ctx: Context,
        item: WidgetRowItem,
        pal: WidgetThemeHelper.WidgetPalette?,
        clickActionExtraKindKey: String = TodoWidgetProvider.EXTRA_ITEM_KIND,
        clickActionExtraIdKey: String = TodoWidgetProvider.EXTRA_ITEM_ID
    ): RemoteViews {
        val rv = RemoteViews(ctx.packageName, R.layout.widget_todo_item)
        if (pal != null) {
            rv.setInt(R.id.widget_item_root, "setBackgroundResource", pal.itemBgRes)
            rv.setTextColor(R.id.widget_item_meta, pal.itemMetaColor)
            rv.setTextColor(R.id.widget_item_title, if (item.dimmed) pal.itemDoneColor else pal.itemTitleColor)
            rv.setTextColor(R.id.widget_item_badge, item.badgeColorOverride ?: pal.accentColor)
        } else {
            rv.setTextColor(R.id.widget_item_title, if (item.dimmed) COLOR_FALLBACK_DIM else COLOR_FALLBACK_WHITE)
        }

        rv.setInt(R.id.widget_item_stripe, "setBackgroundColor", item.stripeColor)
        rv.setTextViewText(R.id.widget_item_check, item.checkSymbol)
        rv.setTextColor(R.id.widget_item_check, item.stripeColor)
        rv.setTextViewText(R.id.widget_item_title, item.title)
        rv.setInt(
            R.id.widget_item_title,
            "setPaintFlags",
            if (item.strikeThrough) (Paint.ANTI_ALIAS_FLAG or Paint.STRIKE_THRU_TEXT_FLAG) else Paint.ANTI_ALIAS_FLAG
        )
        rv.setTextViewText(R.id.widget_item_meta, item.meta)

        if (item.badge.isNotEmpty()) {
            rv.setViewVisibility(R.id.widget_item_badge, View.VISIBLE)
            rv.setTextViewText(R.id.widget_item_badge, item.badge)
        } else {
            rv.setViewVisibility(R.id.widget_item_badge, View.GONE)
        }

        val fillIntent = Intent().apply {
            putExtra(clickActionExtraKindKey, item.kind)
            putExtra(clickActionExtraIdKey, item.id)
        }
        rv.setOnClickFillInIntent(R.id.widget_item_root, fillIntent)
        return rv
    }
}
