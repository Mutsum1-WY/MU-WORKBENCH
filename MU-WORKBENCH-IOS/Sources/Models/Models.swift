import Foundation
import SwiftUI

enum MainTab: Int, CaseIterable, Identifiable {
    case today = 0, calendar, focus, news, course, weijian, jwgl
    var id: Int { rawValue }

    var label: String {
        switch self {
        case .today: return "今日"
        case .calendar: return "日历"
        case .focus: return "专注"
        case .news: return "资讯"
        case .course: return "课程"
        case .weijian: return "味鉴"
        case .jwgl: return "微教务"
        }
    }

    var systemIcon: String {
        switch self {
        case .today: return "checkmark.circle.fill"
        case .calendar: return "calendar"
        case .focus: return "clock.fill"
        case .news: return "newspaper.fill"
        case .course: return "book.fill"
        case .weijian: return "fork.knife"
        case .jwgl: return "graduationcap.fill"
        }
    }
}

enum JwglSub: Int, CaseIterable, Identifiable {
    case exam = 0, grade, select
    var id: Int { rawValue }

    var label: String {
        switch self {
        case .exam: return "考试安排"
        case .grade: return "成绩查询"
        case .select: return "课程退补选"
        }
    }
}

enum FocusSub: String, CaseIterable, Identifiable {
    case clock = "时钟"
    case projects = "项目"
    var id: String { rawValue }
}

enum CourseSub: Int, CaseIterable, Identifiable {
    case course = 0, byrdocs, bonus, hw, zz
    var id: Int { rawValue }

    var label: String {
        switch self {
        case .course: return "课程"
        case .byrdocs: return "找资料"
        case .bonus: return "加分"
        case .hw: return "作业"
        case .zz: return "综测"
        }
    }
}

enum ThemeStyle: String, CaseIterable, Codable, Identifiable {
    case p5r, p3r, ios, minimal, glass, bento, brutal, clay, oled, construct
    var id: String { rawValue }

    var label: String {
        switch self {
        case .p5r: return "P5R · 红黑斜切"
        case .p3r: return "P3R · 蓝白斜切"
        case .ios: return "iOS · 灵动流体"
        case .minimal: return "极简 · 黑白网格"
        case .glass: return "玻璃 · 通透光感"
        case .bento: return "便当盒 · 模块网格"
        case .brutal: return "新粗野 · 撞色硬投影"
        case .clay: return "黏土 · 蓬松立体"
        case .oled: return "暗黑 · 纯黑微光"
        case .construct: return "构成主义 · 先锋海报"
        }
    }

    var desc: String {
        switch self {
        case .p5r: return "Persona 5 Royal 视觉致敬：米纸底、粗黑描边、硬投影与斜切角标。"
        case .p3r: return "Persona 3 Reload 视觉致敬：蓝白斜切、冰青高光与白昼/月夜双模式。"
        case .ios: return "原生 SwiftUI 物理弹簧驱动：柔和阻尼过渡、圆润分组卡片与毛玻璃层次。"
        case .minimal: return "大量留白、黑白灰与细线网格：信息清晰、加载轻快、不易过时。"
        case .glass: return "半透明卡片、彩色光斑背景与高光描边，现代感强、空间层次丰富。"
        case .bento: return "大圆角模块化卡片，今日页拼贴式网格，信息密度高且井井有条。"
        case .brutal: return "粗黑描边、硬投影与高饱和撞色，视觉冲击力强、年轻化。"
        case .clay: return "蓬松立体的大圆角、双层阴影与柔美糖果色，亲和有趣。"
        case .oled: return "纯黑底色、微光层级与低眩光强调色；始终深色，OLED 省电。"
        case .construct: return "苏俄先锋海报美学：报刊米白底纸、朱红炭黑几何色块、斜切构图与锐角边框。"
        }
    }
}

enum AccentStyle: String, CaseIterable, Codable, Identifiable {
    case blue, red, cyan, violet, mint, sunset, rose, p3blue
    var id: String { rawValue }

    var label: String {
        switch self {
        case .blue: return "主题默认"
        case .red: return "绯红"
        case .cyan: return "青碧"
        case .violet: return "紫电"
        case .mint: return "翠绿"
        case .sunset: return "落日"
        case .rose: return "樱粉"
        case .p3blue: return "月蓝"
        }
    }

