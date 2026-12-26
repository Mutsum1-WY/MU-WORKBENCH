package com.mu.workbench.ui.components

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.AddToHomeScreen
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import com.mu.workbench.ui.theme.LocalMuColors
import com.mu.workbench.widget.TodoWidgetProvider
import com.mu.workbench.widget.WidgetPinHelper

@Composable
fun WidgetPinListSection(
    onToast: (String) -> Unit,
    modifier: Modifier = Modifier
) {
    val mu = LocalMuColors.current
    val ctx = LocalContext.current
    val lifecycleOwner = LocalLifecycleOwner.current

    var counts by remember { mutableStateOf(WidgetPinHelper.installedCounts(ctx)) }
    var pinSupported by remember { mutableStateOf(WidgetPinHelper.isPinSupported(ctx)) }
    var lastFeedback by remember { mutableStateOf<WidgetPinHelper.PinResult?>(null) }
    var showManualGuide by remember { mutableStateOf(!pinSupported) }

    DisposableEffect(lifecycleOwner) {
        val observer = LifecycleEventObserver { _, event ->
            if (event == Lifecycle.Event.ON_RESUME) {
                counts = WidgetPinHelper.installedCounts(ctx)
                pinSupported = WidgetPinHelper.isPinSupported(ctx)
            }
        }
        lifecycleOwner.lifecycle.addObserver(observer)
        onDispose { lifecycleOwner.lifecycle.removeObserver(observer) }
    }

    val itemShape = RoundedCornerShape(mu.cardRadius)

    Column(
        modifier = modifier.fillMaxWidth(),
        verticalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        val total = WidgetPinHelper.totalInstalledCount(counts)
        Text(
            text = if (total > 0) "当前桌面已添加 $total 个小组件；也可在此一键添加更多或切换视图。"
            else "点击下方按钮将小组件直接添加到桌面，无需在桌面长按查找。",
            fontSize = 11.5.sp,
            color = mu.ink3,
            lineHeight = 16.sp
        )

        WidgetPinHelper.WidgetKind.entries.forEach { kind ->
            val count = counts[kind] ?: 0
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(itemShape)
                    .background(mu.surface2)
                    .border(1.dp, mu.line2, itemShape)
                    .padding(horizontal = 10.dp, vertical = 9.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Column(
                    modifier = Modifier.weight(1f),
                    verticalArrangement = Arrangement.spacedBy(4.dp)
                ) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        Text(
                            text = kind.title,
                            fontSize = 13.5.sp,
                            fontWeight = FontWeight.ExtraBold,
                            color = mu.ink
                        )
                        MuChip(kind.sizeLabel, mu.accentSoft, mu.accentInk)
                    }
                    if (count > 0) {
                        MuChip("桌面已有 $count 个", mu.ok.copy(alpha = 0.14f), mu.ok)
                    }
                    Text(
                        text = kind.subtitle,
                        fontSize = 11.5.sp,
                        color = mu.ink3,
                        lineHeight = 16.sp
                    )
                }

                Button(
                    onClick = {
                        val res = WidgetPinHelper.requestPin(ctx, kind)
                        lastFeedback = res
                        if (res.needsManualGuide) showManualGuide = true
                        counts = WidgetPinHelper.installedCounts(ctx)
                        onToast(res.message)
                    },
                    shape = itemShape,
                    colors = ButtonDefaults.buttonColors(
                        containerColor = mu.accent,
                        contentColor = Color.White
                    ),
                    contentPadding = PaddingValues(horizontal = 10.dp, vertical = 6.dp),
                    modifier = Modifier.heightIn(min = 34.dp)
                ) {
                    Icon(
                        imageVector = Icons.AutoMirrored.Rounded.AddToHomeScreen,
                        contentDescription = null,
                        modifier = Modifier.size(15.dp)
                    )
                    Spacer(Modifier.width(4.dp))
                    Text(
                        text = "添加到桌面",
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.Bold,
                        maxLines = 1,
                        softWrap = false
                    )
                }
            }
        }

        lastFeedback?.let { fb ->
            val fg = if (fb.outcome == WidgetPinHelper.PinOutcome.REQUESTED) mu.ok else mu.warn
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(itemShape)
                    .background(fg.copy(alpha = 0.12f))
                    .border(1.dp, fg.copy(alpha = 0.35f), itemShape)
                    .padding(horizontal = 10.dp, vertical = 7.dp)
            ) {
                Text(
                    text = fb.message,
                    fontSize = 11.5.sp,
                    fontWeight = FontWeight.SemiBold,
                    color = fg,
                    lineHeight = 16.sp
                )
            }
        }

        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            TextButton(
                onClick = { showManualGuide = !showManualGuide },
                contentPadding = PaddingValues(horizontal = 4.dp, vertical = 2.dp),
                modifier = Modifier.weight(1f)
            ) {
                Text(
                    text = if (showManualGuide) "▾ 收起手动添加指引" else "未弹出添加框？查看手动添加指引",
                    fontSize = 11.5.sp,
                    color = mu.accentInk,
                    maxLines = 1,
                    softWrap = false
                )
            }
        }

        AnimatedVisibility(visible = showManualGuide) {
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(itemShape)
                    .background(mu.paper2)
                    .border(1.dp, mu.line2, itemShape)
                    .padding(10.dp)
            ) {
                Text(
                    text = WidgetPinHelper.MANUAL_GUIDE_TEXT,
                    fontSize = 11.5.sp,
                    color = mu.ink2,
                    lineHeight = 17.sp
                )
            }
        }

        OutlinedButton(
            onClick = {
                TodoWidgetProvider.requestUpdate(ctx)
                counts = WidgetPinHelper.installedCounts(ctx)
                onToast("已刷新全部桌面小组件")
            },
            shape = itemShape,
            modifier = Modifier.fillMaxWidth()
        ) {
            Icon(
                imageVector = Icons.Rounded.Refresh,
                contentDescription = null,
                modifier = Modifier.size(16.dp)
            )
            Spacer(Modifier.width(6.dp))
            Text("立即刷新全部小组件", fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun WidgetPinSheet(
    onDismiss: () -> Unit,
    onToast: (String) -> Unit
) {
    val mu = LocalMuColors.current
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
                    text = "添加桌面小组件",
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
                    .padding(start = 16.dp, end = 16.dp, bottom = 18.dp)
            ) {
                WidgetPinListSection(onToast = onToast)
            }
        }
    }
}
