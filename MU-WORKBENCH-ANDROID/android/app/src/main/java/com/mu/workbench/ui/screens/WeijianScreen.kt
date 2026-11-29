package com.mu.workbench.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.OpenInNew
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Casino
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.LocationOn
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Restaurant
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.ThumbUp
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.mu.workbench.domain.WeijianClient
import com.mu.workbench.ui.WorkbenchViewModel
import com.mu.workbench.ui.components.MuCard
import com.mu.workbench.ui.components.MuChip
import com.mu.workbench.ui.components.MuSectionHeader
import com.mu.workbench.ui.components.MuSegmentedRow
import com.mu.workbench.ui.theme.LocalMuColors
import com.mu.workbench.ui.theme.UiSkin
import com.mu.workbench.ui.theme.muTactileClickable

@OptIn(ExperimentalMaterial3Api::class, ExperimentalLayoutApi::class)
@Composable
fun WeijianScreen(vm: WorkbenchViewModel) {
    val mu = LocalMuColors.current
    val ui by vm.weijian.collectAsState()
    val focus = LocalFocusManager.current

    LaunchedEffect(Unit) {
        vm.ensureWeijianLoaded()
    }

    val campuses = ui.meta?.campuses?.takeIf { it.isNotEmpty() } ?: listOf("西土城", "沙河")
    val areaTypes = ui.meta?.areaTypes?.takeIf { it.isNotEmpty() } ?: listOf("校内食堂", "校外周边")
    val categories = ui.meta?.categories.orEmpty()

    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(start = 10.dp, end = 10.dp, top = 8.dp, bottom = 18.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        // 顶部柏油味鉴概览与快捷操作
        item(key = "wj_hero") {
            MuCard(padding = 12.dp) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(
                        imageVector = Icons.Rounded.Restaurant,
                        contentDescription = null,
                        tint = mu.accent,
                        modifier = Modifier.size(22.dp)
                    )
                    Spacer(Modifier.width(8.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = "柏油味鉴 · 校园美食榜",
                            color = mu.ink,
                            fontWeight = FontWeight.Black,
                            fontSize = 15.5.sp
                        )
                        val countSummary = ui.meta?.let { m ->
                            val parts = m.campusCounts.entries.joinToString(" · ") { "${it.key} ${it.value}" }
                            if (parts.isNotEmpty()) "共收录 ${m.totalCount} 家（$parts）" else "共收录 ${m.totalCount} 家"
                        } ?: "连接 59.110.42.2 实时同步北邮美食"
                        Text(countSummary, color = mu.ink3, fontSize = 11.5.sp)
                    }
                    IconButton(
                        onClick = { vm.refreshWeijian() },
                        enabled = !ui.loading
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.Refresh,
                            contentDescription = "刷新",
                            tint = mu.accentInk,
                            modifier = Modifier.size(20.dp)
                        )
                    }
                }
                Spacer(Modifier.height(9.dp))
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    val btnShape = RoundedCornerShape(
                        when (mu.skin) {
                            UiSkin.P5R -> 0.dp
                            UiSkin.P3R -> 6.dp
                            UiSkin.IOS -> 999.dp
                        }
                    )
                    Box(
                        modifier = Modifier
                            .weight(1f)
                            .clip(btnShape)
                            .background(mu.accent)
                            .muTactileClickable(enabled = !ui.randomLoading) { vm.weijianRandom() }
                            .padding(horizontal = 8.dp, vertical = 7.dp),
                        contentAlignment = Alignment.Center
                    ) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Icon(Icons.Rounded.Casino, null, tint = Color.White, modifier = Modifier.size(15.dp))
                            Spacer(Modifier.width(4.dp))
                            Text(
                                text = if (ui.randomLoading) "抽选中…" else "今天吃啥",
                                color = Color.White,
                                fontSize = 12.sp,
                                fontWeight = FontWeight.Bold,
                                maxLines = 1
                            )
                        }
                    }
                    Box(
                        modifier = Modifier
                            .clip(btnShape)
                            .background(mu.accentSoft)
                            .muTactileClickable { vm.openWeijianSubmit() }
                            .padding(horizontal = 10.dp, vertical = 7.dp),
                        contentAlignment = Alignment.Center
                    ) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Icon(Icons.Rounded.Add, null, tint = mu.accentInk, modifier = Modifier.size(15.dp))
                            Spacer(Modifier.width(3.dp))
                            Text("投稿", color = mu.accentInk, fontSize = 12.sp, fontWeight = FontWeight.Bold, maxLines = 1)
                        }
                    }
                    Box(
                        modifier = Modifier
                            .clip(btnShape)
                            .background(mu.surface2)
                            .border(0.75.dp, mu.line2, btnShape)
                            .muTactileClickable { vm.openWeijianWeb() }
                            .padding(horizontal = 10.dp, vertical = 7.dp),
                        contentAlignment = Alignment.Center
                    ) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Icon(Icons.AutoMirrored.Rounded.OpenInNew, null, tint = mu.ink2, modifier = Modifier.size(14.dp))
                            Spacer(Modifier.width(3.dp))
                            Text("地图/网页", color = mu.ink2, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, maxLines = 1)
                        }
                    }
                }
            }
        }

        // 搜索与筛选区
        item(key = "wj_filter") {
            Column(verticalArrangement = Arrangement.spacedBy(7.dp)) {
                OutlinedTextField(
                    value = ui.query,
                    onValueChange = { vm.weijianSearch(it) },
                    placeholder = { Text("搜店名、菜品、位置或标签") },
                    leadingIcon = { Icon(Icons.Rounded.Search, null) },
                    trailingIcon = {
                        if (ui.query.isNotEmpty()) {
                            IconButton(onClick = { vm.weijianSearch("", immediate = true) }) {
                                Icon(Icons.Rounded.Close, contentDescription = "清空")
                            }
                        }
                    },
                    singleLine = true,
                    shape = RoundedCornerShape(mu.cardRadius),
                    keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
                    keyboardActions = KeyboardActions(onSearch = {
                        focus.clearFocus()
                        vm.weijianSearch(ui.query, immediate = true)
                    }),
                    modifier = Modifier.fillMaxWidth()
                )

                val campusSegs = listOf("" to "全校区") + campuses.map { it to it }
                MuSegmentedRow(
                    items = campusSegs,
                    selected = ui.campus,
                    onSelect = { vm.weijianSelectCampus(it) }
                )

                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    val areaOptions = listOf("" to "全部区域") + areaTypes.map { it to it }
                    areaOptions.forEach { (key, label) ->
                        FilterPill(
                            text = label,
                            selected = ui.areaType == key,
                            onClick = { vm.weijianSelectAreaType(key) }
                        )
                    }
                    if (categories.isNotEmpty()) {
                        Box(Modifier.width(1.dp).height(16.dp).background(mu.line2))
                        categories.forEach { cat ->
                            FilterPill(
                                text = cat,
                                selected = ui.category == cat,
                                onClick = { vm.weijianSelectCategory(cat) }
                            )
                        }
                    }
                }

                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    WeijianClient.SortOption.entries.forEach { s ->
                        FilterPill(
                            text = s.label,
                            selected = ui.sort == s.key,
                            onClick = { vm.weijianSelectSort(s.key) }
                        )
                    }
                }
            }
        }

        item(key = "wj_header") {
            MuSectionHeader("收录列表", "${ui.total} 家")
        }

        if (ui.loading && ui.items.isEmpty()) {
            item(key = "wj_loading") {
                MuCard(padding = 20.dp, showCornerAccent = false) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.Center,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        CircularProgressIndicator(modifier = Modifier.size(18.dp), strokeWidth = 2.dp, color = mu.accent)
                        Spacer(Modifier.width(10.dp))
                        Text("正在加载柏油味鉴…", color = mu.ink2, fontSize = 13.sp)
                    }
                }
            }
        } else if (ui.error != null && ui.items.isEmpty()) {
            item(key = "wj_err") {
                MuCard(padding = 14.dp, borderColor = mu.danger, showCornerAccent = false) {
                    Text("加载失败：${ui.error}", color = mu.danger, fontWeight = FontWeight.Bold, fontSize = 13.5.sp)
                    Spacer(Modifier.height(6.dp))
                    Text("请检查网络连接后点击右上角刷新，或直接点「地图/网页」查看。", color = mu.ink3, fontSize = 12.sp)
                }
            }
        } else if (ui.items.isEmpty()) {
            item(key = "wj_empty") {
                MuCard(padding = 16.dp, showCornerAccent = false) {
                    Text("暂无符合条件的记录", color = mu.ink, fontWeight = FontWeight.Bold, fontSize = 14.sp)
                    Spacer(Modifier.height(4.dp))
                    Text("可以换个关键词/校区筛选，或者点击「投稿」推荐一家宝藏小店。", color = mu.ink3, fontSize = 12.sp)
                }
            }
        } else {
            items(ui.items, key = { it.id }) { food ->
                FoodCardRow(
                    food = food,
                    liking = ui.likingId == food.id,
                    onClick = { vm.openWeijianDetail(food) },
                    onLike = { vm.likeWeijianFood(food.id) }
                )
            }
            if (ui.items.size < ui.total) {
                item(key = "wj_more") {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(mu.cardRadius))
                            .background(mu.surface2)
                            .muTactileClickable(enabled = !ui.loadingMore) { vm.loadMoreWeijian() }
                            .padding(vertical = 10.dp),
                        contentAlignment = Alignment.Center
                    ) {
                        Text(
                            text = if (ui.loadingMore) "正在加载更多…" else "加载更多（已显示 ${ui.items.size}/${ui.total}）",
                            color = mu.accentInk,
                            fontSize = 12.5.sp,
                            fontWeight = FontWeight.Bold
                        )
                    }
                }
            }
        }
    }

    // 随机抽一顿结果弹窗
    ui.randomItem?.let { item ->
        FoodDetailDialog(
            food = item,
            titlePrefix = "🎲 今天吃这家",
            loading = false,
            liking = ui.likingId == item.id,
            onLike = { vm.likeWeijianFood(item.id) },
            onOpenWeb = { vm.openWeijianWeb(item.id) },
            onRetryRandom = { vm.weijianRandom() },
            onDismiss = { vm.dismissWeijianRandom() }
        )
    }

    // 店铺详情弹窗
    ui.detailItem?.let { item ->
        FoodDetailDialog(
            food = item,
            titlePrefix = null,
            loading = ui.detailLoading,
            liking = ui.likingId == item.id,
            onLike = { vm.likeWeijianFood(item.id) },
            onOpenWeb = { vm.openWeijianWeb(item.id) },
            onRetryRandom = null,
            onDismiss = { vm.closeWeijianDetail() }
        )
    }

    // 投稿表单 Sheet
    if (ui.showSubmit) {
        FoodSubmitSheet(
            campuses = campuses,
            areaTypes = areaTypes,
            categories = categories.ifEmpty { listOf("正餐馆子", "食堂窗口", "面粉米线", "小吃夜宵", "咖啡茶饮", "火锅烧烤", "甜品烘焙", "其他") },
            submitting = ui.submitting,
            onDismiss = { vm.closeWeijianSubmit() },
            onSubmit = { vm.submitWeijianFood(it) }
        )
    }
}

