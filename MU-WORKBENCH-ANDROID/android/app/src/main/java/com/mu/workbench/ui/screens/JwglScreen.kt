package com.mu.workbench.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.OpenInNew
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.mu.workbench.data.JwExamItem
import com.mu.workbench.data.JwGradeItem
import com.mu.workbench.data.JwSelectedCourse
import com.mu.workbench.domain.JwglClient
import com.mu.workbench.ui.JwglSub
import com.mu.workbench.ui.JwglUiState
import com.mu.workbench.ui.WorkbenchViewModel
import com.mu.workbench.ui.components.MuCard
import com.mu.workbench.ui.components.MuChip
import com.mu.workbench.ui.components.MuSectionHeader
import com.mu.workbench.ui.components.MuSegmentedRow
import com.mu.workbench.ui.theme.LocalMuColors
import com.mu.workbench.ui.theme.muTactileClickable
import java.time.LocalDate
import java.time.temporal.ChronoUnit

@Composable
fun JwglScreen(vm: WorkbenchViewModel) {
    val mu = LocalMuColors.current
    val state by vm.state.collectAsState()
    val ui by vm.jwglUi.collectAsState()
    val tt = state.timetable
    val jw = state.jwgl

    var showBindPanel by remember(tt.user) { mutableStateOf(tt.user.isBlank() || tt.pwd.isBlank()) }
    var inputUser by remember(tt.user) { mutableStateOf(tt.user) }
    var inputPwd by remember(tt.pwd) { mutableStateOf(tt.pwd) }
    var selectSubMode by remember { mutableStateOf(0) } // 0 = 退选/当前已选, 1 = 检索补选

    val timedExams = remember(jw.exams) {
        jw.exams.filter { it.startDate.isNotEmpty() }.sortedBy { "${it.startDate} ${it.startTime}" }
    }
    val untimedExams = remember(jw.exams) {
        jw.exams.filter { it.startDate.isEmpty() }
    }

    val filteredGrades = remember(jw.grades, ui.gradeSearch) {
        val q = ui.gradeSearch.trim()
        if (q.isEmpty()) jw.grades
        else jw.grades.filter {
            it.courseName.contains(q, true) || it.courseCode.contains(q, true) || it.term.contains(q, true)
        }
    }
    val gradeSummary = remember(filteredGrades) { JwglClient.computeGradeSummary(filteredGrades) }

    val filteredCourses = remember(jw.selectedCourses, ui.courseAttrFilter) {
        val f = ui.courseAttrFilter
        if (f.isEmpty()) jw.selectedCourses
        else jw.selectedCourses.filter { it.attr == f || it.nature.contains(f) }
    }
    val totalCredits = remember(filteredCourses) { filteredCourses.sumOf { it.credit } }
    val totalHours = remember(filteredCourses) { filteredCourses.sumOf { it.hours } }

    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(start = 14.dp, end = 14.dp, top = 12.dp, bottom = 28.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        // 1. 账号与学籍概览卡
        item {
            MuCard(
                backgroundColor = mu.surface1,
                borderColor = if (jw.lastError.isNotEmpty()) mu.danger else null
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            Icon(Icons.Rounded.School, contentDescription = null, tint = mu.accent, modifier = Modifier.size(18.dp))
                            Text(
                                text = if (jw.profile.name.isNotEmpty()) "${jw.profile.name} · ${jw.profile.studentId}" else if (tt.user.isNotEmpty()) "教务账号：${tt.user}" else "微教务 · 未绑定账号",
                                color = mu.ink,
                                fontSize = 15.sp,
                                fontWeight = FontWeight.Black,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis
                            )
                        }
                        val subInfo = listOfNotNull(
                            jw.profile.college.takeIf { it.isNotEmpty() },
                            jw.profile.major.takeIf { it.isNotEmpty() },
                            jw.profile.className.takeIf { it.isNotEmpty() }?.let { "${it}班" }
                        ).joinToString(" · ")
                        Text(
                            text = subInfo.ifEmpty { "统一共用课表教务凭据，覆盖考试 / 成绩 / 退补选" },
                            color = mu.ink2,
                            fontSize = 11.5.sp,
                            maxLines = 2,
                            overflow = TextOverflow.Ellipsis
                        )
                    }
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                        MuChip(
                            text = if (showBindPanel) "收起" else "账号",
                            bgColor = mu.surface3,
                            textColor = mu.ink,
                            modifier = Modifier.muTactileClickable { showBindPanel = !showBindPanel }
                        )
                        MuChip(
                            text = if (ui.loading) "同步中..." else "刷新",
                            bgColor = mu.accent,
                            textColor = Color.White,
                            modifier = Modifier.muTactileClickable {
                                if (!ui.loading) {
                                    if (tt.user.isBlank() || tt.pwd.isBlank()) showBindPanel = true
                                    else vm.syncJwglAll(force = true)
                                }
                            }
                        )
                    }
                }

                if (jw.lastError.isNotEmpty()) {
                    Spacer(Modifier.height(6.dp))
                    Text(jw.lastError, color = mu.danger, fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold)
                }

                if (showBindPanel) {
                    Spacer(Modifier.height(10.dp))
                    HorizontalDivider(color = mu.line)
                    Spacer(Modifier.height(10.dp))
                    OutlinedTextField(
                        value = inputUser,
                        onValueChange = { inputUser = it },
                        label = { Text("教务系统学号") },
                        singleLine = true,
                        modifier = Modifier.fillMaxWidth()
                    )
                    Spacer(Modifier.height(8.dp))
                    OutlinedTextField(
                        value = inputPwd,
                        onValueChange = { inputPwd = it },
                        label = { Text("教务系统密码（jwgl.bupt.edu.cn）") },
                        singleLine = true,
                        visualTransformation = PasswordVisualTransformation(),
                        modifier = Modifier.fillMaxWidth()
                    )
                    Spacer(Modifier.height(8.dp))
                    Button(
                        onClick = {
                            vm.bindAndSyncJwgl(inputUser, inputPwd)
                            showBindPanel = false
                        },
                        enabled = !ui.loading && inputUser.isNotBlank() && inputPwd.isNotBlank(),
                        modifier = Modifier.fillMaxWidth(),
                        shape = RoundedCornerShape(mu.cardRadius),
                        colors = ButtonDefaults.buttonColors(containerColor = mu.accent, contentColor = Color.White)
                    ) {
                        Text(if (ui.loading) "正在登录并拉取..." else "登录并同步微教务", fontWeight = FontWeight.Bold)
                    }
                }
            }
        }

        // 2. 子标签切换
        item {
            MuSegmentedRow(
                items = JwglSub.entries.map { it to it.label },
                selected = ui.subTab,
                onSelect = { vm.selectJwglSub(it) }
            )
        }

        if (ui.loading || ui.actionBusy) {
            item {
                LinearProgressIndicator(
                    modifier = Modifier.fillMaxWidth(),
                    color = mu.accent,
                    trackColor = mu.surface3
                )
            }
        }

        // 3. 子模块内容
        when (ui.subTab) {
            JwglSub.EXAM -> {
                item {
                    ExamFilterCard(
                        terms = jw.terms,
                        selectedTerm = jw.selectedExamTerm,
                        selectedType = jw.selectedExamType,
                        timedExams = timedExams,
                        totalCount = jw.exams.size,
                        onSelectTerm = { vm.refreshJwglExams(it, jw.selectedExamType) },
                        onSelectType = { vm.refreshJwglExams(jw.selectedExamTerm, it) }
                    )
                }

                if (jw.exams.isEmpty()) {
                    item {
                        MuCard {
                            Text(
                                text = if (jw.lastSync == 0L) "点击上方「刷新」获取当前学期考试安排" else "当前所选学期与类别下暂无考试安排",
                                color = mu.ink2,
                                fontSize = 13.sp
                            )
                        }
                    }
                } else {
                    if (timedExams.isNotEmpty()) {
                        item {
                            MuSectionHeader(title = "已排定时间与考场", badge = "${timedExams.size} 场")
                        }
                        items(timedExams, key = { it.id }) { exam ->
                            ExamItemCard(exam = exam, onAddTodo = { vm.addExamToTodo(exam) })
                        }
                    }
                    if (untimedExams.isNotEmpty()) {
                        item {
                            MuSectionHeader(title = "由教师自行安排", badge = "${untimedExams.size} 门")
                        }
                        items(untimedExams, key = { it.id }) { exam ->
                            ExamItemCard(exam = exam, onAddTodo = null)
                        }
                    }
                }
            }

            JwglSub.GRADE -> {
                item {
                    GradeOverviewAndFilterCard(
                        terms = jw.terms,
                        selectedTerm = jw.selectedGradeTerm,
                        showMode = jw.gradeShowMode,
                        searchQuery = ui.gradeSearch,
                        summary = gradeSummary,
                        onSelectTerm = { vm.refreshJwglGrades(it, jw.gradeShowMode) },
                        onSelectMode = { vm.refreshJwglGrades(jw.selectedGradeTerm, it) },
                        onSearchChange = { vm.setJwglGradeSearch(it) }
                    )
                }

                if (filteredGrades.isEmpty()) {
                    item {
                        MuCard {
                            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                Text(
                                    text = if (jw.grades.isEmpty()) "教务系统暂未公布已录入成绩" else "没有匹配「${ui.gradeSearch}」的课程成绩",
                                    color = mu.ink,
                                    fontSize = 14.sp,
                                    fontWeight = FontWeight.Bold
                                )
                                Text(
                                    text = "新学期考试结束出分后，点击顶部「刷新」或切换「全部学期」即可自动计算加权平均分与 GPA。",
                                    color = mu.ink2,
                                    fontSize = 12.sp
                                )
                            }
                        }
                    }
                } else {
                    item {
                        MuSectionHeader(title = "成绩明细", badge = "${filteredGrades.size} 门")
                    }
                    items(filteredGrades, key = { it.id }) { g ->
                        GradeItemCard(item = g)
                    }
                }
            }

            JwglSub.SELECT -> {
                // 实时退补选通道
                item {
                    MuSectionHeader(
                        title = "选课 / 退补选通道",
                        badge = if (jw.rounds.isNotEmpty()) "${jw.rounds.size} 个开放轮次" else "未开放"
                    )
                }
                item {
                    SelectRoundsCard(
                        rounds = jw.rounds,
                        statusMsg = ui.roundStatusMsg,
                        activeRoundId = ui.activeRoundId,
                        selectSubMode = selectSubMode,
                        candidateCategory = ui.candidateCategory,
                        candidateQuery = ui.candidateQuery,
                        onRefresh = { vm.refreshJwglSelection(jw.selectedCourseTerm) },
                        onOpenWeb = { vm.openJwglPortalWeb() },
                        onEnterRound = { vm.enterJwglRound(it) },
                        onExitRound = { vm.exitJwglRound() },
                        onChangeSubMode = { selectSubMode = it },
                        onSearchCandidates = { cat, kw -> vm.searchJwglCandidates(cat, kw) }
                    )
                }

                if (ui.activeRoundId != null) {
                    if (selectSubMode == 0) {
                        item {
                            MuSectionHeader(title = "当前轮次已选（支持退选）", badge = "${ui.roundDroppable.size} 门")
                        }
                        if (ui.roundDroppable.isEmpty()) {
                            item {
                                MuCard {
                                    Text("当前选课轮次暂无已选课程记录", color = mu.ink2, fontSize = 13.sp)
                                }
                            }
                        } else {
                            items(ui.roundDroppable, key = { "${it.id}_${it.jx0404id}" }) { c ->
                                SelectedCourseCard(course = c, showDropBtn = c.jx0404id.isNotEmpty()) {
                                    vm.confirmDropJwglCourse(c)
                                }
                            }
                        }
                    } else {
                        item {
                            MuSectionHeader(title = "可补选课程检索结果", badge = "${ui.roundCandidates.size} 条")
                        }
                        if (ui.roundCandidates.isEmpty()) {
                            item {
                                MuCard {
                                    Text("输入课程名关键词或直接点击「搜索可选课」查看可选列表", color = mu.ink2, fontSize = 12.5.sp)
                                }
                            }
                        } else {
                            items(ui.roundCandidates, key = { it.jx0404id }) { cand ->
                                MuCard {
                                    Row(
                                        modifier = Modifier.fillMaxWidth(),
                                        verticalAlignment = Alignment.CenterVertically
                                    ) {
                                        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                                            Text(cand.courseName, color = mu.ink, fontSize = 14.sp, fontWeight = FontWeight.Black)
                                            Text(
                                                text = "${cand.courseCode} · ${cand.teacher} · ${cand.credit} 学分 · 余量 ${cand.remainCount}",
                                                color = mu.ink2,
                                                fontSize = 11.5.sp
                                            )
                                            if (cand.timeText.isNotEmpty() || cand.room.isNotEmpty()) {
                                                Text(
                                                    text = listOf(cand.timeText, cand.room).filter { it.isNotEmpty() }.joinToString(" · "),
                                                    color = mu.ink3,
                                                    fontSize = 11.sp
                                                )
                                            }
                                            if (cand.conflictText.isNotEmpty()) {
                                                Text("冲突提示：${cand.conflictText}", color = mu.danger, fontSize = 11.sp, fontWeight = FontWeight.SemiBold)
                                            }
                                        }
                                        Spacer(Modifier.width(8.dp))
                                        MuChip(
                                            text = "选课",
                                            bgColor = mu.accent,
                                            textColor = Color.White,
                                            modifier = Modifier.muTactileClickable { vm.confirmAddJwglCourse(cand) }
                                        )
                                    }
                                }
                            }
                        }
                    }
                }

                // 全年已选课程结果（来自 /jsxsd/xkgl/loadXsxkjgList）
                item {
                    Spacer(Modifier.height(4.dp))
                    MuSectionHeader(
                        title = "已选课程结果",
                        badge = "${filteredCourses.size} 门 · ${formatCredit(totalCredits)} 学分"
                    )
                }
                item {
                    SelectedCoursesFilterCard(
                        terms = jw.terms,
                        selectedTerm = jw.selectedCourseTerm,
                        attrFilter = ui.courseAttrFilter,
                        count = filteredCourses.size,
                        totalCredits = totalCredits,
                        totalHours = totalHours,
                        onSelectTerm = { vm.refreshJwglSelection(it) },
                        onSelectAttr = { vm.setJwglCourseAttrFilter(it) }
                    )
                }
                if (filteredCourses.isEmpty()) {
                    item {
                        MuCard {
                            Text("当前学期暂无已选课程记录", color = mu.ink2, fontSize = 13.sp)
                        }
                    }
                } else {
                    items(filteredCourses, key = { it.id }) { c ->
                        SelectedCourseCard(course = c, showDropBtn = false, onDrop = {})
                    }
                }
            }
        }
    }
}

