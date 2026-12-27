package com.mu.workbench.data

import androidx.compose.runtime.Immutable

enum class ThemeStyle(val key: String, val label: String, val desc: String) {
    P5R("p5r", "P5R · 红黑斜切", "Persona 5 Royal 视觉致敬：米纸底、粗黑描边、硬投影与斜切角标。"),
    P3R("p3r", "P3R · 蓝白斜切", "Persona 3 Reload 视觉致敬：蓝白斜切、冰青高光与白昼/月夜双模式。"),
    IOS("ios", "iOS · 灵动流体", "原生 Jetpack Compose 物理弹簧驱动：柔和阻尼过渡、圆润分组卡片与毛玻璃层次。"),
    MINIMAL("minimal", "极简 · 黑白网格", "大量留白、黑白灰与细线网格：信息清晰、加载轻快、不易过时。"),
    GLASS("glass", "玻璃 · 通透光感", "半透明卡片、彩色光斑背景与高光描边，现代感强、空间层次丰富。"),
    BENTO("bento", "便当盒 · 模块网格", "大圆角模块化卡片，今日页拼贴式网格，信息密度高且井井有条。"),
    BRUTAL("brutal", "新粗野 · 撞色硬投影", "粗黑描边、硬投影与高饱和撞色，视觉冲击力强、年轻化。"),
    CLAY("clay", "黏土 · 蓬松立体", "蓬松立体的大圆角、双层阴影与柔美糖果色，亲和有趣。"),
    OLED("oled", "暗黑 · 纯黑微光", "纯黑底色、微光层级与低眩光强调色；始终深色，OLED 省电。"),
    CONSTRUCT("construct", "构成主义 · 先锋海报", "苏俄先锋海报美学：报刊米白底纸、朱红炭黑几何色块、斜切构图与锐角边框。");

    companion object {
        fun fromKey(k: String?): ThemeStyle = entries.firstOrNull { it.key == k } ?: P5R
    }
}

enum class AccentStyle(val key: String, val label: String, val hex: Long, val hex2: Long) {
    BLUE("blue", "主题默认", 0xFF007AFF, 0xFF5AC8FA),
    RED("red", "绯红", 0xFFE4002B, 0xFFFF3355),
    CYAN("cyan", "青碧", 0xFF0D7F86, 0xFF14B8A6),
    VIOLET("violet", "紫电", 0xFF5B32C9, 0xFF8B5CF6),
    MINT("mint", "翠绿", 0xFF0F7A4F, 0xFF22C55E),
    SUNSET("sunset", "落日", 0xFFD94A1E, 0xFFF59E0B),
    ROSE("rose", "樱粉", 0xFFC2185B, 0xFFFB7185),
    P3BLUE("p3blue", "月蓝", 0xFF015FCC, 0xFF16CFFB);

    fun previewHex(theme: ThemeStyle): Long = when (this) {
        BLUE -> when (theme) {
            ThemeStyle.IOS -> 0xFF007AFF
            ThemeStyle.P3R -> 0xFF015FCC
            ThemeStyle.P5R -> 0xFFE4002B
            ThemeStyle.MINIMAL -> 0xFF2B2B2B
            ThemeStyle.GLASS -> 0xFF6C5CE7
            ThemeStyle.BENTO -> 0xFFFF6B35
            ThemeStyle.BRUTAL -> 0xFFFF3D7F
            ThemeStyle.CLAY -> 0xFF7C6CF2
            ThemeStyle.OLED -> 0xFF0A84FF
            ThemeStyle.CONSTRUCT -> 0xFFD62828
        }
        else -> hex
    }

