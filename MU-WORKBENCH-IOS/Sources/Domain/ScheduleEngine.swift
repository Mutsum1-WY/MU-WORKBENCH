import Foundation

enum ScheduleEngine {
    enum ClassStatus { case past, live, upcoming }

    struct WeekStatus {
        var week: Int
        var totalWeeks: Int
        var inRange: Bool
        var daysBeforeStart: Int = 0
    }

    struct TodayClassInfo: Identifiable {
        var id: String { "\(item.name)_\(item.start)_\(item.end)_\(room)" }
        var item: CourseScheduleItem
        var startTime: String
        var endTime: String
        var room: String
        var teacherShort: String
        var status: ClassStatus
        var remainingProgress: Double
        var hintText: String
    }

    struct NextCourseHint {
        var date: Date
        var weekday: Int
        var startTime: String
        var courseName: String
        var room: String
        var inDays: Int
    }

    static let wdNames = ["周一", "周二", "周三", "周四", "周五", "周六", "周日"]

    static func weekStatus(_ data: TimetableData, today: Date = Date()) -> WeekStatus {
        let total = max(1, data.totalWeeks)
        guard let start = TodoEngine.parseDate(data.startMonday) else {
            return WeekStatus(week: 1, totalWeeks: total, inRange: false, daysBeforeStart: 0)
        }
        let days = TodoEngine.daysBetween(start, today)
        if days < 0 { return WeekStatus(week: 0, totalWeeks: total, inRange: false, daysBeforeStart: -days) }
        let week = (days / 7) + 1
        return WeekStatus(week: week, totalWeeks: total, inRange: (1...total).contains(week), daysBeforeStart: 0)
    }

    static func currentWeek(_ data: TimetableData, today: Date = Date()) -> Int {
        let st = weekStatus(data, today: today)
        return min(max(1, st.week), st.totalWeeks)
    }

    static func weekHit(spec: String, week: Int) -> Bool {
        let trimmed = spec.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return false }
        let odd = trimmed.range(of: #"[（(]\s*单\s*[)）]|单周"#, options: .regularExpression) != nil
        let even = trimmed.range(of: #"[（(]\s*双\s*[)）]|双周"#, options: .regularExpression) != nil
        let clean = trimmed.replacingOccurrences(of: #"[（(].*?[)）]"#, with: "", options: .regularExpression)
        var hit = false
        for raw in clean.split(separator: ",") {
            let p = raw.trimmingCharacters(in: .whitespaces)
            if p.isEmpty { continue }
            let parts = p.split(separator: "-").map { $0.trimmingCharacters(in: .whitespaces) }
            if parts.count == 2, let a = Int(parts[0]), let b = Int(parts[1]) {
                if (min(a, b)...max(a, b)).contains(week) { hit = true; break }
            } else if Int(p) == week {
                hit = true; break
            }
        }
        if !hit { return false }
        if odd { return week % 2 == 1 }
        if even { return week % 2 == 0 }
        return true
    }

    static func courseActiveInWeek(_ item: CourseScheduleItem, week: Int) -> Bool {
        if weekHit(spec: item.weeks, week: week) { return true }
        return item.segments.contains { weekHit(spec: $0.weeks, week: week) }
    }

    static func roomForWeek(_ item: CourseScheduleItem, week: Int) -> String {
        for sg in item.segments where weekHit(spec: sg.weeks, week: week) {
            return sg.room
        }
        if let first = item.segments.first?.room, !first.isEmpty { return first }
        return item.room
    }

    static func formatTeacherShort(_ raw: String) -> String {
        let arr = raw.split(whereSeparator: { $0 == "," || $0 == "，" })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        if arr.count <= 2 { return arr.joined(separator: "、") }
        return "\(arr[0]) 等 \(arr.count) 人"
    }

    static func periodSpan(_ data: TimetableData, start: Int, end: Int) -> (String, String) {
        let a = data.periods.first { $0.no == start }?.time ?? ""
        let b = data.periods.first { $0.no == end }?.time ?? ""
        let s = a.split(separator: "-").first.map(String.init) ?? ""
        let bParts = b.split(separator: "-").map(String.init)
        let e = bParts.count > 1 ? bParts[1] : (bParts.first ?? "")
        return (s, e)
    }

    private static func minOf(_ hhmm: String) -> Int? {
        let p = hhmm.split(separator: ":")
        guard p.count == 2, let h = Int(p[0]), let m = Int(p[1]) else { return nil }
        return h * 60 + m
    }

    private static func formatDurMin(_ min: Int) -> String {
        if min <= 0 { return "不到 1 分" }
        let h = min / 60
        let m = min % 60
        if h > 0 && m > 0 { return "\(h) 小时 \(m) 分" }
        if h > 0 { return "\(h) 小时" }
        return "\(m) 分"
    }

    static func classesForDay(_ data: TimetableData, week: Int, weekday: Int, now: Date = Date()) -> [TodayClassInfo] {
        let comps = TodoEngine.calendar.dateComponents([.hour, .minute, .second], from: now)
        let nowSec = (comps.hour ?? 0) * 3600 + (comps.minute ?? 0) * 60 + (comps.second ?? 0)
        return data.courses
            .filter { $0.weekdays.contains(weekday) && courseActiveInWeek($0, week: week) }
            .sorted { a, b in
                if a.start != b.start { return a.start < b.start }
                return a.name < b.name
            }
            .map { c in
                let (sStr, eStr) = periodSpan(data, start: c.start, end: c.end)
                let sSec = (minOf(sStr) ?? 0) * 60
                let eSec = (minOf(eStr) ?? 0) * 60
                let room = roomForWeek(c, week: week)
                let tShort = formatTeacherShort(c.teacher)
                if nowSec >= eSec {
                    return TodayClassInfo(item: c, startTime: sStr, endTime: eStr, room: room, teacherShort: tShort, status: .past, remainingProgress: 0, hintText: "已下课")
                } else if nowSec >= sSec && nowSec < eSec {
                    let total = max(1, eSec - sSec)
                    let left = eSec - nowSec
                    let rem = min(max(0, Double(left) / Double(total)), 1)
                    let lm = (left + 59) / 60
                    return TodayClassInfo(item: c, startTime: sStr, endTime: eStr, room: room, teacherShort: tShort, status: .live, remainingProgress: rem, hintText: "还剩 \(formatDurMin(lm))")
                } else {
                    let waitMin = ((sSec - nowSec) + 59) / 60
                    return TodayClassInfo(item: c, startTime: sStr, endTime: eStr, room: room, teacherShort: tShort, status: .upcoming, remainingProgress: 1, hintText: "距上课 \(formatDurMin(waitMin))")
                }
            }
    }

    static func nextCourseWithin14Days(_ data: TimetableData, today: Date = Date(), now: Date = Date()) -> NextCourseHint? {
        let comps = TodoEngine.calendar.dateComponents([.hour, .minute], from: now)
        let nowMin = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
        for d in 0...14 {
            guard let day = TodoEngine.calendar.date(byAdding: .day, value: d, to: today) else { continue }
            let ws = weekStatus(data, today: day)
            if !ws.inRange { continue }
            let wd = TodoEngine.isoWeekday(day)
            let dayCls = classesForDay(data, week: ws.week, weekday: wd, now: now)
            for c in dayCls {
                guard let sMin = minOf(c.startTime) else { continue }
                if d == 0 && sMin <= nowMin { continue }
                return NextCourseHint(date: day, weekday: wd, startTime: c.startTime, courseName: c.item.name, room: c.room, inDays: d)
            }
        }
        return nullHint()
    }

    private static func nullHint() -> NextCourseHint? { nil }
}