@Composable
private fun ExamFilterCard(
    terms: List<String>,
    selectedTerm: String,
    selectedType: String,
    timedExams: List<JwExamItem>,
    totalCount: Int,
    onSelectTerm: (String) -> Unit,
    onSelectType: (String) -> Unit
) {
    val mu = LocalMuColors.current
    val nextExam = remember(timedExams) {
        val todayStr = LocalDate.now().toString()
        timedExams.firstOrNull { it.startDate >= todayStr } ?: timedExams.firstOrNull()
    }
    val daysUntilNext = remember(nextExam) {
        nextExam?.startDate?.let { d ->
            try { ChronoUnit.DAYS.between(LocalDate.now(), LocalDate.parse(d)) } catch (_: Throwable) { null }
        }
    }

    MuCard {
        if (nextExam != null) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(10.dp))
                    .background(mu.accentSoft)
                    .padding(10.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Text("最近待考：${nextExam.courseName}", color = mu.ink, fontSize = 13.5.sp, fontWeight = FontWeight.Black)
                    Text("${nextExam.timeText} · ${nextExam.room}", color = mu.ink2, fontSize = 11.5.sp)
                }
                if (daysUntilNext != null) {
                    MuChip(
                        text = when {
                            daysUntilNext < 0 -> "已结束"
                            daysUntilNext == 0L -> "今天"
                            else -> "还剩 ${daysUntilNext} 天"
                        },
                        bgColor = mu.accent,
                        textColor = Color.White
                    )
                }
            }
            Spacer(Modifier.height(8.dp))
        }

        if (terms.isNotEmpty()) {
            Text("学期", color = mu.ink2, fontSize = 11.sp, fontWeight = FontWeight.Bold)
            Spacer(Modifier.height(4.dp))
            Row(
                modifier = Modifier.horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                terms.take(8).forEach { t ->
                    val on = t == selectedTerm
                    MuChip(
                        text = t,
                        bgColor = if (on) mu.accent else mu.surface3,
                        textColor = if (on) Color.White else mu.ink2,
                        modifier = Modifier.muTactileClickable { onSelectTerm(t) }
                    )
                }
            }
            Spacer(Modifier.height(8.dp))
        }

        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(6.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            val types = listOf("" to "全部", "1" to "期初", "2" to "期中", "3" to "期末")
            types.forEach { (k, lbl) ->
                val on = k == selectedType
                MuChip(
                    text = lbl,
                    bgColor = if (on) mu.ink else mu.surface3,
                    textColor = if (on) Color.White else mu.ink2,
                    modifier = Modifier.muTactileClickable { onSelectType(k) }
                )
            }
            Spacer(Modifier.weight(1f))
            Text("共 $totalCount 门", color = mu.ink3, fontSize = 11.sp)
        }
    }
}

