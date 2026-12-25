package com.mu.workbench.domain

import com.mu.workbench.data.HolidayEntry
import com.mu.workbench.data.SubStep
import com.mu.workbench.data.TodoItem
import com.mu.workbench.data.TodoPriority
import com.mu.workbench.data.TodoSortMode
import com.mu.workbench.data.TodoType
import com.mu.workbench.data.WorkbenchState
import java.time.DayOfWeek
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.time.temporal.ChronoUnit
import java.time.temporal.TemporalAdjusters

object TodoEngine {

    private val FMT = DateTimeFormatter.ISO_LOCAL_DATE

    fun todayKey(): String = LocalDate.now().format(FMT)

    fun parseDate(k: String): LocalDate? = try {
        LocalDate.parse(k, FMT)
    } catch (_: Throwable) {
        null
    }

    fun formatDate(d: LocalDate): String = d.format(FMT)

    /** 节假日判定优先级：手动标记 > 联网缓存 > 内置 2023-2026 */
    fun holidayOf(
        dateKey: String,
        state: WorkbenchState,
        builtin: Map<String, HolidayEntry>
    ): HolidayEntry? {
        state.holidayManual[dateKey]?.let { return it }
        val year = dateKey.take(4)
        state.holidayCache[year]?.get(dateKey)?.let { return it }
        return builtin[dateKey]
    }

    fun isWorkday(
        date: LocalDate,
        state: WorkbenchState,
        builtin: Map<String, HolidayEntry>
    ): Boolean {
        val key = formatDate(date)
        val h = holidayOf(key, state, builtin)
        if (h != null) return !h.off
        return date.dayOfWeek != DayOfWeek.SATURDAY && date.dayOfWeek != DayOfWeek.SUNDAY
    }

    /** 将 java.time.DayOfWeek 转换为 JS getDay() 口径：0=周日, 1=周一 ... 6=周六 */
    fun jsDayOfWeek(date: LocalDate): Int = when (date.dayOfWeek) {
        DayOfWeek.SUNDAY -> 0
        DayOfWeek.MONDAY -> 1
        DayOfWeek.TUESDAY -> 2
        DayOfWeek.WEDNESDAY -> 3
        DayOfWeek.THURSDAY -> 4
        DayOfWeek.FRIDAY -> 5
        DayOfWeek.SATURDAY -> 6
    }

    fun isSingleCompletion(type: TodoType): Boolean =
        type == TodoType.ONCE || type == TodoType.SPAN

    fun spanBounds(todo: TodoItem): Pair<LocalDate, LocalDate>? {
        val start = parseDate(todo.date) ?: return null
        val rawEnd = parseDate(todo.endDate.ifEmpty { todo.date }) ?: start
        val end = if (rawEnd.isBefore(start)) start else rawEnd
        return start to end
    }

    fun spanShortCountdown(todo: TodoItem, today: LocalDate = LocalDate.now()): String {
        val (start, end) = spanBounds(todo) ?: return ""
        return when {
            today.isBefore(start) -> "${ChronoUnit.DAYS.between(today, start)}天后起"
            today.isEqual(end) -> "今日截止"
            today.isBefore(end) -> {
                val left = ChronoUnit.DAYS.between(today, end)
                if (left == 1L) "明日截止" else "剩${left}天"
            }
            else -> "逾期${ChronoUnit.DAYS.between(end, today)}天"
        }
    }

    fun spanStatusLabel(todo: TodoItem, today: LocalDate = LocalDate.now()): String {
        val (start, end) = spanBounds(todo) ?: return ""
        val range = if (start == end) {
            "${start.monthValue}/${start.dayOfMonth}"
        } else {
            "${start.monthValue}/${start.dayOfMonth}-${end.monthValue}/${end.dayOfMonth}"
        }
        return "$range · ${spanShortCountdown(todo, today)}"
    }

    fun hitsOnDate(
        todo: TodoItem,
        dateKey: String,
        state: WorkbenchState,
        builtin: Map<String, HolidayEntry>
    ): Boolean {
        val date = parseDate(dateKey) ?: return false
        return when (todo.type) {
            TodoType.ONCE -> {
                val base = todo.postponedUntil.ifEmpty { todo.date }
                base == dateKey
            }
            TodoType.SPAN -> {
                val (start, end) = spanBounds(todo) ?: return false
                !date.isBefore(start) && !date.isAfter(end)
            }
            TodoType.DAILY -> true
            TodoType.WORKDAY -> isWorkday(date, state, builtin)
            TodoType.HOLIDAY -> !isWorkday(date, state, builtin)
            TodoType.WEEKDAYS -> jsDayOfWeek(date) in todo.weekdays
            TodoType.MONTHLY_DAYS -> date.dayOfMonth in todo.monthDays
            TodoType.INTERVAL_DAYS -> {
                val start = parseDate(todo.date) ?: return false
                val diff = ChronoUnit.DAYS.between(start, date)
                val step = todo.interval.coerceAtLeast(1)
                diff >= 0 && (diff % step == 0L)
            }
        }
    }

