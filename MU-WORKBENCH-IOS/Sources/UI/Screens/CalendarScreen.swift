import SwiftUI

struct CalendarScreen: View {
    @ObservedObject var vm: WorkbenchViewModel
    @Environment(\.muColors) private var mu
    @State private var showIcsExport: Bool = false

    private let weekdayHeaders = ["一", "二", "三", "四", "五", "六", "日"]

    var body: some View {
        let cal = Calendar(identifier: .gregorian)
        let comps = cal.dateComponents([.year, .month], from: vm.calMonth)
        let monthTitle = String(format: "%d 年 %d 月", comps.year ?? 2026, comps.month ?? 1)
        let cells = monthCells(for: vm.calMonth)
        let dayItems = TodoEngine.dayItems(dateKey: vm.selectedDate, state: vm.state, builtin: vm.builtinHolidays)
        let selDateObj = TodoEngine.parseDate(vm.selectedDate) ?? Date()
        let selHoliday = TodoEngine.holidayOf(dateKey: vm.selectedDate, state: vm.state, builtin: vm.builtinHolidays)
        let isWorkday = TodoEngine.isWorkday(date: selDateObj, state: vm.state, builtin: vm.builtinHolidays)
        let td = vm.effectiveTimetable()
        let ws = ScheduleEngine.weekStatus(td, today: selDateObj)
        let wsLabel = ws.daysBeforeStart > 0 ? "距开学 \(ws.daysBeforeStart) 天" : (ws.inRange ? "第 \(ws.week) 周" : "假期中")
        let selClasses = ScheduleEngine.classesForDay(td, week: ws.week, weekday: TodoEngine.isoWeekday(selDateObj), now: selDateObj)

        ScrollView {
            VStack(spacing: 12) {
                MuCard {
                    VStack(spacing: 10) {
                        HStack {
                            MuTactileButton(action: { shiftMonth(-1) }) {
                                Image(systemName: "chevron.left").padding(8)
                            }
                            Spacer()
                            Text(monthTitle)
                                .font(.system(size: 16, weight: .black))
                                .foregroundColor(mu.ink)
                            Spacer()
                            MuTactileButton(action: { vm.calMonth = Date(); vm.selectedDate = TodoEngine.todayKey() }) {
                                Text("今天")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(mu.accent)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(mu.accentSoft)
                                    .clipShape(Capsule())
                            }
                            MuTactileButton(action: { shiftMonth(1) }) {
                                Image(systemName: "chevron.right").padding(8)
                            }
                        }

                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 6) {
                            ForEach(weekdayHeaders, id: \.self) { h in
                                Text(h)
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(mu.ink3)
                                    .frame(maxWidth: .infinity)
                            }

                            ForEach(cells.indices, id: \.self) { idx in
                                if let date = cells[idx] {
                                    let dk = TodoEngine.formatDate(date)
                                    let isSel = dk == vm.selectedDate
                                    let isToday = dk == TodoEngine.todayKey()
                                    let h = TodoEngine.holidayOf(dateKey: dk, state: vm.state, builtin: vm.builtinHolidays)
                                    let hasTodos = !TodoEngine.dayItems(dateKey: dk, state: vm.state, builtin: vm.builtinHolidays).isEmpty

                                    MuTactileButton(action: { vm.selectedDate = dk }) {
                                        VStack(spacing: 2) {
                                            Text("\(cal.component(.day, from: date))")
                                                .font(.system(size: 13, weight: isSel || isToday ? .black : .medium))
                                                .foregroundColor(isSel ? .white : (isToday ? mu.accent : mu.ink))
                                            if let h {
                                                Text(h.off ? "休" : "班")
                                                    .font(.system(size: 9, weight: .bold))
                                                    .foregroundColor(isSel ? .white.opacity(0.9) : (h.off ? mu.ok : mu.warn))
                                            } else if hasTodos {
                                                Circle()
                                                    .fill(isSel ? Color.white : mu.accent)
                                                    .frame(width: 4, height: 4)
                                            } else {
                                                Spacer().frame(height: 4)
                                            }
                                        }
                                        .frame(maxWidth: .infinity, minHeight: 40)
                                        .background(isSel ? mu.accent : (isToday ? mu.accentSoft : Color.clear))
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                    }
                                } else {
                                    Color.clear.frame(height: 40)
                                }
                            }
                        }
                    }
                }

                // Selected day summary + manual holiday override
                MuCard {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(vm.selectedDate)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(mu.ink)
                            Text("\(selHoliday?.name.isEmpty == false ? "\(selHoliday!.name) · " : "")\(isWorkday ? "工作日" : "休息日") · \(wsLabel)")
                                .font(.system(size: 12))
                                .foregroundColor(mu.ink2)
                        }
                        Spacer()
                        Menu("调休标记") {
                            Button("设为休息日") { vm.toggleManualHoliday(dateKey: vm.selectedDate, off: true) }
                            Button("设为补班工作日") { vm.toggleManualHoliday(dateKey: vm.selectedDate, off: false) }
                            Button("恢复默认") { vm.toggleManualHoliday(dateKey: vm.selectedDate, off: nil) }
                        }
                        .font(.system(size: 12, weight: .semibold))
                    }
                }