    fun displayLabel(theme: ThemeStyle): String = when (this) {
        BLUE -> when (theme) {
            ThemeStyle.IOS -> "经典蓝（默认）"
            ThemeStyle.P3R -> "月海蓝（默认）"
            ThemeStyle.P5R -> "怪盗红（默认）"
            ThemeStyle.MINIMAL -> "墨黑（默认）"
            ThemeStyle.GLASS -> "极光紫（默认）"
            ThemeStyle.BENTO -> "橘橙（默认）"
            ThemeStyle.BRUTAL -> "撞色粉（默认）"
            ThemeStyle.CLAY -> "薰衣草（默认）"
            ThemeStyle.OLED -> "夜光蓝（默认）"
            ThemeStyle.CONSTRUCT -> "先锋红（默认）"
        }
        else -> label
    }

    companion object {
        fun fromKey(k: String?): AccentStyle = entries.firstOrNull { it.key == k } ?: BLUE
    }
}

enum class TodoType(val key: String, val label: String, val desc: String) {
    ONCE("once", "单次", "仅在指定日期出现；逾期未做会自动顺延到今天"),
    SPAN("span", "跨度", "设定起止日期的长期待办；期间持续出现在今日待办与小组件，勾选一次即完成，超期未做自动顺延提醒"),
    DAILY("daily", "每日", "每天都会出现在今日待办"),
    WORKDAY("workday", "工作日", "周一至周五，自动跳过法定节假日，调休补班日自动包含"),
    HOLIDAY("holiday", "休息日", "周末及法定节假日出现，自动跳过调休工作日"),
    WEEKDAYS("weekdays", "自定义星期", "按选定的星期几重复"),
    MONTHLY_DAYS("monthly_days", "每月几号", "按选定的每月 1–31 日重复；当月无此日期时自动跳过"),
    INTERVAL_DAYS("interval_days", "每 N 天", "从起始日起每隔 N 天出现一次");

    companion object {
        fun fromKey(k: String?): TodoType = entries.firstOrNull { it.key == k } ?: ONCE
    }
}

enum class TodoPriority(val key: String, val label: String, val colorHex: Long) {
    HIGH("high", "高", 0xFFFF5D6C),
    MID("mid", "中", 0xFFFF9F2E),
    LOW("low", "低", 0xFF12B981);

    companion object {
        fun fromKey(k: String?): TodoPriority = entries.firstOrNull { it.key == k } ?: MID
    }
}

enum class TodoSortMode(val key: String, val label: String) {
    SMART("smart", "智能排序"),
    MANUAL("manual", "手动顺序"),
    PRIORITY("priority", "按优先级"),
    TIME("time", "按提醒时间");

    companion object {
        fun fromKey(k: String?): TodoSortMode = entries.firstOrNull { it.key == k } ?: SMART
    }
}

@Immutable
data class SubStep(
    val id: String,
    val text: String,
    val done: Boolean = false
)

@Immutable
data class TodoItem(
    val id: String,
    val title: String,
    val type: TodoType = TodoType.ONCE,
    val date: String = "",                  // YYYY-MM-DD (once / span start / interval start)
    val endDate: String = "",               // YYYY-MM-DD (span deadline)
    val weekdays: List<Int> = emptyList(),  // 0=Sun..6=Sat
    val monthDays: List<Int> = emptyList(), // 1..31
    val interval: Int = 2,
    val priority: TodoPriority = TodoPriority.MID,
    val tag: String = "学习",
    val remindTime: String = "",            // HH:mm
    val note: String = "",
    val subSteps: List<SubStep> = emptyList(),
    val subDoneDates: Map<String, Set<String>> = emptyMap(), // dateKey -> completed subStep ids (for recurring)
    val doneDates: Set<String> = emptySet(),
    val postponedUntil: String = "",        // YYYY-MM-DD
    val starred: Boolean = false,
    val sortOrder: Int = 0,
    val createdAt: Long = System.currentTimeMillis(),
    val updatedAt: Long = System.currentTimeMillis()
)

@Immutable
data class SkillItem(
    val id: String,
    val name: String,
    val progress: Int = 0
)