@Composable
private fun ExamItemCard(exam: JwExamItem, onAddTodo: (() -> Unit)?) {
    val mu = LocalMuColors.current
    val daysLeft = remember(exam.startDate) {
        if (exam.startDate.isEmpty()) null
        else try { ChronoUnit.DAYS.between(LocalDate.now(), LocalDate.parse(exam.startDate)) } catch (_: Throwable) { null }
    }
    MuCard(borderColor = if (daysLeft in 0L..7L) mu.accent else null) {
        Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.Top) {
            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    Text(
                        text = exam.courseName,
                        color = mu.ink,
                        fontSize = 14.5.sp,
                        fontWeight = FontWeight.Black,
                        modifier = Modifier.weight(1f, fill = false)
                    )
                    if (daysLeft != null) {
                        MuChip(
                            text = when {
                                daysLeft < 0 -> "已考完"
                                daysLeft == 0L -> "今日开考"
                                else -> "${daysLeft}天后"
                            },
                            bgColor = if (daysLeft in 0L..7L) mu.accent else mu.surface3,
                            textColor = if (daysLeft in 0L..7L) Color.White else mu.ink2
                        )
                    } else if (exam.arrangeType.isNotEmpty()) {
                        MuChip(text = exam.arrangeType, bgColor = mu.surface3, textColor = mu.ink2)
                    }
                }

                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    Icon(Icons.Rounded.Schedule, contentDescription = null, tint = mu.accent, modifier = Modifier.size(13.dp))
                    Text(exam.timeText.ifEmpty { "待定" }, color = mu.ink, fontSize = 12.5.sp, fontWeight = FontWeight.SemiBold)
                }

                val locParts = listOfNotNull(
                    exam.campus.takeIf { it.isNotEmpty() },
                    exam.room.takeIf { it.isNotEmpty() },
                    exam.seatNo.takeIf { it.isNotEmpty() }?.let { "${it}号座" }
                )
                if (locParts.isNotEmpty()) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        Icon(Icons.Rounded.LocationOn, contentDescription = null, tint = mu.ink2, modifier = Modifier.size(13.dp))
                        Text(locParts.joinToString(" · "), color = mu.ink2, fontSize = 12.sp)
                    }
                }

                val meta = listOfNotNull(
                    exam.courseCode.takeIf { it.isNotEmpty() }?.let { "#$it" },
                    exam.classNo.takeIf { it.isNotEmpty() }?.let { "${it}班" },
                    exam.teacher.takeIf { it.isNotEmpty() }
                ).joinToString(" · ")
                if (meta.isNotEmpty()) {
                    Text(meta, color = mu.ink3, fontSize = 11.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
            }

            if (onAddTodo != null) {
                Spacer(Modifier.width(8.dp))
                MuChip(
                    text = "+待办",
                    bgColor = mu.accentSoft,
                    textColor = mu.accentInk,
                    modifier = Modifier.muTactileClickable { onAddTodo() }
                )
            }
        }
    }
}