    var hex: UInt32 {
        switch self {
        case .blue: return 0x007AFF
        case .red: return 0xE4002B
        case .cyan: return 0x0D7F86
        case .violet: return 0x5B32C9
        case .mint: return 0x0F7A4F
        case .sunset: return 0xD94A1E
        case .rose: return 0xC2185B
        case .p3blue: return 0x015FCC
        }
    }

    func previewHex(theme: ThemeStyle) -> UInt32 {
        guard self == .blue else { return hex }
        switch theme {
        case .ios: return 0x007AFF
        case .p3r: return 0x015FCC
        case .p5r: return 0xE4002B
        case .minimal: return 0x2B2B2B
        case .glass: return 0x6C5CE7
        case .bento: return 0xFF6B35
        case .brutal: return 0xFF3D7F
        case .clay: return 0x7C6CF2
        case .oled: return 0x0A84FF
        case .construct: return 0xD62828
        }
    }

    func displayLabel(theme: ThemeStyle) -> String {
        guard self == .blue else { return label }
        switch theme {
        case .ios: return "经典蓝（默认）"
        case .p3r: return "月海蓝（默认）"
        case .p5r: return "怪盗红（默认）"
        case .minimal: return "墨黑（默认）"
        case .glass: return "极光紫（默认）"
        case .bento: return "橘橙（默认）"
        case .brutal: return "撞色粉（默认）"
        case .clay: return "薰衣草（默认）"
        case .oled: return "夜光蓝（默认）"
        case .construct: return "先锋红（默认）"
        }
    }
}

enum TodoType: String, CaseIterable, Codable, Identifiable {
    case once, span, daily, workday, holiday, weekdays, monthlyDays = "monthly_days", intervalDays = "interval_days"
    var id: String { rawValue }

    var label: String {
        switch self {
        case .once: return "单次"
        case .span: return "跨度"
        case .daily: return "每日"
        case .workday: return "工作日"
        case .holiday: return "休息日"
        case .weekdays: return "自定义星期"
        case .monthlyDays: return "每月几号"
        case .intervalDays: return "每 N 天"
        }
    }

    var desc: String {
        switch self {
        case .once: return "仅在指定日期出现；逾期未做会自动顺延到今天"
        case .span: return "设定起止日期的长期待办；期间持续出现在今日待办，勾选一次即完成，超期未做自动顺延提醒"
        case .daily: return "每天都会出现在今日待办"
        case .workday: return "周一至周五，自动跳过法定节假日，调休补班日自动包含"
        case .holiday: return "周末及法定节假日出现，自动跳过调休工作日"
        case .weekdays: return "按选定的星期几重复"
        case .monthlyDays: return "按选定的每月 1–31 日重复；当月无此日期时自动跳过"
        case .intervalDays: return "从起始日起每隔 N 天出现一次"
        }
    }
}

enum TodoPriority: String, CaseIterable, Codable, Identifiable {
    case high, mid, low
    var id: String { rawValue }

    var sortOrder: Int {
        switch self {
        case .high: return 0
        case .mid: return 1
        case .low: return 2
        }
    }

    var label: String {
        switch self {
        case .high: return "高"
        case .mid: return "中"
        case .low: return "低"
        }
    }

    var colorHex: UInt32 {
        switch self {
        case .high: return 0xFF5D6C
        case .mid: return 0xFF9F2E
        case .low: return 0x12B981
        }
    }
}

struct SubStep: Codable, Identifiable, Equatable {
    var id: String
    var text: String
    var done: Bool = false
}

struct TodoItem: Codable, Identifiable, Equatable {
    var id: String
    var title: String
    var type: TodoType = .once
    var date: String = ""
    var endDate: String = ""
    var weekdays: [Int] = []
    var monthDays: [Int] = []
    var interval: Int = 2
    var priority: TodoPriority = .mid
    var tag: String = "学习"
    var remindTime: String = ""
    var note: String = ""
    var subSteps: [SubStep] = []
    var doneDates: [String] = []
    var postponedUntil: String = ""
    var createdAt: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
}