@Immutable
data class ProjectCard(
    val id: String,
    val title: String,
    val emoji: String = "🎯",
    val colorKey: String = "blue",
    val deadline: String = "",
    val items: List<SkillItem> = emptyList()
)

@Immutable
data class HolidayEntry(
    val off: Boolean,
    val name: String = ""
)

@Immutable
data class PeriodSlot(
    val no: Int,
    val time: String
)

@Immutable
data class CourseSegment(
    val weeks: String,
    val room: String
)

@Immutable
data class CourseScheduleItem(
    val name: String,
    val teacher: String,
    val weekdays: List<Int>, // 1=Mon..7=Sun
    val start: Int,
    val end: Int,
    val weeks: String,
    val room: String,
    val practice: Boolean = false,
    val segments: List<CourseSegment> = emptyList()
)

@Immutable
data class TimetableData(
    val semester: String = "",
    val semesterLabel: String = "",
    val startMonday: String = "",
    val totalWeeks: Int = 19,
    val fetched: String = "",
    val source: String = "",
    val periods: List<PeriodSlot> = emptyList(),
    val courses: List<CourseScheduleItem> = emptyList()
)

@Immutable
data class TimetableConfig(
    val user: String = "",
    val pwd: String = "",
    val auto: Boolean = true,
    val cookie: String = "",
    val startMonday: String = "",
    val totalWeeks: Int = 0,
    val data: TimetableData? = null,
    val fetched: String = "",
    val lastOk: Long = 0L,
    val lastError: String = "",
    val trace: List<String> = emptyList()
)

@Immutable
data class UcloudTodoItem(
    val id: String,
    val title: String,
    val endTime: String = "",
    val siteName: String = "",
    val type: Int = 3,
    val activityType: String = "",
    val content: String = ""
)

@Immutable
data class UcloudDetailCache(
    val content: String = "",
    val fullMark: Double = 0.0,
    val chapter: String = "",
    val attachments: Int = 0,
    val beginTime: String = "",
    val endTime: String = "",
    val fetchedAt: Long = 0L,
    val error: String = ""
)

@Immutable
data class UcloudConfig(
    val on: Boolean = true,
    val id: String = "",
    val pwd: String = "",
    val token: String = "",
    val refreshToken: String = "",
    val userId: String = "",
    val userInfoId: String = "",
    val identity: String = "",
    val roleId: String = "",
    val roleName: String = "",
    val tokenAt: Long = 0L,
    val lastSync: Long = 0L,
    val lastError: String = "",
    val alertOn: Boolean = true,
    val seen: Set<String> = emptySet(),
    val seenInit: Boolean = false,
    val courseMap: Map<String, String> = emptyMap(),
    val details: Map<String, UcloudDetailCache> = emptyMap(),
    val trace: List<String> = emptyList(),
    val items: List<UcloudTodoItem> = emptyList(),
    val done: Set<String> = emptySet(),
    val ignored: Set<String> = emptySet(),
    val ignoredUpdatedAt: Map<String, Long> = emptyMap(),
    val doneUpdatedAt: Map<String, Long> = emptyMap()
)

@Immutable
data class HwTerm(
    val id: String,
    val name: String,
    val isCurrent: Boolean = false
)

@Immutable
data class HwCourse(
    val siteId: String,
    val termId: String,
    val name: String,
    val teacher: String = "",
    val termName: String = ""
)

@Immutable
data class HwAttachment(
    val resourceId: String,
    val name: String,
    val sizeText: String = "",
    val ext: String = "",
    val recordFlag: Int = 0
)

@Immutable
data class HwExcellentItem(
    val audiencesId: String,
    val teamId: String = "",
    val userId: String,
    val account: String,
    val realName: String,
    val className: String,
    val score: String,
    val submitTime: String,
    val content: String = "",
    val comment: String = "",
    val files: List<HwAttachment> = emptyList()
)