                MuCard {
                    HStack(spacing: 10) {
                        Image(systemName: "calendar.badge.plus")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundColor(mu.accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("导出标准日历 (.ics)")
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundColor(mu.ink)
                            Text("含课表、待办、考试、云邮与项目截止")
                                .font(.system(size: 11))
                                .foregroundColor(mu.ink2)
                        }
                        Spacer()
                        MuTactileButton(action: { showIcsExport = true }) {
                            Text("导出")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(mu.accent)
                                .clipShape(Capsule())
                        }
                    }
                }

                if !selClasses.isEmpty {
                    MuSectionHeader(title: "当日课程", badge: "\(selClasses.count) 节")
                    ForEach(selClasses) { c in
                        MuCard {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(c.item.name).font(.system(size: 14, weight: .bold)).foregroundColor(mu.ink)
                                    Text("\(c.startTime)-\(c.endTime) · \(c.room)").font(.system(size: 11)).foregroundColor(mu.ink2)
                                }
                                Spacer()
                                MuChip(text: "第\(c.item.start)-\(c.item.end)节", bgColor: mu.accentSoft, textColor: mu.accent)
                            }
                        }
                    }
                }

                HStack {
                    MuSectionHeader(title: "当日待办", badge: "\(dayItems.count) 项")
                    Spacer()
                    MuTactileButton(action: {
                        vm.editingTodo = nil
                        vm.showTodoEditor = true
                    }) {
                        Label("添加", systemImage: "plus")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(mu.accent)
                    }
                }

                if dayItems.isEmpty {
                    MuCard {
                        Text("当日暂无待办")
                            .font(.system(size: 13))
                            .foregroundColor(mu.ink2)
                    }
                } else {
                    ForEach(Array(dayItems.enumerated()), id: \.element.todo.id) { idx, entry in
                        TodoCardRow(
                            todo: entry.todo,
                            isDone: entry.isDone,
                            overdueDays: entry.overdueDays,
                            index: idx,
                            onToggleDone: { vm.toggleTodo(entry.todo, on: vm.selectedDate) },
                            onToggleSubStep: { sid in vm.toggleSubStep(todoId: entry.todo.id, stepId: sid) },
                            onEdit: { vm.editingTodo = entry.todo; vm.showTodoEditor = true },
                            onPostpone: { vm.postponeTodo(entry.todo) },
                            onDelete: { vm.deleteTodo(entry.todo) }
                        )
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
        .sheet(isPresented: $showIcsExport) {
            IcsExportSheet(vm: vm)
        }
    }

    private func shiftMonth(_ delta: Int) {
        if let next = Calendar(identifier: .gregorian).date(byAdding: .month, value: delta, to: vm.calMonth) {
            vm.calMonth = next
        }
    }

    private func monthCells(for monthDate: Date) -> [Date?] {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        let comps = cal.dateComponents([.year, .month], from: monthDate)
        guard let first = cal.date(from: comps),
              let range = cal.range(of: .day, in: .month, for: first) else { return [] }
        let leading = TodoEngine.isoWeekday(first) - 1
        var result: [Date?] = Array(repeating: nil, count: leading)
        for day in range {
            if let d = cal.date(byAdding: .day, value: day - 1, to: first) {
                result.append(d)
            }
        }
        return result
    }
}