extension TodoItem {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        type = try c.decodeIfPresent(TodoType.self, forKey: .type) ?? .once
        date = try c.decodeIfPresent(String.self, forKey: .date) ?? ""
        endDate = try c.decodeIfPresent(String.self, forKey: .endDate) ?? ""
        weekdays = try c.decodeIfPresent([Int].self, forKey: .weekdays) ?? []
        monthDays = try c.decodeIfPresent([Int].self, forKey: .monthDays) ?? []
        interval = try c.decodeIfPresent(Int.self, forKey: .interval) ?? 2
        priority = try c.decodeIfPresent(TodoPriority.self, forKey: .priority) ?? .mid
        tag = try c.decodeIfPresent(String.self, forKey: .tag) ?? "学习"
        remindTime = try c.decodeIfPresent(String.self, forKey: .remindTime) ?? ""
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        subSteps = try c.decodeIfPresent([SubStep].self, forKey: .subSteps) ?? []
        doneDates = try c.decodeIfPresent([String].self, forKey: .doneDates) ?? []
        postponedUntil = try c.decodeIfPresent(String.self, forKey: .postponedUntil) ?? ""
        createdAt = try c.decodeIfPresent(Int64.self, forKey: .createdAt) ?? Int64(Date().timeIntervalSince1970 * 1000)
    }
}

struct SkillItem: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var progress: Int = 0
}

struct ProjectCard: Codable, Identifiable, Equatable {
    var id: String
    var title: String
    var emoji: String = "🎯"
    var colorKey: String = "blue"
    var deadline: String = ""
    var items: [SkillItem] = []
}

struct HolidayEntry: Codable, Equatable {
    var off: Bool
    var name: String = ""
}

struct PeriodSlot: Codable, Equatable {
    var no: Int
    var time: String
}

struct CourseSegment: Codable, Equatable {
    var weeks: String
    var room: String
}

struct CourseScheduleItem: Codable, Equatable {
    var name: String
    var teacher: String
    var weekdays: [Int]
    var start: Int
    var end: Int
    var weeks: String
    var room: String
    var practice: Bool = false
    var segments: [CourseSegment] = []
}

struct TimetableData: Codable, Equatable {
    var semester: String = ""
    var semesterLabel: String = ""
    var startMonday: String = ""
    var totalWeeks: Int = 19
    var fetched: String = ""
    var source: String = ""
    var periods: [PeriodSlot] = []
    var courses: [CourseScheduleItem] = []
}

struct TimetableConfig: Codable, Equatable {
    var user: String = ""
    var pwd: String = ""
    var auto: Bool = true
    var cookie: String = ""
    var startMonday: String = ""
    var totalWeeks: Int = 0
    var data: TimetableData? = nil
    var fetched: String = ""
    var lastOk: Int64 = 0
    var lastError: String = ""
    var trace: [String] = []
}

struct UcloudTodoItem: Codable, Identifiable, Equatable {
    var id: String
    var title: String
    var endTime: String = ""
    var siteName: String = ""
    var type: Int = 3
    var activityType: String = ""
    var content: String = ""
}

struct UcloudDetailCache: Codable, Equatable {
    var content: String = ""
    var fullMark: Double = 0.0
    var chapter: String = ""
    var attachments: Int = 0
    var beginTime: String = ""
    var endTime: String = ""
    var fetchedAt: Int64 = 0
    var error: String = ""
}

struct UcloudConfig: Codable, Equatable {
    var on: Bool = true
    var id: String = ""
    var pwd: String = ""
    var token: String = ""
    var refreshToken: String = ""
    var userId: String = ""
    var userInfoId: String = ""
    var identity: String = ""
    var roleId: String = ""
    var roleName: String = ""
    var tokenAt: Int64 = 0
    var lastSync: Int64 = 0
    var lastError: String = ""
    var alertOn: Bool = true
    var seen: [String] = []
    var seenInit: Bool = false
    var courseMap: [String: String] = [:]
    var details: [String: UcloudDetailCache] = [:]
    var trace: [String] = []
    var items: [UcloudTodoItem] = []
    var done: [String] = []
    var ignored: [String] = []

