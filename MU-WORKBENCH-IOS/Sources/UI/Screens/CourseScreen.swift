import SwiftUI

struct CourseScreen: View {
    @ObservedObject var vm: WorkbenchViewModel
    @Environment(\.muColors) private var mu

    @State private var selectedWeekday: Int = TodoEngine.isoWeekday(Date())
    @State private var bonusCatFilter: String = "全部"

    var body: some View {
        VStack(spacing: 0) {
            MuSegmentedRow(
                items: CourseSub.allCases.map { ($0, $0.label) },
                selected: vm.courseSub,
                onSelect: { vm.courseSub = $0 }
            )
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 6)

            ScrollView {
                VStack(spacing: 12) {
                    switch vm.courseSub {
                    case .course:
                        timetableTab
                    case .byrdocs:
                        byrDocsTab
                    case .bonus:
                        bonusTab
                    case .hw:
                        hwTab
                    case .zz:
                        zzTab
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
            }
        }
    }

    // MARK: - 1. 课表
    private var timetableTab: some View {
        let td = vm.effectiveTimetable()
        let maxW = max(1, td.totalWeeks)
        let dayClasses = ScheduleEngine.classesForDay(td, week: vm.kbViewWeek, weekday: selectedWeekday)

        return VStack(spacing: 12) {
            MuCard {
                VStack(spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(td.semesterLabel.isEmpty ? "学期课表" : td.semesterLabel)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(mu.ink)
                            Text("开学周一：\(td.startMonday) · \(td.courses.count) 门课")
                                .font(.system(size: 11))
                                .foregroundColor(mu.ink2)
                        }
                        Spacer()
                        HStack(spacing: 6) {
                            MuTactileButton(action: { if vm.kbViewWeek > 1 { vm.kbViewWeek -= 1 } }) {
                                Image(systemName: "chevron.left").padding(6)
                            }
                            Text("第 \(vm.kbViewWeek) 周")
                                .font(.system(size: 13, weight: .black))
                                .foregroundColor(mu.accent)
                            MuTactileButton(action: { if vm.kbViewWeek < maxW { vm.kbViewWeek += 1 } }) {
                                Image(systemName: "chevron.right").padding(6)
                            }
                        }
                    }

                    HStack(spacing: 4) {
                        let wds = [(1, "一"), (2, "二"), (3, "三"), (4, "四"), (5, "五"), (6, "六"), (7, "日")]
                        ForEach(wds, id: \.0) { wd, lbl in
                            let isSel = selectedWeekday == wd
                            MuTactileButton(action: { selectedWeekday = wd }) {
                                Text("周\(lbl)")
                                    .font(.system(size: 12, weight: isSel ? .black : .medium))
                                    .foregroundColor(isSel ? .white : mu.ink2)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 6)
                                    .background(isSel ? mu.accent : mu.surface3)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                        }
                    }
                }
            }

            if dayClasses.isEmpty {
                MuCard {
                    Text("本周这一天没有课程安排")
                        .font(.system(size: 13))
                        .foregroundColor(mu.ink2)
                }
            } else {
                ForEach(dayClasses.indices, id: \.self) { i in
                    let c = dayClasses[i]
                    MuCard {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(c.item.name)
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(mu.ink)
                                Spacer()
                                MuChip(text: "第\(c.item.start)-\(c.item.end)节", bgColor: mu.accentSoft, textColor: mu.accent)
                            }
                            HStack(spacing: 10) {
                                Label(c.timeRange, systemImage: "clock")
                                if !c.room.isEmpty { Label(c.room, systemImage: "mappin") }
                                if !c.item.teacher.isEmpty { Label(c.item.teacher, systemImage: "person") }
                            }
                            .font(.system(size: 11))
                            .foregroundColor(mu.ink2)
                            Text("周次：\(c.item.weeks)")
                                .font(.system(size: 11))
                                .foregroundColor(mu.ink3)
                        }
                    }
                }
            }
        }
    }

    // MARK: - 2. 找资料 (BYR Docs)
    private var byrDocsTab: some View {
        VStack(spacing: 12) {
            MuCard {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("BYR Docs 资料检索")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(mu.ink)
                        Spacer()
                        if let st = vm.byrStats {
                            Text("收录 \(st.total) 份")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(mu.accent)
                        }
                    }

                    HStack(spacing: 8) {
                        TextField("搜索课程名、试卷、教材、笔记...", text: $vm.byrQuery)
                            .textFieldStyle(.roundedBorder)
                            .submitLabel(.search)
                            .onSubmit { Task { await vm.searchByrDocs() } }
                        MuTactileButton(action: { Task { await vm.searchByrDocs() } }) {
                            Text("搜索")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(mu.accent)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            let types = [("", "全部"), ("paper", "试卷"), ("book", "教材"), ("doc", "资料")]
                            ForEach(types, id: \.0) { t, lbl in
                                MuTactileButton(action: { vm.byrType = t; Task { await vm.searchByrDocs() } }) {
                                    MuChip(text: lbl, bgColor: vm.byrType == t ? mu.accent : mu.surface3, textColor: vm.byrType == t ? .white : mu.ink2)
                                }
                            }
                        }
                    }
                }
            }
            .task { await vm.loadByrStatsIfNeeded() }

            if vm.byrBusy {
                ProgressView("正在搜索 BYR Docs...")
            } else if !vm.byrError.isEmpty {
                MuCard(backgroundColor: mu.dangerSoft, borderColor: mu.danger) {
                    Text(vm.byrError).font(.system(size: 12)).foregroundColor(mu.danger)
                }
            } else if vm.byrResults.isEmpty {
                MuCard {
                    Text("输入关键词即可检索北邮人资料库（历年真题、课件、电子书）")
                        .font(.system(size: 12))
                        .foregroundColor(mu.ink2)
                }
            } else {
                ForEach(vm.byrResults) { item in
                    MuCard {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(item.title)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(mu.ink)
                            HStack(spacing: 8) {
                                if !item.type.isEmpty {
                                    MuChip(text: item.type, bgColor: mu.accentSoft, textColor: mu.accent)
                                }
                                if !item.displayCourse.isEmpty {
                                    Text(item.displayCourse).font(.system(size: 11)).foregroundColor(mu.ink2)
                                }
                                if !item.displaySize.isEmpty {
                                    Text(item.displaySize).font(.system(size: 11)).foregroundColor(mu.ink3)
                                }
                                Spacer()
                                if let u = URL(string: item.downloadUrl.isEmpty ? item.detailUrl : item.downloadUrl) {
                                    Link("打开", destination: u)
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(mu.accent)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - 3. 加分计算器
    private var bonusTab: some View {
        let totalPi = vm.state.bonus.entries.reduce(0.0) { $0 + $1.pi }
        let totalTui = vm.state.bonus.entries.reduce(0.0) { $0 + $1.tui }

        return VStack(spacing: 12) {
            MuCard(backgroundColor: mu.accentSoft, borderColor: mu.accent) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("竞赛与成果加分统计")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(mu.ink)
                        Text("已计入 \(vm.state.bonus.entries.count) 项成果")
                            .font(.system(size: 12))
                            .foregroundColor(mu.ink2)
                    }
                    Spacer()
                    VStack(alignment: .trailing) {
                        Text(String(format: "综测 +%.2f", totalPi))
                            .font(.system(size: 14, weight: .black))
                            .foregroundColor(mu.accent)
                        Text(String(format: "保研 +%.2f", totalTui))
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(mu.ink)
                    }
                }
            }

            MuSectionHeader(title: "我的加分记录", badge: "\(vm.state.bonus.entries.count) 项")
            if vm.state.bonus.entries.isEmpty {
                MuCard {
                    Text("点击下方参考项目快速加入计算")
                        .font(.system(size: 12))
                        .foregroundColor(mu.ink2)
                }
            } else {
                ForEach(vm.state.bonus.entries) { e in
                    MuCard {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(e.title).font(.system(size: 13, weight: .bold)).foregroundColor(mu.ink)
                                Text("\(e.cat) · 综测 +\(String(format: "%.2f", e.pi)) / 保研 +\(String(format: "%.2f", e.tui))")
                                    .font(.system(size: 11)).foregroundColor(mu.ink2)
                            }
                            Spacer()
                            Button(role: .destructive) {
                                vm.state.bonus.entries.removeAll { $0.id == e.id }
                                vm.saveState()
                            } label: {
                                Image(systemName: "trash").font(.system(size: 13))
                            }
                        }
                    }
                }
            }

            MuSectionHeader(title: "常见加分项目速查", badge: "\(vm.bonusData.others.count) 项")
            ForEach(vm.bonusData.others.prefix(20), id: \.key) { o in
                MuCard {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(o.name).font(.system(size: 13, weight: .semibold)).foregroundColor(mu.ink)
                            Text("\(o.cat) · 综测 +\(String(format: "%.2f", o.pi)) · 保研 +\(String(format: "%.2f", o.tui))")
                                .font(.system(size: 11)).foregroundColor(mu.ink2)
                        }
                        Spacer()
                        MuTactileButton(action: {
                            let entry = BonusEntry(id: UUID().uuidString, title: o.name, pi: o.pi, tui: o.tui, ach: o.ach, hours: o.h, cat: o.cat, note: o.note)
                            vm.state.bonus.entries.append(entry)
                            vm.saveState()
                            vm.showToast("已计入「\(o.name)」")
                        }) {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 20))
                                .foregroundColor(mu.accent)
                        }
                    }
                }
            }
        }
    }

    // MARK: - 4. 作业档案
    private var hwTab: some View {
        let items = vm.state.hw.byTerm[vm.hwSelectedTermId]?.items ?? []

        return VStack(spacing: 12) {
            MuCard {
                HStack {
                    if vm.state.hw.terms.isEmpty {
                        Text("作业档案")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(mu.ink)
                    } else {
                        Picker("学期", selection: $vm.hwSelectedTermId) {
                            ForEach(vm.state.hw.terms) { t in
                                Text(t.name).tag(t.id)
                            }
                        }
                        .onChange(of: vm.hwSelectedTermId) { newId in
                            if vm.state.hw.byTerm[newId] == nil {
                                Task { await vm.syncHwTerm(newId) }
                            }
                        }
                    }
                    Spacer()
                    MuTactileButton(action: { Task { await vm.syncHwTermsAndCurrent() } }) {
                        HStack(spacing: 4) {
                            if vm.hwBusy { ProgressView().scaleEffect(0.7) }
                            else { Image(systemName: "arrow.clockwise") }
                            Text("同步")
                        }
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(mu.accent)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }
            }

            if items.isEmpty {
                MuCard {
                    Text(vm.state.ucloud.id.isEmpty ? "请先在设置中绑定云邮账号" : "点击右上角「同步」拉取历史已提交作业及批改成绩")
                        .font(.system(size: 12))
                        .foregroundColor(mu.ink2)
                }
            } else {
                ForEach(items) { hw in
                    MuCard {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(hw.title)
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(mu.ink)
                                Spacer()
                                if !hw.score.isEmpty {
                                    MuChip(text: "\(hw.score) 分", bgColor: mu.okSoft, textColor: mu.ok)
                                } else {
                                    MuChip(text: hw.status == 2 ? "已批改" : "已提交", bgColor: mu.surface3, textColor: mu.ink2)
                                }
                            }
                            Text("\(hw.courseName) · 提交于 \(hw.submitTime)")
                                .font(.system(size: 11))
                                .foregroundColor(mu.ink2)
                            if !hw.comment.isEmpty {
                                Text("评语：\(hw.comment)")
                                    .font(.system(size: 12))
                                    .foregroundColor(mu.ink)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - 5. 综测计算器
    private var zzTab: some View {
        let selfS = Double(vm.state.zz.selfScore) ?? 0
        let peerS = Double(vm.state.zz.peerScore) ?? 0
        let counsS = Double(vm.state.zz.counselorScore) ?? 0
        let moral = selfS * 0.2 + peerS * 0.4 + counsS * 0.4
        let bonusTotal = vm.state.bonus.entries.reduce(0.0) { $0 + $1.pi }

        return VStack(spacing: 12) {
            MuCard(backgroundColor: mu.accentSoft, borderColor: mu.accent) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("综合素质测评估算")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(mu.ink)
                        Text("思想品德加权：\(String(format: "%.2f", moral)) · 加分项：+\(String(format: "%.2f", bonusTotal))")
                            .font(.system(size: 12))
                            .foregroundColor(mu.ink2)
                    }
                    Spacer()
                }
            }

            MuCard {
                VStack(alignment: .leading, spacing: 10) {
                    Text("思想品德评分（百分制）")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(mu.ink)
                    HStack(spacing: 8) {
                        zzField("自评(20%)", text: Binding(get: { vm.state.zz.selfScore }, set: { vm.state.zz.selfScore = $0; vm.saveState() }))
                        zzField("互评(40%)", text: Binding(get: { vm.state.zz.peerScore }, set: { vm.state.zz.peerScore = $0; vm.saveState() }))
                        zzField("导员(40%)", text: Binding(get: { vm.state.zz.counselorScore }, set: { vm.state.zz.counselorScore = $0; vm.saveState() }))
                    }
                }
            }

            MuCard {
                VStack(alignment: .leading, spacing: 10) {
                    Text("体测与课外活动")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(mu.ink)
                    HStack(spacing: 8) {
                        zzField("体测成绩", text: Binding(get: { vm.state.zz.physicalTest }, set: { vm.state.zz.physicalTest = $0; vm.saveState() }))
                        zzField("锻炼分", text: Binding(get: { vm.state.zz.exerciseScore }, set: { vm.state.zz.exerciseScore = $0; vm.saveState() }))
                        zzField("活动评价", text: Binding(get: { vm.state.zz.activityEval }, set: { vm.state.zz.activityEval = $0; vm.saveState() }))
                    }
                }
            }

            MuSectionHeader(title: "发展性素质加分上限参考", badge: "\(vm.zzData.devItems.count) 项")
            ForEach(vm.zzData.devItems) { item in
                MuCard {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.label).font(.system(size: 13, weight: .semibold)).foregroundColor(mu.ink)
                            Text("\(item.category) · 上限 \(String(format: "%.1f", item.maxPoint)) 分").font(.system(size: 11)).foregroundColor(mu.ink2)
                        }
                        Spacer()
                        TextField("0", text: Binding(
                            get: { vm.state.zz.devScores[item.key] ?? "" },
                            set: { vm.state.zz.devScores[item.key] = $0; vm.saveState() }
                        ))
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.decimalPad)
                        .frame(width: 68)
                    }
                }
            }
        }
    }

    private func zzField(_ label: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.system(size: 10)).foregroundColor(mu.ink2)
            TextField("0", text: text)
                .textFieldStyle(.roundedBorder)
                .keyboardType(.decimalPad)
        }
    }
}
