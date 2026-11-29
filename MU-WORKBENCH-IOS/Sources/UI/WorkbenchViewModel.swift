import Foundation
import SwiftUI
import Combine

@MainActor
final class WorkbenchViewModel: ObservableObject {

    @Published var state: WorkbenchState

    // Built-in static datasets
    let builtinHolidays: [String: HolidayEntry]
    let builtinTimetable: TimetableData
    let catalog: CourseCatalog
    let bonusData: BonusData
    let zzData: ZzData

    // Navigation & Modals
    @Published var tab: MainTab = .today
    @Published var focusSub: FocusSub = .clock
    @Published var courseSub: CourseSub = .course
    @Published var selectedDate: String = TodoEngine.todayKey()
    @Published var calMonth: Date = Date()

    @Published var showSettings: Bool = false
    @Published var showQrScanner: Bool = false
    @Published var showTodoEditor: Bool = false
    @Published var editingTodo: TodoItem? = nil
    @Published var showProjectEditor: Bool = false
    @Published var editingProject: ProjectCard? = nil

    // Clock & Timers
    @Published var clockNow: Date = Date()
    @Published var pomoRunning: Bool = false
    @Published var pomoIsBreak: Bool = false
    @Published var pomoLeftSec: Int = 25 * 60
    @Published var pomoTotalSec: Int = 25 * 60

    @Published var swRunning: Bool = false
    @Published var swElapsedSec: Int = 0

    @Published var cdRunning: Bool = false
    @Published var cdLeftSec: Int = 15 * 60
    @Published var cdTotalSec: Int = 15 * 60

    // Toast
    @Published var toastMsg: String? = nil
    @Published var toastIsError: Bool = false
    private var toastTask: Task<Void, Never>? = nil

    // Ucloud & QR
    @Published var ucBusy: Bool = false
    @Published var qrBusy: Bool = false
    @Published var qrResult: BuptNetworkClients.QrSignResult? = nil
    @Published var selectedUcTodo: UcloudTodoItem? = nil
    @Published var ucDetailLoadingId: String? = nil

    // Portal
    @Published var ptBusy: Bool = false
    @Published var ptReadingArticle: PortalArticle? = nil
    @Published var ptReaderLoading: Bool = false
    @Published var ptImageCache: [String: Data] = [:]

    // Timetable
    @Published var jwBusy: Bool = false
    @Published var jwTestTrace: [String] = []
    @Published var kbViewWeek: Int = 1

    // HW Archive
    @Published var hwBusy: Bool = false
    @Published var hwSelectedTermId: String = ""

    // BYR Docs
    @Published var byrStats: ByrDocsStats? = nil
    @Published var byrQuery: String = ""
    @Published var byrType: String = ""
    @Published var byrResults: [ByrDocsItem] = []
    @Published var byrBusy: Bool = false
    @Published var byrError: String = ""

    // Weijian
    @Published var wjMeta: WeijianMeta? = nil
    @Published var wjFoods: [WeijianFoodItem] = []
    @Published var wjTotal: Int = 0
    @Published var wjBusy: Bool = false
    @Published var wjError: String = ""
    @Published var wjSelectedDetail: WeijianFoodDetail? = nil
    @Published var wjLikedIds: Set<Int> = []

    // Updater
    @Published var updateInfo: AppUpdater.ReleaseInfo? = nil
    @Published var updateBusy: Bool = false
    private var didAutoCheckOnLaunch = false

    private var timerCancellable: AnyCancellable? = nil

    init() {
        let loaded = WorkbenchRepository.shared.load()
        self.state = loaded
        self.builtinHolidays = AssetsLoader.loadBuiltinHolidays()
        self.builtinTimetable = AssetsLoader.loadBuiltinTimetable()
        self.catalog = AssetsLoader.loadCourseCatalog()
        self.bonusData = AssetsLoader.loadBonusData()
        self.zzData = AssetsLoader.loadZzData()

        let focusMin = max(1, loaded.settings.focusMinutes)
        self.pomoLeftSec = focusMin * 60
        self.pomoTotalSec = focusMin * 60

        let td = effectiveTimetable()
        self.kbViewWeek = max(1, ScheduleEngine.currentWeek(td))
        if let cur = loaded.hw.terms.first(where: { $0.isCurrent }) ?? loaded.hw.terms.first {
            self.hwSelectedTermId = cur.id
        }

        startClockLoop()
        Task {
            await refreshHolidaysIfNeeded()
        }
    }