    init(
        on: Bool = true,
        id: String = "",
        pwd: String = "",
        token: String = "",
        refreshToken: String = "",
        userId: String = "",
        userInfoId: String = "",
        identity: String = "",
        roleId: String = "",
        roleName: String = "",
        tokenAt: Int64 = 0,
        lastSync: Int64 = 0,
        lastError: String = "",
        alertOn: Bool = true,
        seen: [String] = [],
        seenInit: Bool = false,
        courseMap: [String: String] = [:],
        details: [String: UcloudDetailCache] = [:],
        trace: [String] = [],
        items: [UcloudTodoItem] = [],
        done: [String] = [],
        ignored: [String] = []
    ) {
        self.on = on
        self.id = id
        self.pwd = pwd
        self.token = token
        self.refreshToken = refreshToken
        self.userId = userId
        self.userInfoId = userInfoId
        self.identity = identity
        self.roleId = roleId
        self.roleName = roleName
        self.tokenAt = tokenAt
        self.lastSync = lastSync
        self.lastError = lastError
        self.alertOn = alertOn
        self.seen = seen
        self.seenInit = seenInit
        self.courseMap = courseMap
        self.details = details
        self.trace = trace
        self.items = items
        self.done = done
        self.ignored = ignored
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        on = try c.decodeIfPresent(Bool.self, forKey: .on) ?? true
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? ""
        pwd = try c.decodeIfPresent(String.self, forKey: .pwd) ?? ""
        token = try c.decodeIfPresent(String.self, forKey: .token) ?? ""
        refreshToken = try c.decodeIfPresent(String.self, forKey: .refreshToken) ?? ""
        userId = try c.decodeIfPresent(String.self, forKey: .userId) ?? ""
        userInfoId = try c.decodeIfPresent(String.self, forKey: .userInfoId) ?? ""
        identity = try c.decodeIfPresent(String.self, forKey: .identity) ?? ""
        roleId = try c.decodeIfPresent(String.self, forKey: .roleId) ?? ""
        roleName = try c.decodeIfPresent(String.self, forKey: .roleName) ?? ""
        tokenAt = try c.decodeIfPresent(Int64.self, forKey: .tokenAt) ?? 0
        lastSync = try c.decodeIfPresent(Int64.self, forKey: .lastSync) ?? 0
        lastError = try c.decodeIfPresent(String.self, forKey: .lastError) ?? ""
        alertOn = try c.decodeIfPresent(Bool.self, forKey: .alertOn) ?? true
        seen = try c.decodeIfPresent([String].self, forKey: .seen) ?? []
        seenInit = try c.decodeIfPresent(Bool.self, forKey: .seenInit) ?? false
        courseMap = try c.decodeIfPresent([String: String].self, forKey: .courseMap) ?? [:]
        details = try c.decodeIfPresent([String: UcloudDetailCache].self, forKey: .details) ?? [:]
        trace = try c.decodeIfPresent([String].self, forKey: .trace) ?? []
        items = try c.decodeIfPresent([UcloudTodoItem].self, forKey: .items) ?? []
        done = try c.decodeIfPresent([String].self, forKey: .done) ?? []
        ignored = try c.decodeIfPresent([String].self, forKey: .ignored) ?? []
    }
}

struct HwTerm: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var isCurrent: Bool = false
}

struct HwCourse: Codable, Identifiable, Equatable {
    var id: String { siteId }
    var siteId: String
    var termId: String
    var name: String
    var teacher: String = ""
    var termName: String = ""
}

struct HwAttachment: Codable, Equatable {
    var resourceId: String
    var name: String
    var sizeText: String = ""
    var ext: String = ""
    var recordFlag: Int = 0
}

struct HwExcellentItem: Codable, Equatable {
    var audiencesId: String
    var teamId: String = ""
    var userId: String
    var account: String
    var realName: String
    var className: String
    var score: String
    var submitTime: String
    var content: String = ""
    var comment: String = ""
    var files: [HwAttachment] = []
}