    fun isDoneOnDate(todo: TodoItem, dateKey: String): Boolean {
        return if (isSingleCompletion(todo.type)) todo.doneDates.isNotEmpty()
        else dateKey in todo.doneDates
    }

    /** 重复待办的子步骤按日独立记录，第二天自动重置；单次/跨度待办沿用 step.done 跨天持久保留 */
    fun isSubStepDoneOnDate(todo: TodoItem, step: SubStep, dateKey: String): Boolean {
        return if (isSingleCompletion(todo.type)) step.done
        else step.id in (todo.subDoneDates[dateKey] ?: emptySet())
    }

    fun toggleSubStepOnDate(todo: TodoItem, stepId: String, dateKey: String): TodoItem {
        val nowMs = System.currentTimeMillis()
        if (isSingleCompletion(todo.type)) {
            return todo.copy(
                subSteps = todo.subSteps.map { st ->
                    if (st.id == stepId) st.copy(done = !st.done) else st
                },
                updatedAt = nowMs
            )
        }
        val nextMap = todo.subDoneDates.toMutableMap()
        val cur = (nextMap[dateKey] ?: emptySet()).toMutableSet()
        if (stepId in cur) cur.remove(stepId) else cur.add(stepId)
        if (cur.isEmpty()) nextMap.remove(dateKey) else nextMap[dateKey] = cur
        // 清理 60 天前的历史子步骤勾选，防止 JSON 膨胀
        val cutoff = formatDate(LocalDate.now().minusDays(60))
        nextMap.keys.removeAll { it < cutoff }
        return todo.copy(subDoneDates = nextMap, updatedAt = nowMs)
    }

    val DEFAULT_TAGS = listOf("学习", "工作", "生活", "运动", "阅读", "其他")

    fun allTags(state: WorkbenchState): List<String> =
        (DEFAULT_TAGS + state.settings.customTags).map { it.trim() }.filter { it.isNotEmpty() }.distinct()

    data class QuickAddParsed(
        val title: String,
        val type: TodoType,
        val date: String,
        val remindTime: String,
        val tag: String,
        val priority: TodoPriority,
        val starred: Boolean
    )

    /** 轻量自然语言快速解析：支持 明天/后天/下周X/每天/工作日/休息日/14:30/下午3点半/#标签/!重要 */
    fun parseQuickAdd(raw: String, today: LocalDate = LocalDate.now(), defaultTag: String = "学习"): QuickAddParsed {
        var text = raw.trim()
        var type = TodoType.ONCE
        var date = today
        var remind = ""
        var tag = defaultTag
        var priority = TodoPriority.MID
        var starred = false

        // #标签
        Regex("#([^\\s#]{1,12})").find(text)?.let { m ->
            tag = m.groupValues[1]
            text = text.replaceFirst(m.value, " ")
        }
        // 重要 / 紧急 / !
        if (text.contains("!!") || text.startsWith("!") || text.contains("重要") || text.contains("紧急")) {
            priority = TodoPriority.HIGH
            starred = true
            text = text.replace("!!", " ").replaceFirst(Regex("^!+"), " ")
        }
        // 重复关键词
        when {
            text.contains("每天") || text.contains("每日") -> {
                type = TodoType.DAILY
                text = text.replace("每天", " ").replace("每日", " ")
            }
            text.contains("工作日") -> {
                type = TodoType.WORKDAY
                text = text.replace("工作日", " ")
            }
            text.contains("休息日") || text.contains("周末") -> {
                type = TodoType.HOLIDAY
                text = text.replace("休息日", " ").replace("周末", " ")
            }
        }
        // 相对日期
        when {
            text.contains("大后天") -> { date = today.plusDays(3); text = text.replace("大后天", " ") }
            text.contains("后天") -> { date = today.plusDays(2); text = text.replace("后天", " ") }
            text.contains("明天") -> { date = today.plusDays(1); text = text.replace("明天", " ") }
            text.contains("今天") || text.contains("今日") -> { date = today; text = text.replace("今天", " ").replace("今日", " ") }
        }
        // 下周一..下周日
        val nextWkMap = mapOf(
            "下周一" to DayOfWeek.MONDAY, "下周二" to DayOfWeek.TUESDAY, "下周三" to DayOfWeek.WEDNESDAY,
            "下周四" to DayOfWeek.THURSDAY, "下周五" to DayOfWeek.FRIDAY, "下周六" to DayOfWeek.SATURDAY,
            "下周日" to DayOfWeek.SUNDAY, "下周天" to DayOfWeek.SUNDAY
        )
        for ((kw, dow) in nextWkMap) {
            if (text.contains(kw)) {
                val nextMon = today.with(TemporalAdjusters.next(DayOfWeek.MONDAY))
                date = if (dow == DayOfWeek.MONDAY) nextMon else nextMon.with(TemporalAdjusters.next(dow))
                text = text.replace(kw, " ")
                break
            }
        }
        // 时间 HH:mm
        Regex("(?<!\\d)([01]?\\d|2[0-3])[:：]([0-5]\\d)(?!\\d)").find(text)?.let { m ->
            val h = m.groupValues[1].toInt()
            val min = m.groupValues[2].toInt()
            remind = "%02d:%02d".format(h, min)
            text = text.replaceFirst(m.value, " ")
        }
        // 中文时间：上午/下午/晚上 X点(半/XX分)
        if (remind.isEmpty()) {
            Regex("(上午|早上|中午|下午|晚上|今晚)?\\s*(\\d{1,2})\\s*点(半|([0-5]?\\d)分?)?").find(text)?.let { m ->
                val period = m.groupValues[1]
                var h = m.groupValues[2].toIntOrNull() ?: 9
                val minPart = m.groupValues[3]
                val min = when {
                    minPart == "半" -> 30
                    m.groupValues[4].isNotEmpty() -> m.groupValues[4].toIntOrNull() ?: 0
                    else -> 0
                }
                if ((period == "下午" || period == "晚上" || period == "今晚") && h in 1..11) h += 12
                if (period == "中午" && h in 1..5) h += 12
                remind = "%02d:%02d".format(h.coerceIn(0, 23), min.coerceIn(0, 59))
                text = text.replaceFirst(m.value, " ")
            }
        }
        val cleanTitle = text.replace(Regex("\\s+"), " ").trim().ifEmpty { raw.trim() }
        return QuickAddParsed(
            title = cleanTitle,
            type = type,
            date = formatDate(date),
            remindTime = remind,
            tag = tag,
            priority = priority,
            starred = starred
        )
    }

