import Foundation

enum AssetsLoader {

    private static func readData(_ name: String) -> Data? {
        let base = (name as NSString).deletingPathExtension
        let ext = (name as NSString).pathExtension
        if let url = Bundle.main.url(forResource: base, withExtension: ext, subdirectory: "data")
            ?? Bundle.main.url(forResource: base, withExtension: ext) {
            return try? Data(contentsOf: url)
        }
        return nil
    }

    static func loadWelcomeText() -> String {
        guard let data = readData("welcome.txt"),
              let raw = String(data: data, encoding: .utf8) else {
            return "欢迎使用 MU WORKBENCH！这是一款面向北邮同学的个人工作台，整合待办、课表、专注、资讯、课程与微教务等常用功能。"
        }
        let cleaned = raw
            .replacingOccurrences(of: "\u{FEFF}", with: "")
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty
            ? "欢迎使用 MU WORKBENCH！这是一款面向北邮同学的个人工作台，整合待办、课表、专注、资讯、课程与微教务等常用功能。"
            : cleaned
    }

    private static func jsonObj(_ name: String) -> [String: Any] {
        guard let data = readData(name),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return [:]
        }
        return obj
    }

    static func loadBuiltinHolidays() -> [String: HolidayEntry] {
        let root = jsonObj("holidays.json")
        var out: [String: HolidayEntry] = [:]
        for (_, value) in root {
            guard let arr = value as? [[Any]] else { continue }
            for row in arr {
                let date = (row.first as? String) ?? ""
                let offNum = (row.count > 1 ? (row[1] as? NSNumber)?.intValue : 0) ?? 0
                let name = (row.count > 2 ? (row[2] as? String) : "") ?? ""
                if !date.isEmpty {
                    out[date] = HolidayEntry(off: offNum != 0, name: name)
                }
            }
        }
        return out
    }

    static func loadBuiltinTimetable() -> TimetableData {
        parseTimetableJson(jsonObj("kb_builtin.json"))
    }

    static func parseTimetableJson(_ o: [String: Any]) -> TimetableData {
        let meta = (o["meta"] as? [String: Any]) ?? [:]
        var periods: [PeriodSlot] = []
        if let pArr = o["periods"] as? [[String: Any]] {
            for p in pArr {
                let no = (p["no"] as? NSNumber)?.intValue ?? 0
                let time = (p["time"] as? String) ?? ""
                periods.append(PeriodSlot(no: no, time: time))
            }
        }
        var courses: [CourseScheduleItem] = []
        if let cArr = o["courses"] as? [[String: Any]] {
            for c in cArr {
                let wds = ((c["weekdays"] as? [NSNumber]) ?? []).map { $0.intValue }
                var segs: [CourseSegment] = []
                if let sArr = c["segments"] as? [[String: Any]] {
                    for sg in sArr {
                        segs.append(CourseSegment(
                            weeks: (sg["weeks"] as? String) ?? "",
                            room: (sg["room"] as? String) ?? ""
                        ))
                    }
                }
                courses.append(CourseScheduleItem(
                    name: (c["name"] as? String) ?? "",
                    teacher: (c["teacher"] as? String) ?? "",
                    weekdays: wds,
                    start: (c["start"] as? NSNumber)?.intValue ?? 1,
                    end: (c["end"] as? NSNumber)?.intValue ?? 1,
                    weeks: (c["weeks"] as? String) ?? "",
                    room: (c["room"] as? String) ?? "",
                    practice: (c["practice"] as? Bool) ?? false,
                    segments: segs
                ))
            }
        }
        return TimetableData(
            semester: (meta["semester"] as? String) ?? "",
            semesterLabel: (meta["semesterLabel"] as? String) ?? "",
            startMonday: (meta["startMonday"] as? String) ?? "",
            totalWeeks: (meta["totalWeeks"] as? NSNumber)?.intValue ?? 19,
            fetched: (meta["fetched"] as? String) ?? "",
            source: (meta["source"] as? String) ?? "",
            periods: periods,
            courses: courses
        )
    }

    static func loadCourseCatalog() -> CourseCatalog {
        let root = jsonObj("cr_data.json")
        let grad = (root["grad"] as? NSNumber)?.intValue ?? 145
        var majors: [CourseMajorInfo] = []
        if let mArr = root["majors"] as? [[Any]] {
            for row in mArr {
                majors.append(CourseMajorInfo(
                    key: row.count > 0 ? "\(row[0])" : "",
                    shortName: row.count > 1 ? "\(row[1])" : "",
                    fullName: row.count > 2 ? "\(row[2])" : "",
                    structureDesc: row.count > 3 ? "\(row[3])" : ""
                ))
            }
        }
        var pool: [CourseCatalogItem] = []
        if let pArr = root["pool"] as? [[Any]] {
            for p in pArr {
                let ts = p.count > 6 ? "\(p[6])" : ""
                let minT = ts.firstMatchInt() ?? 0
                pool.append(CourseCatalogItem(
                    code: p.count > 0 ? "\(p[0])" : "",
                    name: p.count > 1 ? "\(p[1])" : "",
                    module: p.count > 2 ? "\(p[2])" : "",
                    credits: p.count > 3 ? ((p[3] as? NSNumber)?.doubleValue ?? 0.0) : 0.0,
                    hours: p.count > 4 ? ((p[4] as? NSNumber)?.doubleValue ?? 0.0) : 0.0,
                    practiceHours: p.count > 5 ? ((p[5] as? NSNumber)?.doubleValue ?? 0.0) : 0.0,
                    termSpec: ts,
                    minTerm: minT,
                    requiredType: p.count > 7 ? "\(p[7])" : "",
                    examType: p.count > 8 ? "\(p[8])" : "",
                    difficulty: p.count > 9 ? ((p[9] as? NSNumber)?.doubleValue ?? 1.0) : 1.0,
                    zzFlag: p.count > 10 ? ((p[10] as? NSNumber)?.intValue ?? 0) : 0,
                    note: p.count > 11 ? "\(p[11])" : ""
                ))
            }
        }
        var byMajor: [String: [CourseCatalogItem]] = [:]
        if let idx = root["idx"] as? [String: [NSNumber]] {
            for (mk, arr) in idx {
                var list: [CourseCatalogItem] = []
                for num in arr {
                    let k = num.intValue
                    if k >= 0 && k < pool.count { list.append(pool[k]) }
                }
                byMajor[mk] = list
            }
        }
        return CourseCatalog(gradCredits: grad, majors: majors, byMajor: byMajor)
    }

    static func loadBonusData() -> BonusData {
        let root = jsonObj("bonus_data.json")
        var grades: [BonusGradeRule] = []
        for o in (root["grades"] as? [[String: Any]]) ?? [] {
            grades.append(BonusGradeRule(key: (o["k"] as? String) ?? "", name: (o["n"] as? String) ?? "", rule: (o["rule"] as? String) ?? ""))
        }
        var levels: [BonusLevel] = []
        for o in (root["levels"] as? [[String: Any]]) ?? [] {
            let pi = ((o["pi"] as? [NSNumber]) ?? []).map { $0.doubleValue }
            let tuiRaw = (o["tui"] as? [Any]) ?? []
            let tui: [Double?] = tuiRaw.map { ($0 as? NSNumber)?.doubleValue }
            levels.append(BonusLevel(
                key: (o["k"] as? String) ?? "",
                name: (o["n"] as? String) ?? "",
                pi: pi,
                tui: tui,
                src: (o["src"] as? String) ?? "",
                note: (o["note"] as? String) ?? ""
            ))
        }
        var comps: [BonusComp] = []
        for row in (root["comps"] as? [[Any]]) ?? [] {
            comps.append(BonusComp(level: row.count > 0 ? "\(row[0])" : "", name: row.count > 1 ? "\(row[1])" : ""))
        }
        var others: [BonusOther] = []
        for o in (root["others"] as? [[String: Any]]) ?? [] {
            others.append(BonusOther(
                key: (o["k"] as? String) ?? "",
                cat: (o["cat"] as? String) ?? "",
                name: (o["n"] as? String) ?? "",
                pi: (o["pi"] as? NSNumber)?.doubleValue ?? 0.0,
                tui: (o["tui"] as? NSNumber)?.doubleValue ?? 0.0,
                h: (o["h"] as? NSNumber)?.doubleValue ?? 0.0,
                p: (o["p"] as? NSNumber)?.doubleValue ?? 0.0,
                ach: ((o["ach"] as? NSNumber)?.intValue ?? 0) != 0,
                note: (o["note"] as? String) ?? ""
            ))
        }
        var steps: [BonusStep] = []
        for o in (root["steps"] as? [[String: Any]]) ?? [] {
            steps.append(BonusStep(title: (o["t"] as? String) ?? "", desc: (o["d"] as? String) ?? "", src: (o["src"] as? String) ?? ""))
        }
        let traps = (root["traps"] as? [String]) ?? []
        var docs: [BonusDoc] = []
        for o in (root["docs"] as? [[String: Any]]) ?? [] {
            docs.append(BonusDoc(
                title: (o["t"] as? String) ?? "",
                no: (o["no"] as? String) ?? "",
                org: (o["org"] as? String) ?? "",
                url: (o["url"] as? String) ?? "",
                keyPoint: (o["key"] as? String) ?? "",
                primary: ((o["primary"] as? NSNumber)?.intValue ?? 0) != 0
            ))
        }
        return BonusData(grades: grades, levels: levels, comps: comps, others: others, steps: steps, traps: traps, docs: docs)
    }

    static func loadZzData() -> ZzData {
        let root = jsonObj("zz_data.json")
        var deduct: [ZzDeductItem] = []
        if let basic = root["basic"] as? [String: Any], let arr = basic["deduct"] as? [[String: Any]] {
            for (i, o) in arr.enumerated() {
                deduct.append(ZzDeductItem(
                    key: (o["k"] as? String) ?? "d\(i)",
                    label: (o["n"] as? String) ?? (o["t"] as? String) ?? "扣分项",
                    desc: (o["desc"] as? String) ?? "",
                    minPoint: (o["min"] as? NSNumber)?.doubleValue ?? 0.0,
                    maxPoint: (o["max"] as? NSNumber)?.doubleValue ?? 10.0
                ))
            }
        }
        var dev: [ZzDevItem] = []
        if let devObj = root["dev"] as? [String: Any],
           let other = devObj["other"] as? [String: Any],
           let arr = other["items"] as? [[String: Any]] {
            for (i, o) in arr.enumerated() {
                let ex = (o["examples"] as? [String])?.first ?? ""
                dev.append(ZzDevItem(
                    key: (o["k"] as? String) ?? "dev\(i)",
                    category: "其他发展素质（上限 60 分）",
                    label: (o["n"] as? String) ?? (o["t"] as? String) ?? "",
                    maxPoint: (o["max"] as? NSNumber)?.doubleValue ?? 10.0,
                    desc: ex
                ))
            }
        }
        let notes = (root["notes"] as? [String]) ?? []
        let principles = (root["principles"] as? [String]) ?? []
        var chapters: [ZzRuleChapter] = []
        for ch in (root["chapters"] as? [[String: Any]]) ?? [] {
            var secs: [ZzRuleSection] = []
            for so in (ch["sections"] as? [[String: Any]]) ?? [] {
                secs.append(ZzRuleSection(
                    no: (so["no"] as? String) ?? "",
                    title: (so["title"] as? String) ?? "",
                    body: (so["body"] as? String) ?? ""
                ))
            }
            chapters.append(ZzRuleChapter(no: (ch["no"] as? String) ?? "", title: (ch["title"] as? String) ?? "", sections: secs))
        }
        let meta = (root["meta"] as? [String: Any]) ?? [:]
        return ZzData(
            deductItems: deduct,
            devItems: dev,
            notes: notes,
            principles: principles,
            chapters: chapters,
            metaTitle: ((meta["title"] as? String).flatMap { $0.isEmpty ? nil : $0 }) ?? "北京邮电大学本科生综合素质评价办法",
            metaOrg: ((meta["org"] as? String).flatMap { $0.isEmpty ? nil : $0 }) ?? "北京邮电大学学生处",
            metaUrl: (meta["url"] as? String) ?? ""
        )
    }
}

private extension String {
    func firstMatchInt() -> Int? {
        guard let range = self.range(of: #"\d+"#, options: .regularExpression) else { return nil }
        return Int(self[range])
    }
}