@Composable
private fun GradeOverviewAndFilterCard(
    terms: List<String>,
    selectedTerm: String,
    showMode: String,
    searchQuery: String,
    summary: JwglClient.GradeSummary,
    onSelectTerm: (String) -> Unit,
    onSelectMode: (String) -> Unit,
    onSearchChange: (String) -> Unit
) {
    val mu = LocalMuColors.current
    MuCard {
        // 概览数据栏
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(10.dp))
                .background(mu.accentSoft)
                .padding(vertical = 10.dp, horizontal = 8.dp),
            horizontalArrangement = Arrangement.SpaceEvenly
        ) {
            SummaryStat("加权均分", if (summary.weightedAvgScore > 0) String.format("%.2f", summary.weightedAvgScore) else "--")
            SummaryStat("加权 GPA", if (summary.weightedGpa > 0) String.format("%.2f", summary.weightedGpa) else "--")
            SummaryStat("总学分", formatCredit(summary.totalCredits))
            SummaryStat("课程数", "${summary.count}")
        }

        Spacer(Modifier.height(8.dp))
        OutlinedTextField(
            value = searchQuery,
            onValueChange = onSearchChange,
            placeholder = { Text("按课程名 / 编号筛选成绩...") },
            singleLine = true,
            leadingIcon = { Icon(Icons.Rounded.Search, contentDescription = null) },
            modifier = Modifier.fillMaxWidth()
        )

        Spacer(Modifier.height(8.dp))
        Row(
            modifier = Modifier.horizontalScroll(rememberScrollState()),
            horizontalArrangement = Arrangement.spacedBy(6.dp)
        ) {
            MuChip(
                text = "全部学期",
                bgColor = if (selectedTerm.isEmpty()) mu.accent else mu.surface3,
                textColor = if (selectedTerm.isEmpty()) Color.White else mu.ink2,
                modifier = Modifier.muTactileClickable { onSelectTerm("") }
            )
            terms.take(8).forEach { t ->
                val on = t == selectedTerm
                MuChip(
                    text = t,
                    bgColor = if (on) mu.accent else mu.surface3,
                    textColor = if (on) Color.White else mu.ink2,
                    modifier = Modifier.muTactileClickable { onSelectTerm(t) }
                )
            }
        }

        Spacer(Modifier.height(6.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            val modes = listOf("max" to "最好成绩", "all" to "全部成绩", "ypd" to "辅修成绩")
            modes.forEach { (k, lbl) ->
                val on = showMode == k
                MuChip(
                    text = lbl,
                    bgColor = if (on) mu.ink else mu.surface3,
                    textColor = if (on) Color.White else mu.ink2,
                    modifier = Modifier.muTactileClickable { onSelectMode(k) }
                )
            }
        }
    }
}

