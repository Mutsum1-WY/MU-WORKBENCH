import SwiftUI

struct SettingsScreen: View {
    @ObservedObject var vm: WorkbenchViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.muColors) private var mu

    @State private var ucUser: String = ""
    @State private var ucPwd: String = ""
    @State private var jwUser: String = ""
    @State private var jwPwd: String = ""
    @State private var importText: String = ""
    @State private var showImportAlert: Bool = false
    @State private var showIcsExport: Bool = false
    @State private var showIgnoredUcloud: Bool = false

    var body: some View {
        NavigationStack {
            Form {
                Section("外观主题 (10套 · 专属字体)") {
                    Picker("界面风格", selection: Binding(
                        get: { vm.state.settings.theme },
                        set: { vm.state.settings.theme = $0; vm.saveState() }
                    )) {
                        ForEach(ThemeStyle.allCases) { t in
                            Text("\(t.label) · \(muThemeFontSpec(style: t).label)")
                                .font(muThemeFontSpec(style: t).display(14))
                                .tag(t)
                        }
                    }
                    Text("\(vm.state.settings.theme.desc)\n专属字体：\(mu.fontSpec.label)")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Picker("强调色", selection: Binding(
                        get: { vm.state.settings.accent },
                        set: { vm.state.settings.accent = $0; vm.saveState() }
                    )) {
                        ForEach(AccentStyle.allCases) { a in
                            Text(a.displayLabel(theme: vm.state.settings.theme)).tag(a)
                        }
                    }
                }

                Section("专注与提醒") {
                    Stepper("专注时长：\(vm.state.settings.focusMinutes) 分钟", value: Binding(
                        get: { vm.state.settings.focusMinutes },
                        set: { vm.state.settings.focusMinutes = $0; vm.saveState() }
                    ), in: 5...90, step: 5)

                    Stepper("休息时长：\(vm.state.settings.breakMinutes) 分钟", value: Binding(
                        get: { vm.state.settings.breakMinutes },
                        set: { vm.state.settings.breakMinutes = $0; vm.saveState() }
                    ), in: 1...30)

                    Toggle("开启待办定时通知", isOn: Binding(
                        get: { vm.state.settings.remindOn },
                        set: { on in
                            vm.state.settings.remindOn = on
                            if on { NotificationHelper.requestAuthorization() }
                            vm.saveState(rescheduleNotifications: true)
                        }
                    ))

                    Picker("提示音强度", selection: Binding(
                        get: { vm.state.settings.soundLevel },
                        set: { vm.state.settings.soundLevel = $0; vm.saveState() }
                    )) {
                        Text("静音").tag(0)
                        Text("轻柔").tag(1)
                        Text("标准").tag(2)
                        Text("响亮").tag(3)
                    }
                    .pickerStyle(.segmented)
                }

                Section("云邮 & 统一身份认证 (Ucloud / 门户)") {
                    TextField("学工号", text: $ucUser)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("统一身份认证密码", text: $ucPwd)

                    HStack {
                        Button(vm.ucBusy ? "登录中..." : "登录并同步云邮") {
                            Task { await vm.loginAndSyncUcloud(user: ucUser, pwd: ucPwd) }
                        }
                        .disabled(vm.ucBusy || ucUser.isEmpty || ucPwd.isEmpty)
                    }

                    if !vm.state.ucloud.roleName.isEmpty {
                        Text("已绑定：\(vm.state.ucloud.id) (\(vm.state.ucloud.roleName))")
                            .font(.caption)
                            .foregroundColor(.green)
                    }
                    if !vm.state.ucloud.lastError.isEmpty {
                        Text(vm.state.ucloud.lastError)
                            .font(.caption)
                            .foregroundColor(.red)
                    }

                    let ignoredUcCount = vm.state.ucloud.items.filter { vm.state.ucloud.ignored.contains($0.id) }.count
                    Button {
                        showIgnoredUcloud = true
                    } label: {
                        Label("忽略的作业（\(ignoredUcCount)）", systemImage: "eye.slash")
                    }
                }

                Section("教务系统课表 (jwgl.bupt.edu.cn)") {
                    TextField("教务系统账号", text: $jwUser)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("教务系统密码", text: $jwPwd)

                    HStack {
                        Button("测试登录") {
                            Task { await vm.testJwLogin(user: jwUser, pwd: jwPwd) }
                        }
                        .disabled(vm.jwBusy || jwUser.isEmpty || jwPwd.isEmpty)

                        Spacer()

                        Button(vm.jwBusy ? "同步中..." : "拉取最新课表") {
                            Task { await vm.syncJwTimetable(user: jwUser, pwd: jwPwd) }
                        }
                        .disabled(vm.jwBusy || jwUser.isEmpty || jwPwd.isEmpty)
                    }

                    if !vm.state.timetable.fetched.isEmpty {
                        Text("上次同步：\(vm.state.timetable.fetched) · 开学 \(vm.state.timetable.startMonday)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    if !vm.state.timetable.lastError.isEmpty {
                        Text(vm.state.timetable.lastError)
                            .font(.caption)
                            .foregroundColor(.red)
                    }
                }

                Section("数据备份与恢复") {
                    Button {
                        showIcsExport = true
                    } label: {
                        Label("导出日历 (.ics)（含课表与待办）", systemImage: "calendar.badge.plus")
                    }
                    ShareLink(item: WorkbenchRepository.shared.exportJson(vm.state)) {
                        Label("导出 JSON 备份", systemImage: "square.and.arrow.up")
                    }
                    Button("粘贴 JSON 恢复备份") {
                        showImportAlert = true
                    }
                }

                Section("关于与更新") {
                    HStack {
                        Text("当前版本")
                        Spacer()
                        Text("v\(AppUpdater.currentVersionName) (\(AppUpdater.currentVersionCode))")
                            .foregroundColor(.secondary)
                    }
                    Button(vm.updateBusy ? "检查中..." : "检查新版本") {
                        Task { await vm.checkUpdate(manual: true) }
                    }
                    .disabled(vm.updateBusy)

                    if let relURL = URL(string: AppUpdater.releasesPageURL) {
                        Link("前往 GitHub Releases 页面", destination: relURL)
                    }
                    Button("查看应用初始说明") {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            vm.openWelcomeDialog()
                        }
                    }
                }
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .onAppear {
                ucUser = vm.state.ucloud.id
                ucPwd = vm.state.ucloud.pwd
                jwUser = vm.state.timetable.user
                jwPwd = vm.state.timetable.pwd
            }
            .sheet(isPresented: $showIcsExport) {
                IcsExportSheet(vm: vm)
            }
            .sheet(isPresented: $showIgnoredUcloud) {
                IgnoredUcloudSheet(vm: vm)
            }
            .alert("恢复 JSON 备份", isPresented: $showImportAlert) {
                TextField("粘贴备份 JSON", text: $importText)
                Button("取消", role: .cancel) {}
                Button("恢复") {
                    do {
                        let restored = try WorkbenchRepository.shared.importJson(importText)
                        vm.state = restored
                        vm.saveState(rescheduleNotifications: true)
                        vm.showToast("备份已恢复")
                    } catch {
                        vm.showToast("JSON 格式无效", isError: true)
                    }
                    importText = ""
                }
            }
        }
    }
}