struct HwSubmissionItem: Codable, Identifiable, Equatable {
    var id: String
    var siteId: String
    var courseName: String
    var title: String
    var chapterName: String = ""
    var submitTime: String = ""
    var gradeTime: String = ""
    var gradeLocal: Bool = false
    var endTime: String = ""
    var isOverTime: Bool = false
    var status: Int = 0
    var score: String = ""
    var comment: String = ""
    var groupScore: String = ""
    var evalAvgScore: String = ""
    var evalInfos: String = ""
    var myContent: String = ""
    var myFiles: [HwAttachment] = []
    var excellent: [HwExcellentItem] = []
    var mergedCount: Int = 1
    var gradedSeenAt: Int64 = 0
}

struct HwTermCache: Codable, Equatable {
    var termId: String
    var fetchedAt: Int64 = 0
    var items: [HwSubmissionItem] = []
    var err: String = ""
}

struct HwArchiveState: Codable, Equatable {
    var terms: [HwTerm] = []
    var courses: [HwCourse] = []
    var byTerm: [String: HwTermCache] = [:]
    var fetchedAt: Int64 = 0
    var lastError: String = ""
    var gradedSeen: [String: Int64] = [:]
}

struct PortalAttachment: Codable, Equatable {
    var name: String
    var url: String
}

struct PortalBlock: Codable, Equatable {
    var type: String
    var text: String = ""
    var src: String = ""
    var altSrc: String = ""
    var level: Int = 2
    var width: Int = 0
}

struct PortalLectureMeta: Codable, Equatable {
    var whenText: String = ""
    var who: String = ""
    var host: String = ""
    var whereText: String = ""
    var abstractText: String = ""
}

struct PortalArticle: Codable, Identifiable, Equatable {
    var id: String
    var kind: String
    var title: String
    var url: String
    var dept: String = ""
    var date: String = ""
    var bodyText: String = ""
    var blocks: [PortalBlock] = []
    var imageCount: Int = 0
    var lecture: PortalLectureMeta? = nil
    var detailFetched: Bool = false
    var attachments: [PortalAttachment] = []
    var isNew: Bool = false
}

struct PortalConfig: Codable, Equatable {
    var on: Bool = true
    var kind: String = "notice"
    var cookieJarJson: String = ""
    var lastSync: Int64 = 0
    var lastError: String = ""
    var notices: [PortalArticle] = []
    var lectures: [PortalArticle] = []
    var seen: [String] = []
    var seenInit: Bool = false
}

struct CourseMajorInfo: Equatable, Identifiable {
    var id: String { key }
    var key: String
    var shortName: String
    var fullName: String
    var structureDesc: String
}

struct CourseCatalogItem: Equatable, Identifiable {
    var id: String { "\(code)_\(name)" }
    var code: String
    var name: String
    var module: String
    var credits: Double
    var hours: Double
    var practiceHours: Double
    var termSpec: String
    var minTerm: Int
    var requiredType: String
    var examType: String
    var difficulty: Double
    var zzFlag: Int
    var note: String
}

struct CourseCatalog {
    var gradCredits: Int
    var majors: [CourseMajorInfo]
    var byMajor: [String: [CourseCatalogItem]]
}

struct BonusEntry: Codable, Identifiable, Equatable {
    var id: String
    var title: String
    var pi: Double
    var tui: Double
    var ach: Bool = false
    var hours: Double = 0.0
    var cat: String = "竞赛"
    var note: String = ""
}

struct BonusState: Codable, Equatable {
    var entries: [BonusEntry] = []
    var hasCityDc: Bool = false
}

struct BonusGradeRule: Equatable { var key: String; var name: String; var rule: String }
struct BonusLevel: Equatable { var key: String; var name: String; var pi: [Double]; var tui: [Double?]; var src: String; var note: String }
struct BonusComp: Equatable { var level: String; var name: String }
struct BonusOther: Equatable { var key: String; var cat: String; var name: String; var pi: Double; var tui: Double; var h: Double; var p: Double; var ach: Bool; var note: String }
struct BonusStep: Equatable { var title: String; var desc: String; var src: String }
struct BonusDoc: Equatable { var title: String; var no: String; var org: String; var url: String; var keyPoint: String; var primary: Bool }

struct BonusData {
    var grades: [BonusGradeRule]
    var levels: [BonusLevel]
    var comps: [BonusComp]
    var others: [BonusOther]
    var steps: [BonusStep]
    var traps: [String]
    var docs: [BonusDoc]
}