@Immutable
data class HwSubmissionItem(
    val id: String,
    val siteId: String,
    val courseName: String,
    val title: String,
    val chapterName: String = "",
    val submitTime: String = "",
    val gradeTime: String = "",
    val gradeLocal: Boolean = false,
    val endTime: String = "",
    val isOverTime: Boolean = false,
    val status: Int = 0,              // 0=待批改 1=已批改 2=被驳回 99=未提交
    val score: String = "",
    val comment: String = "",
    val groupScore: String = "",
    val evalAvgScore: String = "",
    val evalInfos: String = "",
    val myContent: String = "",
    val myFiles: List<HwAttachment> = emptyList(),
    val excellent: List<HwExcellentItem> = emptyList(),
    val mergedCount: Int = 1,
    val gradedSeenAt: Long = 0L
)

@Immutable
data class HwTermCache(
    val termId: String,
    val fetchedAt: Long = 0L,
    val items: List<HwSubmissionItem> = emptyList(),
    val err: String = ""
)

@Immutable
data class HwArchiveState(
    val terms: List<HwTerm> = emptyList(),
    val courses: List<HwCourse> = emptyList(),
    val byTerm: Map<String, HwTermCache> = emptyMap(),
    val fetchedAt: Long = 0L,
    val lastError: String = "",
    val gradedSeen: Map<String, Long> = emptyMap()
)

@Immutable
data class PortalAttachment(
    val name: String,
    val url: String
)

@Immutable
data class PortalBlock(
    val type: String,          // "p", "h", "li", "q", "hr", "img"
    val text: String = "",
    val src: String = "",      // 绝对图片 URL
    val altSrc: String = "",   // 备用原图 URL（如 VSB orisrc）
    val level: Int = 2,
    val width: Int = 0
)

@Immutable
data class PortalLectureMeta(
    val whenText: String = "",
    val who: String = "",
    val host: String = "",
    val where: String = "",
    val abstractText: String = ""
)

@Immutable
data class PortalArticle(
    val id: String,
    val kind: String, // "notice" or "lecture"
    val title: String,
    val url: String,
    val dept: String = "",
    val date: String = "",
    val bodyText: String = "",
    val blocks: List<PortalBlock> = emptyList(),
    val imageCount: Int = 0,
    val lecture: PortalLectureMeta? = null,
    val detailFetched: Boolean = false,
    val attachments: List<PortalAttachment> = emptyList(),
    val isNew: Boolean = false
)

@Immutable
data class PortalConfig(
    val on: Boolean = true,
    val kind: String = "notice",
    val cookieJarJson: String = "",
    val lastSync: Long = 0L,
    val lastError: String = "",
    val notices: List<PortalArticle> = emptyList(),
    val lectures: List<PortalArticle> = emptyList(),
    val seen: Set<String> = emptySet(),
    val seenInit: Boolean = false
)

@Immutable
data class CourseMajorInfo(
    val key: String,
    val shortName: String,
    val fullName: String,
    val structureDesc: String
)

@Immutable
data class CourseCatalogItem(
    val code: String,
    val name: String,
    val module: String,
    val credits: Double,
    val hours: Double,
    val practiceHours: Double,
    val termSpec: String,
    val minTerm: Int,
    val requiredType: String,
    val examType: String,
    val difficulty: Double,
    val zzFlag: Int,
    val note: String
)

@Immutable
data class CourseCatalog(
    val gradCredits: Int,
    val majors: List<CourseMajorInfo>,
    val byMajor: Map<String, List<CourseCatalogItem>>
)

@Immutable
data class BonusEntry(
    val id: String,
    val title: String,
    val pi: Double,
    val tui: Double,
    val ach: Boolean = false,
    val hours: Double = 0.0,
    val cat: String = "竞赛",
    val note: String = ""
)

@Immutable
data class BonusState(
    val entries: List<BonusEntry> = emptyList(),
    val hasCityDc: Boolean = false
)

