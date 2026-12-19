import SwiftUI

struct WorkbenchShellView: View {
    @ObservedObject var vm: WorkbenchViewModel
    @Environment(\.muColors) private var mu
    @Environment(\.openURL) private var openURL

    var body: some View {
        ZStack(alignment: .bottom) {
            MuPageBackground(chapterNumber: String(format: "%02d", vm.tab.rawValue + 1))

            VStack(spacing: 0) {
                topBar

                Group {
                    switch vm.tab {
                    case .today:
                        TodayScreen(vm: vm)
                    case .calendar:
                        CalendarScreen(vm: vm)
                    case .focus:
                        FocusScreen(vm: vm)
                    case .news:
                        NewsScreen(vm: vm)
                    case .course:
                        CourseScreen(vm: vm)
                    case .weijian:
                        WeijianScreen(vm: vm)
                    case .jwgl:
                        JwglScreen(vm: vm)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                bottomTabBar
            }

            if let toast = vm.toastMsg {
                Text(toast)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(vm.toastIsError ? mu.danger : mu.ink)
                    .clipShape(Capsule())
                    .shadow(radius: 8)
                    .padding(.bottom, 74)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .animation(.spring(response: 0.3), value: vm.toastMsg)
            }

            if vm.showWelcomeDialog {
                welcomeOverlay
                    .transition(.opacity)
                    .zIndex(20)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: vm.showWelcomeDialog)
        .sheet(isPresented: $vm.showSettings) {
            SettingsScreen(vm: vm)
                .environment(\.muColors, mu)
        }
        .sheet(isPresented: $vm.showQrScanner) {
            QrScannerSheet(vm: vm)
                .environment(\.muColors, mu)
        }
        .sheet(isPresented: $vm.showTodoEditor) {
            TodoEditorSheet(vm: vm, initial: vm.editingTodo)
                .environment(\.muColors, mu)
        }
        .sheet(isPresented: $vm.showProjectEditor) {
            ProjectEditorSheet(vm: vm, initial: vm.editingProject)
                .environment(\.muColors, mu)
        }
    }

    private var welcomeOverlay: some View {
        let corner = mu.cardRadius
        let innerRadius: CGFloat = (mu.skin == .p5r || mu.style == .construct) ? 0 : 10
        return ZStack {
            Color.black.opacity(0.45)
                .ignoresSafeArea()
                .onTapGesture { vm.dismissWelcomeDialog() }

            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("欢迎使用 MU WORKBENCH")
                        .font(mu.displayFont(18, weight: .black))
                        .foregroundColor(mu.ink)
                    Text("v\(AppUpdater.currentVersionName) · 初始说明")
                        .font(mu.bodyFont(12, weight: .bold))
                        .foregroundColor(mu.accentInk)
                }

                ScrollView {
                    Text(vm.welcomeText)
                        .font(mu.bodyFont(13))
                        .lineSpacing(4)
                        .foregroundColor(mu.ink2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 240)
                .padding(12)
                .background(mu.surface2)
                .clipShape(RoundedRectangle(cornerRadius: innerRadius, style: .continuous))

                if let repoURL = URL(string: AppUpdater.repoURL) {
                    Link(destination: repoURL) {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Image(systemName: "star.fill")
                                    .font(.system(size: 13))
                                    .foregroundColor(mu.accentInk)
                                Text("项目 GitHub 主页（欢迎点个 Star）")
                                    .font(mu.bodyFont(12.5, weight: .bold))
                                    .foregroundColor(mu.ink)
                            }
                            Text(AppUpdater.repoURL)
                                .font(mu.numFont(11.5, weight: .medium))
                                .underline()
                                .foregroundColor(mu.accentInk)
                                .multilineTextAlignment(.leading)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(mu.accentSoft)
                        .clipShape(RoundedRectangle(cornerRadius: innerRadius, style: .continuous))
                    }
                }

                HStack(spacing: 10) {
                    if let repoURL = URL(string: AppUpdater.repoURL) {
                        Button(action: {
                            openURL(repoURL)
                            vm.dismissWelcomeDialog()
                        }) {
                            Text("去 Star")
                                .font(mu.displayFont(14, weight: .semibold))
                                .foregroundColor(mu.accentInk)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                        }
                    }

                    MuTactileButton(action: { vm.dismissWelcomeDialog() }) {
                        Text("开始使用")
                            .font(mu.displayFont(14, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(mu.accent)
                            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
                    }
                }
            }
            .padding(18)
            .background(mu.surface1)
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .stroke(mu.line, lineWidth: max(mu.cardBorderWidth, 0.5))
            )
            .shadow(color: .black.opacity(0.25), radius: 18, x: 0, y: 8)
            .padding(.horizontal, 24)
        }
    }

    private var topBar: some View {
        let darkChrome = mu.skin != .ios || mu.style == .construct
        return HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text("MU WORKBENCH")
                    .font(mu.numFont(10.5, weight: .black))
                    .tracking(1.4)
                    .foregroundColor(darkChrome ? mu.chromeSoft : mu.accent)
                Text(vm.tab.label)
                    .font(mu.displayFont(20, weight: .black))
                    .foregroundColor(darkChrome ? mu.chromeInk : mu.ink)
            }
            Spacer()
            HStack(spacing: 10) {
                MuTactileButton(action: {
                    vm.qrResult = nil
                    vm.showQrScanner = true
                }) {
                    Image(systemName: "qrcode.viewfinder")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(darkChrome ? mu.chromeInk : mu.ink)
                        .padding(8)
                        .background((darkChrome ? Color.white : mu.surface3).opacity(0.14))
                        .clipShape(RoundedRectangle(cornerRadius: mu.style == .construct ? 0 : 999))
                        .overlay(
                            Group {
                                if mu.style == .construct {
                                    Rectangle().stroke(mu.chromeInk, lineWidth: 1.5)
                                }
                            }
                        )
                }

                MuTactileButton(action: { vm.showSettings = true }) {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(darkChrome ? mu.chromeInk : mu.ink)
                        .padding(8)
                        .background((darkChrome ? Color.white : mu.surface3).opacity(0.14))
                        .clipShape(RoundedRectangle(cornerRadius: mu.style == .construct ? 0 : 999))
                        .overlay(
                            Group {
                                if mu.style == .construct {
                                    Rectangle().stroke(mu.chromeInk, lineWidth: 1.5)
                                }
                            }
                        )
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(darkChrome ? (mu.skin == .p3r ? mu.p3Deep : mu.chrome) : mu.surface1)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(mu.style == .construct ? mu.accent : mu.line)
                .frame(height: mu.style == .construct ? 3 : 1)
        }
    }

    private var bottomTabBar: some View {
        let darkChrome = mu.skin != .ios || mu.style == .construct
        return HStack(spacing: 2) {
            ForEach(MainTab.allCases) { item in
                let isSel = vm.tab == item
                MuTactileButton(action: {
                    MuHaptic.light()
                    vm.tab = item
                }) {
                    VStack(spacing: 3) {
                        Image(systemName: item.systemIcon)
                            .font(.system(size: 16, weight: isSel ? .bold : .regular))
                        Text(item.label)
                            .font(.system(size: 9.5, weight: isSel ? .black : .medium))
                            .lineLimit(1)
                    }
                    .foregroundColor(isSel ? ((mu.skin == .p5r || mu.style == .construct) ? .white : (mu.skin == .p3r ? mu.p3Cyan : mu.accent)) : (darkChrome ? mu.chromeSoft : mu.ink2))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(isSel && (mu.skin == .p5r || mu.style == .construct) ? mu.accent : Color.clear)
                    .overlay(alignment: .top) {
                        if isSel && mu.style == .construct {
                            Rectangle().fill(mu.accent2).frame(height: 3)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: (mu.skin == .p5r || mu.style == .construct) ? 0 : 10))
                }
            }
        }
        .padding(.horizontal, 6)
        .padding(.top, 4)
        .padding(.bottom, 6)
        .background(darkChrome ? (mu.skin == .p3r ? mu.p3Deep : mu.chrome) : mu.surface1)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(mu.style == .construct ? mu.accent : mu.line)
                .frame(height: mu.style == .construct ? 3 : 1)
        }
    }
}
