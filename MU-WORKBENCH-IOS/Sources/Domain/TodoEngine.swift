import Foundation

enum TodoEngine {
    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        c.firstWeekday = 2
        return c
    }()

    static func todayKey() -> String {
        formatDate(Date())
    }

    static func parseDate(_ key: String) -> Date? {
        formatter.date(from: String(key.prefix(10)))
    }

    static func formatDate(_ date: Date) -> String {
        formatter.string(from: date)
    }

    static func daysBetween(_ from: Date, _ to: Date) -> Int {
        let d1 = calendar.startOfDay(for: from)
        let d2 = calendar.startOfDay(for: to)
        return calendar.dateComponents([.day], from: d1, to: d2).day ?? 0
    }

    static func holidayOf(dateKey: String, state: WorkbenchState, builtin: [String: HolidayEntry]) -> HolidayEntry? {
        if let m = state.holidayManual[dateKey] { return m }
        let year = String(dateKey.prefix(4))
        if let c = state.holidayCache[year]?[dateKey] { return c }
        return builtin[dateKey]
    }

    static func isWorkday(date: Date, state: WorkbenchState, builtin: [String: HolidayEntry]) -> Bool {
        let key = formatDate(date)
        if let h = holidayOf(dateKey: key, state: state, builtin: builtin) { return !h.off }
        let wd = calendar.component(.weekday, from: date) // 1=Sun, 7=Sat
        return wd != 1 && wd != 7
    }

    /// 0=周日, 1=周一 ... 6=周六
    static func jsDayOfWeek(_ date: Date) -> Int {
        calendar.component(.weekday, from: date) - 1
    }

    /// 1=周一 ... 7=周日
    static func isoWeekday(_ date: Date) -> Int {
        let w = calendar.component(.weekday, from: date) // 1=Sun..7=Sat
        return w == 1 ? 7 : w - 1
    }

    static func isSingleCompletion(_ type: TodoType) -> Bool {
        type == .once || type == .span
    }

    static func spanBounds(todo: TodoItem) -> (start: Date, end: Date)? {
        guard let start = parseDate(todo.date) else { return nil }
        let rawEnd = todo.endDate.isEmpty ? start : (parseDate(todo.endDate) ?? start)
        let end = daysBetween(start, rawEnd) < 0 ? start : rawEnd
        return (start, end)
    }

    static func spanShortCountdown(todo: TodoItem, today: Date = Date()) -> String {
        guard let (start, end) = spanBounds(todo: todo) else { return "" }
        let toStart = daysBetween(today, start)
        if toStart > 0 { return "\(toStart)天后起" }
        let toEnd = daysBetween(today, end)
        if toEnd == 0 { return "今日截止" }
        if toEnd == 1 { return "明日截止" }
        if toEnd > 1 { return "剩\(toEnd)天" }
        return "逾期\(-toEnd)天"
    }

    static func spanStatusLabel(todo: TodoItem, today: Date = Date()) -> String {
        guard let (start, end) = spanBounds(todo: todo) else { return "" }
        let sm = calendar.component(.month, from: start)
        let sd = calendar.component(.day, from: start)
        let em = calendar.component(.month, from: end)
        let ed = calendar.component(.day, from: end)
        let range = (sm == em && sd == ed) ? "\(sm)/\(sd)" : "\(sm)/\(sd)-\(em)/\(ed)"
        return "\(range) · \(spanShortCountdown(todo: todo, today: today))"
    }

    static func hitsOnDate(todo: TodoItem, dateKey: String, state: WorkbenchState, builtin: [String: HolidayEntry]) -> Bool {
        guard let date = parseDate(dateKey) else { return false }
        switch todo.type {
        case .once:
            let base = todo.postponedUntil.isEmpty ? todo.date : todo.postponedUntil
            return base == dateKey
        case .span:
            guard let (start, end) = spanBounds(todo: todo) else { return false }
            return daysBetween(start, date) >= 0 && daysBetween(date, end) >= 0
        case .daily:
            return true
        case .workday:
            return isWorkday(date: date, state: state, builtin: builtin)
        case .holiday:
            return !isWorkday(date: date, state: state, builtin: builtin)
        case .weekdays:
            return todo.weekdays.contains(jsDayOfWeek(date))
        case .monthlyDays:
            let dom = calendar.component(.day, from: date)
            return todo.monthDays.contains(dom)
        case .intervalDays:
            guard let start = parseDate(todo.date) else { return false }
            let diff = daysBetween(start, date)
            let step = max(1, todo.interval)
            return diff >= 0 && (diff % step == 0)
        }
    }

    static func isDoneOnDate(todo: TodoItem, dateKey: String) -> Bool {
        if isSingleCompletion(todo.type) { return !todo.doneDates.isEmpty }
        return todo.doneDates.contains(dateKey)
    }

    struct TodayOccurrence: Identifiable, Equatable {
        var id: String { todo.id }
        var todo: TodoItem
        var overdueDays: Int = 0
        var isDone: Bool = false
    }

    static func todayItems(state: WorkbenchState, builtin: [String: HolidayEntry], today: Date = Date()) -> [TodayOccurrence] {
        let tk = formatDate(today)
        var out: [TodayOccurrence] = []
        for t in state.todos {
            if t.type == .once {
                let rawDate = t.postponedUntil.isEmpty ? t.date : t.postponedUntil
                if let target = parseDate(rawDate) {
                    let diff = daysBetween(target, today)
                    let done = isDoneOnDate(todo: t, dateKey: tk)
                    if diff == 0 {
                        out.append(TodayOccurrence(todo: t, overdueDays: 0, isDone: done))
                    } else if diff > 0 && !done {
                        out.append(TodayOccurrence(todo: t, overdueDays: diff, isDone: false))
                    }
                }
            } else if t.type == .span {
                if let (start, end) = spanBounds(todo: t) {
                    let done = isDoneOnDate(todo: t, dateKey: tk)
                    let fromStart = daysBetween(start, today)
                    let toEnd = daysBetween(today, end)
                    if fromStart >= 0 && toEnd >= 0 {
                        if !done {
                            out.append(TodayOccurrence(todo: t, overdueDays: 0, isDone: false))
                        } else if t.doneDates.contains(tk) {
                            out.append(TodayOccurrence(todo: t, overdueDays: 0, isDone: true))
                        }
                    } else if toEnd < 0 && !done {
                        out.append(TodayOccurrence(todo: t, overdueDays: -toEnd, isDone: false))
                    }
                }
            } else if hitsOnDate(todo: t, dateKey: tk, state: state, builtin: builtin) {
                out.append(TodayOccurrence(todo: t, overdueDays: 0, isDone: isDoneOnDate(todo: t, dateKey: tk)))
            }
        }
        return out.sorted { a, b in
            if a.isDone != b.isDone { return !a.isDone && b.isDone }
            if a.overdueDays != b.overdueDays { return a.overdueDays > b.overdueDays }
            if a.todo.priority.sortOrder != b.todo.priority.sortOrder { return a.todo.priority.sortOrder < b.todo.priority.sortOrder }
            let at = a.todo.remindTime.isEmpty ? "99:99" : a.todo.remindTime
            let bt = b.todo.remindTime.isEmpty ? "99:99" : b.todo.remindTime
            return at < bt
        }
    }

    static func dayItems(dateKey: String, state: WorkbenchState, builtin: [String: HolidayEntry]) -> [TodayOccurrence] {
        state.todos
            .filter { hitsOnDate(todo: $0, dateKey: dateKey, state: state, builtin: builtin) }
            .map { TodayOccurrence(todo: $0, overdueDays: 0, isDone: isDoneOnDate(todo: $0, dateKey: dateKey)) }
            .sorted { a, b in
                if a.isDone != b.isDone { return !a.isDone && b.isDone }
                return a.todo.priority.sortOrder < b.todo.priority.sortOrder
            }
    }
}