@Composable
private fun SummaryStat(label: String, value: String) {
    val mu = LocalMuColors.current
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        Text(value, color = mu.accentInk, fontSize = 17.sp, fontWeight = FontWeight.Black)
        Text(label, color = mu.ink2, fontSize = 10.5.sp, fontWeight = FontWeight.SemiBold)
    }
}

@Composable
private fun GradeItemCard(item: JwGradeItem) {
    val mu = LocalMuColors.current
    val scoreColor = when {
        item.scoreNum != null && item.scoreNum >= 90.0 -> mu.ok
        item.scoreNum != null && item.scoreNum < 60.0 -> mu.danger
        else -> mu.accent
    }
    MuCard {
        Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                Text(item.courseName, color = mu.ink, fontSize = 14.sp, fontWeight = FontWeight.Black)
                Text(
                    text = listOfNotNull(
                        item.term.takeIf { it.isNotEmpty() },
                        item.courseAttr.takeIf { it.isNotEmpty() },
                        item.examMode.takeIf { it.isNotEmpty() },
                        "学分 ${formatCredit(item.credit)}"
                    ).joinToString(" · "),
                    color = mu.ink2,
                    fontSize = 11.5.sp
                )
            }
            Spacer(Modifier.width(8.dp))
            Column(horizontalAlignment = Alignment.End) {
                Text(item.scoreText.ifEmpty { "--" }, color = scoreColor, fontSize = 18.sp, fontWeight = FontWeight.Black)
                if (item.gpa != null) {
                    Text("绩点 ${String.format("%.2f", item.gpa)}", color = mu.ink3, fontSize = 11.sp, fontWeight = FontWeight.SemiBold)
                }
            }
        }
    }
}

