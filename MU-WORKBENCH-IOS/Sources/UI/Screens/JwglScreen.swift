import SwiftUI

struct JwglScreen: View {
    @ObservedObject var vm: WorkbenchViewModel
    @Environment(\.muColors) private var mu

    @State private var showBind: Bool = false
    @State private var inputUser: String = ""
    @State private var inputPwd: String = ""
    @State private var gradeSearch: String = ""
    @State private var courseAttrFilter: String = ""
    @State private var selectSubMode: Int = 0
    @State private var candidateKw: String = ""

    @State private var confirmDropItem: JwSelectedCourse? = nil
    @State private var confirmAddItem: JwCandidateCourse? = nil

    var body: some View {
        let jw = vm.state.jwgl
        let tt = vm.state.timetable
        let timedExams = jw.exams.filter { !$0.startDate.isEmpty }.sorted { "\($0.startDate) \($0.startTime)" < "\($1.startDate) \($1.startTime)" }
        let untimedExams = jw.exams.filter { $0.startDate.isEmpty }

        let filteredGrades = gradeSearch.trimmingCharacters(in: .whitespaces).isEmpty ? jw.grades : jw.grades.filter {
            $0.courseName.localizedCaseInsensitiveContains(gradeSearch) ||
            $0.courseCode.localizedCaseInsensitiveContains(gradeSearch) ||
            $0.term.localizedCaseInsensitiveContains(gradeSearch)
        }
        let gradeSummary = BuptNetworkClients.jwComputeGradeSummary(filteredGrades)

        let filteredCourses = courseAttrFilter.isEmpty ? jw.selectedCourses : jw.selectedCourses.filter {
            $0.attr == courseAttrFilter || $0.nature.contains(courseAttrFilter)
        }
        let totalCredits = filteredCourses.reduce(0.0) { $0 + $1.credit }
        let totalHours = filteredCourses.reduce(0.0) { $0 + $1.hours }

        ScrollView {
            VStack(spacing: 12) {
                accountCard(jw: jw, tt: tt)

                MuSegmentedRow(
                    items: JwglSub.allCases.map { ($0, $0.label) },
                    selected: vm.jwglSub,
                    onSelect: { vm.jwglSub = $0 }
                )

                if vm.jwglBusy || vm.jwglActionBusy {
                    ProgressView("正在与教务系统同步...")
                        .frame(maxWidth: .infinity)
                }

                switch vm.jwglSub {
                case .exam:
                    examSection(jw: jw, timed: timedExams, untimed: untimedExams)
                case .grade:
                    gradeSection(jw: jw, items: filteredGrades, summary: gradeSummary)
                case .select:
                    selectSection(jw: jw, courses: filteredCourses, totalCredits: totalCredits, totalHours: totalHours)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
        .onAppear {
            inputUser = tt.user
            inputPwd = tt.pwd
            if tt.user.isEmpty || tt.pwd.isEmpty { showBind = true }
            if jw.lastSync == 0 && !tt.user.isEmpty && !tt.pwd.isEmpty {
                Task { await vm.syncJwglAll(manual: false) }
            }
        }
        .alert("确认退选课程？", isPresented: Binding(get: { confirmDropItem != nil }, set: { if !$0 { confirmDropItem = nil } })) {
            Button("取消", role: .cancel) { confirmDropItem = nil }
            Button("确认退选", role: .destructive) {
                if let item = confirmDropItem {
                    Task { await vm.dropJwglCourse(item) }
                }
                confirmDropItem = nil
            }
        } message: {
            Text("确定要退选「\(confirmDropItem?.courseName ?? "")」吗？退选后名额可能被他人抢占。")
        }
        .alert("确认补选课程？", isPresented: Binding(get: { confirmAddItem != nil }, set: { if !$0 { confirmAddItem = nil } })) {
            Button("取消", role: .cancel) { confirmAddItem = nil }
            Button("确认选课") {
                if let item = confirmAddItem {
                    Task { await vm.addJwglCourse(item) }
                }
                confirmAddItem = nil
            }
        } message: {
            Text("确定要选修「\(confirmAddItem?.courseName ?? "")」(\(confirmAddItem?.teacher ?? "")) 吗？")
        }
    }

    // MARK: - Account Card
    private func accountCard(jw: JwglCacheState, tt: TimetableConfig) -> some View {
        MuCard(borderColor: !jw.lastError.isEmpty ? mu.danger : nil) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(jw.profile.name.isEmpty ? (tt.user.isEmpty ? "微教务 · 未绑定账号" : "教务账号：\(tt.user)") : "\(jw.profile.name) · \(jw.profile.studentId)")
                            .font(.system(size: 15, weight: .black))
                            .foregroundColor(mu.ink)
                        let sub = [jw.profile.college, jw.profile.major, jw.profile.className.isEmpty ? nil : "\(jw.profile.className)班"].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
                        Text(sub.isEmpty ? "复用课表教务凭据 · 考试 / 成绩 / 退补选" : sub)
                            .font(.system(size: 11))
                            .foregroundColor(mu.ink2)
                    }
                    Spacer()
                    HStack(spacing: 6) {
                        MuTactileButton(action: { showBind.toggle() }) {
                            MuChip(text: showBind ? "收起" : "账号", bgColor: mu.surface3, textColor: mu.ink)
                        }
                        MuTactileButton(action: {
                            if tt.user.isEmpty || tt.pwd.isEmpty { showBind = true }
                            else { Task { await vm.syncJwglAll(manual: true) } }
                        }) {
                            MuChip(text: vm.jwglBusy ? "同步中" : "刷新", bgColor: mu.accent, textColor: .white)
                        }
                    }
                }

                if !jw.lastError.isEmpty {
                    Text(jw.lastError).font(.system(size: 11)).foregroundColor(mu.danger)
                }

                if showBind {
                    Divider()
                    TextField("教务系统学号", text: $inputUser)
                        .textFieldStyle(.roundedBorder)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("教务系统密码（jwgl.bupt.edu.cn）", text: $inputPwd)
                        .textFieldStyle(.roundedBorder)
                    MuTactileButton(action: {
                        Task {
                            await vm.bindAndSyncJwgl(user: inputUser, pwd: inputPwd)
                            showBind = false
                        }
                    }) {
                        Text("登录并同步微教务")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(mu.accent)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }
            }
        }
    }

