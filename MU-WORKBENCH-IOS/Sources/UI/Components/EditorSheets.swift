import SwiftUI

struct TodoEditorSheet: View {
    @ObservedObject var vm: WorkbenchViewModel
    let initial: TodoItem?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.muColors) private var colors

    @State private var title: String = ""
    @State private var type: TodoType = .once
    @State private var date: Date = Date()
    @State private var endDate: Date = Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()
    @State private var weekdays: Set<Int> = [1, 3, 5]
    @State private var monthDaysText: String = "1, 15"
    @State private var interval: Int = 2
    @State private var priority: TodoPriority = .mid
    @State private var tag: String = "学习"
    @State private var remindEnabled: Bool = false
    @State private var remindTime: Date = Date()
    @State private var note: String = ""
    @State private var subSteps: [SubStep] = []
    @State private var newStepText: String = ""

    private let tags = ["学习", "课程", "生活", "竞赛", "工作", "其他"]

    var body: some View {
        NavigationStack {
            Form {
                Section("基本信息") {
                    TextField("待办标题", text: $title)
                    Picker("优先级", selection: $priority) {
                        ForEach(TodoPriority.allCases) { p in
                            Text(p.label).tag(p)
                        }
                    }
                    .pickerStyle(.segmented)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(tags, id: \.self) { t in
                                MuTactileButton(action: { tag = t }) {
                                    MuChip(
                                        text: t,
                                        bgColor: tag == t ? colors.accent : colors.surface3,
                                        textColor: tag == t ? .white : colors.ink2
                                    )
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }

                Section("重复规则") {
                    Picker("类型", selection: $type) {
                        ForEach(TodoType.allCases) { t in
                            Text(t.label).tag(t)
                        }
                    }
                    Text(type.desc)
                        .font(.caption)
                        .foregroundColor(.secondary)

                    if type == .once || type == .intervalDays {
                        DatePicker(type == .once ? "日期" : "起始日期", selection: $date, displayedComponents: .date)
                    }
                    if type == .span {
                        DatePicker("开始日期", selection: $date, displayedComponents: .date)
                            .onChange(of: date) { newStart in
                                if endDate < newStart { endDate = newStart }
                            }
                        DatePicker("截止日期", selection: $endDate, in: date..., displayedComponents: .date)
                    }
                    if type == .intervalDays {
                        Stepper("每 \(interval) 天一次", value: $interval, in: 2...90)
                    }
                    if type == .weekdays {
                        HStack(spacing: 6) {
                            let names = [(1, "一"), (2, "二"), (3, "三"), (4, "四"), (5, "五"), (6, "六"), (0, "日")]
                            ForEach(names, id: \.0) { d, lbl in
                                let sel = weekdays.contains(d)
                                Button(lbl) {
                                    if sel { weekdays.remove(d) } else { weekdays.insert(d) }
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(sel ? colors.accent : .gray.opacity(0.3))
                            }
                        }
                    }
                    if type == .monthlyDays {
                        TextField("每月几号（逗号分隔，如 1,15,28）", text: $monthDaysText)
                            .keyboardType(.numbersAndPunctuation)
                    }
                }

                Section("提醒与备注") {
                    Toggle("开启定时提醒", isOn: $remindEnabled)
                    if remindEnabled {
                        DatePicker("提醒时间", selection: $remindTime, displayedComponents: .hourAndMinute)
                    }
                    TextField("备注（可选）", text: $note, axis: .vertical)
                        .lineLimit(2...4)
                }

                Section("子步骤") {
                    ForEach(subSteps) { s in
                        HStack {
                            Image(systemName: s.done ? "checkmark.circle.fill" : "circle")
                                .foregroundColor(s.done ? colors.ok : .secondary)
                            Text(s.text)
                        }
                    }
                    .onDelete { idx in subSteps.remove(atOffsets: idx) }

                    HStack {
                        TextField("添加子步骤", text: $newStepText)
                        Button("添加") {
                            let t = newStepText.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !t.isEmpty else { return }
                            subSteps.append(SubStep(id: UUID().uuidString, text: t))
                            newStepText = ""
                        }
                    }
                }
            }
            .navigationTitle(initial == nil ? "新建待办" : "编辑待办")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear(perform: loadInitial)
        }
    }

    private func loadInitial() {
        guard let it = initial else {
            date = TodoEngine.parseDate(vm.selectedDate) ?? Date()
            return
        }
        title = it.title
        type = it.type
        date = TodoEngine.parseDate(it.date) ?? Date()
        if let e = TodoEngine.parseDate(it.endDate), e >= date {
            endDate = e
        } else {
            endDate = Calendar.current.date(byAdding: .day, value: 7, to: date) ?? date
        }
        weekdays = Set(it.weekdays)
        monthDaysText = it.monthDays.map(String.init).joined(separator: ", ")
        interval = max(2, it.interval)
        priority = it.priority
        tag = it.tag
        note = it.note
        subSteps = it.subSteps
        if !it.remindTime.isEmpty {
            remindEnabled = true
            let parts = it.remindTime.split(separator: ":").compactMap { Int($0) }
            if parts.count == 2 {
                remindTime = Calendar.current.date(bySettingHour: parts[0], minute: parts[1], second: 0, of: Date()) ?? Date()
            }
        }
    }

    private func save() {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty else { return }
        let df = DateFormatter(); df.dateFormat = "HH:mm"
        let remindStr = remindEnabled ? df.string(from: remindTime) : ""
        let mDays = monthDaysText.split { $0 == "," || $0 == "，" || $0 == " " }
            .compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
            .filter { (1...31).contains($0) }

        var item = initial ?? TodoItem(id: "t_\(Int(Date().timeIntervalSince1970 * 1000))_\(Int.random(in: 100...999))", title: cleanTitle)
        item.title = cleanTitle
        item.type = type
        item.date = TodoEngine.formatDate(date)
        if type == .span {
            let finalEnd = endDate < date ? date : endDate
            item.endDate = TodoEngine.formatDate(finalEnd)
        } else {
            item.endDate = ""
        }
        item.weekdays = Array(weekdays).sorted()
        item.monthDays = mDays
        item.interval = interval
        item.priority = priority
        item.tag = tag
        item.remindTime = remindStr
        item.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        item.subSteps = subSteps
        vm.upsertTodo(item)
        dismiss()
    }
}

struct ProjectEditorSheet: View {
    @ObservedObject var vm: WorkbenchViewModel
    let initial: ProjectCard?
    @Environment(\.dismiss) private var dismiss

    @State private var title: String = ""
    @State private var emoji: String = "🎯"
    @State private var deadline: String = ""
    @State private var items: [SkillItem] = []
    @State private var newSkillName: String = ""

    private let emojis = ["🎯", "🚀", "📚", "💻", "🏆", "🧪", "🎨", "⚡️"]

    var body: some View {
        NavigationStack {
            Form {
                Section("项目卡片") {
                    TextField("项目名称（如：大创 / 期末复习）", text: $title)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(emojis, id: \.self) { e in
                                Button(e) { emoji = e }
                                    .font(.title2)
                                    .padding(6)
                                    .background(emoji == e ? Color.accentColor.opacity(0.2) : Color.clear)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                        }
                    }
                    TextField("截止日期（可选，如 2026-06-30）", text: $deadline)
                }

                Section("技能 / 里程碑") {
                    ForEach($items) { $sk in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(sk.name).font(.subheadline.bold())
                                Spacer()
                                Text("\(sk.progress)%").font(.caption.monospacedDigit())
                            }
                            Slider(value: Binding(
                                get: { Double(sk.progress) },
                                set: { sk.progress = Int($0) }
                            ), in: 0...100, step: 5)
                        }
                    }
                    .onDelete { idx in items.remove(atOffsets: idx) }

                    HStack {
                        TextField("新增阶段目标", text: $newSkillName)
                        Button("添加") {
                            let s = newSkillName.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !s.isEmpty else { return }
                            items.append(SkillItem(id: UUID().uuidString, name: s, progress: 0))
                            newSkillName = ""
                        }
                    }
                }
            }
            .navigationTitle(initial == nil ? "新建项目" : "编辑项目")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !t.isEmpty else { return }
                        var card = initial ?? ProjectCard(id: "p_\(Int(Date().timeIntervalSince1970 * 1000))", title: t)
                        card.title = t
                        card.emoji = emoji
                        card.deadline = deadline.trimmingCharacters(in: .whitespacesAndNewlines)
                        card.items = items
                        vm.upsertProject(card)
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                if let c = initial {
                    title = c.title
                    emoji = c.emoji
                    deadline = c.deadline
                    items = c.items
                }
            }
        }
    }
}
