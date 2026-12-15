import SwiftUI

struct WorkbenchShellView: View {
    @ObservedObject var vm: WorkbenchViewModel
    @Environment(\.muColors) private var mu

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
        }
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
