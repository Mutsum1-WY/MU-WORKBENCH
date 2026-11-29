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
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text("MU WORKBENCH")
                    .font(.system(size: 10, weight: .black))
                    .tracking(1.4)
                    .foregroundColor(mu.skin == .ios ? mu.accent : mu.chromeSoft)
                Text(vm.tab.label)
                    .font(.system(size: 20, weight: .black))
                    .foregroundColor(mu.skin == .ios ? mu.ink : .white)
            }
            Spacer()
            HStack(spacing: 10) {
                MuTactileButton(action: {
                    vm.qrResult = nil
                    vm.showQrScanner = true
                }) {
                    Image(systemName: "qrcode.viewfinder")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(mu.skin == .ios ? mu.ink : .white)
                        .padding(8)
                        .background((mu.skin == .ios ? mu.surface3 : Color.white).opacity(0.14))
                        .clipShape(Circle())
                }

                MuTactileButton(action: { vm.showSettings = true }) {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(mu.skin == .ios ? mu.ink : .white)
                        .padding(8)
                        .background((mu.skin == .ios ? mu.surface3 : Color.white).opacity(0.14))
                        .clipShape(Circle())
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(mu.skin == .ios ? mu.surface1 : (mu.skin == .p3r ? mu.p3Deep : mu.chrome))
        .overlay(alignment: .bottom) {
            Rectangle().fill(mu.line).frame(height: 1)
        }
    }

    private var bottomTabBar: some View {
        HStack(spacing: 2) {
            ForEach(MainTab.allCases) { item in
                let isSel = vm.tab == item
                MuTactileButton(action: {
                    MuHaptic.selection()
                    vm.tab = item
                }) {
                    VStack(spacing: 3) {
                        Image(systemName: item.systemIcon)
                            .font(.system(size: 17, weight: isSel ? .bold : .regular))
                        Text(item.label)
                            .font(.system(size: 10, weight: isSel ? .black : .medium))
                    }
                    .foregroundColor(isSel ? (mu.skin == .p5r ? .white : (mu.skin == .p3r ? mu.p3Cyan : mu.accent)) : (mu.skin == .ios ? mu.ink2 : mu.chromeSoft))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(isSel && mu.skin == .p5r ? mu.accent : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: mu.skin == .p5r ? 0 : 10))
                }
            }
        }
        .padding(.horizontal, 6)
        .padding(.top, 4)
        .padding(.bottom, 6)
        .background(mu.skin == .ios ? mu.surface1 : (mu.skin == .p3r ? mu.p3Deep : mu.chrome))
        .overlay(alignment: .top) {
            Rectangle().fill(mu.line).frame(height: 1)
        }
    }
}