struct ZzCustomCourse: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var credit: String
    var score: String
}

struct ZzDeductItem: Equatable, Identifiable {
    var id: String { key }
    var key: String
    var label: String
    var desc: String
    var minPoint: Double
    var maxPoint: Double
}

struct ZzDevItem: Equatable, Identifiable {
    var id: String { key }
    var key: String
    var category: String
    var label: String
    var maxPoint: Double
    var desc: String
}

struct ZzRuleSection: Equatable { var no: String; var title: String; var body: String }
struct ZzRuleChapter: Equatable { var no: String; var title: String; var sections: [ZzRuleSection] }

struct ZzData {
    var deductItems: [ZzDeductItem]
    var devItems: [ZzDevItem]
    var notes: [String]
    var principles: [String]
    var chapters: [ZzRuleChapter]
    var metaTitle: String
    var metaOrg: String
    var metaUrl: String
}

struct ZzState: Codable, Equatable {
    var major: String = "se"
    var selfScore: String = ""
    var peerScore: String = ""
    var counselorScore: String = ""
    var deduct: [String: String] = [:]
    var courseScores: [String: String] = [:]
    var customCourses: [ZzCustomCourse] = []
    var physicalTest: String = ""
    var exerciseScore: String = ""
    var activityEval: String = ""
    var devScores: [String: String] = [:]
}

struct SettingsState: Codable, Equatable {
    var theme: ThemeStyle = .p5r
    var accent: AccentStyle = .blue
    var focusMinutes: Int = 25
    var breakMinutes: Int = 5
    var remindOn: Bool = true
    var summaryTime: String = "08:30"
    var summaryOn: Bool = false
    var soundLevel: Int = 2
    var keepAliveOn: Bool = false
    var bgCheckOn: Bool = false
    var bgCheckUc: Bool = true
    var bgCheckPt: Bool = true
    var bgCheckWifiOnly: Bool = false
    var courseMajor: String = "se"
    var kExam: Double = 1.25
    var kDiff: Double = 1.0
    var kOut: Double = 0.15
}

struct JwStudentProfile: Codable, Equatable {
    var name: String = ""
    var studentId: String = ""
    var college: String = ""
    var major: String = ""
    var className: String = ""
}

struct JwExamItem: Codable, Identifiable, Equatable {
    var id: String
    var courseCode: String = ""
    var courseName: String = ""
    var classNo: String = ""
    var teacher: String = ""
    var timeText: String = ""
    var startDate: String = ""
    var startTime: String = ""
    var endTime: String = ""
    var campus: String = ""
    var building: String = ""
    var room: String = ""
    var seatNo: String = ""
    var ticketNo: String = ""
    var arrangeType: String = ""
    var examMethod: String = ""
    var deferred: String = ""
    var remark: String = ""
}

struct JwGradeItem: Codable, Identifiable, Equatable {
    var id: String
    var term: String = ""
    var courseCode: String = ""
    var courseName: String = ""
    var groupName: String = ""
    var scoreText: String = ""
    var scoreNum: Double? = nil
    var scoreFlag: String = ""
    var credit: Double = 0.0
    var hours: Double = 0.0
    var gpa: Double? = nil
    var retakeTerm: String = ""
    var examMode: String = ""
    var courseAttr: String = ""
    var courseNature: String = ""
}

struct JwSelectRound: Codable, Identifiable, Equatable {
    var id: String
    var term: String = ""
    var name: String = ""
    var timeRange: String = ""
    var enterUrl: String = ""
}

struct JwSelectedCourse: Codable, Identifiable, Equatable {
    var id: String
    var term: String = ""
    var courseCode: String = ""
    var courseName: String = ""
    var teacher: String = ""
    var hours: Double = 0.0
    var credit: Double = 0.0
    var attr: String = ""
    var nature: String = ""
    var exemptListen: String = ""
    var studyType: String = ""
    var jx0404id: String = ""
}

struct JwCandidateCourse: Identifiable, Equatable {
    var id: String { jx0404id }
    var jx0404id: String
    var courseCode: String = ""
    var courseName: String = ""
    var teacher: String = ""
    var credit: Double = 0.0
    var hours: Double = 0.0
    var timeText: String = ""
    var room: String = ""
    var remainCount: Int = 0
    var conflictText: String = ""
    var categoryKey: String = "xx"
}

