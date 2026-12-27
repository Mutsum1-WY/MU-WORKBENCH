package com.mu.workbench.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.CalendarMonth
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.mu.workbench.domain.IcsExporter
import com.mu.workbench.ui.WorkbenchViewModel
import com.mu.workbench.ui.theme.LocalMuColors

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun IcsExportSheet(
    vm: WorkbenchViewModel,
    onDismiss: () -> Unit
) {
    val mu = LocalMuColors.current
    val state by vm.state.collectAsState()
    val today by vm.nowDate.collectAsState()
    var options by remember { mutableStateOf(IcsExporter.Options()) }

    val stats = remember(state, today, options) {
        vm.previewIcsStats(options)
    }
    val itemShape = RoundedCornerShape(mu.cardRadius)

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        containerColor = mu.surface1,
        contentColor = mu.ink,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    ) {
        Column(modifier = Modifier.fillMaxWidth().navigationBarsPadding()) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 18.dp, vertical = 4.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    text = "导出日历 (.ics)",
                    fontSize = 18.sp,
                    fontWeight = FontWeight.ExtraBold,
                    color = mu.ink,
                    modifier = Modifier.weight(1f)
                )
                IconButton(onClick = onDismiss) {
                    Icon(Icons.Rounded.Close, contentDescription = "关闭", tint = mu.ink2)
                }
            }

            Column(
                modifier = Modifier
                    .weight(1f, fill = false)
                    .verticalScroll(rememberScrollState())
                    .padding(start = 16.dp, end = 16.dp, bottom = 18.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(itemShape)
                        .background(mu.accentSoft)
                        .padding(horizontal = 12.dp, vertical = 10.dp)
                ) {
                    Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                        Text(
                            text = "预计导出 ${stats.total} 条日程",
                            fontSize = 14.sp,
                            fontWeight = FontWeight.ExtraBold,
                            color = mu.accentInk
                        )
                        Text(
                            text = "标准 RFC 5545 .ics 格式（含 Asia/Shanghai 时区），支持苹果 / 华为 / 小米 / OPPO / vivo / Google 日历直接导入。",
                            fontSize = 11.5.sp,
                            color = mu.ink2,
                            lineHeight = 16.sp
                        )
                    }
                }

                IcsToggleRow(
                    title = "课表课程",
                    subtitle = "按学期周次展开，含单双周与分段教室",
                    count = stats.courses,
                    checked = options.includeCourses,
                    onCheckedChange = { options = options.copy(includeCourses = it) }
                )
                IcsToggleRow(
                    title = "个人待办",
                    subtitle = "含单次、跨度、重复规则及工作日/休息日展开",
                    count = stats.todos,
                    checked = options.includeTodos,
                    onCheckedChange = { options = options.copy(includeTodos = it) }
                )
                IcsToggleRow(
                    title = "教务考试",
                    subtitle = "导出已排定日期的考试时间、考场与座号",
                    count = stats.exams,
                    checked = options.includeExams,
                    onCheckedChange = { options = options.copy(includeExams = it) }
                )
                IcsToggleRow(
                    title = "云邮作业与测验",
                    subtitle = "导出带截止时间的云邮待办",
                    count = stats.ucloud,
                    checked = options.includeUcloud,
                    onCheckedChange = { options = options.copy(includeUcloud = it) }
                )
                IcsToggleRow(
                    title = "项目截止日期",
                    subtitle = "导出设置了截止日期的项目卡片",
                    count = stats.projects,
                    checked = options.includeProjects,
                    onCheckedChange = { options = options.copy(includeProjects = it) }
                )

                HorizontalDivider(color = mu.line2, modifier = Modifier.padding(vertical = 2.dp))

                IcsSimpleSwitchRow(
                    title = "附带提前提醒（VALARM）",
                    subtitle = "课表提前 ${options.courseAlarmMinutes} 分钟 · 考试与云邮提前 60 分钟",
                    checked = options.includeAlarms,
                    onCheckedChange = { options = options.copy(includeAlarms = it) }
                )
                IcsSimpleSwitchRow(
                    title = "包含已完成待办 / 云邮",
                    subtitle = "默认跳过已勾选完成的单次、跨度及云邮事项",
                    checked = options.includeCompletedTodos,
                    onCheckedChange = { options = options.copy(includeCompletedTodos = it) }
                )

                Spacer(Modifier.height(4.dp))

                Button(
                    onClick = {
                        vm.shareOrOpenIcs(options, openInCalendar = true)
                        onDismiss()
                    },
                    enabled = stats.total > 0,
                    shape = itemShape,
                    colors = ButtonDefaults.buttonColors(
                        containerColor = mu.accent,
                        contentColor = Color.White
                    ),
                    modifier = Modifier.fillMaxWidth().heightIn(min = 44.dp)
                ) {
                    Icon(Icons.Rounded.CalendarMonth, contentDescription = null, modifier = Modifier.size(18.dp))
                    Spacer(Modifier.width(6.dp))
                    Text("一键导入系统日历", fontWeight = FontWeight.Bold, fontSize = 14.sp)
                }

                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                    OutlinedButton(
                        onClick = {
                            vm.exportIcsToDownloads(options)
                            onDismiss()
                        },
                        enabled = stats.total > 0,
                        shape = itemShape,
                        modifier = Modifier.weight(1f)
                    ) {
                        Icon(Icons.Rounded.Download, contentDescription = null, modifier = Modifier.size(16.dp))
                        Spacer(Modifier.width(4.dp))
                        Text("保存到下载目录", fontSize = 12.sp, fontWeight = FontWeight.SemiBold, maxLines = 1)
                    }
                    OutlinedButton(
                        onClick = {
                            vm.shareOrOpenIcs(options, openInCalendar = false)
                            onDismiss()
                        },
                        enabled = stats.total > 0,
                        shape = itemShape,
                        modifier = Modifier.weight(1f)
                    ) {
                        Icon(Icons.Rounded.Share, contentDescription = null, modifier = Modifier.size(16.dp))
                        Spacer(Modifier.width(4.dp))
                        Text("分享 .ics 文件", fontSize = 12.sp, fontWeight = FontWeight.SemiBold, maxLines = 1)
                    }
                }
            }
        }
    }
}