    data class TodayOccurrence(
        val todo: TodoItem,
        val overdueDays: Long = 0L,
        val isDone: Boolean = false
    )

    private fun occurrenceComparator(mode: TodoSortMode): Comparator<TodayOccurrence> = when (mode) {
        TodoSortMode.MANUAL -> compareBy<TodayOccurrence> { it.isDone }
            .thenBy { it.todo.sortOrder }
            .thenByDescending { it.todo.createdAt }
        TodoSortMode.PRIORITY -> compareBy<TodayOccurrence> { it.isDone }
            .thenBy { it.todo.priority.ordinal }
            .thenByDescending { it.todo.starred }
            .thenBy { it.todo.remindTime.ifEmpty { "99:99" } }
        TodoSortMode.TIME -> compareBy<TodayOccurrence> { it.isDone }
            .thenBy { it.todo.remindTime.ifEmpty { "99:99" } }
            .thenBy { it.todo.priority.ordinal }
        TodoSortMode.SMART -> compareBy<TodayOccurrence> { it.isDone }
            .thenByDescending { it.todo.starred }
            .thenByDescending { it.overdueDays }
            .thenBy { it.todo.priority.ordinal }
            .thenBy { it.todo.remindTime.ifEmpty { "99:99" } }
    }

    fun todayItems(
        state: WorkbenchState,
        builtin: Map<String, HolidayEntry>,
        today: LocalDate = LocalDate.now(),
        sortMode: TodoSortMode = state.settings.todoSortMode
    ): List<TodayOccurrence> {
        val tk = formatDate(today)
        val out = mutableListOf<TodayOccurrence>()
        for (t in state.todos) {
            if (t.type == TodoType.ONCE) {
                val target = parseDate(t.postponedUntil.ifEmpty { t.date })
                if (target != null) {
                    val diff = ChronoUnit.DAYS.between(target, today)
                    val done = isDoneOnDate(t, tk)
                    if (diff == 0L) {
                        out += TodayOccurrence(t, 0L, done)
                    } else if (diff > 0L && !done) {
                        // 逾期未完成自动顺延到今日并标出逾期天数
                        out += TodayOccurrence(t, diff, false)
                    }
                }
            } else if (t.type == TodoType.SPAN) {
                val bounds = spanBounds(t)
                if (bounds != null) {
                    val (start, end) = bounds
                    val done = isDoneOnDate(t, tk)
                    if (!today.isBefore(start) && !today.isAfter(end)) {
                        if (!done) {
                            out += TodayOccurrence(t, 0L, false)
                        } else if (tk in t.doneDates) {
                            // 当天刚勾完时保留在今日列表方便反选撤销，次日起不再打扰
                            out += TodayOccurrence(t, 0L, true)
                        }
                    } else if (today.isAfter(end) && !done) {
                        out += TodayOccurrence(t, ChronoUnit.DAYS.between(end, today), false)
                    }
                }
            } else if (hitsOnDate(t, tk, state, builtin)) {
                out += TodayOccurrence(t, 0L, isDoneOnDate(t, tk))
            }
        }
        return out.sortedWith(occurrenceComparator(sortMode))
    }

    fun dayItems(
        dateKey: String,
        state: WorkbenchState,
        builtin: Map<String, HolidayEntry>,
        sortMode: TodoSortMode = state.settings.todoSortMode
    ): List<TodayOccurrence> {
        return state.todos
            .filter { hitsOnDate(it, dateKey, state, builtin) }
            .map { TodayOccurrence(it, 0L, isDoneOnDate(it, dateKey)) }
            .sortedWith(occurrenceComparator(sortMode))
    }
}
