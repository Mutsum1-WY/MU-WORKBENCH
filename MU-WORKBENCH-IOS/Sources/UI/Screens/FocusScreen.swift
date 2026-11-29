import SwiftUI

struct FocusScreen: View {
    @ObservedObject var vm: WorkbenchViewModel
    @Environment(\.muColors) private var mu
    @State private var clockTab: Int = 0 // 0=番茄, 1=正计时, 2=倒计时

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                MuSegmentedRow(
                    items: FocusSub.allCases.map { ($0, $0.rawValue) },
                    selected: vm.focusSub,
                    onSelect: { vm.focusSub = $0 }
                )

                if vm.focusSub == .clock {
                    clockSection
                } else {
                    projectsSection
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
    }

    private var clockSection: some View {
        VStack(spacing: 12) {
            MuCard {
                VStack(spacing: 14) {
                    Picker("计时模式", selection: $clockTab) {
                        Text("番茄钟").tag(0)
                        Text("正计时").tag(1)
                        Text("倒计时").tag(2)
                    }
                    .pickerStyle(.segmented)

                    if clockTab == 0 {
                        HStack(spacing: 8) {
                            MuTactileButton(action: { vm.switchPomoMode(isBreak: false) }) {
                                MuChip(text: "专注 \(vm.state.settings.focusMinutes)m", bgColor: !vm.pomoIsBreak ? mu.accent : mu.surface3, textColor: !vm.pomoIsBreak ? .white : mu.ink2)
                            }
                            MuTactileButton(action: { vm.switchPomoMode(isBreak: true) }) {
                                MuChip(text: "休息 \(vm.state.settings.breakMinutes)m", bgColor: vm.pomoIsBreak ? mu.ok : mu.surface3, textColor: vm.pomoIsBreak ? .white : mu.ink2)
                            }
                            Spacer()
                            Text("今日完成 \(vm.state.todayPomos) 🍅")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(mu.ink2)
                        }

                        timerRing(seconds: vm.pomoLeftSec, total: vm.pomoTotalSec, color: vm.pomoIsBreak ? mu.ok : mu.accent)

                        HStack(spacing: 12) {
                            MuTactileButton(action: { vm.pomoRunning.toggle() }) {
                                Text(vm.pomoRunning ? "暂停" : "开始专注")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .background(vm.pomoIsBreak ? mu.ok : mu.accent)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                            MuTactileButton(action: { vm.resetPomodoro() }) {
                                Text("重置")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(mu.ink)
                                    .padding(.horizontal, 20)
                                    .padding(.vertical, 11)
                                    .background(mu.surface3)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                        }
                    } else if clockTab == 1 {
                        Text(formatHMS(vm.swElapsedSec))
                            .font(.system(size: 48, weight: .black, design: .monospaced))
                            .foregroundColor(mu.ink)
                            .padding(.vertical, 24)

                        HStack(spacing: 12) {
                            MuTactileButton(action: { vm.swRunning.toggle() }) {
                                Text(vm.swRunning ? "暂停" : "开始")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .background(mu.accent)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                            MuTactileButton(action: { vm.swRunning = false; vm.swElapsedSec = 0 }) {
                                Text("清零")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(mu.ink)
                                    .padding(.horizontal, 20)
                                    .padding(.vertical, 11)
                                    .background(mu.surface3)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                        }
                    } else {
                        HStack(spacing: 8) {
                            ForEach([5, 15, 30, 45, 60], id: \.self) { m in
                                MuTactileButton(action: { vm.setCountdown(minutes: m) }) {
                                    MuChip(text: "\(m)m", bgColor: vm.cdTotalSec == m * 60 ? mu.accent : mu.surface3, textColor: vm.cdTotalSec == m * 60 ? .white : mu.ink2)
                                }
                            }
                        }

                        timerRing(seconds: vm.cdLeftSec, total: vm.cdTotalSec, color: mu.accent2)

                        HStack(spacing: 12) {
                            MuTactileButton(action: { vm.cdRunning.toggle() }) {
                                Text(vm.cdRunning ? "暂停" : "开始倒计时")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .background(mu.accent)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                            MuTactileButton(action: { vm.setCountdown(minutes: max(1, vm.cdTotalSec / 60)) }) {
                                Text("重置")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(mu.ink)
                                    .padding(.horizontal, 20)
                                    .padding(.vertical, 11)
                                    .background(mu.surface3)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                        }
                    }
                }
            }
        }
    }

    private func timerRing(seconds: Int, total: Int, color: Color) -> some View {
        let progress = total > 0 ? Double(seconds) / Double(total) : 0
        return ZStack {
            Circle()
                .stroke(mu.surface3, lineWidth: 12)
                .frame(width: 190, height: 190)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(color, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .frame(width: 190, height: 190)
                .animation(.linear(duration: 0.3), value: progress)
            Text(formatMS(seconds))
                .font(.system(size: 40, weight: .black, design: .monospaced))
                .foregroundColor(mu.ink)
        }
        .padding(.vertical, 8)
    }

    private var projectsSection: some View {
        VStack(spacing: 10) {
            HStack {
                MuSectionHeader(title: "长期项目与技能树", badge: "\(vm.state.projects.count) 个")
                Spacer()
                MuTactileButton(action: {
                    vm.editingProject = nil
                    vm.showProjectEditor = true
                }) {
                    Label("新建项目", systemImage: "plus.circle.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(mu.accent)
                }
            }

            if vm.state.projects.isEmpty {
                MuCard {
                    Text("还没有长期项目，点击右上角「新建项目」追踪进度")
                        .font(.system(size: 13))
                        .foregroundColor(mu.ink2)
                }
            } else {
                ForEach(vm.state.projects) { card in
                    MuCard {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("\(card.emoji) \(card.title)")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundColor(mu.ink)
                                Spacer()
                                if !card.deadline.isEmpty {
                                    MuChip(text: "DDL \(card.deadline)", bgColor: mu.accentSoft, textColor: mu.accent)
                                }
                                Menu {
                                    Button("编辑") {
                                        vm.editingProject = card
                                        vm.showProjectEditor = true
                                    }
                                    Button("删除", role: .destructive) {
                                        vm.deleteProject(card.id)
                                    }
                                } label: {
                                    Image(systemName: "ellipsis.circle")
                                        .foregroundColor(mu.ink2)
                                }
                            }

                            ForEach(card.items) { sk in
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack {
                                        Text(sk.name).font(.system(size: 12, weight: .medium)).foregroundColor(mu.ink)
                                        Spacer()
                                        Text("\(sk.progress)%").font(.system(size: 11, design: .monospaced)).foregroundColor(mu.ink2)
                                    }
                                    ProgressView(value: Double(sk.progress), total: 100)
                                        .tint(mu.accent)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func formatMS(_ s: Int) -> String {
        String(format: "%02d:%02d", s / 60, s % 60)
    }

    private func formatHMS(_ s: Int) -> String {
        String(format: "%02d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60)
    }
}
