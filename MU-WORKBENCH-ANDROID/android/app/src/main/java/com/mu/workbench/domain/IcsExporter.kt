package com.mu.workbench.domain

import com.mu.workbench.data.HolidayEntry
import com.mu.workbench.data.TimetableData
import com.mu.workbench.data.TodoItem
import com.mu.workbench.data.TodoType
import com.mu.workbench.data.WorkbenchState
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneOffset
import java.time.format.DateTimeFormatter

/**
 * 标准 RFC 5545 (.ics / iCalendar) 日历导出器。
 * 支持导出课表课程、待办（单次/跨度/重复/工作日/休息日）、教务考试、云邮待办与项目截止。
 */
object IcsExporter {

    private const val TZ_ID = "Asia/Shanghai"
    private const val CRLF = "\r\n"
    private val DATE_BASIC = DateTimeFormatter.ofPattern("yyyyMMdd")
    private val TIME_BASIC = DateTimeFormatter.ofPattern("HHmmss")
    private val UTC_STAMP = DateTimeFormatter.ofPattern("yyyyMMdd'T'HHmmss'Z'").withZone(ZoneOffset.UTC)

    data class Options(
        val includeCourses: Boolean = true,
        val includeTodos: Boolean = true,
        val includeExams: Boolean = true,
        val includeUcloud: Boolean = true,
        val includeProjects: Boolean = true,
        val includeCompletedTodos: Boolean = false,
        val includeAlarms: Boolean = true,
        val courseAlarmMinutes: Int = 15,
        val recurringHorizonDays: Int = 90,
        val rruleHorizonDays: Int = 180
    )

    data class ExportStats(
        val courses: Int = 0,
        val todos: Int = 0,
        val exams: Int = 0,
        val ucloud: Int = 0,
        val projects: Int = 0
    ) {
        val total: Int get() = courses + todos + exams + ucloud + projects
    }

    data class ExportResult(
        val icsContent: String,
        val stats: ExportStats
    )

    fun suggestedFileName(today: LocalDate = LocalDate.now()): String =
        "MU-WORKBENCH-日历-${TodoEngine.formatDate(today)}.ics"

    internal fun escapeText(raw: String): String =
        raw.replace("\\", "\\\\")
            .replace("\r\n", "\n")
            .replace("\r", "\n")
            .replace("\n", "\\n")
            .replace(";", "\\;")
            .replace(",", "\\,")

    /**
     * 按 RFC 5545 §3.1 规则将超过 75 UTF-8 字节的行折行，且绝不截断多字节 UTF-8 字符。
     */
    internal fun foldLine(line: String): String {
        val totalBytes = line.toByteArray(Charsets.UTF_8).size
        if (totalBytes <= 75) return line

        val sb = StringBuilder(line.length + 16)
        var lineBytes = 0
        var maxBytes = 75
        var idx = 0
        while (idx < line.length) {
            val cp = line.codePointAt(idx)
            val charCount = Character.charCount(cp)
            val chStr = line.substring(idx, idx + charCount)
            val chBytes = chStr.toByteArray(Charsets.UTF_8).size
            if (lineBytes + chBytes > maxBytes && lineBytes > 0) {
                sb.append(CRLF).append(' ')
                lineBytes = 0
                maxBytes = 74
            }
            sb.append(chStr)
            lineBytes += chBytes
            idx += charCount
        }
        return sb.toString()
    }

    private fun stableUidHash(seed: String): String {
        var hash = -3750763034362895579L // FNV-1a 64-bit offset basis
        val prime = 1099511628211L
        for (b in seed.toByteArray(Charsets.UTF_8)) {
            hash = hash xor (b.toLong() and 0xFFL)
            hash *= prime
        }
        return java.lang.Long.toUnsignedString(hash, 16)
    }

    private fun parseTime(raw: String): LocalTime? {
        val m = Regex("""^(\d{1,2}):(\d{2})(?::(\d{2}))?""").find(raw.trim()) ?: return null
        val h = m.groupValues[1].toIntOrNull() ?: return null
        val min = m.groupValues[2].toIntOrNull() ?: return null
        val sec = m.groupValues[3].toIntOrNull() ?: 0
        if (h !in 0..23 || min !in 0..59 || sec !in 0..59) return null
        return LocalTime.of(h, min, sec)
    }

