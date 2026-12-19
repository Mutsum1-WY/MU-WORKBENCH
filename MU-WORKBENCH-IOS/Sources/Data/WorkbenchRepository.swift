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

    func load() -> WorkbenchState {
        guard let data = try? Data(contentsOf: fileURL),
              let state = try? JSONDecoder().decode(WorkbenchState.self, from: data) else {
            return defaultState()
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