    // MARK: - 1. 考试安排
    private func examSection(jw: JwglCacheState, timed: [JwExamItem], untimed: [JwExamItem]) -> some View {
        VStack(spacing: 10) {
            MuCard {
                VStack(alignment: .leading, spacing: 8) {
                    if let next = nextExam(from: timed) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("最近待考：\(next.courseName)").font(.system(size: 13, weight: .black)).foregroundColor(mu.ink)
                                Text("\(next.timeText) · \(next.room)").font(.system(size: 11)).foregroundColor(mu.ink2)
                            }
                            Spacer()
                            if let d = daysUntil(next.startDate) {
                                MuChip(text: d == 0 ? "今天" : (d < 0 ? "已结束" : "还剩 \(d) 天"), bgColor: mu.accent, textColor: .white)
                            }
                        }
                        .padding(8)
                        .background(mu.accentSoft)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }

                    if !jw.terms.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(jw.terms.prefix(8), id: \.self) { t in
                                    MuTactileButton(action: { Task { await vm.refreshJwglExams(term: t, examType: jw.selectedExamType) } }) {
                                        MuChip(text: t, bgColor: jw.selectedExamTerm == t ? mu.accent : mu.surface3, textColor: jw.selectedExamTerm == t ? .white : mu.ink2)
                                    }
                                }
                            }
                        }
                    }

                    HStack(spacing: 6) {
                        ForEach([("", "全部"), ("1", "期初"), ("2", "期中"), ("3", "期末")], id: \.0) { k, lbl in
                            MuTactileButton(action: { Task { await vm.refreshJwglExams(term: jw.selectedExamTerm, examType: k) } }) {
                                MuChip(text: lbl, bgColor: jw.selectedExamType == k ? mu.ink : mu.surface3, textColor: jw.selectedExamType == k ? .white : mu.ink2)
                            }
                        }
                        Spacer()
                        Text("共 \(jw.exams.count) 门").font(.system(size: 11)).foregroundColor(mu.ink3)
                    }
                }
            }

            if jw.exams.isEmpty {
                MuCard {
                    Text(jw.lastSync == 0 ? "点击右上角「刷新」获取当前学期考试安排" : "当前所选学期与类别下暂无考试安排")
                        .font(.system(size: 13))
                        .foregroundColor(mu.ink2)
                }
            } else {
                if !timed.isEmpty {
                    MuSectionHeader(title: "已排定时间与考场", badge: "\(timed.count) 场")
                    ForEach(timed) { ex in
                        examRow(ex, showAddTodo: true)
                    }
                }
                if !untimed.isEmpty {
                    MuSectionHeader(title: "由教师自行安排", badge: "\(untimed.count) 门")
                    ForEach(untimed) { ex in
                        examRow(ex, showAddTodo: false)
                    }
                }
            }
        }
    }

    private func examRow(_ ex: JwExamItem, showAddTodo: Bool) -> some View {
        let dLeft = daysUntil(ex.startDate)
        return MuCard(borderColor: (dLeft != nil && (0...7).contains(dLeft!)) ? mu.accent : nil) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(ex.courseName).font(.system(size: 14, weight: .bold)).foregroundColor(mu.ink)
                        if let dLeft {
                            MuChip(
                                text: dLeft < 0 ? "已考完" : (dLeft == 0 ? "今日开考" : "\(dLeft)天后"),
                                bgColor: (0...7).contains(dLeft) ? mu.accent : mu.surface3,
                                textColor: (0...7).contains(dLeft) ? .white : mu.ink2
                            )
                        } else if !ex.arrangeType.isEmpty {
                            MuChip(text: ex.arrangeType, bgColor: mu.surface3, textColor: mu.ink2)
                        }
                    }
                    Label(ex.timeText.isEmpty ? "待定" : ex.timeText, systemImage: "clock")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(mu.ink)
                    let loc = [ex.campus, ex.room, ex.seatNo.isEmpty ? "" : "\(ex.seatNo)号座"].filter { !$0.isEmpty }.joined(separator: " · ")
                    if !loc.isEmpty {
                        Label(loc, systemImage: "mappin.and.ellipse")
                            .font(.system(size: 11))
                            .foregroundColor(mu.ink2)
                    }
                }
                Spacer()
                if showAddTodo {
                    MuTactileButton(action: { vm.addExamToTodo(ex) }) {
                        MuChip(text: "+待办", bgColor: mu.accentSoft, textColor: mu.accent)
                    }
                }
            }
        }
    }

    // MARK: - 2. 成绩查询
    private func gradeSection(jw: JwglCacheState, items: [JwGradeItem], summary: BuptNetworkClients.JwGradeSummary) -> some View {
        VStack(spacing: 10) {
            MuCard {
                VStack(spacing: 8) {
                    HStack {
                        statBlock("加权均分", summary.weightedAvgScore > 0 ? String(format: "%.2f", summary.weightedAvgScore) : "--")
                        Spacer()
                        statBlock("加权 GPA", summary.weightedGpa > 0 ? String(format: "%.2f", summary.weightedGpa) : "--")
                        Spacer()
                        statBlock("总学分", fmtCredit(summary.totalCredits))
                        Spacer()
                        statBlock("课程数", "\(summary.count)")
                    }
                    .padding(10)
                    .background(mu.accentSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                    TextField("按课程名 / 编号筛选成绩...", text: $gradeSearch)
                        .textFieldStyle(.roundedBorder)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            MuTactileButton(action: { Task { await vm.refreshJwglGrades(term: "", showMode: jw.gradeShowMode) } }) {
                                MuChip(text: "全部学期", bgColor: jw.selectedGradeTerm.isEmpty ? mu.accent : mu.surface3, textColor: jw.selectedGradeTerm.isEmpty ? .white : mu.ink2)
                            }
                            ForEach(jw.terms.prefix(8), id: \.self) { t in
                                MuTactileButton(action: { Task { await vm.refreshJwglGrades(term: t, showMode: jw.gradeShowMode) } }) {
                                    MuChip(text: t, bgColor: jw.selectedGradeTerm == t ? mu.accent : mu.surface3, textColor: jw.selectedGradeTerm == t ? .white : mu.ink2)
                                }
                            }
                        }
                    }

                    HStack(spacing: 6) {
                        ForEach([("max", "最好成绩"), ("all", "全部成绩"), ("ypd", "辅修成绩")], id: \.0) { k, lbl in
                            MuTactileButton(action: { Task { await vm.refreshJwglGrades(term: jw.selectedGradeTerm, showMode: k) } }) {
                                MuChip(text: lbl, bgColor: jw.gradeShowMode == k ? mu.ink : mu.surface3, textColor: jw.gradeShowMode == k ? .white : mu.ink2)
                            }
                        }
                        Spacer()
                    }
                }
            }

            if items.isEmpty {
                MuCard {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(jw.grades.isEmpty ? "教务系统暂未公布已录入成绩" : "没有匹配「\(gradeSearch)」的课程成绩")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(mu.ink)
                        Text("出分后点击右上角「刷新」或切换「全部学期」即可自动计算加权平均分与 GPA。")
                            .font(.system(size: 12))
                            .foregroundColor(mu.ink2)
                    }
                }
            } else {
                MuSectionHeader(title: "成绩明细", badge: "\(items.count) 门")
                ForEach(items) { g in
                    let col: Color = {
                        if let s = g.scoreNum {
                            if s >= 90 { return mu.ok }
                            if s < 60 { return mu.danger }
                        }
                        return mu.accent
                    }()
                    MuCard {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(g.courseName).font(.system(size: 14, weight: .bold)).foregroundColor(mu.ink)
                                let meta = [g.term, g.courseAttr, g.examMode, "学分 \(fmtCredit(g.credit))"].filter { !$0.isEmpty }.joined(separator: " · ")
                                Text(meta).font(.system(size: 11)).foregroundColor(mu.ink2)
                            }
                            Spacer()
                            VStack(alignment: .trailing) {
                                Text(g.scoreText.isEmpty ? "--" : g.scoreText).font(.system(size: 18, weight: .black)).foregroundColor(col)
                                if let gpa = g.gpa {
                                    Text(String(format: "绩点 %.2f", gpa)).font(.system(size: 10)).foregroundColor(mu.ink3)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func statBlock(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.system(size: 16, weight: .black)).foregroundColor(mu.accent)
            Text(title).font(.system(size: 10)).foregroundColor(mu.ink2)
        }
    }

    // MARK: - 3. 课程退补选
    private func selectSection(jw: JwglCacheState, courses: [JwSelectedCourse], totalCredits: Double, totalHours: Double) -> some View {
        VStack(spacing: 10) {
            MuSectionHeader(title: "选课 / 退补选通道", badge: jw.rounds.isEmpty ? "未开放" : "\(jw.rounds.count) 个轮次")
            MuCard {
                if jw.rounds.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(vm.jwglRoundMsg.isEmpty ? "当前暂无开放的选课 / 退补选轮次" : vm.jwglRoundMsg)
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(mu.ink)
                        Text("教务系统开放退补选后，这里会列出可进入的选课轮次与原生退选/补选入口。")
                            .font(.system(size: 11.5))
                            .foregroundColor(mu.ink2)
                        HStack(spacing: 8) {
                            MuTactileButton(action: { Task { await vm.refreshJwglSelection(term: jw.selectedCourseTerm) } }) {
                                MuChip(text: "重新检测", bgColor: mu.accent, textColor: .white)
                            }
                            if let u = URL(string: "https://jwgl.bupt.edu.cn/jsxsd/") {
                                Link("打开教务官网", destination: u)
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(mu.ink)
                            }
                        }
                    }
                } else {
                    VStack(spacing: 8) {
                        ForEach(jw.rounds) { rd in
                            let isActive = rd.id == vm.jwglActiveRoundId
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(rd.name).font(.system(size: 13.5, weight: .bold)).foregroundColor(mu.ink)
                                    Text("\(rd.term) · \(rd.timeRange)").font(.system(size: 11)).foregroundColor(mu.ink2)
                                }
                                Spacer()
                                MuTactileButton(action: {
                                    if isActive { vm.jwglActiveRoundId = nil }
                                    else { Task { await vm.enterJwglRound(rd) } }
                                }) {
                                    MuChip(text: isActive ? "退出轮次" : "进入轮次", bgColor: isActive ? mu.ink : mu.accent, textColor: .white)
                                }
                            }
                            .padding(8)
                            .background(isActive ? mu.accentSoft : mu.surface2)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }

                        if vm.jwglActiveRoundId != nil {
                            HStack(spacing: 8) {
                                MuTactileButton(action: { selectSubMode = 0 }) {
                                    MuChip(text: "当前已选 · 退选", bgColor: selectSubMode == 0 ? mu.accent : mu.surface3, textColor: selectSubMode == 0 ? .white : mu.ink2)
                                }
                                MuTactileButton(action: { selectSubMode = 1 }) {
                                    MuChip(text: "检索补选课程", bgColor: selectSubMode == 1 ? mu.accent : mu.surface3, textColor: selectSubMode == 1 ? .white : mu.ink2)
                                }
                                Spacer()
                            }
                            if selectSubMode == 1 {
                                HStack(spacing: 6) {
                                    ForEach([("xx", "选修"), ("bx", "必修"), ("gg", "公选"), ("kzy", "跨专业")], id: \.0) { k, lbl in
                                        MuTactileButton(action: {
                                            Task { await vm.searchJwglCandidates(categoryKey: k, keyword: candidateKw) }
                                        }) {
                                            MuChip(text: lbl, bgColor: vm.jwglCandidateCat == k ? mu.ink : mu.surface3, textColor: vm.jwglCandidateCat == k ? .white : mu.ink2)
                                        }
                                    }
                                }
                                HStack {
                                    TextField("课程名 / 编号", text: $candidateKw)
                                        .textFieldStyle(.roundedBorder)
                                    Button("搜索") {
                                        Task { await vm.searchJwglCandidates(categoryKey: vm.jwglCandidateCat, keyword: candidateKw) }
                                    }
                                    .buttonStyle(.borderedProminent)
                                }
                            }
                        }
                    }
                }
            }

            if vm.jwglActiveRoundId != nil {
                if selectSubMode == 0 {
                    MuSectionHeader(title: "当前轮次已选（支持退选）", badge: "\(vm.jwglRoundDroppable.count) 门")
                    ForEach(vm.jwglRoundDroppable) { c in
                        courseRow(c, showDrop: !c.jx0404id.isEmpty) { confirmDropItem = c }
                    }
                } else {
                    MuSectionHeader(title: "可补选课程", badge: "\(vm.jwglCandidates.count) 条")
                    ForEach(vm.jwglCandidates) { cand in
                        MuCard {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(cand.courseName).font(.system(size: 14, weight: .bold)).foregroundColor(mu.ink)
                                    Text("\(cand.courseCode) · \(cand.teacher) · \(fmtCredit(cand.credit))学分 · 余量 \(cand.remainCount)")
                                        .font(.system(size: 11)).foregroundColor(mu.ink2)
                                    if !cand.timeText.isEmpty || !cand.room.isEmpty {
                                        Text("\(cand.timeText) · \(cand.room)").font(.system(size: 11)).foregroundColor(mu.ink3)
                                    }
                                    if !cand.conflictText.isEmpty {
                                        Text("冲突：\(cand.conflictText)").font(.system(size: 11)).foregroundColor(mu.danger)
                                    }
                                }
                                Spacer()
                                MuTactileButton(action: { confirmAddItem = cand }) {
                                    MuChip(text: "选课", bgColor: mu.accent, textColor: .white)
                                }
                            }
                        }
                    }
                }
            }

            MuSectionHeader(title: "已选课程结果", badge: "\(courses.count) 门 · \(fmtCredit(totalCredits)) 学分")
            MuCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text("共 \(courses.count) 门课 · \(fmtCredit(totalCredits)) 学分 · \(Int(totalHours)) 学时")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(mu.ink)
                    if !jw.terms.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(jw.terms.prefix(8), id: \.self) { t in
                                    MuTactileButton(action: { Task { await vm.refreshJwglSelection(term: t) } }) {
                                        MuChip(text: t, bgColor: jw.selectedCourseTerm == t ? mu.accent : mu.surface3, textColor: jw.selectedCourseTerm == t ? .white : mu.ink2)
                                    }
                                }
                            }
                        }
                    }
                    HStack(spacing: 6) {
                        ForEach([("", "全部"), ("必修", "必修"), ("选修", "选修"), ("任选", "任选")], id: \.0) { k, lbl in
                            MuTactileButton(action: { courseAttrFilter = k }) {
                                MuChip(text: lbl, bgColor: courseAttrFilter == k ? mu.ink : mu.surface3, textColor: courseAttrFilter == k ? .white : mu.ink2)
                            }
                        }
                        Spacer()
                    }
                }
            }

            ForEach(courses) { c in
                courseRow(c, showDrop: false, onDrop: {})
            }
        }
    }

    private func courseRow(_ c: JwSelectedCourse, showDrop: Bool, onDrop: @escaping () -> Void) -> some View {
        MuCard {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(c.courseName).font(.system(size: 14, weight: .bold)).foregroundColor(mu.ink)
                        if !c.attr.isEmpty {
                            MuChip(text: c.attr, bgColor: c.attr == "必修" ? mu.accentSoft : mu.surface3, textColor: c.attr == "必修" ? mu.accent : mu.ink2)
                        }
                    }
                    let meta = [c.courseCode, c.teacher.isEmpty ? "教师待定" : c.teacher, "\(fmtCredit(c.credit))学分", "\(Int(c.hours))学时", c.nature].filter { !$0.isEmpty }.joined(separator: " · ")
                    Text(meta).font(.system(size: 11)).foregroundColor(mu.ink2)
                }
                Spacer()
                if showDrop {
                    MuTactileButton(action: onDrop) {
                        MuChip(text: "退选", bgColor: mu.danger, textColor: .white)
                    }
                }
            }
        }
    }

    private func nextExam(from timed: [JwExamItem]) -> JwExamItem? {
        let todayStr = TodoEngine.todayKey()
        return timed.first(where: { $0.startDate >= todayStr }) ?? timed.first
    }

    private func daysUntil(_ dateStr: String) -> Int? {
        guard let d = TodoEngine.parseDate(dateStr),
              let today = TodoEngine.parseDate(TodoEngine.todayKey()) else { return nil }
        return TodoEngine.daysBetween(today, d)
    }

    private func fmtCredit(_ v: Double) -> String {
        v.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(v)) : String(format: "%.1f", v)
    }
}