    private func startClockLoop() {
        timerCancellable = Timer.publish(every: 1, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] now in
                guard let self else { return }
                self.clockNow = now
                self.tickTimers()
            }
    }

    private func tickTimers() {
        if pomoRunning {
            if pomoLeftSec > 0 {
                pomoLeftSec -= 1
            }
            if pomoLeftSec == 0 {
                pomoRunning = false
                NotificationHelper.shared.playChime(level: state.settings.soundLevel)
                if !pomoIsBreak {
                    let today = TodoEngine.todayKey()
                    if state.todayPomoDate != today {
                        state.todayPomoDate = today
                        state.todayPomos = 0
                    }
                    state.todayPomos += 1
                    saveState()
                    showToast("专注完成！今日已完成 \(state.todayPomos) 个番茄")
                    pomoIsBreak = true
                    let brk = max(1, state.settings.breakMinutes) * 60
                    pomoTotalSec = brk
                    pomoLeftSec = brk
                } else {
                    showToast("休息结束，准备下一轮专注")
                    pomoIsBreak = false
                    let foc = max(1, state.settings.focusMinutes) * 60
                    pomoTotalSec = foc
                    pomoLeftSec = foc
                }
            }
        }
        if swRunning {
            swElapsedSec += 1
        }
        if cdRunning {
            if cdLeftSec > 0 {
                cdLeftSec -= 1
            }
            if cdLeftSec == 0 {
                cdRunning = false
                NotificationHelper.shared.playChime(level: state.settings.soundLevel)
                showToast("倒计时结束")
            }
        }
    }

    func saveState(rescheduleNotifications: Bool = false) {
        WorkbenchRepository.shared.save(state)
        if rescheduleNotifications {
            NotificationHelper.shared.rescheduleAll(state: state, builtinHolidays: builtinHolidays)
        }
    }

    func showToast(_ msg: String, isError: Bool = false) {
        toastTask?.cancel()
        toastMsg = msg
        toastIsError = isError
        toastTask = Task {
            try? await Task.sleep(nanoseconds: 2_800_000_000)
            if !Task.isCancelled {
                toastMsg = nil
            }
        }
    }

    func onAppForegrounded() {
        let today = TodoEngine.todayKey()
        if state.todayPomoDate != today {
            state.todayPomoDate = today
            state.todayPomos = 0
            saveState()
        }
        AppMetrics.ping(versionName: AppUpdater.currentVersionName)
        if !didAutoCheckOnLaunch {
            didAutoCheckOnLaunch = true
            Task {
                await checkUpdate(manual: false)
            }
        }
    }

    func effectiveTimetable() -> TimetableData {
        let cfg = state.timetable
        if let d = cfg.data, !d.courses.isEmpty {
            var copy = d
            if !cfg.startMonday.isEmpty { copy.startMonday = cfg.startMonday }
            if cfg.totalWeeks > 0 { copy.totalWeeks = cfg.totalWeeks }
            return copy
        }
        var copy = builtinTimetable
        if !cfg.startMonday.isEmpty { copy.startMonday = cfg.startMonday }
        if cfg.totalWeeks > 0 { copy.totalWeeks = cfg.totalWeeks }
        return copy
    }

    // MARK: - Todos

    func toggleTodo(_ item: TodoItem, on dateKey: String = TodoEngine.todayKey()) {
        guard let idx = state.todos.firstIndex(where: { $0.id == item.id }) else { return }
        if state.todos[idx].doneDates.contains(dateKey) {
            state.todos[idx].doneDates.removeAll { $0 == dateKey }
        } else {
            state.todos[idx].doneDates.append(dateKey)
            MuHaptic.success()
        }
        saveState(rescheduleNotifications: true)
    }

    func toggleSubStep(todoId: String, stepId: String) {
        guard let tIdx = state.todos.firstIndex(where: { $0.id == todoId }),
              let sIdx = state.todos[tIdx].subSteps.firstIndex(where: { $0.id == stepId }) else { return }
        state.todos[tIdx].subSteps[sIdx].done.toggle()
        saveState()
    }

    func postponeTodo(_ item: TodoItem) {
        guard let idx = state.todos.firstIndex(where: { $0.id == item.id }) else { return }
        let tomorrow = TodoEngine.formatDate(Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date())
        state.todos[idx].postponedUntil = tomorrow
        saveState(rescheduleNotifications: true)
        showToast("已顺延至明天")
    }

    func deleteTodo(_ item: TodoItem) {
        state.todos.removeAll { $0.id == item.id }
        saveState(rescheduleNotifications: true)
        showToast("已删除「\(item.title)」")
    }

    func upsertTodo(_ item: TodoItem) {
        if let idx = state.todos.firstIndex(where: { $0.id == item.id }) {
            state.todos[idx] = item
        } else {
            state.todos.insert(item, at: 0)
        }
        saveState(rescheduleNotifications: true)
    }

    // MARK: - Projects

    func upsertProject(_ card: ProjectCard) {
        if let idx = state.projects.firstIndex(where: { $0.id == card.id }) {
            state.projects[idx] = card
        } else {
            state.projects.append(card)
        }
        saveState()
    }

    func deleteProject(_ id: String) {
        state.projects.removeAll { $0.id == id }
        saveState()
    }

    func updateSkillProgress(projectId: String, skillId: String, progress: Int) {
        guard let pIdx = state.projects.firstIndex(where: { $0.id == projectId }),
              let sIdx = state.projects[pIdx].items.firstIndex(where: { $0.id == skillId }) else { return }
        state.projects[pIdx].items[sIdx].progress = min(100, max(0, progress))
        saveState()
    }

    // MARK: - Holidays

    func refreshHolidaysIfNeeded() async {
        let year = Calendar.current.component(.year, from: Date())
        for y in [year, year + 1] {
            let key = String(y)
            if state.holidayCache[key]?.isEmpty == false { continue }
            if let fetched = try? await BuptNetworkClients.fetchHolidays(year: y), !fetched.isEmpty {
                state.holidayCache[key] = fetched
                saveState(rescheduleNotifications: true)
            }
        }
    }

    func toggleManualHoliday(dateKey: String, off: Bool?, name: String = "") {
        if let off {
            state.holidayManual[dateKey] = HolidayEntry(off: off, name: name.isEmpty ? (off ? "自定义休息日" : "自定义工作日") : name)
        } else {
            state.holidayManual.removeValue(forKey: dateKey)
        }
        saveState(rescheduleNotifications: true)
    }

    // MARK: - Focus Timers

    func resetPomodoro() {
        pomoRunning = false
        let mins = pomoIsBreak ? max(1, state.settings.breakMinutes) : max(1, state.settings.focusMinutes)
        pomoTotalSec = mins * 60
        pomoLeftSec = mins * 60
    }

    func switchPomoMode(isBreak: Bool) {
        pomoIsBreak = isBreak
        resetPomodoro()
    }

    func setCountdown(minutes: Int) {
        cdRunning = false
        let m = max(1, min(180, minutes))
        cdTotalSec = m * 60
        cdLeftSec = m * 60
    }

    // MARK: - Ucloud

    func loginAndSyncUcloud(user: String, pwd: String) async {
        guard !ucBusy else { return }
        ucBusy = true
        defer { ucBusy = false }
        do {
            let cfg = try await BuptNetworkClients.ucloudLogin(user: user, pwd: pwd)
            let (syncedCfg, items) = try await BuptNetworkClients.syncUcloudTodos(cfg)
            state.ucloud = syncedCfg
            saveState()
            MuHaptic.success()
            showToast("云邮已同步：\(items.count) 条未完成")
        } catch {
            state.ucloud.lastError = error.localizedDescription
            saveState()
            showToast(error.localizedDescription, isError: true)
        }
    }

    func syncUcloud() async {
        guard !ucBusy else { return }
        guard !state.ucloud.id.isEmpty, !state.ucloud.pwd.isEmpty else {
            showToast("请先在设置中绑定云邮账号密码", isError: true)
            return
        }
        ucBusy = true
        defer { ucBusy = false }
        do {
            let (cfg, items) = try await BuptNetworkClients.syncUcloudTodos(state.ucloud)
            state.ucloud = cfg
            saveState()
            showToast("云邮已刷新（\(items.count) 条）")
        } catch {
            state.ucloud.lastError = error.localizedDescription
            saveState()
            showToast(error.localizedDescription, isError: true)
        }
    }

    func toggleUcloudDone(_ itemId: String) {
        if state.ucloud.done.contains(itemId) {
            state.ucloud.done.removeAll { $0 == itemId }
        } else {
            state.ucloud.done.append(itemId)
            MuHaptic.success()
        }
        saveState()
    }

    func loadUcloudDetail(for item: UcloudTodoItem) async {
        selectedUcTodo = item
        if state.ucloud.details[item.id] != nil { return }
        ucDetailLoadingId = item.id
        defer { ucDetailLoadingId = nil }
        do {
            let (cfg, cache) = try await BuptNetworkClients.fetchUcloudTodoDetail(state.ucloud, activityId: item.id)
            state.ucloud = cfg
            state.ucloud.details[item.id] = cache
            saveState()
        } catch {
            showToast("详情获取失败：\(error.localizedDescription)", isError: true)
        }
    }

    func submitQrCheckin(rawQr: String) async {
        guard !qrBusy else { return }
        guard !state.ucloud.id.isEmpty, !state.ucloud.pwd.isEmpty else {
            showToast("请先在设置中绑定云邮账号密码", isError: true)
            return
        }
        qrBusy = true
        defer { qrBusy = false }
        do {
            let res = try await BuptNetworkClients.submitQrSignDetailed(state.ucloud, rawQr: rawQr)
            if let updated = res.updatedCfg { state.ucloud = updated; saveState() }
            qrResult = res
            if res.ok {
                MuHaptic.success()
                showToast(res.summaryMsg)
            } else {
                showToast(res.summaryMsg, isError: true)
            }
        } catch {
            showToast(error.localizedDescription, isError: true)
        }
    }

    // MARK: - Portal

    func syncPortal(kind: String, page: Int = 1) async {
        guard !ptBusy else { return }
        let user = !state.timetable.user.isEmpty ? state.timetable.user : state.ucloud.id
        let pwd = !state.timetable.pwd.isEmpty ? state.timetable.pwd : state.ucloud.pwd
        guard !user.isEmpty, !pwd.isEmpty else {
            showToast("请先在设置中填写统一身份认证账号密码", isError: true)
            return
        }
        ptBusy = true
        defer { ptBusy = false }
        do {
            let (list, nextCookie) = try await BuptNetworkClients.syncPortalNews(
                user: user, pwd: pwd, kind: kind, page: page, cachedCookieJson: state.portal.cookieJarJson
            )
            state.portal.cookieJarJson = nextCookie
            state.portal.lastSync = Int64(Date().timeIntervalSince1970 * 1000)
            state.portal.lastError = ""
            if kind == "lecture" {
                if page == 1 { state.portal.lectures = list }
                else {
                    let existing = Set(state.portal.lectures.map { $0.id })
                    state.portal.lectures.append(contentsOf: list.filter { !existing.contains($0.id) })
                }
            } else {
                if page == 1 { state.portal.notices = list }
                else {
                    let existing = Set(state.portal.notices.map { $0.id })
                    state.portal.notices.append(contentsOf: list.filter { !existing.contains($0.id) })
                }
            }
            saveState()
            showToast("已同步 \(list.count) 条\(kind == "lecture" ? "讲座" : "通知")")
        } catch {
            state.portal.lastError = error.localizedDescription
            saveState()
            showToast(error.localizedDescription, isError: true)
        }
    }

    func openPortalArticle(_ article: PortalArticle) async {
        ptReadingArticle = article
        if !article.blocks.isEmpty || !article.bodyText.isEmpty { return }
        let user = !state.timetable.user.isEmpty ? state.timetable.user : state.ucloud.id
        let pwd = !state.timetable.pwd.isEmpty ? state.timetable.pwd : state.ucloud.pwd
        ptReaderLoading = true
        defer { ptReaderLoading = false }
        do {
            let (updated, nextCookie) = try await BuptNetworkClients.fetchPortalDetail(
                user: user, pwd: pwd, article: article, cachedCookieJson: state.portal.cookieJarJson
            )
            state.portal.cookieJarJson = nextCookie
            if article.kind == "lecture", let idx = state.portal.lectures.firstIndex(where: { $0.id == article.id }) {
                state.portal.lectures[idx] = updated
            } else if let idx = state.portal.notices.firstIndex(where: { $0.id == article.id }) {
                state.portal.notices[idx] = updated
            }
            ptReadingArticle = updated
            saveState()
        } catch {
            showToast("正文加载失败：\(error.localizedDescription)", isError: true)
        }
    }

    func loadPortalImage(url: String) async {
        if ptImageCache[url] != nil { return }
        let user = !state.timetable.user.isEmpty ? state.timetable.user : state.ucloud.id
        let pwd = !state.timetable.pwd.isEmpty ? state.timetable.pwd : state.ucloud.pwd
        if let (data, nextCookie) = try? await BuptNetworkClients.fetchPortalImageData(
            user: user, pwd: pwd, imgUrl: url, cachedCookieJson: state.portal.cookieJarJson
        ) {
            state.portal.cookieJarJson = nextCookie
            ptImageCache[url] = data
        }
    }

    // MARK: - JWGL Timetable

    func testJwLogin(user: String, pwd: String) async {
        guard !jwBusy else { return }
        jwBusy = true
        defer { jwBusy = false }
        do {
            let trace = try await BuptNetworkClients.testJwLogin(user: user, pwd: pwd)
            jwTestTrace = trace
            state.timetable.user = user
            state.timetable.pwd = pwd
            saveState()
            MuHaptic.success()
            showToast("教务登录测试通过")
        } catch {
            showToast(error.localizedDescription, isError: true)
        }
    }

    func syncJwTimetable(user: String, pwd: String) async {
        guard !jwBusy else { return }
        jwBusy = true
        defer { jwBusy = false }
        do {
            let res = try await BuptNetworkClients.fetchJwTimetable(
                user: user,
                pwd: pwd,
                fallbackPeriods: effectiveTimetable().periods,
                fallbackStartMonday: state.timetable.startMonday.isEmpty ? builtinTimetable.startMonday : state.timetable.startMonday,
                fallbackTotalWeeks: state.timetable.totalWeeks > 0 ? state.timetable.totalWeeks : builtinTimetable.totalWeeks
            )
            state.timetable.user = user
            state.timetable.pwd = pwd
            state.timetable.data = res.timetable
            state.timetable.startMonday = res.startMonday
            state.timetable.totalWeeks = res.totalWeeks
            state.timetable.fetched = res.timetable.fetched
            state.timetable.lastOk = Int64(Date().timeIntervalSince1970 * 1000)
            state.timetable.lastError = ""
            state.timetable.trace = res.trace
            kbViewWeek = max(1, ScheduleEngine.currentWeek(effectiveTimetable()))
            saveState()
            MuHaptic.success()
            showToast("课表已更新：\(res.timetable.courses.count) 门课程")
        } catch {
            state.timetable.lastError = error.localizedDescription
            saveState()
            showToast(error.localizedDescription, isError: true)
        }
    }

    // MARK: - HW Archive

    func syncHwTermsAndCurrent() async {
        guard !hwBusy else { return }
        guard !state.ucloud.id.isEmpty, !state.ucloud.pwd.isEmpty else {
            showToast("请先在设置中绑定云邮账号", isError: true)
            return
        }
        hwBusy = true
        defer { hwBusy = false }
        do {
            let (cfg, terms, courses) = try await BuptNetworkClients.fetchHwTermsAndCourses(state.ucloud)
            state.ucloud = cfg
            state.hw.terms = terms
            state.hw.courses = courses
            if hwSelectedTermId.isEmpty || !terms.contains(where: { $0.id == hwSelectedTermId }) {
                hwSelectedTermId = terms.first(where: { $0.isCurrent })?.id ?? terms.first?.id ?? ""
            }
            if !hwSelectedTermId.isEmpty {
                let termCourses = courses.filter { $0.termId == hwSelectedTermId }
                var gradedSeen = state.hw.gradedSeen
                let (cfg2, items) = try await BuptNetworkClients.fetchHwTermItems(state.ucloud, courses: termCourses, gradedSeen: &gradedSeen)
                state.ucloud = cfg2
                state.hw.gradedSeen = gradedSeen
                state.hw.byTerm[hwSelectedTermId] = HwTermCache(
                    termId: hwSelectedTermId,
                    fetchedAt: Int64(Date().timeIntervalSince1970 * 1000),
                    items: items
                )
            }
            state.hw.fetchedAt = Int64(Date().timeIntervalSince1970 * 1000)
            state.hw.lastError = ""
            saveState()
            showToast("作业档案已同步")
        } catch {
            state.hw.lastError = error.localizedDescription
            saveState()
            showToast(error.localizedDescription, isError: true)
        }
    }

    func syncHwTerm(_ termId: String) async {
        guard !hwBusy else { return }
        hwBusy = true
        defer { hwBusy = false }
        hwSelectedTermId = termId
        do {
            let termCourses = state.hw.courses.filter { $0.termId == termId }
            var gradedSeen = state.hw.gradedSeen
            let (cfg2, items) = try await BuptNetworkClients.fetchHwTermItems(state.ucloud, courses: termCourses, gradedSeen: &gradedSeen)
            state.ucloud = cfg2
            state.hw.gradedSeen = gradedSeen
            state.hw.byTerm[termId] = HwTermCache(
                termId: termId,
                fetchedAt: Int64(Date().timeIntervalSince1970 * 1000),
                items: items
            )
            saveState()
            showToast("已加载 \(items.count) 条作业")
        } catch {
            showToast(error.localizedDescription, isError: true)
        }
    }

    // MARK: - BYR Docs

    func loadByrStatsIfNeeded() async {
        if byrStats != nil { return }
        if let st = try? await ByrDocsClient.stats() {
            byrStats = st
        }
    }

    func searchByrDocs() async {
        let q = byrQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        byrBusy = true
        byrError = ""
        defer { byrBusy = false }
        do {
            let res = try await ByrDocsClient.search(q: q, type: byrType, limit: 30)
            byrResults = res.items
        } catch {
            byrError = error.localizedDescription
        }
    }

    // MARK: - Weijian

    func loadWeijianInitialIfNeeded() async {
        if wjMeta != nil && !wjFoods.isEmpty { return }
        await loadWeijianList()
    }

    func loadWeijianList(q: String = "", campus: String = "", canteen: String = "", category: String = "", sort: String = "hot") async {
        wjBusy = true
        wjError = ""
        defer { wjBusy = false }
        do {
            if wjMeta == nil {
                wjMeta = try await WeijianClient.fetchMeta()
            }
            let res = try await WeijianClient.fetchFoods(q: q, campus: campus, canteen: canteen, category: category, sort: sort)
            wjFoods = res.items
            wjTotal = res.total
        } catch {
            wjError = error.localizedDescription
        }
    }

    func openWeijianDetail(id: Int) async {
        do {
            wjSelectedDetail = try await WeijianClient.fetchFoodDetail(id: id)
        } catch {
            showToast(error.localizedDescription, isError: true)
        }
    }

    func likeWeijianFood(id: Int) async {
        do {
            let likes = try await WeijianClient.likeFood(id: id)
            wjLikedIds.insert(id)
            if let idx = wjFoods.firstIndex(where: { $0.id == id }) {
                wjFoods[idx].likes = likes
            }
            if wjSelectedDetail?.id == id {
                wjSelectedDetail?.likes = likes
            }
            MuHaptic.success()
        } catch {
            showToast(error.localizedDescription, isError: true)
        }
    }

    // MARK: - Updater

    func checkUpdate(manual: Bool) async {
        if updateBusy { return }
        if manual { updateBusy = true }
        defer { if manual { updateBusy = false } }
        do {
            if let rel = try await AppUpdater.fetchLatestRelease() {
                if AppUpdater.isNewer(remote: rel.version, local: AppUpdater.currentVersionName) {
                    updateInfo = rel
                    if manual { showToast("发现新版本 v\(rel.version)") }
                } else if manual {
                    showToast("当前已是最新版本 v\(AppUpdater.currentVersionName)")
                }
            } else if manual {
                showToast("暂无可用更新")
            }
        } catch {
            if manual { showToast("检查更新失败：\(error.localizedDescription)", isError: true) }
        }
    }
}
