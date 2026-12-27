package com.mu.workbench.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Restore
import androidx.compose.material.icons.rounded.VisibilityOff
import androidx.compose.material3.*
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.mu.workbench.ui.WorkbenchViewModel
import com.mu.workbench.ui.theme.LocalMuColors

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun IgnoredUcloudSheet(
    vm: WorkbenchViewModel,
    onDismiss: () -> Unit
) {
    val mu = LocalMuColors.current
    val state by vm.state.collectAsState()
    val ignoredItems = state.ucloud.items.filter { it.id in state.ucloud.ignored }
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
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Text(
                    text = "忽略的作业",
                    fontSize = 18.sp,
                    fontWeight = FontWeight.ExtraBold,
                    color = mu.ink
                )
                MuChip("${ignoredItems.size} 项", mu.surface3, mu.ink2)
                Spacer(Modifier.weight(1f))
                if (ignoredItems.isNotEmpty()) {
                    TextButton(
                        onClick = {
                            vm.askConfirm(
                                title = "全部复原？",
                                msg = "确定将全部 ${ignoredItems.size} 项忽略的作业恢复到首页云邮待办吗？",
                                confirmLabel = "全部复原",
                                isDanger = false
                            ) {
                                vm.restoreAllIgnoredUcloudTodos()
                            }
                        },
                        contentPadding = PaddingValues(horizontal = 6.dp, vertical = 2.dp)
                    ) {
                        Text("全部复原", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = mu.accentInk)
                    }
                }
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
                if (ignoredItems.isEmpty()) {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(itemShape)
                            .background(mu.surface2)
                            .border(1.dp, mu.line2, itemShape)
                            .padding(horizontal = 14.dp, vertical = 22.dp),
                        contentAlignment = Alignment.Center
                    ) {
                        Column(
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            Icon(
                                imageVector = Icons.Rounded.VisibilityOff,
                                contentDescription = null,
                                tint = mu.ink3,
                                modifier = Modifier.size(28.dp)
                            )
                            Text(
                                text = "暂无忽略的作业",
                                fontSize = 14.sp,
                                fontWeight = FontWeight.Bold,
                                color = mu.ink2
                            )
                            Text(
                                text = "在首页展开云邮待办点击「忽略」并确认后，作业会移到这里，不再在首页、小组件和日历中展示。",
                                fontSize = 11.5.sp,
                                color = mu.ink3,
                                lineHeight = 16.sp
                            )
                        }
                    }
                } else {
                    Text(
                        text = "以下作业已从首页、桌面小组件和日历导出中隐藏，点击「复原」可重新显示。",
                        fontSize = 11.5.sp,
                        color = mu.ink3,
                        lineHeight = 16.sp
                    )
                    ignoredItems.forEach { u ->
                        val typeLabel = when (u.type) {
                            1 -> "作业"
                            2 -> "测验"
                            else -> "待办"
                        }
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(itemShape)
                                .background(mu.surface2)
                                .border(1.dp, mu.line2, itemShape)
                                .padding(horizontal = 12.dp, vertical = 10.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(10.dp)
                        ) {
                            Column(
                                modifier = Modifier.weight(1f),
                                verticalArrangement = Arrangement.spacedBy(4.dp)
                            ) {
                                Row(
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                                ) {
                                    MuChip(typeLabel, mu.accentSoft, mu.accentInk)
                                    Text(
                                        text = u.title,
                                        fontSize = 13.5.sp,
                                        fontWeight = FontWeight.Bold,
                                        color = mu.ink
                                    )
                                }
                                val meta = buildList {
                                    if (u.siteName.isNotEmpty()) add(u.siteName)
                                    if (u.endTime.isNotEmpty()) add("截止 ${u.endTime.take(16)}")
                                }.joinToString(" · ")
                                if (meta.isNotEmpty()) {
                                    Text(
                                        text = meta,
                                        fontSize = 11.5.sp,
                                        color = mu.ink3
                                    )
                                }
                            }
                            Button(
                                onClick = { vm.restoreUcloudTodo(u.id) },
                                shape = itemShape,
                                colors = ButtonDefaults.buttonColors(
                                    containerColor = mu.accent,
                                    contentColor = Color.White
                                ),
                                contentPadding = PaddingValues(horizontal = 10.dp, vertical = 6.dp),
                                modifier = Modifier.heightIn(min = 34.dp)
                            ) {
                                Icon(
                                    imageVector = Icons.Rounded.Restore,
                                    contentDescription = null,
                                    modifier = Modifier.size(15.dp)
                                )
                                Spacer(Modifier.width(4.dp))
                                Text("复原", fontSize = 12.sp, fontWeight = FontWeight.Bold, maxLines = 1, softWrap = false)
                            }
                        }
                    }
                }
            }
        }
    }
}
