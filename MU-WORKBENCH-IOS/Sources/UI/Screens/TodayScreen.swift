import SwiftUI

struct TodayScreen: View {
    @ObservedObject var vm: WorkbenchViewModel
    @Environment(\.muColors) private var mu
    @State private var showIgnoredUcloud: Bool = false
    @State private var pendingIgnoreItem: UcloudTodoItem? = nil

    var body: some View {
        let todayKey = TodoEngine.todayKey()
        let items = TodoEngine.todayItems(state: vm.state, builtin: vm.builtinHolidays)
        let doneCount = items.filter { $0.isDone }.count
        let totalCount = items.count
        let pct = totalCount > 0 ? Int((Double(doneCount) / Double(totalCount)) * 100) : 0
        let td = vm.effectiveTimetable()
        let ws = ScheduleEngine.weekStatus(td)
        let wsLabel = ws.daysBeforeStart > 0 ? "距开学 \(ws.daysBeforeStart) 天" : (ws.inRange ? "第 \(ws.week)/\(ws.totalWeeks) 周" : "假期中")
        let todayClasses = ScheduleEngine.classesForDay(td, week: ws.week, weekday: TodoEngine.isoWeekday(vm.clockNow), now: vm.clockNow)
        let ignoredUcCount = vm.state.ucloud.items.filter { vm.state.ucloud.ignored.contains($0.id) }.count
        let ucUndone = vm.state.ucloud.items.filter {
            !vm.state.ucloud.ignored.contains($0.id) && !vm.state.ucloud.done.contains($0.id)
        }

        ScrollView {
            VStack(spacing: 12) {
                if let info = vm.updateInfo {
                    updateBanner(info)
                }

                heroCard(doneCount: doneCount, totalCount: totalCount, pct: pct, weekLabel: wsLabel, todayClassesCount: todayClasses.count, ucCount: ucUndone.count)

                // Quick actions row
                HStack(spacing: 8) {
                    MuTactileButton(action: {
                        vm.editingTodo = nil
                        vm.showTodoEditor = true
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: "plus.circle.fill")
                            Text("新建待办")
                        }
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(mu.accent)
                        .clipShape(RoundedRectangle(cornerRadius: mu.cardRadius))
                    }

                    MuTactileButton(action: {
                        vm.qrResult = nil
                        vm.showQrScanner = true
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: "qrcode.viewfinder")
                            Text("云邮签到")
                        }
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(mu.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(mu.surface1)
                        .overlay(RoundedRectangle(cornerRadius: mu.cardRadius).stroke(mu.line, lineWidth: max(1, mu.cardBorderWidth)))
                        .clipShape(RoundedRectangle(cornerRadius: mu.cardRadius))
                    }
                }

                // Today's Classes
                MuSectionHeader(
                    title: "今日课表",
                    badge: ws.inRange ? "第 \(ws.week) 周 · \(todayClasses.count) 节" : wsLabel
                )

                if todayClasses.isEmpty {
                    MuCard {
                        HStack {
                            Image(systemName: "sparkles")
                                .foregroundColor(mu.accent)
                            Text(ws.inRange ? "今天没有排课，自由支配时间！" : wsLabel)
                                .font(.system(size: 13))
                                .foregroundColor(mu.ink2)
                            Spacer()
                        }
                    }
                } else {
                    ForEach(todayClasses) { cls in
                        classRow(cls)
                    }
                }

                // Ucloud Undone
                if vm.state.ucloud.on {
                    HStack(spacing: 8) {
                        MuSectionHeader(title: "云邮待办", badge: "\(ucUndone.count) 项")
                        Spacer()
                        if ignoredUcCount > 0 || !vm.state.ucloud.id.isEmpty {
                            MuTactileButton(action: { showIgnoredUcloud = true }) {
                                Text(ignoredUcCount > 0 ? "忽略的作业(\(ignoredUcCount))" : "忽略的作业")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(ignoredUcCount > 0 ? mu.accent : mu.ink3)
                            }
                        }
                        MuTactileButton(action: { Task { await vm.syncUcloud() } }) {
                            HStack(spacing: 4) {
                                if vm.ucBusy { ProgressView().scaleEffect(0.7) }
                                else { Image(systemName: "arrow.clockwise") }
                                Text("同步")
                            }
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(mu.accent)
                        }
                    }

                    if ucUndone.isEmpty {
                        MuCard {
                            if ignoredUcCount > 0 {
                                Button("当前云邮待办均已忽略（\(ignoredUcCount) 项），点此查看或复原") {
                                    showIgnoredUcloud = true
                                }
                                .font(.system(size: 13))
                                .foregroundColor(mu.accent)
                            } else {
                                Text(vm.state.ucloud.id.isEmpty ? "前往右上角设置绑定云邮账号，自动同步课程作业与测验" : "云邮暂无未完成作业")
                                    .font(.system(size: 13))
                                    .foregroundColor(mu.ink2)
                            }
                        }
                    } else {
                        ForEach(ucUndone) { item in
                            ucloudRow(item)
                        }
                    }
                }

                // Today's Todos
                MuSectionHeader(title: "今日待办", badge: "\(doneCount)/\(totalCount)")

                if items.isEmpty {
                    MuCard {
                        VStack(spacing: 6) {
                            Text("今天还没有待办事项")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(mu.ink)
                            Text("点击上方「新建待办」开始规划今天")
                                .font(.system(size: 12))
                                .foregroundColor(mu.ink2)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                    }
                } else {
                    ForEach(Array(items.enumerated()), id: \.element.todo.id) { idx, entry in
                        TodoCardRow(
                            todo: entry.todo,
                            isDone: entry.isDone,
                            overdueDays: entry.overdueDays,
                            index: idx,
                            onToggleDone: { vm.toggleTodo(entry.todo, on: todayKey) },
                            onToggleSubStep: { stepId in vm.toggleSubStep(todoId: entry.todo.id, stepId: stepId) },
                            onEdit: {
                                vm.editingTodo = entry.todo
                                vm.showTodoEditor = true
                            },
                            onPostpone: { vm.postponeTodo(entry.todo) },
                            onDelete: { vm.deleteTodo(entry.todo) }
                        )
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
        .sheet(item: $vm.selectedUcTodo) { item in
            ucloudDetailSheet(item)
        }
        .sheet(isPresented: $showIgnoredUcloud) {
            IgnoredUcloudSheet(vm: vm)
        }
        .alert(
            "忽略该云邮作业？",
            isPresented: Binding(
                get: { pendingIgnoreItem != nil },
                set: { if !$0 { pendingIgnoreItem = nil } }
            ),
            presenting: pendingIgnoreItem
        ) { target in
            Button("取消", role: .cancel) { pendingIgnoreItem = nil }
            Button("确认忽略", role: .destructive) {
                vm.ignoreUcloudTodo(target.id)
                if vm.selectedUcTodo?.id == target.id {
                    vm.selectedUcTodo = nil
                }
                pendingIgnoreItem = nil
            }
        } message: { target in
            Text("确定忽略「\(target.title)」吗？\n忽略后将不再在首页和导出日历中显示，可随时在「忽略的作业」中复原。")
        }
    }

    private func updateBanner(_ info: AppUpdater.ReleaseInfo) -> some View {
        MuCard(backgroundColor: mu.accentSoft, borderColor: mu.accent) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("发现新版本 v\(info.versionName)")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(mu.ink)
                    Text("点击前往 GitHub Release 下载最新安装包")
                        .font(.system(size: 11))
                        .foregroundColor(mu.ink2)
                }
                Spacer()
                if let u = URL(string: info.htmlUrl) ?? URL(string: AppUpdater.releasesPageURL) {
                    Link("去下载", destination: u)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(mu.accent)
                        .clipShape(Capsule())
                }
            }
        }
    }

    @ViewBuilder
    private func heroCard(doneCount: Int, totalCount: Int, pct: Int, weekLabel: String, todayClassesCount: Int, ucCount: Int) -> some View {
        let timeStr: String = {
            let df = DateFormatter(); df.dateFormat = "HH:mm"
            return df.string(from: vm.clockNow)
        }()
        let dateStr: String = {
            let df = DateFormatter(); df.locale = Locale(identifier: "zh_CN"); df.dateFormat = "M月d日 EEEE"
            return df.string(from: vm.clockNow)
        }()

        switch mu.style {
        case .bento:
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    MuCard(backgroundColor: mu.accent, borderColor: .clear) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(timeStr)
                                .font(.system(size: 32, weight: .black, design: .rounded))
                                .foregroundColor(.white)
                            Text("\(dateStr) · \(weekLabel)")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.white.opacity(0.9))
                        }
                    }
                    MuCard {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("完成率 \(pct)%")
                                .font(.system(size: 16, weight: .black))
                                .foregroundColor(mu.ink)
                            Text("待办 \(doneCount)/\(totalCount)\n课程 \(todayClassesCount) · 云邮 \(ucCount)")
                                .font(.system(size: 11))
                                .foregroundColor(mu.ink2)
                        }
                    }
                }
            }
        case .construct:
            MuCard(backgroundColor: mu.surface1, borderColor: mu.line, padding: 0, showCornerAccent: false) {
                VStack(spacing: 0) {
                    HStack(spacing: 8) {
                        Rectangle().fill(mu.accent).frame(width: 10, height: 10)
                        Text("CONSTRUCT // 今日工作台")
                            .font(.system(size: 11, weight: .black))
                            .tracking(1.4)
                            .foregroundColor(mu.chromeInk)
                        Spacer()
                        Text("\(pct)%")
                            .font(.system(size: 11, weight: .black))
                            .foregroundColor(Color(hex: 0x111111))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(mu.accent2)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(mu.chrome)

                    HStack(spacing: 0) {
                        Rectangle().fill(mu.accent).frame(width: 6)
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(dateStr.uppercased())
                                    .font(.system(size: 11, weight: .black))
                                    .foregroundColor(mu.ink2)
                                Text(timeStr)
                                    .font(mu.numFont(36, weight: .black))
                                    .foregroundColor(mu.ink)
                                Text("\(weekLabel) · 课程 \(todayClassesCount) · 云邮 \(ucCount)")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(mu.ink2)
                            }
                            Spacer()
                            VStack(spacing: 2) {
                                Text("\(doneCount)/\(totalCount)")
                                    .font(.system(size: 20, weight: .black))
                                    .foregroundColor(mu.paper)
                                Text("DONE")
                                    .font(.system(size: 9.5, weight: .black))
                                    .tracking(1)
                                    .foregroundColor(mu.accent2)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(mu.ink)
                            .background(Rectangle().fill(mu.accent).offset(x: 3, y: 3))
                        }
                        .padding(14)
                    }
                }
            }
        case .brutal:
            MuCard(backgroundColor: mu.accent2, borderColor: mu.ink) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(dateStr.uppercased())
                            .font(.system(size: 11, weight: .black))
                            .foregroundColor(mu.ink)
                        Text(timeStr)
                            .font(mu.numFont(38, weight: .black))
                            .foregroundColor(mu.ink)
                        Text("\(weekLabel) · 课程 \(todayClassesCount) · 云邮 \(ucCount)")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(mu.ink)
                    }
                    Spacer()
                    VStack {
                        Text("\(pct)%")
                            .font(.system(size: 28, weight: .black))
                            .foregroundColor(.white)
                        Text("\(doneCount)/\(totalCount)")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .padding(12)
                    .background(mu.ink)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
        case .minimal:
            MuCard {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(dateStr)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(mu.ink2)
                        Text(timeStr)
                            .font(mu.numFont(40, weight: .thin))
                            .foregroundColor(mu.ink)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(weekLabel)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(mu.ink)
                        Text("待办 \(doneCount)/\(totalCount) · 课 \(todayClassesCount) · 云邮 \(ucCount)")
                            .font(.system(size: 11))
                            .foregroundColor(mu.ink3)
                    }
                }
            }
        default:
            MuCard(
                backgroundColor: mu.skin == .p5r ? mu.chrome : (mu.skin == .p3r ? mu.p3Deep : mu.surface1),
                borderColor: mu.skin == .p5r ? mu.ink : nil
            ) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(dateStr)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(mu.skin == .ios ? mu.ink2 : .white.opacity(0.8))
                        Text(timeStr)
                            .font(mu.numFont(36, weight: .black))
                            .foregroundColor(mu.skin == .ios ? mu.ink : .white)
                        Text("\(weekLabel) · 课程 \(todayClassesCount) 节 · 云邮 \(ucCount)")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(mu.skin == .ios ? mu.ink2 : (mu.skin == .p3r ? mu.p3Cyan : mu.accent2))
                    }
                    Spacer()
                    VStack(spacing: 4) {
                        Text("\(pct)%")
                            .font(.system(size: 24, weight: .black))
                            .foregroundColor(mu.skin == .ios ? mu.accent : .white)
                        Text("\(doneCount)/\(totalCount)")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(mu.skin == .ios ? mu.ink2 : .white.opacity(0.75))
                    }
                    .padding(10)
                    .background((mu.skin == .ios ? mu.accent : Color.white).opacity(0.14))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
        }
    }

    private func classRow(_ cls: ScheduleEngine.TodayClassInfo) -> some View {
        MuCard(
            borderColor: cls.status == .live ? mu.accent : nil
        ) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(cls.item.name)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(mu.ink)
                    Spacer()
                    if cls.status == .live {
                        MuChip(text: "进行中", bgColor: mu.accent, textColor: .white)
                    } else if cls.status == .upcoming {
                        MuChip(text: "第\(cls.item.start)-\(cls.item.end)节", bgColor: mu.accentSoft, textColor: mu.accent)
                    } else {
                        MuChip(text: "已结束", bgColor: mu.surface3, textColor: mu.ink3)
                    }
                }
                HStack(spacing: 10) {
                    Label("\(cls.startTime)-\(cls.endTime)", systemImage: "clock")
                    if !cls.room.isEmpty {
                        Label(cls.room, systemImage: "mappin.and.ellipse")
                    }
                    if !cls.teacherShort.isEmpty {
                        Label(cls.teacherShort, systemImage: "person")
                    }
                }
                .font(.system(size: 11))
                .foregroundColor(mu.ink2)

                if cls.status == .live {
                    ProgressView(value: cls.remainingProgress)
                        .tint(mu.accent)
                }
            }
        }
    }

    private func ucloudRow(_ item: UcloudTodoItem) -> some View {
        MuCard {
            HStack(spacing: 10) {
                MuTactileButton(action: { vm.toggleUcloudDone(item.id) }) {
                    Image(systemName: "circle")
                        .font(.system(size: 20))
                        .foregroundColor(mu.accent)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(mu.ink)
                        .lineLimit(2)
                    HStack(spacing: 6) {
                        if !item.siteName.isEmpty {
                            Text(item.siteName)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(mu.accent)
                        }
                        if !item.endTime.isEmpty {
                            Text("截止 \(item.endTime)")
                                .font(.system(size: 11))
                                .foregroundColor(mu.ink2)
                        }
                    }
                }
                Spacer()
                MuTactileButton(action: { pendingIgnoreItem = item }) {
                    Text("忽略")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(mu.danger)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 4)
                }
                MuTactileButton(action: { Task { await vm.loadUcloudDetail(for: item) } }) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(mu.ink3)
                        .padding(6)
                }
            }
        }
    }

    private func ucloudDetailSheet(_ item: UcloudTodoItem) -> some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(item.title).font(.title3.bold())
                    if !item.siteName.isEmpty {
                        Label(item.siteName, systemImage: "book.closed")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    if !item.endTime.isEmpty {
                        Label("截止时间：\(item.endTime)", systemImage: "calendar.badge.clock")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    Divider()
                    if vm.ucDetailLoadingId == item.id {
                        ProgressView("加载作业详情...")
                    } else if let d = vm.state.ucloud.details[item.id] {
                        if !d.chapter.isEmpty {
                            Text("章节：\(d.chapter)").font(.caption).foregroundColor(.secondary)
                        }
                        if d.fullMark > 0 {
                            Text("满分：\(Int(d.fullMark))").font(.caption).foregroundColor(.secondary)
                        }
                        Text(d.content.isEmpty ? "暂无正文说明" : d.content)
                            .font(.body)
                    }
                }
                .padding()
            }
            .navigationTitle("云邮任务详情")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("忽略", role: .destructive) {
                        pendingIgnoreItem = item
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("关闭") { vm.selectedUcTodo = nil }
                }
            }
        }
    }
}