struct JwglCacheState: Codable, Equatable {
    var profile: JwStudentProfile = JwStudentProfile()
    var terms: [String] = []
    var selectedExamTerm: String = ""
    var selectedExamType: String = ""
    var exams: [JwExamItem] = []
    var selectedGradeTerm: String = ""
    var gradeShowMode: String = "max"
    var grades: [JwGradeItem] = []
    var selectedCourseTerm: String = ""
    var selectedCourses: [JwSelectedCourse] = []
    var rounds: [JwSelectRound] = []
    var lastSync: Int64 = 0
    var lastError: String = ""
}

struct WorkbenchState: Codable, Equatable {
    var todos: [TodoItem] = []
    var projects: [ProjectCard] = []
    var settings: SettingsState = SettingsState()
    var holidayManual: [String: HolidayEntry] = [:]
    var holidayCache: [String: [String: HolidayEntry]] = [:]
    var todayPomos: Int = 0
    var todayPomoDate: String = ""
    var timetable: TimetableConfig = TimetableConfig()
    var ucloud: UcloudConfig = UcloudConfig()
    var portal: PortalConfig = PortalConfig()
    var hw: HwArchiveState = HwArchiveState()
    var bonus: BonusState = BonusState()
    var zz: ZzState = ZzState()
    var jwgl: JwglCacheState = JwglCacheState()

    init(
        todos: [TodoItem] = [],
        projects: [ProjectCard] = [],
        settings: SettingsState = SettingsState(),
        holidayManual: [String: HolidayEntry] = [:],
        holidayCache: [String: [String: HolidayEntry]] = [:],
        todayPomos: Int = 0,
        todayPomoDate: String = "",
        timetable: TimetableConfig = TimetableConfig(),
        ucloud: UcloudConfig = UcloudConfig(),
        portal: PortalConfig = PortalConfig(),
        hw: HwArchiveState = HwArchiveState(),
        bonus: BonusState = BonusState(),
        zz: ZzState = ZzState(),
        jwgl: JwglCacheState = JwglCacheState()
    ) {
        self.todos = todos
        self.projects = projects
        self.settings = settings
        self.holidayManual = holidayManual
        self.holidayCache = holidayCache
        self.todayPomos = todayPomos
        self.todayPomoDate = todayPomoDate
        self.timetable = timetable
        self.ucloud = ucloud
        self.portal = portal
        self.hw = hw
        self.bonus = bonus
        self.zz = zz
        self.jwgl = jwgl
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        todos = try c.decodeIfPresent([TodoItem].self, forKey: .todos) ?? []
        projects = try c.decodeIfPresent([ProjectCard].self, forKey: .projects) ?? []
        settings = try c.decodeIfPresent(SettingsState.self, forKey: .settings) ?? SettingsState()
        holidayManual = try c.decodeIfPresent([String: HolidayEntry].self, forKey: .holidayManual) ?? [:]
        holidayCache = try c.decodeIfPresent([String: [String: HolidayEntry]].self, forKey: .holidayCache) ?? [:]
        todayPomos = try c.decodeIfPresent(Int.self, forKey: .todayPomos) ?? 0
        todayPomoDate = try c.decodeIfPresent(String.self, forKey: .todayPomoDate) ?? ""
        timetable = try c.decodeIfPresent(TimetableConfig.self, forKey: .timetable) ?? TimetableConfig()
        ucloud = try c.decodeIfPresent(UcloudConfig.self, forKey: .ucloud) ?? UcloudConfig()
        portal = try c.decodeIfPresent(PortalConfig.self, forKey: .portal) ?? PortalConfig()
        hw = try c.decodeIfPresent(HwArchiveState.self, forKey: .hw) ?? HwArchiveState()
        bonus = try c.decodeIfPresent(BonusState.self, forKey: .bonus) ?? BonusState()
        zz = try c.decodeIfPresent(ZzState.self, forKey: .zz) ?? ZzState()
        jwgl = try c.decodeIfPresent(JwglCacheState.self, forKey: .jwgl) ?? JwglCacheState()
    }
}
