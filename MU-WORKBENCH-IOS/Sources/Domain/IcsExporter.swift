import Foundation

/// 标准 RFC 5545 (.ics / iCalendar) 日历导出器。
/// 支持导出课表课程、个人待办、教务考试、云邮待办与项目截止日期。
enum IcsExporter {
    private static let tzId = "Asia/Shanghai"
    private static let crlf = "\r\n"

    struct Options: Equatable {
        var includeCourses: Bool = true
        var includeTodos: Bool = true
        var includeExams: Bool = true
        var includeUcloud: Bool = true
        var includeProjects: Bool = true
        var includeCompletedTodos: Bool = false
        var includeAlarms: Bool = true
        var courseAlarmMinutes: Int = 15
        var recurringHorizonDays: Int = 90
        var rruleHorizonDays: Int = 180
    }

    struct ExportStats: Equatable {
        var courses: Int = 0
        var todos: Int = 0
        var exams: Int = 0
        var ucloud: Int = 0
        var projects: Int = 0
        var total: Int { courses + todos + exams + ucloud + projects }
    }

    struct ExportResult {
        var icsContent: String
        var stats: ExportStats
    }

    static func suggestedFileName(today: Date = Date()) -> String {
        "MU-WORKBENCH-日历-\(TodoEngine.formatDate(today)).ics"
    }

    static func escapeText(_ raw: String) -> String {
        raw.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .replacingOccurrences(of: "\n", with: "\\n")
            .replacingOccurrences(of: ";", with: "\\;")
            .replacingOccurrences(of: ",", with: "\\,")
    }

    /// 按 RFC 5545 §3.1 规则将超过 75 UTF-8 字节的行折行，且不截断多字节字符。
    static func foldLine(_ line: String) -> String {
        if line.utf8.count <= 75 { return line }
        var out = ""
        var lineBytes = 0
        var maxBytes = 75
        for ch in line {
            let s = String(ch)
            let b = s.utf8.count
            if lineBytes + b > maxBytes && lineBytes > 0 {
                out += crlf + " "
                lineBytes = 0
                maxBytes = 74
            }
            out += s
            lineBytes += b
        }
        return out
    }

    private static func stableUidHash(_ seed: String) -> String {
        var hash: UInt64 = 14695981039346656037
        let prime: UInt64 = 1099511628211
        for b in seed.utf8 {
            hash ^= UInt64(b)
            hash &*= prime
        }
        return String(hash, radix: 16)
    }