    private fun parseDateTime(raw: String): Pair<LocalDate, LocalTime?>? {
        val trimmed = raw.trim()
        if (trimmed.isEmpty()) return null
        val m = Regex("""^(\d{4}-\d{2}-\d{2})(?:[T\s]+(\d{1,2}:\d{2}(?::\d{2})?))?""").find(trimmed)
            ?: return null
        val date = TodoEngine.parseDate(m.groupValues[1]) ?: return null
        val time = if (m.groupValues[2].isNotEmpty()) parseTime(m.groupValues[2]) else null
        return date to time
    }

    private fun fmtDate(d: LocalDate): String = d.format(DATE_BASIC)
    private fun fmtDateTime(d: LocalDate, t: LocalTime): String = "${d.format(DATE_BASIC)}T${t.format(TIME_BASIC)}"

    private fun clampPlusMinutesSameDay(start: LocalTime, minutes: Int): LocalTime {
        val maxSec = 23 * 3600 + 59 * 60 + 59
        val target = (start.toSecondOfDay() + minutes * 60).coerceAtMost(maxSec)
        return LocalTime.ofSecondOfDay(target.toLong())
    }

    private fun jsDayToByDay(jsDay: Int): String? = when (jsDay) {
        0 -> "SU"
        1 -> "MO"
        2 -> "TU"
        3 -> "WE"
        4 -> "TH"
        5 -> "FR"
        6 -> "SA"
        else -> null
    }

    private fun buildTodoDescription(t: TodoItem): String = buildList {
        add("优先级：${t.priority.label}")
        if (t.tag.isNotEmpty()) add("分类：${t.tag}")
        if (t.type != TodoType.ONCE) add("类型：${t.type.label}")
        if (t.type == TodoType.SPAN && t.remindTime.isNotEmpty()) add("提醒时间：${t.remindTime}")
        if (t.note.isNotBlank()) add(t.note.trim())
        if (t.subSteps.isNotEmpty()) {
            add("子步骤：")
            t.subSteps.forEach { st ->
                add("${if (st.done) "[x]" else "[ ]"} ${st.text}")
            }
        }
    }.joinToString("\n")

    fun previewStats(
        state: WorkbenchState,
        timetable: TimetableData,
        builtinHolidays: Map<String, HolidayEntry>,
        options: Options = Options(),
        today: LocalDate = LocalDate.now()
    ): ExportStats = generate(state, timetable, builtinHolidays, options, today).stats

