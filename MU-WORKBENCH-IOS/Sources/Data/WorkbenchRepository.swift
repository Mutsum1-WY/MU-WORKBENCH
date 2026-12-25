import Foundation

final class WorkbenchRepository {
    static let shared = WorkbenchRepository()
    private let fileURL: URL
    private let queue = DispatchQueue(label: "com.mu.workbench.repo", qos: .utility)

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        self.fileURL = docs.appendingPathComponent("mu_workbench_v1.json")
    }

    func hasSavedState() -> Bool {
        FileManager.default.fileExists(atPath: fileURL.path)
    }

    private static let jwWeek0MigrationKey = "mu_jw_week0_fix_v2391"

    func load() -> WorkbenchState {
        guard let data = try? Data(contentsOf: fileURL),
              var state = try? JSONDecoder().decode(WorkbenchState.self, from: data) else {
            return defaultState()
        }
        let defaults = UserDefaults.standard
        if !defaults.bool(forKey: Self.jwWeek0MigrationKey) {
            var changed = false
            if state.timetable.startMonday == "2026-08-24" {
                state.timetable.startMonday = "2026-08-31"
                if state.timetable.totalWeeks == 23 {
                    state.timetable.totalWeeks = 22
                }
                changed = true
            }
            if var td = state.timetable.data, td.startMonday == "2026-08-24" {
                td.startMonday = "2026-08-31"
                if td.totalWeeks == 23 {
                    td.totalWeeks = 22
                }
                state.timetable.data = td
                changed = true
            }
            if state.timetable.data?.source.contains("jwgl.bupt.edu.cn") == true,
               !state.timetable.user.isEmpty,
               !state.timetable.pwd.isEmpty,
               state.timetable.lastOk > 0 {
                state.timetable.lastOk = 0
                changed = true
            }
            defaults.set(true, forKey: Self.jwWeek0MigrationKey)
            if changed {
                save(state)
            }
        }
        return state
    }

    func save(_ state: WorkbenchState) {
        queue.sync {
            do {
                let encoder = JSONEncoder()
                let data = try encoder.encode(state)
                try data.write(to: fileURL, options: .atomic)
            } catch {}
        }
    }

    func exportJson(_ state: WorkbenchState) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(state),
              let text = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return text
    }

    func importJson(_ raw: String) throws -> WorkbenchState {
        guard let data = raw.data(using: .utf8) else {
            throw NSError(domain: "WorkbenchRepo", code: 1, userInfo: [NSLocalizedDescriptionKey: "无效文本"])
        }
        let state = try JSONDecoder().decode(WorkbenchState.self, from: data)
        save(state)
        return state
    }

    func defaultState() -> WorkbenchState {
        let today = TodoEngine.todayKey()
        return WorkbenchState(
            todos: [
                TodoItem(
                    id: "demo1",
                    title: "熟悉 MU WORKBENCH 原生 iOS 版",
                    type: .once,
                    date: today,
                    priority: .mid,
                    tag: "学习",
                    remindTime: "",
                    note: "支持 9 套主题风格、左滑完成/删除、云邮/门户/教务与柏油味鉴。"
                )
            ],
            projects: [
                ProjectCard(
                    id: "proj1",
                    title: "本学期目标",
                    emoji: "🎯",
                    colorKey: "blue",
                    deadline: "",
                    items: [
                        SkillItem(id: "s1", name: "高分通过核心专业课", progress: 40),
                        SkillItem(id: "s2", name: "完成阶段性竞赛项目", progress: 25)
                    ]
                )
            ]
        )
    }
}