@Composable
private fun FilterPill(
    text: String,
    selected: Boolean,
    onClick: () -> Unit
) {
    val mu = LocalMuColors.current
    val shape = RoundedCornerShape(
        when (mu.skin) {
            UiSkin.P5R -> 0.dp
            UiSkin.P3R -> 5.dp
            UiSkin.IOS -> 999.dp
        }
    )
    Box(
        modifier = Modifier
            .clip(shape)
            .background(if (selected) mu.accent else mu.surface1)
            .border(
                width = if (selected) 0.dp else 0.75.dp,
                color = if (selected) Color.Transparent else mu.line2,
                shape = shape
            )
            .muTactileClickable(onClick = onClick)
            .padding(horizontal = 10.dp, vertical = 5.dp)
    ) {
        Text(
            text = text,
            color = if (selected) Color.White else mu.ink2,
            fontSize = 11.5.sp,
            fontWeight = if (selected) FontWeight.Bold else FontWeight.Medium,
            maxLines = 1,
            softWrap = false
        )
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun FoodCardRow(
    food: WeijianClient.FoodItem,
    liking: Boolean,
    onClick: () -> Unit,
    onLike: () -> Unit
) {
    val mu = LocalMuColors.current
    MuCard(padding = 11.dp, showCornerAccent = false, onClick = onClick) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = food.name,
                    color = mu.ink,
                    fontWeight = FontWeight.ExtraBold,
                    fontSize = 15.sp,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
                if (food.location.isNotEmpty()) {
                    Spacer(Modifier.height(2.dp))
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Rounded.LocationOn, null, tint = mu.ink3, modifier = Modifier.size(12.dp))
                        Spacer(Modifier.width(2.dp))
                        Text(
                            text = "${food.campus} · ${food.location}",
                            color = mu.ink3,
                            fontSize = 11.5.sp,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                    }
                }
            }
            Spacer(Modifier.width(8.dp))
            Column(horizontalAlignment = Alignment.End) {
                Text(
                    text = "★".repeat(food.rating) + "☆".repeat(5 - food.rating),
                    color = mu.warn,
                    fontSize = 12.sp,
                    fontWeight = FontWeight.Bold
                )
                if (food.avgPrice != null && food.avgPrice > 0) {
                    Text(
                        text = "人均 ¥${food.avgPrice}",
                        color = mu.accentInk,
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.Bold
                    )
                }
            }
        }

        Spacer(Modifier.height(6.dp))
        FlowRow(
            horizontalArrangement = Arrangement.spacedBy(5.dp),
            verticalArrangement = Arrangement.spacedBy(4.dp)
        ) {
            if (food.areaType.isNotEmpty()) MuChip(food.areaType, mu.accentSoft, mu.accentInk)
            if (food.category.isNotEmpty()) MuChip(food.category, mu.surface3, mu.ink2)
            food.tags.take(3).forEach { tag ->
                MuChip("#$tag", mu.paper2, mu.ink2)
            }
        }

        if (food.recommendedDishes.isNotEmpty() || food.description.isNotEmpty()) {
            Spacer(Modifier.height(6.dp))
            if (food.recommendedDishes.isNotEmpty()) {
                Text(
                    text = "推荐：${food.recommendedDishes}",
                    color = mu.ink2,
                    fontSize = 12.sp,
                    fontWeight = FontWeight.SemiBold,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            }
            if (food.description.isNotEmpty()) {
                Text(
                    text = food.description,
                    color = mu.ink3,
                    fontSize = 11.5.sp,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis
                )
            }
        }

        Spacer(Modifier.height(6.dp))
        Row(verticalAlignment = Alignment.CenterVertically) {
            if (food.submitterName.isNotEmpty()) {
                Text("by ${food.submitterName}", color = mu.ink3, fontSize = 11.sp, modifier = Modifier.weight(1f))
            } else {
                Spacer(Modifier.weight(1f))
            }
            val likeShape = RoundedCornerShape(999.dp)
            Row(
                modifier = Modifier
                    .clip(likeShape)
                    .background(mu.accentSoft)
                    .muTactileClickable(enabled = !liking, onClick = onLike)
                    .padding(horizontal = 9.dp, vertical = 4.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Icon(Icons.Rounded.ThumbUp, null, tint = mu.accentInk, modifier = Modifier.size(13.dp))
                Spacer(Modifier.width(4.dp))
                Text("${food.likesCount}", color = mu.accentInk, fontSize = 11.5.sp, fontWeight = FontWeight.Bold)
            }
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun FoodDetailDialog(
    food: WeijianClient.FoodItem,
    titlePrefix: String?,
    loading: Boolean,
    liking: Boolean,
    onLike: () -> Unit,
    onOpenWeb: () -> Unit,
    onRetryRandom: (() -> Unit)?,
    onDismiss: () -> Unit
) {
    val mu = LocalMuColors.current
    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = mu.surface1,
        titleContentColor = mu.ink,
        textContentColor = mu.ink2,
        shape = RoundedCornerShape(mu.cardRadius),
        title = {
            Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                if (titlePrefix != null) {
                    Text(titlePrefix, color = mu.accentInk, fontSize = 12.sp, fontWeight = FontWeight.Bold)
                }
                Text(food.name, fontWeight = FontWeight.Black, fontSize = 18.sp)
            }
        },
        text = {
            Column(
                modifier = Modifier.verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                if (loading) {
                    LinearProgressIndicator(modifier = Modifier.fillMaxWidth().height(2.dp), color = mu.accent)
                }
                FlowRow(
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                    verticalArrangement = Arrangement.spacedBy(4.dp)
                ) {
                    if (food.campus.isNotEmpty()) MuChip(food.campus, mu.accent, Color.White)
                    if (food.areaType.isNotEmpty()) MuChip(food.areaType, mu.accentSoft, mu.accentInk)
                    if (food.category.isNotEmpty()) MuChip(food.category, mu.surface3, mu.ink2)
                }
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text(
                        text = "★".repeat(food.rating) + "☆".repeat(5 - food.rating),
                        color = mu.warn,
                        fontWeight = FontWeight.Bold,
                        fontSize = 14.sp
                    )
                    if (food.avgPrice != null && food.avgPrice > 0) {
                        Text("人均 ¥${food.avgPrice}", color = mu.accentInk, fontWeight = FontWeight.Bold, fontSize = 13.sp)
                    }
                }
                if (food.location.isNotEmpty()) {
                    Text("位置：${food.location}", color = mu.ink, fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
                }
                if (food.openHours.isNotEmpty()) {
                    Text("营业时间：${food.openHours}", color = mu.ink2, fontSize = 12.5.sp)
                }
                if (food.recommendedDishes.isNotEmpty()) {
                    Text("推荐菜品：${food.recommendedDishes}", color = mu.ink, fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
                }
                if (food.description.isNotEmpty()) {
                    Text(food.description, color = mu.ink2, fontSize = 13.sp, lineHeight = 19.sp)
                }
                if (food.tags.isNotEmpty()) {
                    FlowRow(
                        horizontalArrangement = Arrangement.spacedBy(5.dp),
                        verticalArrangement = Arrangement.spacedBy(4.dp)
                    ) {
                        food.tags.forEach { MuChip("#$it", mu.paper2, mu.ink2) }
                    }
                }
                val metaText = buildList {
                    if (food.submitterName.isNotEmpty()) add("投稿人：${food.submitterName}")
                    if (food.createdAt.isNotEmpty()) add("收录：${food.createdAt.take(10)}")
                }.joinToString(" · ")
                if (metaText.isNotEmpty()) {
                    Text(metaText, color = mu.ink3, fontSize = 11.sp)
                }
            }
        },
        confirmButton = {
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                if (onRetryRandom != null) {
                    TextButton(onClick = onRetryRandom) {
                        Text("换一家", color = mu.ink2, fontWeight = FontWeight.Bold)
                    }
                }
                TextButton(onClick = onOpenWeb) {
                    Text("网页/地图", color = mu.accentInk, fontWeight = FontWeight.Bold)
                }
                Button(
                    onClick = onLike,
                    enabled = !liking,
                    colors = ButtonDefaults.buttonColors(containerColor = mu.accent, contentColor = Color.White),
                    shape = RoundedCornerShape(mu.cardRadius)
                ) {
                    Icon(Icons.Rounded.ThumbUp, null, modifier = Modifier.size(14.dp))
                    Spacer(Modifier.width(4.dp))
                    Text("${food.likesCount}", fontWeight = FontWeight.Bold)
                }
            }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) {
                Text("关闭", color = mu.ink3)
            }
        }
    )
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun FoodSubmitSheet(
    campuses: List<String>,
    areaTypes: List<String>,
    categories: List<String>,
    submitting: Boolean,
    onDismiss: () -> Unit,
    onSubmit: (WeijianClient.SubmitRequest) -> Unit
) {
    val mu = LocalMuColors.current
    var name by remember { mutableStateOf("") }
    var campus by remember { mutableStateOf(campuses.firstOrNull() ?: "西土城") }
    var areaType by remember { mutableStateOf(areaTypes.firstOrNull() ?: "校内食堂") }
    var category by remember { mutableStateOf(categories.firstOrNull() ?: "正餐馆子") }
    var location by remember { mutableStateOf("") }
    var avgPrice by remember { mutableStateOf("") }
    var rating by remember { mutableIntStateOf(5) }
    var dishes by remember { mutableStateOf("") }
    var tags by remember { mutableStateOf("") }
    var hours by remember { mutableStateOf("") }
    var submitter by remember { mutableStateOf("") }
    var desc by remember { mutableStateOf("") }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        containerColor = mu.surface1,
        contentColor = mu.ink
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 16.dp)
                .padding(bottom = 24.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            Text("向柏油味鉴投稿", fontSize = 17.sp, fontWeight = FontWeight.Black, color = mu.ink)
            OutlinedTextField(
                value = name,
                onValueChange = { name = it },
                label = { Text("店名 / 窗口名 *") },
                singleLine = true,
                modifier = Modifier.fillMaxWidth()
            )
            MuSegmentedRow(
                items = campuses.map { it to it },
                selected = campus,
                onSelect = { campus = it }
            )
            MuSegmentedRow(
                items = areaTypes.map { it to it },
                selected = areaType,
                onSelect = { areaType = it }
            )
            Text("分类", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = mu.ink2)
            Row(
                modifier = Modifier.horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                categories.forEach { cat ->
                    FilterPill(text = cat, selected = category == cat, onClick = { category = cat })
                }
            }
            OutlinedTextField(
                value = location,
                onValueChange = { location = it },
                label = { Text("具体位置 *（如：学一食堂二楼 / 南门对面）") },
                singleLine = true,
                modifier = Modifier.fillMaxWidth()
            )
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedTextField(
                    value = avgPrice,
                    onValueChange = { avgPrice = it.filter(Char::isDigit) },
                    label = { Text("人均（元）") },
                    singleLine = true,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                    modifier = Modifier.weight(1f)
                )
                OutlinedTextField(
                    value = hours,
                    onValueChange = { hours = it },
                    label = { Text("营业时间") },
                    singleLine = true,
                    modifier = Modifier.weight(1f)
                )
            }
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                Text("推荐星级", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = mu.ink2)
                (1..5).forEach { star ->
                    FilterPill(text = "${star}★", selected = rating == star, onClick = { rating = star })
                }
            }
            OutlinedTextField(
                value = dishes,
                onValueChange = { dishes = it },
                label = { Text("推荐菜品") },
                singleLine = true,
                modifier = Modifier.fillMaxWidth()
            )
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedTextField(
                    value = tags,
                    onValueChange = { tags = it },
                    label = { Text("标签（空格或逗号分隔）") },
                    singleLine = true,
                    modifier = Modifier.weight(1f)
                )
                OutlinedTextField(
                    value = submitter,
                    onValueChange = { submitter = it },
                    label = { Text("你的昵称") },
                    singleLine = true,
                    modifier = Modifier.weight(1f)
                )
            }
            OutlinedTextField(
                value = desc,
                onValueChange = { desc = it },
                label = { Text("评价 / 避雷提示") },
                minLines = 2,
                maxLines = 4,
                modifier = Modifier.fillMaxWidth()
            )
            Button(
                onClick = {
                    onSubmit(
                        WeijianClient.SubmitRequest(
                            name = name,
                            campus = campus,
                            areaType = areaType,
                            category = category,
                            location = location,
                            avgPrice = avgPrice,
                            rating = rating,
                            openHours = hours,
                            submitterName = submitter,
                            recommendedDishes = dishes,
                            tags = tags,
                            description = desc
                        )
                    )
                },
                enabled = !submitting,
                colors = ButtonDefaults.buttonColors(containerColor = mu.accent, contentColor = Color.White),
                shape = RoundedCornerShape(mu.cardRadius),
                modifier = Modifier.fillMaxWidth().height(44.dp)
            ) {
                Text(if (submitting) "提交中…" else "提交审核", fontWeight = FontWeight.Bold)
            }
        }
    }
}