@Immutable data class BonusGradeRule(val key: String, val name: String, val rule: String)
@Immutable data class BonusLevel(val key: String, val name: String, val pi: List<Double>, val tui: List<Double?>, val src: String, val note: String = "")
@Immutable data class BonusComp(val level: String, val name: String)
@Immutable data class BonusOther(val key: String, val cat: String, val name: String, val pi: Double, val tui: Double, val h: Double, val p: Double, val ach: Boolean, val note: String = "")
@Immutable data class BonusStep(val title: String, val desc: String, val src: String)
@Immutable data class BonusDoc(val title: String, val no: String, val org: String, val url: String, val keyPoint: String, val primary: Boolean = false)

@Immutable
data class BonusData(
    val grades: List<BonusGradeRule>,
    val levels: List<BonusLevel>,
    val comps: List<BonusComp>,
    val others: List<BonusOther>,
    val steps: List<BonusStep>,
    val traps: List<String>,
    val docs: List<BonusDoc>
)

@Immutable
data class ZzCustomCourse(
    val id: String,
    val name: String,
    val credit: String,
    val score: String
)

@Immutable
data class ZzDeductItem(
    val key: String,
    val label: String,
    val desc: String,
    val minPoint: Double = 0.0,
    val maxPoint: Double
)

@Immutable
data class ZzDevItem(
    val key: String,
    val category: String,
    val label: String,
    val maxPoint: Double,
    val desc: String = ""
)

@Immutable
data class ZzRuleSection(
    val no: String,
    val title: String,
    val body: String
)

@Immutable
data class ZzRuleChapter(
    val no: String,
    val title: String,
    val sections: List<ZzRuleSection>
)

@Immutable
data class ZzData(
    val deductItems: List<ZzDeductItem>,
    val devItems: List<ZzDevItem>,
    val notes: List<String>,
    val principles: List<String> = emptyList(),
    val chapters: List<ZzRuleChapter> = emptyList(),
    val metaTitle: String = "北京邮电大学本科生综合素质评价办法",
    val metaOrg: String = "北京邮电大学学生处",
    val metaUrl: String = ""
)

@Immutable
data class ZzState(
    val major: String = "se",
    val selfScore: String = "",
    val peerScore: String = "",
    val counselorScore: String = "",
    val deduct: Map<String, String> = emptyMap(),
    val courseScores: Map<String, String> = emptyMap(),
    val customCourses: List<ZzCustomCourse> = emptyList(),
    val physicalTest: String = "",
    val exerciseScore: String = "",
    val activityEval: String = "",
    val devScores: Map<String, String> = emptyMap()
)

@Immutable
data class SettingsState(
    val theme: ThemeStyle = ThemeStyle.P5R,
    val accent: AccentStyle = AccentStyle.BLUE,
    val focusMinutes: Int = 25,
    val breakMinutes: Int = 5,
    val remindOn: Boolean = true,
    val summaryTime: String = "08:30",
    val summaryOn: Boolean = false,
    val soundLevel: Int = 2, // 0=静默 1=轻 2=标准
    val keepAliveOn: Boolean = false,
    val bgCheckOn: Boolean = false,
    val bgCheckUc: Boolean = true,
    val bgCheckPt: Boolean = true,
    val bgCheckWifiOnly: Boolean = false,
    val courseMajor: String = "se",
    val kExam: Double = 1.25,
    val kDiff: Double = 1.0,
    val kOut: Double = 0.15,
    val customTags: List<String> = emptyList(),
    val todoSortMode: TodoSortMode = TodoSortMode.SMART
)

@Immutable
data class CloudSyncConfig(
    val enabled: Boolean = false,
    val serverUrl: String = "https://59.110.42.2/api/workbench/sync",
    val passphrase: String = "",
    val autoSync: Boolean = true,
    val deviceId: String = "",
    val lastRevision: Int = 0,
    val lastSyncAt: Long = 0L,
    val lastError: String = ""
)

