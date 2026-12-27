import SwiftUI

struct IcsExportSheet: View {
    @ObservedObject var vm: WorkbenchViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var options = IcsExporter.Options()
    @State private var preparedURL: URL? = nil

    var body: some View {
        let result = IcsExporter.generate(
            state: vm.state,
            timetable: vm.effectiveTimetable(),
            builtinHolidays: vm.builtinHolidays,
            options: options
        )
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("预计导出 \(result.stats.total) 条日程")
                            .font(.headline)
                        Text("标准 RFC 5545 .ics 格式，导出后选择「添加到日历」即可同步到系统日历。")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                Section("包含内容") {
                    Toggle("课表课程（\(result.stats.courses) 节）", isOn: $options.includeCourses)
                    Toggle("个人待办（\(result.stats.todos) 条）", isOn: $options.includeTodos)
                    Toggle("教务考试（\(result.stats.exams) 场）", isOn: $options.includeExams)
                    Toggle("云邮作业与测验（\(result.stats.ucloud) 项）", isOn: $options.includeUcloud)
                    Toggle("项目截止日期（\(result.stats.projects) 项）", isOn: $options.includeProjects)
                }

                Section("选项") {
                    Toggle("附带提前提醒（VALARM）", isOn: $options.includeAlarms)
                    Toggle("包含已完成待办 / 云邮", isOn: $options.includeCompletedTodos)
                }

                Section {
                    if let url = preparedURL, result.stats.total > 0 {
                        ShareLink(item: url) {
                            Label("分享 / 添加到系统日历 (.ics)", systemImage: "calendar.badge.plus")
                                .frame(maxWidth: .infinity)
                        }
                    } else {
                        Text(result.stats.total == 0 ? "当前没有可导出的日程" : "正在准备日历文件...")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .navigationTitle("导出日历 (.ics)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .onAppear { regenerate() }
            .onChange(of: options) { _ in regenerate() }
        }
    }

    private func regenerate() {
        preparedURL = IcsExporter.writeTempFile(
            state: vm.state,
            timetable: vm.effectiveTimetable(),
            builtinHolidays: vm.builtinHolidays,
            options: options
        )
    }
}
