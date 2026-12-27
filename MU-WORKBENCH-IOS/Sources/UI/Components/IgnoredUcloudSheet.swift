import SwiftUI

struct IgnoredUcloudSheet: View {
    @ObservedObject var vm: WorkbenchViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var showRestoreAllConfirm: Bool = false

    var body: some View {
        let ignoredItems = vm.state.ucloud.items.filter { vm.state.ucloud.ignored.contains($0.id) }
        NavigationStack {
            List {
                if ignoredItems.isEmpty {
                    Section {
                        VStack(spacing: 8) {
                            Image(systemName: "eye.slash")
                                .font(.system(size: 28))
                                .foregroundColor(.secondary)
                            Text("暂无忽略的作业")
                                .font(.headline)
                                .foregroundColor(.secondary)
                            Text("在首页点击云邮待办的「忽略」并确认后，作业会移到这里，不再在首页和日历导出中展示。")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                    }
                } else {
                    Section {
                        Text("以下作业已从首页和日历导出中隐藏，点击「复原」可重新显示。")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        ForEach(ignoredItems) { item in
                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.title)
                                        .font(.system(size: 14, weight: .semibold))
                                    HStack(spacing: 6) {
                                        if !item.siteName.isEmpty {
                                            Text(item.siteName)
                                                .font(.caption)
                                                .foregroundColor(.accentColor)
                                        }
                                        if !item.endTime.isEmpty {
                                            Text("截止 \(String(item.endTime.prefix(16)))")
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        }
                                    }
                                }
                                Spacer()
                                Button("复原") {
                                    vm.restoreUcloudTodo(item.id)
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
            .navigationTitle("忽略的作业")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !ignoredItems.isEmpty {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("全部复原") { showRestoreAllConfirm = true }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .alert("全部复原？", isPresented: $showRestoreAllConfirm) {
                Button("取消", role: .cancel) {}
                Button("全部复原") {
                    vm.restoreAllIgnoredUcloudTodos()
                }
            } message: {
                Text("确定将全部 \(ignoredItems.count) 项忽略的作业恢复到首页云邮待办吗？")
            }
        }
    }
}