@Immutable
data class JwStudentProfile(
    val name: String = "",
    val studentId: String = "",
    val college: String = "",
    val major: String = "",
    val className: String = ""
)

@Immutable
data class JwExamItem(
    val id: String,
    val courseCode: String = "",
    val courseName: String = "",
    val classNo: String = "",
    val teacher: String = "",
    val timeText: String = "",
    val startDate: String = "",
    val startTime: String = "",
    val endTime: String = "",
    val campus: String = "",
    val building: String = "",
    val room: String = "",
    val seatNo: String = "",
    val ticketNo: String = "",
    val arrangeType: String = "",
    val examMethod: String = "",
    val deferred: String = "",
    val remark: String = ""
)

@Immutable
data class JwGradeItem(
    val id: String,
    val term: String = "",
    val courseCode: String = "",
    val courseName: String = "",
    val groupName: String = "",
    val scoreText: String = "",
    val scoreNum: Double? = null,
    val scoreFlag: String = "",
    val credit: Double = 0.0,
    val hours: Double = 0.0,
    val gpa: Double? = null,
    val retakeTerm: String = "",
    val examMode: String = "",
    val courseAttr: String = "",
    val courseNature: String = ""
)

@Immutable
data class JwSelectRound(
    val id: String,
    val term: String = "",
    val name: String = "",
    val timeRange: String = "",
    val enterUrl: String = ""
)

@Immutable
data class JwSelectedCourse(
    val id: String,
    val term: String = "",
    val courseCode: String = "",
    val courseName: String = "",
    val teacher: String = "",
    val hours: Double = 0.0,
    val credit: Double = 0.0,
    val attr: String = "",
    val nature: String = "",
    val exemptListen: String = "",
    val studyType: String = "",
    val jx0404id: String = ""
)

@Immutable
data class JwCandidateCourse(
    val jx0404id: String,
    val courseCode: String = "",
    val courseName: String = "",
    val teacher: String = "",
    val credit: Double = 0.0,
    val hours: Double = 0.0,
    val timeText: String = "",
    val room: String = "",
    val remainCount: Int = 0,
    val conflictText: String = "",
    val categoryKey: String = "xx"
)

@Immutable
data class JwglCacheState(
    val profile: JwStudentProfile = JwStudentProfile(),
    val terms: List<String> = emptyList(),
    val selectedExamTerm: String = "",
    val selectedExamType: String = "",
    val exams: List<JwExamItem> = emptyList(),
    val selectedGradeTerm: String = "",
    val gradeShowMode: String = "max",
    val grades: List<JwGradeItem> = emptyList(),
    val selectedCourseTerm: String = "",
    val selectedCourses: List<JwSelectedCourse> = emptyList(),
    val rounds: List<JwSelectRound> = emptyList(),
    val lastSync: Long = 0L,
    val lastError: String = ""
)

@Immutable
data class WorkbenchState(
    val todos: List<TodoItem> = emptyList(),
    val projects: List<ProjectCard> = emptyList(),
    val settings: SettingsState = SettingsState(),
    val holidayManual: Map<String, HolidayEntry> = emptyMap(),
    val holidayCache: Map<String, Map<String, HolidayEntry>> = emptyMap(),
    val todayPomos: Int = 0,
    val todayPomoDate: String = "",
    val timetable: TimetableConfig = TimetableConfig(),
    val ucloud: UcloudConfig = UcloudConfig(),
    val portal: PortalConfig = PortalConfig(),
    val hw: HwArchiveState = HwArchiveState(),
    val bonus: BonusState = BonusState(),
    val zz: ZzState = ZzState(),
    val jwgl: JwglCacheState = JwglCacheState(),
    val cloudSync: CloudSyncConfig = CloudSyncConfig(),
    val deletedTodoIds: Map<String, Long> = emptyMap()
)