@Composable
private fun IcsToggleRow(
    title: String,
    subtitle: String,
    count: Int,
    checked: Boolean,
    onCheckedChange: (Boolean) -> Unit
) {
    val mu = LocalMuColors.current
    val shape = RoundedCornerShape(mu.cardRadius)
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(shape)
            .background(mu.surface2)
            .border(1.dp, mu.line2, shape)
            .clickable { onCheckedChange(!checked) }
            .padding(horizontal = 12.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                Text(title, fontSize = 13.5.sp, fontWeight = FontWeight.Bold, color = mu.ink)
                MuChip(
                    text = if (checked) "$count 条" else "已跳过",
                    bgColor = if (checked && count > 0) mu.accentSoft else mu.surface3,
                    textColor = if (checked && count > 0) mu.accentInk else mu.ink3
                )
            }
            Text(subtitle, fontSize = 11.sp, color = mu.ink3, lineHeight = 15.sp)
        }
        Switch(checked = checked, onCheckedChange = onCheckedChange)
    }
}

@Composable
private fun IcsSimpleSwitchRow(
    title: String,
    subtitle: String,
    checked: Boolean,
    onCheckedChange: (Boolean) -> Unit
) {
    val mu = LocalMuColors.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable { onCheckedChange(!checked) }
            .padding(horizontal = 4.dp, vertical = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(1.dp)) {
            Text(title, fontSize = 13.sp, fontWeight = FontWeight.Bold, color = mu.ink)
            Text(subtitle, fontSize = 11.sp, color = mu.ink3)
        }
        Switch(checked = checked, onCheckedChange = onCheckedChange)
    }
}