@Composable
private fun SelectRoundsCard(
    rounds: List<com.mu.workbench.data.JwSelectRound>,
    statusMsg: String,
    activeRoundId: String?,
    selectSubMode: Int,
    candidateCategory: String,
    candidateQuery: String,
    onRefresh: () -> Unit,
    onOpenWeb: () -> Unit,
    onEnterRound: (com.mu.workbench.data.JwSelectRound) -> Unit,
    onExitRound: () -> Unit,
    onChangeSubMode: (Int) -> Unit,
    onSearchCandidates: (String, String) -> Unit
) {
    val mu = LocalMuColors.current
    var kw by remember(candidateQuery) { mutableStateOf(candidateQuery) }

    MuCard {
        if (rounds.isEmpty()) {
            Text(
                text = statusMsg.ifEmpty { "当前暂无开放的选课 / 退补选轮次" },
                color = mu.ink,
                fontSize = 13.5.sp,
                fontWeight = FontWeight.Bold
            )
            Spacer(Modifier.height(4.dp))
            Text(
                text = "教务系统在退补选窗口开放后，这里将直接列出可进入的选课轮次与原生退选/补选入口。",
                color = mu.ink2,
                fontSize = 11.5.sp
            )
            Spacer(Modifier.height(8.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                MuChip(
                    text = "重新检测",
                    bgColor = mu.accent,
                    textColor = Color.White,
                    modifier = Modifier.muTactileClickable { onRefresh() }
                )
                MuChip(
                    text = "打开教务官网",
                    bgColor = mu.surface3,
                    textColor = mu.ink,
                    modifier = Modifier.muTactileClickable { onOpenWeb() }
                )
            }
        } else {
            rounds.forEach { rd ->
                val isActive = rd.id == activeRoundId
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(8.dp))
                        .background(if (isActive) mu.accentSoft else mu.surface2)
                        .padding(10.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text(rd.name.ifEmpty { "选课轮次" }, color = mu.ink, fontSize = 13.5.sp, fontWeight = FontWeight.Black)
                        Text("${rd.term} · ${rd.timeRange}", color = mu.ink2, fontSize = 11.sp)
                    }
                    MuChip(
                        text = if (isActive) "退出轮次" else "进入轮次",
                        bgColor = if (isActive) mu.ink else mu.accent,
                        textColor = Color.White,
                        modifier = Modifier.muTactileClickable {
                            if (isActive) onExitRound() else onEnterRound(rd)
                        }
                    )
                }
                Spacer(Modifier.height(6.dp))
            }

            if (activeRoundId != null) {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    MuChip(
                        text = "当前已选 · 退选",
                        bgColor = if (selectSubMode == 0) mu.accent else mu.surface3,
                        textColor = if (selectSubMode == 0) Color.White else mu.ink2,
                        modifier = Modifier.muTactileClickable { onChangeSubMode(0) }
                    )
                    MuChip(
                        text = "检索补选课程",
                        bgColor = if (selectSubMode == 1) mu.accent else mu.surface3,
                        textColor = if (selectSubMode == 1) Color.White else mu.ink2,
                        modifier = Modifier.muTactileClickable { onChangeSubMode(1) }
                    )
                }
                if (selectSubMode == 1) {
                    Spacer(Modifier.height(8.dp))
                    val cats = listOf("xx" to "选修", "bx" to "必修", "gg" to "公选", "kzy" to "跨专业")
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        cats.forEach { (k, lbl) ->
                            val on = k == candidateCategory
                            MuChip(
                                text = lbl,
                                bgColor = if (on) mu.ink else mu.surface3,
                                textColor = if (on) Color.White else mu.ink2,
                                modifier = Modifier.muTactileClickable { onSearchCandidates(k, kw) }
                            )
                        }
                    }
                    Spacer(Modifier.height(8.dp))
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        OutlinedTextField(
                            value = kw,
                            onValueChange = { kw = it },
                            placeholder = { Text("课程名称 / 编号关键词") },
                            singleLine = true,
                            modifier = Modifier.weight(1f)
                        )
                        Button(
                            onClick = { onSearchCandidates(candidateCategory, kw) },
                            colors = ButtonDefaults.buttonColors(containerColor = mu.accent, contentColor = Color.White)
                        ) {
                            Text("搜索")
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun SelectedCoursesFilterCard(
    terms: List<String>,
    selectedTerm: String,
    attrFilter: String,
    count: Int,
    totalCredits: Double,
    totalHours: Double,
    onSelectTerm: (String) -> Unit,
    onSelectAttr: (String) -> Unit
) {
    val mu = LocalMuColors.current
    MuCard {
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text(
                text = "共 $count 门课 · ${formatCredit(totalCredits)} 学分 · ${totalHours.toInt()} 学时",
                color = mu.ink,
                fontSize = 13.sp,
                fontWeight = FontWeight.Black
            )
        }
        if (terms.isNotEmpty()) {
            Spacer(Modifier.height(8.dp))
            Row(
                modifier = Modifier.horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                terms.take(8).forEach { t ->
                    val on = t == selectedTerm
                    MuChip(
                        text = t,
                        bgColor = if (on) mu.accent else mu.surface3,
                        textColor = if (on) Color.White else mu.ink2,
                        modifier = Modifier.muTactileClickable { onSelectTerm(t) }
                    )
                }
            }
        }
        Spacer(Modifier.height(6.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            listOf("" to "全部", "必修" to "必修", "选修" to "选修", "任选" to "任选").forEach { (k, lbl) ->
                val on = attrFilter == k
                MuChip(
                    text = lbl,
                    bgColor = if (on) mu.ink else mu.surface3,
                    textColor = if (on) Color.White else mu.ink2,
                    modifier = Modifier.muTactileClickable { onSelectAttr(k) }
                )
            }
        }
    }
}

@Composable
private fun SelectedCourseCard(
    course: JwSelectedCourse,
    showDropBtn: Boolean,
    onDrop: () -> Unit
) {
    val mu = LocalMuColors.current
    MuCard {
        Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    Text(
                        text = course.courseName,
                        color = mu.ink,
                        fontSize = 14.sp,
                        fontWeight = FontWeight.Black,
                        modifier = Modifier.weight(1f, fill = false)
                    )
                    if (course.attr.isNotEmpty()) {
                        MuChip(
                            text = course.attr,
                            bgColor = if (course.attr == "必修") mu.accentSoft else mu.surface3,
                            textColor = if (course.attr == "必修") mu.accentInk else mu.ink2
                        )
                    }
                }
                Text(
                    text = listOfNotNull(
                        course.courseCode.takeIf { it.isNotEmpty() },
                        course.teacher.takeIf { it.isNotEmpty() } ?: "教师待定",
                        "${formatCredit(course.credit)} 学分",
                        "${course.hours.toInt()} 学时",
                        course.nature.takeIf { it.isNotEmpty() }
                    ).joinToString(" · "),
                    color = mu.ink2,
                    fontSize = 11.5.sp
                )
            }
            if (showDropBtn) {
                Spacer(Modifier.width(8.dp))
                MuChip(
                    text = "退选",
                    bgColor = mu.danger,
                    textColor = Color.White,
                    modifier = Modifier.muTactileClickable { onDrop() }
                )
            }
        }
    }
}

private fun formatCredit(v: Double): String {
    return if (v % 1.0 == 0.0) v.toInt().toString() else String.format("%.1f", v)
}