    fun generate(
        state: WorkbenchState,
        timetable: TimetableData,
        builtinHolidays: Map<String, HolidayEntry>,
        options: Options = Options(),
        today: LocalDate = LocalDate.now(),
        nowUtc: Instant = Instant.now()
    ): ExportResult {
        val lines = mutableListOf<String>()
        val dtStamp = UTC_STAMP.format(nowUtc)

        var courseCount = 0
        var todoCount = 0
        var examCount = 0
        var ucloudCount = 0
        var projectCount = 0

        fun emit(line: String) {
            lines += foldLine(line)
        }

        fun emitAlarm(trigger: String, description: String) {
            emit("BEGIN:VALARM")
            emit("ACTION:DISPLAY")
            emit("TRIGGER:$trigger")
            emit("DESCRIPTION:${escapeText(description)}")
            emit("END:VALARM")
        }

        fun emitEvent(
            uid: String,
            summary: String,
            dtStart: String,
            dtEnd: String,
            location: String = "",
            description: String = "",
            categories: String = "",
            rrule: String = "",
            alarmTrigger: String? = null,
            alarmDescription: String = summary
        ) {
            emit("BEGIN:VEVENT")
            emit("UID:$uid")
            emit("DTSTAMP:$dtStamp")
            emit(dtStart)
            emit(dtEnd)
            if (rrule.isNotEmpty()) emit("RRULE:$rrule")
            emit("SUMMARY:${escapeText(summary)}")
            if (location.isNotBlank()) emit("LOCATION:${escapeText(location)}")
            if (description.isNotBlank()) emit("DESCRIPTION:${escapeText(description)}")
            if (categories.isNotBlank()) emit("CATEGORIES:$categories")
            if (alarmTrigger != null) emitAlarm(alarmTrigger, alarmDescription)
            emit("END:VEVENT")
        }

        // VCALENDAR 头部 + Asia/Shanghai 时区定义
        emit("BEGIN:VCALENDAR")
        emit("VERSION:2.0")
        emit("PRODID:-//MU WORKBENCH//Calendar Export 2.40//ZH")
        emit("CALSCALE:GREGORIAN")
        emit("METHOD:PUBLISH")
        emit("X-WR-CALNAME:MU WORKBENCH 日程")
        emit("X-WR-TIMEZONE:$TZ_ID")
        emit("BEGIN:VTIMEZONE")
        emit("TZID:$TZ_ID")
        emit("BEGIN:STANDARD")
        emit("TZOFFSETFROM:+0800")
        emit("TZOFFSETTO:+0800")
        emit("TZNAME:CST")
        emit("DTSTART:19700101T000000")
        emit("END:STANDARD")
        emit("END:VTIMEZONE")

        // 1. 课表课程
        if (options.includeCourses) {
            val startMon = TodoEngine.parseDate(timetable.startMonday)
            val totalWeeks = timetable.totalWeeks.coerceAtLeast(1)
            if (startMon != null) {
                val alarmTrigger = if (options.includeAlarms && options.courseAlarmMinutes > 0) {
                    "-PT${options.courseAlarmMinutes}M"
                } else null
                for (week in 1..totalWeeks) {
                    for (course in timetable.courses) {
                        if (!ScheduleEngine.courseActiveInWeek(course, week)) continue
                        val (sRaw, eRaw) = ScheduleEngine.periodSpan(timetable, course.start, course.end)
                        val startTime = parseTime(sRaw) ?: LocalTime.of(8, 0)
                        val endTime = parseTime(eRaw) ?: clampPlusMinutesSameDay(startTime, 45)
                        val room = ScheduleEngine.roomForWeek(course, week)
                        val teacherShort = ScheduleEngine.formatTeacherShort(course.teacher)
                        val desc = buildList {
                            add("第 $week 周 · 第 ${course.start}-${course.end} 节")
                            if (teacherShort.isNotEmpty()) add("教师：$teacherShort")
                            if (course.practice) add("类型：实践课")
                            if (timetable.semesterLabel.isNotEmpty()) add("学期：${timetable.semesterLabel}")
                        }.joinToString("\n")
                        for (wd in course.weekdays.distinct().filter { it in 1..7 }) {
                            val date = startMon.plusDays(((week - 1) * 7L + (wd - 1)).toLong())
                            val uidSeed = "${course.name}|$week|$wd|${course.start}|${course.end}|$room"
                            emitEvent(
                                uid = "mu-course-${stableUidHash(uidSeed)}@mu-workbench",
                                summary = course.name,
                                dtStart = "DTSTART;TZID=$TZ_ID:${fmtDateTime(date, startTime)}",
                                dtEnd = "DTEND;TZID=$TZ_ID:${fmtDateTime(date, endTime)}",
                                location = room,
                                description = desc,
                                categories = "课程",
                                alarmTrigger = alarmTrigger,
                                alarmDescription = "即将上课：${course.name}" + if (room.isNotEmpty()) "（$room）" else ""
                            )
                            courseCount++
                        }
                    }
                }
            }
        }

        // 2. 个人待办
        if (options.includeTodos) {
            val rruleUntilDate = today.plusDays(options.rruleHorizonDays.coerceAtLeast(1).toLong())
            val untilUtc = "${fmtDate(rruleUntilDate)}T235959Z"

            for (t in state.todos) {
                if (!options.includeCompletedTodos && TodoEngine.isSingleCompletion(t.type) && t.doneDates.isNotEmpty()) {
                    continue
                }
                val desc = buildTodoDescription(t)
                val remind = if (t.remindTime.isNotEmpty()) parseTime(t.remindTime) else null
                val cats = if (t.tag.isNotEmpty()) "待办,${escapeText(t.tag)}" else "待办"

                when (t.type) {
                    TodoType.ONCE -> {
                        val effectiveKey = t.postponedUntil.ifEmpty { t.date }
                        val date = TodoEngine.parseDate(effectiveKey) ?: continue
                        val (dtStart, dtEnd, alarm) = if (remind != null) {
                            val end = clampPlusMinutesSameDay(remind, 30)
                            Triple(
                                "DTSTART;TZID=$TZ_ID:${fmtDateTime(date, remind)}",
                                "DTEND;TZID=$TZ_ID:${fmtDateTime(date, end)}",
                                if (options.includeAlarms) "PT0M" else null
                            )
                        } else {
                            Triple(
                                "DTSTART;VALUE=DATE:${fmtDate(date)}",
                                "DTEND;VALUE=DATE:${fmtDate(date.plusDays(1))}",
                                null
                            )
                        }
                        emitEvent(
                            uid = "mu-todo-${stableUidHash(t.id)}@mu-workbench",
                            summary = t.title,
                            dtStart = dtStart,
                            dtEnd = dtEnd,
                            description = desc,
                            categories = cats,
                            alarmTrigger = alarm,
                            alarmDescription = "待办提醒：${t.title}"
                        )
                        todoCount++
                    }

                    TodoType.SPAN -> {
                        val (start, end) = TodoEngine.spanBounds(t) ?: continue
                        val spanCats = if (t.tag.isNotEmpty()) "待办,跨度,${escapeText(t.tag)}" else "待办,跨度"
                        emitEvent(
                            uid = "mu-todo-${stableUidHash(t.id)}@mu-workbench",
                            summary = "[跨度] ${t.title}",
                            dtStart = "DTSTART;VALUE=DATE:${fmtDate(start)}",
                            dtEnd = "DTEND;VALUE=DATE:${fmtDate(end.plusDays(1))}",
                            description = desc,
                            categories = spanCats
                        )
                        todoCount++
                    }

                    TodoType.DAILY, TodoType.WEEKDAYS, TodoType.MONTHLY_DAYS, TodoType.INTERVAL_DAYS -> {
                        val startAndRule: Pair<LocalDate, String>? = when (t.type) {
                            TodoType.DAILY -> today to "FREQ=DAILY;UNTIL=$untilUtc"
                            TodoType.WEEKDAYS -> {
                                val sortedDays = t.weekdays.distinct().filter { it in 0..6 }.sorted()
                                val byDay = sortedDays.mapNotNull(::jsDayToByDay).joinToString(",")
                                if (byDay.isEmpty()) null else {
                                    val first = (0..6)
                                        .map { today.plusDays(it.toLong()) }
                                        .firstOrNull { TodoEngine.jsDayOfWeek(it) in sortedDays }
                                    if (first == null) null else first to "FREQ=WEEKLY;BYDAY=$byDay;UNTIL=$untilUtc"
                                }
                            }
                            TodoType.MONTHLY_DAYS -> {
                                val sortedDays = t.monthDays.distinct().filter { it in 1..31 }.sorted()
                                if (sortedDays.isEmpty()) null else {
                                    val first = (0..31)
                                        .map { today.plusDays(it.toLong()) }
                                        .firstOrNull { it.dayOfMonth in sortedDays }
                                        ?: today
                                    first to "FREQ=MONTHLY;BYMONTHDAY=${sortedDays.joinToString(",")};UNTIL=$untilUtc"
                                }
                            }
                            TodoType.INTERVAL_DAYS -> {
                                val base = TodoEngine.parseDate(t.date) ?: today
                                val step = t.interval.coerceAtLeast(1)
                                base to "FREQ=DAILY;INTERVAL=$step;UNTIL=$untilUtc"
                            }
                            else -> null
                        }
                        if (startAndRule == null) continue
                        val (startDate, rrule) = startAndRule
                        val (dtStart, dtEnd, alarm) = if (remind != null) {
                            val end = clampPlusMinutesSameDay(remind, 30)
                            Triple(
                                "DTSTART;TZID=$TZ_ID:${fmtDateTime(startDate, remind)}",
                                "DTEND;TZID=$TZ_ID:${fmtDateTime(startDate, end)}",
                                if (options.includeAlarms) "PT0M" else null
                            )
                        } else {
                            Triple(
                                "DTSTART;VALUE=DATE:${fmtDate(startDate)}",
                                "DTEND;VALUE=DATE:${fmtDate(startDate.plusDays(1))}",
                                null
                            )
                        }
                        emitEvent(
                            uid = "mu-todo-${stableUidHash(t.id)}@mu-workbench",
                            summary = t.title,
                            dtStart = dtStart,
                            dtEnd = dtEnd,
                            description = desc,
                            categories = cats,
                            rrule = rrule,
                            alarmTrigger = alarm,
                            alarmDescription = "待办提醒：${t.title}"
                        )
                        todoCount++
                    }

                    TodoType.WORKDAY, TodoType.HOLIDAY -> {
                        val horizon = options.recurringHorizonDays.coerceAtLeast(1)
                        for (d in 0 until horizon) {
                            val day = today.plusDays(d.toLong())
                            val dk = TodoEngine.formatDate(day)
                            if (!TodoEngine.hitsOnDate(t, dk, state, builtinHolidays)) continue
                            val (dtStart, dtEnd, alarm) = if (remind != null) {
                                val end = clampPlusMinutesSameDay(remind, 30)
                                Triple(
                                    "DTSTART;TZID=$TZ_ID:${fmtDateTime(day, remind)}",
                                    "DTEND;TZID=$TZ_ID:${fmtDateTime(day, end)}",
                                    if (options.includeAlarms) "PT0M" else null
                                )
                            } else {
                                Triple(
                                    "DTSTART;VALUE=DATE:${fmtDate(day)}",
                                    "DTEND;VALUE=DATE:${fmtDate(day.plusDays(1))}",
                                    null
                                )
                            }
                            emitEvent(
                                uid = "mu-todo-${stableUidHash("${t.id}|$dk")}@mu-workbench",
                                summary = t.title,
                                dtStart = dtStart,
                                dtEnd = dtEnd,
                                description = desc,
                                categories = cats,
                                alarmTrigger = alarm,
                                alarmDescription = "待办提醒：${t.title}"
                            )
                            todoCount++
                        }
                    }
                }
            }
        }

        // 3. 教务考试
        if (options.includeExams) {
            val alarmTrigger = if (options.includeAlarms) "-PT60M" else null
            for (e in state.jwgl.exams) {
                val date = TodoEngine.parseDate(e.startDate) ?: continue
                val startTime = parseTime(e.startTime)
                val (dtStart, dtEnd, alarm) = if (startTime != null) {
                    val endTime = parseTime(e.endTime) ?: clampPlusMinutesSameDay(startTime, 120)
                    val safeEnd = if (!endTime.isAfter(startTime)) clampPlusMinutesSameDay(startTime, 120) else endTime
                    Triple(
                        "DTSTART;TZID=$TZ_ID:${fmtDateTime(date, startTime)}",
                        "DTEND;TZID=$TZ_ID:${fmtDateTime(date, safeEnd)}",
                        alarmTrigger
                    )
                } else {
                    Triple(
                        "DTSTART;VALUE=DATE:${fmtDate(date)}",
                        "DTEND;VALUE=DATE:${fmtDate(date.plusDays(1))}",
                        null
                    )
                }
                val location = listOf(
                    e.campus,
                    e.building,
                    e.room,
                    e.seatNo.takeIf { it.isNotEmpty() }?.let { "座号 $it" }.orEmpty()
                ).filter { it.isNotBlank() }.joinToString(" ")
                val desc = buildList {
                    if (e.courseCode.isNotEmpty()) add("课程代码：${e.courseCode}")
                    if (e.teacher.isNotEmpty()) add("教师：${e.teacher}")
                    if (e.examMethod.isNotEmpty()) add("方式：${e.examMethod}")
                    if (e.ticketNo.isNotEmpty()) add("准考证号：${e.ticketNo}")
                    if (e.remark.isNotEmpty()) add("备注：${e.remark}")
                }.joinToString("\n")
                emitEvent(
                    uid = "mu-exam-${stableUidHash(e.id.ifEmpty { "${e.courseName}|${e.startDate}|${e.startTime}" })}@mu-workbench",
                    summary = "[考试] ${e.courseName}",
                    dtStart = dtStart,
                    dtEnd = dtEnd,
                    location = location,
                    description = desc,
                    categories = "考试",
                    alarmTrigger = alarm,
                    alarmDescription = "考试提醒：${e.courseName}" + if (location.isNotEmpty()) "（$location）" else ""
                )
                examCount++
            }
        }

        // 4. 云邮作业 / 测验截止
        if (options.includeUcloud) {
            val alarmTrigger = if (options.includeAlarms) "-PT60M" else null
            for (u in state.ucloud.items) {
                if (u.id in state.ucloud.ignored) continue
                if (!options.includeCompletedTodos && u.id in state.ucloud.done) continue
                val (date, endTime) = parseDateTime(u.endTime) ?: continue
                val typeLabel = when (u.type) {
                    1 -> "作业"
                    2 -> "测验"
                    else -> "待办"
                }
                val (dtStart, dtEnd, alarm) = if (endTime != null) {
                    val startSec = (endTime.toSecondOfDay() - 30 * 60).coerceAtLeast(0)
                    val sTime = LocalTime.ofSecondOfDay(startSec.toLong())
                    val eTime = if (endTime.toSecondOfDay() == 0) LocalTime.of(0, 30) else endTime
                    Triple(
                        "DTSTART;TZID=$TZ_ID:${fmtDateTime(date, sTime)}",
                        "DTEND;TZID=$TZ_ID:${fmtDateTime(date, eTime)}",
                        alarmTrigger
                    )
                } else {
                    Triple(
                        "DTSTART;VALUE=DATE:${fmtDate(date)}",
                        "DTEND;VALUE=DATE:${fmtDate(date.plusDays(1))}",
                        null
                    )
                }
                val cachedContent = state.ucloud.details[u.id]?.content.orEmpty().ifBlank { u.content }
                val desc = buildList {
                    if (u.siteName.isNotEmpty()) add("课程：${u.siteName}")
                    add("截止：${u.endTime}")
                    if (cachedContent.isNotBlank()) add(cachedContent.trim())
                }.joinToString("\n")
                emitEvent(
                    uid = "mu-ucloud-${stableUidHash(u.id)}@mu-workbench",
                    summary = "[云邮$typeLabel] ${u.title}",
                    dtStart = dtStart,
                    dtEnd = dtEnd,
                    description = desc,
                    categories = "云邮",
                    alarmTrigger = alarm,
                    alarmDescription = "云邮$typeLabel 即将截止：${u.title}"
                )
                ucloudCount++
            }
        }

        // 5. 项目截止日期
        if (options.includeProjects) {
            for (p in state.projects) {
                val date = TodoEngine.parseDate(p.deadline) ?: continue
                val desc = if (p.items.isNotEmpty()) {
                    p.items.joinToString("\n") { sk -> "• ${sk.name}：${sk.progress}%" }
                } else ""
                val summaryPrefix = if (p.emoji.isNotBlank()) "${p.emoji} " else ""
                emitEvent(
                    uid = "mu-project-${stableUidHash(p.id)}@mu-workbench",
                    summary = "[项目截止] $summaryPrefix${p.title}".trim(),
                    dtStart = "DTSTART;VALUE=DATE:${fmtDate(date)}",
                    dtEnd = "DTEND;VALUE=DATE:${fmtDate(date.plusDays(1))}",
                    description = desc,
                    categories = "项目"
                )
                projectCount++
            }
        }

        emit("END:VCALENDAR")

        return ExportResult(
            icsContent = lines.joinToString(CRLF) + CRLF,
            stats = ExportStats(
                courses = courseCount,
                todos = todoCount,
                exams = examCount,
                ucloud = ucloudCount,
                projects = projectCount
            )
        )
    }
}