    private static func gregorianCalendar() -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        cal.timeZone = TimeZone(identifier: tzId) ?? .current
        return cal
    }

    private static func fmtDate(_ d: Date) -> String {
        let df = DateFormatter()
        df.calendar = Calendar(identifier: .gregorian)
        df.timeZone = TimeZone(identifier: tzId) ?? .current
        df.dateFormat = "yyyyMMdd"
        return df.string(from: d)
    }

    private static func fmtDateTime(_ d: Date, hour: Int, minute: Int, second: Int = 0) -> String {
        String(format: "%@T%02d%02d%02d", fmtDate(d), hour, minute, second)
    }

    private static func fmtUtcStamp(_ d: Date) -> String {
        let df = DateFormatter()
        df.calendar = Calendar(identifier: .gregorian)
        df.timeZone = TimeZone(secondsFromGMT: 0)
        df.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
        return df.string(from: d)
    }

    private static func parseHM(_ raw: String) -> (Int, Int)? {
        let parts = raw.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ":")
        guard parts.count >= 2,
              let h = Int(parts[0]), let m = Int(parts[1]),
              (0...23).contains(h), (0...59).contains(m) else { return nil }
        return (h, m)
    }

    private static func clampPlusMinutes(_ h: Int, _ m: Int, add: Int) -> (Int, Int) {
        let total = min(h * 60 + m + add, 23 * 60 + 59)
        return (total / 60, total % 60)
    }

    private static func parseDateAndTime(_ raw: String) -> (Date, (Int, Int)?)? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 10 else { return nil }
        let datePart = String(trimmed.prefix(10))
        guard let date = TodoEngine.parseDate(datePart) else { return nil }
        if trimmed.count >= 16 {
            let startIdx = trimmed.index(trimmed.startIndex, offsetBy: 11)
            let timeStr = String(trimmed[startIdx...])
            return (date, parseHM(timeStr))
        }
        return (date, nil)
    }

    private static func jsDayToByDay(_ jsDay: Int) -> String? {
        switch jsDay {
        case 0: return "SU"
        case 1: return "MO"
        case 2: return "TU"
        case 3: return "WE"
        case 4: return "TH"
        case 5: return "FR"
        case 6: return "SA"
        default: return nil
        }
    }

    private static func todoDescription(_ t: TodoItem) -> String {
        var parts = ["优先级：\(t.priority.label)"]
        if !t.tag.isEmpty { parts.append("分类：\(t.tag)") }
        if t.type != .once { parts.append("类型：\(t.type.label)") }
        if t.type == .span && !t.remindTime.isEmpty { parts.append("提醒时间：\(t.remindTime)") }
        if !t.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            parts.append(t.note.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        if !t.subSteps.isEmpty {
            parts.append("子步骤：")
            for st in t.subSteps {
                parts.append("\(st.done ? "[x]" : "[ ]") \(st.text)")
            }
        }
        return parts.joined(separator: "\n")
    }

    static func generate(
        state: WorkbenchState,
        timetable: TimetableData,
        builtinHolidays: [String: HolidayEntry],
        options: Options = Options(),
        today: Date = Date(),
        nowUtc: Date = Date()
    ) -> ExportResult {
        var lines: [String] = []
        let cal = gregorianCalendar()
        let dtStamp = fmtUtcStamp(nowUtc)

        var courseCount = 0
        var todoCount = 0
        var examCount = 0
        var ucloudCount = 0
        var projectCount = 0

        func emit(_ line: String) {
            lines.append(foldLine(line))
        }

        func emitEvent(
            uid: String,
            summary: String,
            dtStart: String,
            dtEnd: String,
            location: String = "",
            description: String = "",
            categories: String = "",
            rrule: String = "",
            alarmTrigger: String? = nil,
            alarmDescription: String = ""
        ) {
            emit("BEGIN:VEVENT")
            emit("UID:\(uid)")
            emit("DTSTAMP:\(dtStamp)")
            emit(dtStart)
            emit(dtEnd)
            if !rrule.isEmpty { emit("RRULE:\(rrule)") }
            emit("SUMMARY:\(escapeText(summary))")
            if !location.isEmpty { emit("LOCATION:\(escapeText(location))") }
            if !description.isEmpty { emit("DESCRIPTION:\(escapeText(description))") }
            if !categories.isEmpty { emit("CATEGORIES:\(categories)") }
            if let trig = alarmTrigger {
                emit("BEGIN:VALARM")
                emit("ACTION:DISPLAY")
                emit("TRIGGER:\(trig)")
                emit("DESCRIPTION:\(escapeText(alarmDescription.isEmpty ? summary : alarmDescription))")
                emit("END:VALARM")
            }
            emit("END:VEVENT")
        }

        emit("BEGIN:VCALENDAR")
        emit("VERSION:2.0")
        emit("PRODID:-//MU WORKBENCH//Calendar Export 2.40//ZH")
        emit("CALSCALE:GREGORIAN")
        emit("METHOD:PUBLISH")
        emit("X-WR-CALNAME:MU WORKBENCH 日程")
        emit("X-WR-TIMEZONE:\(tzId)")
        emit("BEGIN:VTIMEZONE")
        emit("TZID:\(tzId)")
        emit("BEGIN:STANDARD")
        emit("TZOFFSETFROM:+0800")
        emit("TZOFFSETTO:+0800")
        emit("TZNAME:CST")
        emit("DTSTART:19700101T000000")
        emit("END:STANDARD")
        emit("END:VTIMEZONE")

        // 1. 课表课程
        if options.includeCourses, let startMon = TodoEngine.parseDate(timetable.startMonday) {
            let totalWeeks = max(1, timetable.totalWeeks)
            let alarm = (options.includeAlarms && options.courseAlarmMinutes > 0) ? "-PT\(options.courseAlarmMinutes)M" : nil
            for week in 1...totalWeeks {
                for course in timetable.courses {
                    guard ScheduleEngine.courseActiveInWeek(course, week: week) else { continue }
                    let (sRaw, eRaw) = ScheduleEngine.periodSpan(timetable, start: course.start, end: course.end)
                    let (sh, sm) = parseHM(sRaw) ?? (8, 0)
                    let (eh, em) = parseHM(eRaw) ?? clampPlusMinutes(sh, sm, add: 45)
                    let room = ScheduleEngine.roomForWeek(course, week: week)
                    let teacherShort = ScheduleEngine.formatTeacherShort(course.teacher)
                    var descParts = ["第 \(week) 周 · 第 \(course.start)-\(course.end) 节"]
                    if !teacherShort.isEmpty { descParts.append("教师：\(teacherShort)") }
                    if course.practice { descParts.append("类型：实践课") }
                    if !timetable.semesterLabel.isEmpty { descParts.append("学期：\(timetable.semesterLabel)") }
                    let desc = descParts.joined(separator: "\n")

                    var seenWd = Set<Int>()
                    for wd in course.weekdays where (1...7).contains(wd) && seenWd.insert(wd).inserted {
                        let offset = (week - 1) * 7 + (wd - 1)
                        guard let date = cal.date(byAdding: .day, value: offset, to: startMon) else { continue }
                        let seed = "\(course.name)|\(week)|\(wd)|\(course.start)|\(course.end)|\(room)"
                        emitEvent(
                            uid: "mu-course-\(stableUidHash(seed))@mu-workbench",
                            summary: course.name,
                            dtStart: "DTSTART;TZID=\(tzId):\(fmtDateTime(date, hour: sh, minute: sm))",
                            dtEnd: "DTEND;TZID=\(tzId):\(fmtDateTime(date, hour: eh, minute: em))",
                            location: room,
                            description: desc,
                            categories: "课程",
                            alarmTrigger: alarm,
                            alarmDescription: "即将上课：\(course.name)" + (room.isEmpty ? "" : "（\(room)）")
                        )
                        courseCount += 1
                    }
                }
            }
        }

        // 2. 个人待办
        if options.includeTodos {
            let untilDate = cal.date(byAdding: .day, value: max(1, options.rruleHorizonDays), to: today) ?? today
            let untilUtc = "\(fmtDate(untilDate))T235959Z"

            for t in state.todos {
                if !options.includeCompletedTodos && TodoEngine.isSingleCompletion(t.type) && !t.doneDates.isEmpty {
                    continue
                }
                let desc = todoDescription(t)
                let remind = t.remindTime.isEmpty ? nil : parseHM(t.remindTime)
                let cats = t.tag.isEmpty ? "待办" : "待办,\(escapeText(t.tag))"

                switch t.type {
                case .once:
                    let key = t.postponedUntil.isEmpty ? t.date : t.postponedUntil
                    guard let date = TodoEngine.parseDate(key),
                          let nextDay = cal.date(byAdding: .day, value: 1, to: date) else { continue }
                    if let (rh, rm) = remind {
                        let (eh, em) = clampPlusMinutes(rh, rm, add: 30)
                        emitEvent(
                            uid: "mu-todo-\(stableUidHash(t.id))@mu-workbench",
                            summary: t.title,
                            dtStart: "DTSTART;TZID=\(tzId):\(fmtDateTime(date, hour: rh, minute: rm))",
                            dtEnd: "DTEND;TZID=\(tzId):\(fmtDateTime(date, hour: eh, minute: em))",
                            description: desc,
                            categories: cats,
                            alarmTrigger: options.includeAlarms ? "PT0M" : nil,
                            alarmDescription: "待办提醒：\(t.title)"
                        )
                    } else {
                        emitEvent(
                            uid: "mu-todo-\(stableUidHash(t.id))@mu-workbench",
                            summary: t.title,
                            dtStart: "DTSTART;VALUE=DATE:\(fmtDate(date))",
                            dtEnd: "DTEND;VALUE=DATE:\(fmtDate(nextDay))",
                            description: desc,
                            categories: cats
                        )
                    }
                    todoCount += 1

                case .span:
                    guard let (start, end) = TodoEngine.spanBounds(todo: t),
                          let endExcl = cal.date(byAdding: .day, value: 1, to: end) else { continue }
                    let spanCats = t.tag.isEmpty ? "待办,跨度" : "待办,跨度,\(escapeText(t.tag))"
                    emitEvent(
                        uid: "mu-todo-\(stableUidHash(t.id))@mu-workbench",
                        summary: "[跨度] \(t.title)",
                        dtStart: "DTSTART;VALUE=DATE:\(fmtDate(start))",
                        dtEnd: "DTEND;VALUE=DATE:\(fmtDate(endExcl))",
                        description: desc,
                        categories: spanCats
                    )
                    todoCount += 1

                case .daily, .weekdays, .monthlyDays, .intervalDays:
                    var startDate = today
                    var rrule = ""
                    switch t.type {
                    case .daily:
                        rrule = "FREQ=DAILY;UNTIL=\(untilUtc)"
                    case .weekdays:
                        let sortedDays = Array(Set(t.weekdays.filter { (0...6).contains($0) })).sorted()
                        let byDay = sortedDays.compactMap(jsDayToByDay).joined(separator: ",")
                        guard !byDay.isEmpty else { continue }
                        let found = (0...6).compactMap { cal.date(byAdding: .day, value: $0, to: today) }
                            .first { sortedDays.contains(TodoEngine.jsDayOfWeek($0)) }
                        guard let first = found else { continue }
                        startDate = first
                        rrule = "FREQ=WEEKLY;BYDAY=\(byDay);UNTIL=\(untilUtc)"
                    case .monthlyDays:
                        let sortedDays = Array(Set(t.monthDays.filter { (1...31).contains($0) })).sorted()
                        guard !sortedDays.isEmpty else { continue }
                        startDate = (0...31).compactMap { cal.date(byAdding: .day, value: $0, to: today) }
                            .first { sortedDays.contains(cal.component(.day, from: $0)) } ?? today
                        rrule = "FREQ=MONTHLY;BYMONTHDAY=\(sortedDays.map(String.init).joined(separator: ","));UNTIL=\(untilUtc)"
                    case .intervalDays:
                        startDate = TodoEngine.parseDate(t.date) ?? today
                        rrule = "FREQ=DAILY;INTERVAL=\(max(1, t.interval));UNTIL=\(untilUtc)"
                    default:
                        break
                    }
                    guard let nextDay = cal.date(byAdding: .day, value: 1, to: startDate) else { continue }
                    if let (rh, rm) = remind {
                        let (eh, em) = clampPlusMinutes(rh, rm, add: 30)
                        emitEvent(
                            uid: "mu-todo-\(stableUidHash(t.id))@mu-workbench",
                            summary: t.title,
                            dtStart: "DTSTART;TZID=\(tzId):\(fmtDateTime(startDate, hour: rh, minute: rm))",
                            dtEnd: "DTEND;TZID=\(tzId):\(fmtDateTime(startDate, hour: eh, minute: em))",
                            description: desc,
                            categories: cats,
                            rrule: rrule,
                            alarmTrigger: options.includeAlarms ? "PT0M" : nil,
                            alarmDescription: "待办提醒：\(t.title)"
                        )
                    } else {
                        emitEvent(
                            uid: "mu-todo-\(stableUidHash(t.id))@mu-workbench",
                            summary: t.title,
                            dtStart: "DTSTART;VALUE=DATE:\(fmtDate(startDate))",
                            dtEnd: "DTEND;VALUE=DATE:\(fmtDate(nextDay))",
                            description: desc,
                            categories: cats,
                            rrule: rrule
                        )
                    }
                    todoCount += 1

                case .workday, .holiday:
                    for d in 0..<max(1, options.recurringHorizonDays) {
                        guard let day = cal.date(byAdding: .day, value: d, to: today) else { continue }
                        let dk = TodoEngine.formatDate(day)
                        guard TodoEngine.hitsOnDate(t, dateKey: dk, state: state, builtin: builtinHolidays) else { continue }
                        guard let nextDay = cal.date(byAdding: .day, value: 1, to: day) else { continue }
                        if let (rh, rm) = remind {
                            let (eh, em) = clampPlusMinutes(rh, rm, add: 30)
                            emitEvent(
                                uid: "mu-todo-\(stableUidHash("\(t.id)|\(dk)"))@mu-workbench",
                                summary: t.title,
                                dtStart: "DTSTART;TZID=\(tzId):\(fmtDateTime(day, hour: rh, minute: rm))",
                                dtEnd: "DTEND;TZID=\(tzId):\(fmtDateTime(day, hour: eh, minute: em))",
                                description: desc,
                                categories: cats,
                                alarmTrigger: options.includeAlarms ? "PT0M" : nil,
                                alarmDescription: "待办提醒：\(t.title)"
                            )
                        } else {
                            emitEvent(
                                uid: "mu-todo-\(stableUidHash("\(t.id)|\(dk)"))@mu-workbench",
                                summary: t.title,
                                dtStart: "DTSTART;VALUE=DATE:\(fmtDate(day))",
                                dtEnd: "DTEND;VALUE=DATE:\(fmtDate(nextDay))",
                                description: desc,
                                categories: cats
                            )
                        }
                        todoCount += 1
                    }
                }
            }
        }

        // 3. 教务考试
        if options.includeExams {
            let alarm = options.includeAlarms ? "-PT60M" : nil
            for e in state.jwgl.exams {
                guard let date = TodoEngine.parseDate(e.startDate),
                      let nextDay = cal.date(byAdding: .day, value: 1, to: date) else { continue }
                let locParts = [e.campus, e.building, e.room, e.seatNo.isEmpty ? "" : "座号 \(e.seatNo)"]
                let location = locParts.filter { !$0.isEmpty }.joined(separator: " ")
                var descParts: [String] = []
                if !e.courseCode.isEmpty { descParts.append("课程代码：\(e.courseCode)") }
                if !e.teacher.isEmpty { descParts.append("教师：\(e.teacher)") }
                if !e.examMethod.isEmpty { descParts.append("方式：\(e.examMethod)") }
                if !e.ticketNo.isEmpty { descParts.append("准考证号：\(e.ticketNo)") }
                if !e.remark.isEmpty { descParts.append("备注：\(e.remark)") }
                let uidSeed = e.id.isEmpty ? "\(e.courseName)|\(e.startDate)|\(e.startTime)" : e.id

                if let (sh, sm) = parseHM(e.startTime) {
                    let parsedEnd = parseHM(e.endTime)
                    let (eh, em): (Int, Int)
                    if let pe = parsedEnd, pe.0 * 60 + pe.1 > sh * 60 + sm {
                        (eh, em) = pe
                    } else {
                        (eh, em) = clampPlusMinutes(sh, sm, add: 120)
                    }
                    emitEvent(
                        uid: "mu-exam-\(stableUidHash(uidSeed))@mu-workbench",
                        summary: "[考试] \(e.courseName)",
                        dtStart: "DTSTART;TZID=\(tzId):\(fmtDateTime(date, hour: sh, minute: sm))",
                        dtEnd: "DTEND;TZID=\(tzId):\(fmtDateTime(date, hour: eh, minute: em))",
                        location: location,
                        description: descParts.joined(separator: "\n"),
                        categories: "考试",
                        alarmTrigger: alarm,
                        alarmDescription: "考试提醒：\(e.courseName)" + (location.isEmpty ? "" : "（\(location)）")
                    )
                } else {
                    emitEvent(
                        uid: "mu-exam-\(stableUidHash(uidSeed))@mu-workbench",
                        summary: "[考试] \(e.courseName)",
                        dtStart: "DTSTART;VALUE=DATE:\(fmtDate(date))",
                        dtEnd: "DTEND;VALUE=DATE:\(fmtDate(nextDay))",
                        location: location,
                        description: descParts.joined(separator: "\n"),
                        categories: "考试"
                    )
                }
                examCount += 1
            }
        }

        // 4. 云邮作业 / 测验
        if options.includeUcloud {
            let alarm = options.includeAlarms ? "-PT60M" : nil
            for u in state.ucloud.items {
                if state.ucloud.ignored.contains(u.id) { continue }
                if !options.includeCompletedTodos && state.ucloud.done.contains(u.id) { continue }
                guard let (date, hm) = parseDateAndTime(u.endTime),
                      let nextDay = cal.date(byAdding: .day, value: 1, to: date) else { continue }
                let typeLabel = u.type == 1 ? "作业" : (u.type == 2 ? "测验" : "待办")
                var descParts: [String] = []
                if !u.siteName.isEmpty { descParts.append("课程：\(u.siteName)") }
                descParts.append("截止：\(u.endTime)")
                let cached = state.ucloud.details[u.id]?.content ?? ""
                let body = cached.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? u.content : cached
                if !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    descParts.append(body.trimmingCharacters(in: .whitespacesAndNewlines))
                }

                if let (ehRaw, emRaw) = hm {
                    let startMin = max(0, ehRaw * 60 + emRaw - 30)
                    let sh = startMin / 60, sm = startMin % 60
                    let (eh, em) = (ehRaw == 0 && emRaw == 0) ? (0, 30) : (ehRaw, emRaw)
                    emitEvent(
                        uid: "mu-ucloud-\(stableUidHash(u.id))@mu-workbench",
                        summary: "[云邮\(typeLabel)] \(u.title)",
                        dtStart: "DTSTART;TZID=\(tzId):\(fmtDateTime(date, hour: sh, minute: sm))",
                        dtEnd: "DTEND;TZID=\(tzId):\(fmtDateTime(date, hour: eh, minute: em))",
                        description: descParts.joined(separator: "\n"),
                        categories: "云邮",
                        alarmTrigger: alarm,
                        alarmDescription: "云邮\(typeLabel) 即将截止：\(u.title)"
                    )
                } else {
                    emitEvent(
                        uid: "mu-ucloud-\(stableUidHash(u.id))@mu-workbench",
                        summary: "[云邮\(typeLabel)] \(u.title)",
                        dtStart: "DTSTART;VALUE=DATE:\(fmtDate(date))",
                        dtEnd: "DTEND;VALUE=DATE:\(fmtDate(nextDay))",
                        description: descParts.joined(separator: "\n"),
                        categories: "云邮"
                    )
                }
                ucloudCount += 1
            }
        }

        // 5. 项目截止日期
        if options.includeProjects {
            for p in state.projects {
                guard let date = TodoEngine.parseDate(p.deadline),
                      let nextDay = cal.date(byAdding: .day, value: 1, to: date) else { continue }
                let desc = p.items.map { "• \($0.name)：\($0.progress)%" }.joined(separator: "\n")
                let prefix = p.emoji.isEmpty ? "" : "\(p.emoji) "
                emitEvent(
                    uid: "mu-project-\(stableUidHash(p.id))@mu-workbench",
                    summary: "[项目截止] \(prefix)\(p.title)",
                    dtStart: "DTSTART;VALUE=DATE:\(fmtDate(date))",
                    dtEnd: "DTEND;VALUE=DATE:\(fmtDate(nextDay))",
                    description: desc,
                    categories: "项目"
                )
                projectCount += 1
            }
        }

        emit("END:VCALENDAR")

        return ExportResult(
            icsContent = lines.joined(separator: crlf) + crlf,
            stats = ExportStats(
                courses: courseCount,
                todos: todoCount,
                exams: examCount,
                ucloud: ucloudCount,
                projects: projectCount
            )
        )
    }

    static func writeTempFile(
        state: WorkbenchState,
        timetable: TimetableData,
        builtinHolidays: [String: HolidayEntry],
        options: Options = Options()
    ) -> URL? {
        let res = generate(state: state, timetable: timetable, builtinHolidays: builtinHolidays, options: options)
        guard res.stats.total > 0 else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(suggestedFileName())
        do {
            try res.icsContent.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }
}
