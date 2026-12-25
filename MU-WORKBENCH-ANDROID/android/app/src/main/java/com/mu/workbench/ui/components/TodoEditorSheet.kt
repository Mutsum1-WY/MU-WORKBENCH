package com.mu.workbench.ui.components

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.CalendarMonth
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Schedule
import androidx.compose.material.icons.rounded.Star
import androidx.compose.material.icons.rounded.StarOutline
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.mu.workbench.data.SubStep
import com.mu.workbench.data.TodoItem
import com.mu.workbench.data.TodoPriority
import com.mu.workbench.data.TodoType
import com.mu.workbench.domain.TodoEngine
import com.mu.workbench.ui.theme.LocalMuColors
import java.time.DayOfWeek
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneOffset
import java.time.format.TextStyle
import java.time.temporal.TemporalAdjusters
import java.util.Locale
import java.util.UUID

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun TodoEditorSheet(
    initial: TodoItem,
    availableTags: List<String> = TodoEngine.DEFAULT_TAGS,
    onAddCustomTag: (String) -> Unit = {},
    onDismiss: () -> Unit,
    onSave: (TodoItem) -> Unit,
    onDelete: (() -> Unit)? = null
) {
    val mu = LocalMuColors.current
    var title by remember(initial) { mutableStateOf(initial.title) }
    var type by remember(initial) { mutableStateOf(initial.type) }
    var date by remember(initial) { mutableStateOf(initial.date) }
    var endDate by remember(initial) { mutableStateOf(initial.endDate) }
    var weekdays by remember(initial) { mutableStateOf(initial.weekdays.ifEmpty { listOf(1, 3, 5) }) }
    var monthDays by remember(initial) { mutableStateOf(initial.monthDays.ifEmpty { listOf(1) }) }
    var intervalText by remember(initial) { mutableStateOf(initial.interval.toString()) }
    var priority by remember(initial) { mutableStateOf(initial.priority) }
    var tag by remember(initial) { mutableStateOf(initial.tag.ifEmpty { "学习" }) }
    var remindTime by remember(initial) { mutableStateOf(initial.remindTime) }
    var starred by remember(initial) { mutableStateOf(initial.starred) }
    var note by remember(initial) { mutableStateOf(initial.note) }
    var subSteps by remember(initial) { mutableStateOf(initial.subSteps) }
    var newStepText by remember { mutableStateOf("") }
    var showMore by remember { mutableStateOf(initial.note.isNotEmpty() || initial.subSteps.isNotEmpty()) }

    var datePickerTarget by remember { mutableStateOf<String?>(null) } // "start" | "end" | null
    var showTimePicker by remember { mutableStateOf(false) }
    var showAddTagDialog by remember { mutableStateOf(false) }
    var newTagDraft by remember { mutableStateOf("") }

    val tags = remember(availableTags, tag) {
        (availableTags + tag).map { it.trim() }.filter { it.isNotEmpty() }.distinct()
    }
    val weekLabels = listOf(1 to "一", 2 to "二", 3 to "三", 4 to "四", 5 to "五", 6 to "六", 0 to "日")
    val today = remember { LocalDate.now() }
    val quickDates = remember(today) {
        listOf(
            "今天" to TodoEngine.formatDate(today),
            "明天" to TodoEngine.formatDate(today.plusDays(1)),
            "后天" to TodoEngine.formatDate(today.plusDays(2)),
            "下周一" to TodoEngine.formatDate(today.with(TemporalAdjusters.next(DayOfWeek.MONDAY))),
            "收集箱" to ""
        )
    }
    val quickTimes = listOf("08:00", "09:00", "14:00", "20:00", "")

    val activePickerTarget = datePickerTarget
    if (activePickerTarget != null) {
        val seedDate = if (activePickerTarget == "end") endDate.ifEmpty { date } else date
        val initMillis = remember(activePickerTarget, seedDate) {
            val ld = TodoEngine.parseDate(seedDate) ?: today
            ld.atStartOfDay(ZoneOffset.UTC).toInstant().toEpochMilli()
        }
        val pickerState = rememberDatePickerState(initialSelectedDateMillis = initMillis)
        DatePickerDialog(
            onDismissRequest = { datePickerTarget = null },
            confirmButton = {
                TextButton(onClick = {
                    pickerState.selectedDateMillis?.let { ms ->
                        val ld = Instant.ofEpochMilli(ms).atZone(ZoneOffset.UTC).toLocalDate()
                        val picked = TodoEngine.formatDate(ld)
                        if (activePickerTarget == "start") {
                            date = picked
                            if (type == TodoType.SPAN) {
                                val curEnd = TodoEngine.parseDate(endDate)
                                if (curEnd == null || curEnd.isBefore(ld)) {
                                    endDate = picked
                                }
                            }
                        } else {
                            val startLd = TodoEngine.parseDate(date) ?: today
                            endDate = if (ld.isBefore(startLd)) TodoEngine.formatDate(startLd) else picked
                        }
                    }
                    datePickerTarget = null
                }) { Text("确定", fontWeight = FontWeight.Bold) }
            },
            dismissButton = {
                TextButton(onClick = { datePickerTarget = null }) { Text("取消") }
            }
        ) {
            DatePicker(state = pickerState)
        }
    }

    if (showTimePicker) {
        val parts = remindTime.split(":")
        val initH = parts.getOrNull(0)?.toIntOrNull()?.coerceIn(0, 23) ?: 9
        val initM = parts.getOrNull(1)?.toIntOrNull()?.coerceIn(0, 59) ?: 0
        val timeState = rememberTimePickerState(initialHour = initH, initialMinute = initM, is24Hour = true)
        AlertDialog(
            onDismissRequest = { showTimePicker = false },
            title = { Text("选择提醒时间", fontWeight = FontWeight.Bold, fontSize = 16.sp) },
            text = {
                Box(modifier = Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
                    TimePicker(state = timeState)
                }
            },
            confirmButton = {
                TextButton(onClick = {
                    remindTime = "%02d:%02d".format(timeState.hour, timeState.minute)
                    showTimePicker = false
                }) { Text("确定", fontWeight = FontWeight.Bold) }
            },
            dismissButton = {
                Row {
                    if (remindTime.isNotEmpty()) {
                        TextButton(onClick = {
                            remindTime = ""
                            showTimePicker = false
                        }) { Text("清除提醒", color = mu.danger) }
                    }
                    TextButton(onClick = { showTimePicker = false }) { Text("取消") }
                }
            }
        )
    }

    if (showAddTagDialog) {
        AlertDialog(
            onDismissRequest = { showAddTagDialog = false },
            title = { Text("新建自定义分类", fontWeight = FontWeight.Bold, fontSize = 16.sp) },
            text = {
                OutlinedTextField(
                    value = newTagDraft,
                    onValueChange = { if (it.length <= 12) newTagDraft = it },
                    label = { Text("分类名称（如：大创 / 实习 / 购物）") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
            },
            confirmButton = {
                TextButton(
                    enabled = newTagDraft.trim().isNotEmpty(),
                    onClick = {
                        val clean = newTagDraft.trim()
                        onAddCustomTag(clean)
                        tag = clean
                        newTagDraft = ""
                        showAddTagDialog = false
                    }
                ) { Text("添加", fontWeight = FontWeight.Bold) }
            },
            dismissButton = {
                TextButton(onClick = { showAddTagDialog = false }) { Text("取消") }
            }
        )
    }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        containerColor = mu.surface1,
        contentColor = mu.ink,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .navigationBarsPadding()
        ) {
            Row(
                modifier = Modifier.fillMaxWidth().padding(horizontal = 18.dp, vertical = 4.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    if (initial.id.isEmpty()) "新建待办" else "编辑待办",
                    fontSize = 18.sp,
                    fontWeight = FontWeight.ExtraBold,
                    color = mu.ink,
                    modifier = Modifier.weight(1f)
                )
                IconButton(onClick = { starred = !starred }) {
                    Icon(
                        imageVector = if (starred) Icons.Rounded.Star else Icons.Rounded.StarOutline,
                        contentDescription = if (starred) "取消重要" else "标为重要",
                        tint = if (starred) Color(0xFFFFB020) else mu.ink3
                    )
                }
                IconButton(onClick = onDismiss) {
                    Icon(Icons.Rounded.Close, contentDescription = "关闭", tint = mu.ink2)
                }
            }

            Column(
                modifier = Modifier
                    .weight(1f, fill = false)
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 18.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                OutlinedTextField(
                    value = title,
                    onValueChange = { title = it },
                    label = { Text("要做什么") },
                    placeholder = { Text("例如：复习高数 / 交实验报告") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )

                Text("重复类型", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = mu.ink2)
                Row(
                    modifier = Modifier.horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    TodoType.entries.forEach { tp ->
                        val on = tp == type
                        FilterChip(
                            selected = on,
                            onClick = {
                                type = tp
                                if (tp == TodoType.SPAN) {
                                    val base = TodoEngine.parseDate(date) ?: today
                                    if (date.isBlank()) date = TodoEngine.formatDate(base)
                                    val curEnd = TodoEngine.parseDate(endDate)
                                    if (curEnd == null || curEnd.isBefore(base)) {
                                        endDate = TodoEngine.formatDate(base.plusDays(7))
                                    }
                                }
                            },
                            label = { Text(tp.label, fontWeight = FontWeight.Bold) },
                            colors = FilterChipDefaults.filterChipColors(
                                selectedContainerColor = mu.accent,
                                selectedLabelColor = Color.White
                            )
                        )
                    }
                }
                Text(type.desc, fontSize = 11.5.sp, color = mu.ink3)

                if (type == TodoType.ONCE || type == TodoType.SPAN || type == TodoType.INTERVAL_DAYS) {
                    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text(
                            when (type) {
                                TodoType.ONCE -> "日期"
                                TodoType.SPAN -> "开始日期"
                                else -> "起始日期"
                            },
                            fontSize = 12.sp,
                            fontWeight = FontWeight.Bold,
                            color = mu.ink2
                        )
                        Row(
                            modifier = Modifier.horizontalScroll(rememberScrollState()),
                            horizontalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            quickDates.forEach { (lbl, dk) ->
                                if ((type == TodoType.INTERVAL_DAYS || type == TodoType.SPAN) && dk.isEmpty()) return@forEach
                                val on = date == dk
                                FilterChip(
                                    selected = on,
                                    onClick = {
                                        date = dk
                                        if (type == TodoType.SPAN) {
                                            val startLd = TodoEngine.parseDate(dk)
                                            val curEnd = TodoEngine.parseDate(endDate)
                                            if (startLd != null && (curEnd == null || curEnd.isBefore(startLd))) {
                                                endDate = dk
                                            }
                                        }
                                    },
                                    label = { Text(lbl, fontSize = 12.sp, fontWeight = FontWeight.Bold) },
                                    colors = FilterChipDefaults.filterChipColors(
                                        selectedContainerColor = mu.accent,
                                        selectedLabelColor = Color.White
                                    )
                                )
                            }
                        }
                        val dateLabel = remember(date) {
                            val ld = TodoEngine.parseDate(date)
                            if (ld != null) {
                                val wk = ld.dayOfWeek.getDisplayName(TextStyle.SHORT, Locale.CHINA)
                                "$date · $wk"
                            } else "未安排日期（放入收集箱）"
                        }
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(10.dp))
                                .background(mu.surface2)
                                .border(1.dp, mu.line2, RoundedCornerShape(10.dp))
                                .clickable { datePickerTarget = "start" }
                                .padding(horizontal = 12.dp, vertical = 11.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Icon(Icons.Rounded.CalendarMonth, null, tint = mu.accentInk, modifier = Modifier.size(18.dp))
                            Spacer(Modifier.width(8.dp))
                            Text(dateLabel, fontSize = 13.5.sp, fontWeight = FontWeight.Bold, color = mu.ink, modifier = Modifier.weight(1f))
                            Text("点此选择", fontSize = 11.5.sp, color = mu.accentInk, fontWeight = FontWeight.Bold)
                        }
                    }
                }
                if (type == TodoType.SPAN) {
                    val startLd = TodoEngine.parseDate(date) ?: today
                    val quickSpans = remember(startLd) {
                        listOf(
                            "+3天" to TodoEngine.formatDate(startLd.plusDays(3)),
                            "+7天" to TodoEngine.formatDate(startLd.plusDays(7)),
                            "+14天" to TodoEngine.formatDate(startLd.plusDays(14)),
                            "+30天" to TodoEngine.formatDate(startLd.plusDays(30)),
                            "本月底" to TodoEngine.formatDate(startLd.with(TemporalAdjusters.lastDayOfMonth()))
                        )
                    }
                    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text("截止日期", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = mu.ink2)
                        Row(
                            modifier = Modifier.horizontalScroll(rememberScrollState()),
                            horizontalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            quickSpans.forEach { (lbl, dk) ->
                                val on = endDate == dk
                                FilterChip(
                                    selected = on,
                                    onClick = { endDate = dk },
                                    label = { Text(lbl, fontSize = 12.sp, fontWeight = FontWeight.Bold) },
                                    colors = FilterChipDefaults.filterChipColors(
                                        selectedContainerColor = mu.accent,
                                        selectedLabelColor = Color.White
                                    )
                                )
                            }
                        }
                        val endLabel = remember(date, endDate) {
                            val s = TodoEngine.parseDate(date) ?: today
                            val rawE = TodoEngine.parseDate(endDate) ?: s
                            val e = if (rawE.isBefore(s)) s else rawE
                            val wk = e.dayOfWeek.getDisplayName(TextStyle.SHORT, Locale.CHINA)
                            val totalDays = java.time.temporal.ChronoUnit.DAYS.between(s, e) + 1L
                            "${TodoEngine.formatDate(e)} · $wk · 共 $totalDays 天"
                        }
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(10.dp))
                                .background(mu.surface2)
                                .border(1.dp, mu.line2, RoundedCornerShape(10.dp))
                                .clickable { datePickerTarget = "end" }
                                .padding(horizontal = 12.dp, vertical = 11.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Icon(Icons.Rounded.CalendarMonth, null, tint = Color(0xFF7C3AED), modifier = Modifier.size(18.dp))
                            Spacer(Modifier.width(8.dp))
                            Text(endLabel, fontSize = 13.5.sp, fontWeight = FontWeight.Bold, color = mu.ink, modifier = Modifier.weight(1f))
                            Text("点此选择", fontSize = 11.5.sp, color = mu.accentInk, fontWeight = FontWeight.Bold)
                        }
                    }
                }
                if (type == TodoType.INTERVAL_DAYS) {
                    OutlinedTextField(
                        value = intervalText,
                        onValueChange = { intervalText = it.filter { c -> c.isDigit() } },
                        label = { Text("间隔天数（N）") },
                        singleLine = true,
                        modifier = Modifier.fillMaxWidth()
                    )
                }
                if (type == TodoType.WEEKDAYS) {
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp), modifier = Modifier.fillMaxWidth()) {
                        weekLabels.forEach { (idx, lbl) ->
                            val on = idx in weekdays
                            Box(
                                modifier = Modifier
                                    .weight(1f)
                                    .clip(RoundedCornerShape(8.dp))
                                    .background(if (on) mu.accent else mu.surface2)
                                    .border(1.dp, if (on) mu.accent else mu.line2, RoundedCornerShape(8.dp))
                                    .clickable {
                                        weekdays = if (on && weekdays.size > 1) weekdays - idx else if (on) weekdays else weekdays + idx
                                    }
                                    .padding(vertical = 8.dp),
                                contentAlignment = Alignment.Center
                            ) {
                                Text(lbl, color = if (on) Color.White else mu.ink, fontWeight = FontWeight.Bold, fontSize = 13.sp)
                            }
                        }
                    }
                }
                if (type == TodoType.MONTHLY_DAYS) {
                    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        for (row in 0..4) {
                            Row(horizontalArrangement = Arrangement.spacedBy(5.dp), modifier = Modifier.fillMaxWidth()) {
                                for (col in 1..7) {
                                    val day = row * 7 + col
                                    if (day <= 31) {
                                        val on = day in monthDays
                                        Box(
                                            modifier = Modifier
                                                .weight(1f)
                                                .clip(RoundedCornerShape(6.dp))
                                                .background(if (on) mu.accent else mu.surface2)
                                                .border(1.dp, if (on) mu.accent else mu.line, RoundedCornerShape(6.dp))
                                                .clickable {
                                                    monthDays = if (on && monthDays.size > 1) monthDays - day else if (on) monthDays else monthDays + day
                                                }
                                                .padding(vertical = 6.dp),
                                            contentAlignment = Alignment.Center
                                        ) {
                                            Text("$day", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = if (on) Color.White else mu.ink)
                                        }
                                    } else {
                                        Spacer(Modifier.weight(1f))
                                    }
                                }
                            }
                        }
                    }
                }

                // 优先级
                Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Text("优先级", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = mu.ink2)
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                        TodoPriority.entries.forEach { p ->
                            val on = p == priority
                            Box(
                                modifier = Modifier
                                    .weight(1f)
                                    .clip(RoundedCornerShape(8.dp))
                                    .background(if (on) Color(p.colorHex) else mu.surface2)
                                    .border(1.dp, if (on) Color(p.colorHex) else mu.line, RoundedCornerShape(8.dp))
                                    .clickable { priority = p }
                                    .padding(vertical = 9.dp),
                                contentAlignment = Alignment.Center
                            ) {
                                Text("${p.label}优先级", color = if (on) Color.White else mu.ink, fontWeight = FontWeight.Bold, fontSize = 12.5.sp)
                            }
                        }
                    }
                }

                // 提醒时间（可视化选择器 + 快捷时间）
                Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Text("到点提醒", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = mu.ink2)
                    Row(
                        modifier = Modifier.horizontalScroll(rememberScrollState()),
                        horizontalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        quickTimes.forEach { tm ->
                            val on = remindTime == tm
                            FilterChip(
                                selected = on,
                                onClick = { remindTime = tm },
                                label = { Text(if (tm.isEmpty()) "不提醒" else tm, fontSize = 12.sp, fontWeight = FontWeight.Bold) },
                                colors = FilterChipDefaults.filterChipColors(
                                    selectedContainerColor = mu.accent,
                                    selectedLabelColor = Color.White
                                )
                            )
                        }
                    }
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(10.dp))
                            .background(mu.surface2)
                            .border(1.dp, mu.line2, RoundedCornerShape(10.dp))
                            .clickable { showTimePicker = true }
                            .padding(horizontal = 12.dp, vertical = 11.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Icon(Icons.Rounded.Schedule, null, tint = mu.accentInk, modifier = Modifier.size(18.dp))
                        Spacer(Modifier.width(8.dp))
                        Text(
                            if (remindTime.isEmpty()) "未设置单独提醒（进入每日汇总）" else "每天 / 当日 $remindTime 响铃提醒",
                            fontSize = 13.sp,
                            fontWeight = FontWeight.Bold,
                            color = if (remindTime.isEmpty()) mu.ink3 else mu.ink,
                            modifier = Modifier.weight(1f)
                        )
                        Text("自选时间", fontSize = 11.5.sp, color = mu.accentInk, fontWeight = FontWeight.Bold)
                    }
                }

                // 分类/清单（支持自定义新建）
                Text("分类 / 清单", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = mu.ink2)
                Row(
                    modifier = Modifier.horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    tags.forEach { tg ->
                        FilterChip(
                            selected = tag == tg,
                            onClick = { tag = tg },
                            label = { Text(tg, fontWeight = FontWeight.Bold) },
                            colors = FilterChipDefaults.filterChipColors(
                                selectedContainerColor = mu.accent,
                                selectedLabelColor = Color.White
                            )
                        )
                    }
                    AssistChip(
                        onClick = { showAddTagDialog = true },
                        label = { Text("+ 新分类", fontWeight = FontWeight.Bold) }
                    )
                }

                TextButton(onClick = { showMore = !showMore }) {
                    Text(if (showMore) "收起更多选项（子步骤 / 备注）" else "展开更多选项（子步骤 / 备注）", color = mu.accentInk)
                }

                AnimatedVisibility(visible = showMore) {
                    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            OutlinedTextField(
                                value = newStepText,
                                onValueChange = { newStepText = it },
                                label = { Text("添加子步骤") },
                                singleLine = true,
                                modifier = Modifier.weight(1f)
                            )
                            IconButton(onClick = {
                                if (newStepText.isNotBlank()) {
                                    subSteps = subSteps + SubStep(UUID.randomUUID().toString().take(6), newStepText.trim())
                                    newStepText = ""
                                }
                            }) {
                                Icon(Icons.Rounded.Add, contentDescription = "添加")
                            }
                        }
                        subSteps.forEach { st ->
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Text("• ${st.text}", modifier = Modifier.weight(1f), color = mu.ink2, fontSize = 13.sp)
                                IconButton(onClick = { subSteps = subSteps.filterNot { it.id == st.id } }) {
                                    Icon(Icons.Rounded.Close, contentDescription = "删步骤", modifier = Modifier.size(16.dp))
                                }
                            }
                        }
                        OutlinedTextField(
                            value = note,
                            onValueChange = { note = it },
                            label = { Text("备注") },
                            minLines = 2,
                            modifier = Modifier.fillMaxWidth()
                        )
                    }
                }
                Spacer(Modifier.height(6.dp))
            }

            // Sticky 底部操作栏
            HorizontalDivider(color = mu.line)
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .background(mu.surface1)
                    .padding(horizontal = 18.dp, vertical = 12.dp),
                horizontalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                if (onDelete != null && initial.id.isNotEmpty()) {
                    OutlinedButton(
                        onClick = onDelete,
                        colors = ButtonDefaults.outlinedButtonColors(contentColor = mu.danger)
                    ) { Text("删除") }
                }
                OutlinedButton(onClick = onDismiss, modifier = Modifier.weight(1f)) {
                    Text("取消")
                }
                Button(
                    onClick = {
                        if (title.isBlank()) return@Button
                        val cleanDate = if ((type == TodoType.INTERVAL_DAYS || type == TodoType.SPAN) && date.isBlank()) {
                            TodoEngine.todayKey()
                        } else date.trim()
                        val cleanEndDate = if (type == TodoType.SPAN) {
                            val s = TodoEngine.parseDate(cleanDate) ?: today
                            val rawE = TodoEngine.parseDate(endDate) ?: s
                            TodoEngine.formatDate(if (rawE.isBefore(s)) s else rawE)
                        } else ""
                        onSave(
                            initial.copy(
                                title = title.trim(),
                                type = type,
                                date = cleanDate,
                                endDate = cleanEndDate,
                                weekdays = weekdays,
                                monthDays = monthDays.sorted(),
                                interval = (intervalText.toIntOrNull() ?: 2).coerceAtLeast(1),
                                priority = priority,
                                tag = tag,
                                remindTime = remindTime.trim(),
                                starred = starred,
                                note = note.trim(),
                                subSteps = subSteps,
                                updatedAt = System.currentTimeMillis()
                            )
                        )
                    },
                    enabled = title.isNotBlank(),
                    colors = ButtonDefaults.buttonColors(containerColor = mu.accent, contentColor = Color.White),
                    modifier = Modifier.weight(1.4f)
                ) {
                    Text("保存", fontWeight = FontWeight.Bold)
                }
            }
        }
    }
}
