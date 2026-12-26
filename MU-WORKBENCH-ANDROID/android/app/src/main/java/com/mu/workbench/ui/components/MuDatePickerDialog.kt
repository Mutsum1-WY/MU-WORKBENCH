package com.mu.workbench.ui.components

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.ChevronLeft
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.mu.workbench.domain.ScheduleEngine
import com.mu.workbench.domain.TodoEngine
import com.mu.workbench.ui.theme.LocalMuColors
import com.mu.workbench.ui.theme.UiSkin
import java.time.LocalDate
import java.time.YearMonth

/**
 * 主题化纯 Kotlin 日期选择弹窗：
 * 使用显式「日 一 二 三 四 五 六」表头，规避 Material 3 DatePicker 在部分 Android 中文 ICU
 * 下调用 TextStyle.NARROW 将 7 个星期表头全部显示为「星」字的系统级缺陷。
 */
@Composable
fun MuDatePickerDialog(
    title: String,
    initialDate: LocalDate,
    minDate: LocalDate? = null,
    onDismiss: () -> Unit,
    onConfirm: (LocalDate) -> Unit
) {
    val mu = LocalMuColors.current
    val today = remember { LocalDate.now() }
    val clampedInitial = remember(initialDate, minDate) {
        if (minDate != null && initialDate.isBefore(minDate)) minDate else initialDate
    }
    var picked by remember(clampedInitial) { mutableStateOf(clampedInitial) }
    var currentYm by remember(clampedInitial) { mutableStateOf(YearMonth.from(clampedInitial)) }
    var showYmPicker by remember { mutableStateOf(false) }

    val canPickToday = minDate == null || !today.isBefore(minDate)
    val cellRadius = if (mu.skin == UiSkin.P5R) 0.dp else 7.dp
    val firstColOffset = ScheduleEngine.sundayFirstOffset(currentYm.atDay(1))
    val daysInMonth = currentYm.lengthOfMonth()
    val totalCells = ((firstColOffset + daysInMonth + 6) / 7) * 7

    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = mu.surface1,
        titleContentColor = mu.ink,
        textContentColor = mu.ink,
        tonalElevation = 0.dp,
        shape = RoundedCornerShape(mu.cardRadius),
        title = {
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Text(title, fontSize = 16.sp, fontWeight = FontWeight.ExtraBold, color = mu.ink)
                    Text(
                        text = "${TodoEngine.formatDate(picked)} · ${ScheduleEngine.weekdayName(picked)}",
                        fontSize = 12.5.sp,
                        fontWeight = FontWeight.Bold,
                        color = mu.accentInk
                    )
                }
                if (canPickToday) {
                    TextButton(
                        onClick = {
                            picked = today
                            currentYm = YearMonth.from(today)
                            showYmPicker = false
                        },
                        contentPadding = PaddingValues(horizontal = 8.dp, vertical = 2.dp)
                    ) {
                        Text("今天", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = mu.accentInk)
                    }
                }
            }
        },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Row(
                    modifier = Modifier.fillMaxWidth().height(36.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    IconButton(
                        onClick = { currentYm = currentYm.minusMonths(1) },
                        modifier = Modifier.size(32.dp)
                    ) {
                        Icon(Icons.Rounded.ChevronLeft, contentDescription = "上个月", tint = mu.ink)
                    }
                    TextButton(
                        onClick = { showYmPicker = !showYmPicker },
                        contentPadding = PaddingValues(horizontal = 6.dp, vertical = 2.dp),
                        modifier = Modifier.weight(1f).height(32.dp)
                    ) {
                        Text(
                            text = "${currentYm.year} 年 ${currentYm.monthValue} 月 ▾",
                            fontSize = 14.sp,
                            fontWeight = FontWeight.ExtraBold,
                            color = mu.ink
                        )
                    }
                    IconButton(
                        onClick = { currentYm = currentYm.plusMonths(1) },
                        modifier = Modifier.size(32.dp)
                    ) {
                        Icon(Icons.Rounded.ChevronRight, contentDescription = "下个月", tint = mu.ink)
                    }
                }

                AnimatedVisibility(visible = showYmPicker) {
                    Column(
                        modifier = Modifier.padding(bottom = 4.dp),
                        verticalArrangement = Arrangement.spacedBy(5.dp)
                    ) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(4.dp)
                        ) {
                            (-1..3).forEach { delta ->
                                val y = today.year + delta
                                val on = currentYm.year == y
                                Box(
                                    modifier = Modifier
                                        .weight(1f)
                                        .clip(RoundedCornerShape(cellRadius))
                                        .background(if (on) mu.accent else mu.surface2)
                                        .clickable { currentYm = YearMonth.of(y, currentYm.monthValue) }
                                        .padding(vertical = 5.dp),
                                    contentAlignment = Alignment.Center
                                ) {
                                    Text(
                                        "$y",
                                        fontSize = 11.5.sp,
                                        fontWeight = FontWeight.Bold,
                                        color = if (on) Color.White else mu.ink
                                    )
                                }
                            }
                        }
                        for (r in 0..1) {
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.spacedBy(4.dp)
                            ) {
                                for (c in 1..6) {
                                    val m = r * 6 + c
                                    val on = currentYm.monthValue == m
                                    Box(
                                        modifier = Modifier
                                            .weight(1f)
                                            .clip(RoundedCornerShape(cellRadius))
                                            .background(if (on) mu.accent else mu.surface2)
                                            .clickable {
                                                currentYm = YearMonth.of(currentYm.year, m)
                                                showYmPicker = false
                                            }
                                            .padding(vertical = 5.dp),
                                        contentAlignment = Alignment.Center
                                    ) {
                                        Text(
                                            "${m}月",
                                            fontSize = 11.5.sp,
                                            fontWeight = FontWeight.Bold,
                                            color = if (on) Color.White else mu.ink
                                        )
                                    }
                                }
                            }
                        }
                    }
                }

                // 显式纯 Kotlin 中文单字星期表头（周日开头）
                Row(modifier = Modifier.fillMaxWidth()) {
                    ScheduleEngine.WD_SHORT_CHARS_SUN_FIRST.forEach { w ->
                        Box(modifier = Modifier.weight(1f), contentAlignment = Alignment.Center) {
                            Text(
                                text = w,
                                fontSize = 11.5.sp,
                                fontWeight = FontWeight.Bold,
                                color = mu.ink3
                            )
                        }
                    }
                }

                Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
                    for (row in 0 until (totalCells / 7)) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(3.dp)
                        ) {
                            for (col in 0 until 7) {
                                val cellIdx = row * 7 + col
                                val dayNum = cellIdx - firstColOffset + 1
                                if (dayNum !in 1..daysInMonth) {
                                    Spacer(Modifier.weight(1f).height(36.dp))
                                } else {
                                    val d = currentYm.atDay(dayNum)
                                    val disabled = minDate != null && d.isBefore(minDate)
                                    val isSel = d == picked
                                    val isToday = d == today
                                    Box(
                                        modifier = Modifier
                                            .weight(1f)
                                            .height(36.dp)
                                            .clip(RoundedCornerShape(cellRadius))
                                            .background(
                                                when {
                                                    isSel -> mu.accent
                                                    disabled -> Color.Transparent
                                                    else -> mu.surface2
                                                }
                                            )
                                            .border(
                                                width = if (isToday && !isSel) 1.5.dp else 0.75.dp,
                                                color = when {
                                                    isToday && !isSel -> mu.accent
                                                    disabled -> mu.line2.copy(alpha = 0.4f)
                                                    else -> mu.line2
                                                },
                                                shape = RoundedCornerShape(cellRadius)
                                            )
                                            .then(
                                                if (!disabled) Modifier.clickable { picked = d } else Modifier
                                            ),
                                        contentAlignment = Alignment.Center
                                    ) {
                                        Text(
                                            text = "$dayNum",
                                            fontSize = 13.sp,
                                            fontWeight = if (isSel || isToday) FontWeight.Black else FontWeight.SemiBold,
                                            color = when {
                                                isSel -> Color.White
                                                disabled -> mu.ink3.copy(alpha = 0.35f)
                                                else -> mu.ink
                                            }
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }
        },
        confirmButton = {
            Button(
                onClick = { onConfirm(picked) },
                shape = RoundedCornerShape(mu.cardRadius),
                colors = ButtonDefaults.buttonColors(
                    containerColor = mu.accent,
                    contentColor = Color.White
                )
            ) {
                Text("确定", fontWeight = FontWeight.Bold)
            }
        },
        dismissButton = {
            TextButton(
                onClick = onDismiss,
                colors = ButtonDefaults.textButtonColors(contentColor = mu.ink2)
            ) {
                Text("取消")
            }
        }
    )
}
