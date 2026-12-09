package com.mu.workbench.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import com.mu.workbench.MainActivity
import com.mu.workbench.R
import com.mu.workbench.alarm.NotificationHelper
import com.mu.workbench.data.AssetsLoader
import com.mu.workbench.data.TodoType
import com.mu.workbench.data.WorkbenchRepository
import com.mu.workbench.domain.ScheduleEngine
import com.mu.workbench.domain.TodoEngine
import java.time.LocalDate
import java.time.LocalTime
import java.time.format.TextStyle
import java.util.Locale

class TodoWidgetProvider : AppWidgetProvider() {

    companion object {
        const val ACTION_TOGGLE_ITEM = "com.mu.workbench.widget.ACTION_TOGGLE_ITEM"
        const val ACTION_REFRESH = "com.mu.workbench.widget.ACTION_REFRESH"
        const val ACTION_CYCLE_STYLE = "com.mu.workbench.widget.ACTION_CYCLE_STYLE"
        const val ACTION_SET_FILTER = "com.mu.workbench.widget.ACTION_SET_FILTER"
        const val EXTRA_ITEM_KIND = "item_kind"
        const val EXTRA_ITEM_ID = "item_id"
        const val EXTRA_WIDGET_ID = "widget_id"
        const val EXTRA_FILTER_MODE = "filter_mode"

        fun requestUpdate(context: Context) {
            try {
                val mgr = AppWidgetManager.getInstance(context)
                val ids = mgr.getAppWidgetIds(ComponentName(context, TodoWidgetProvider::class.java))
                for (id in ids) {
                    updateSingleWidget(context, mgr, id)
                }
                if (ids.isNotEmpty()) {
                    mgr.notifyAppWidgetViewDataChanged(ids, R.id.widget_list)
                }
            } catch (_: Throwable) {
            }
            CompactWidgetProvider.requestUpdate(context)
        }

        private fun updateSingleWidget(context: Context, mgr: AppWidgetManager, appWidgetId: Int) {
            val views = RemoteViews(context.packageName, R.layout.widget_todo)
            val repo = WorkbenchRepository(context)
            val state = repo.load()
            val holidays = AssetsLoader.loadBuiltinHolidays(context)
            val today = LocalDate.now()
            val todayKey = TodoEngine.formatDate(today)
            val nowTime = LocalTime.now()

            val palette = WidgetThemeHelper.resolvePalette(context, state, appWidgetId)
            val filterMode = WidgetThemeHelper.getFilterMode(context, appWidgetId)

            val todayTodos = TodoEngine.todayItems(state, holidays, today)
            val todayPending = todayTodos.count { !it.isDone }
            val todayDone = todayTodos.count { it.isDone }
            val allPending = state.todos.count { !TodoEngine.isDoneOnDate(it, todayKey) }
            val ucPending = if (state.ucloud.on) state.ucloud.items.count { it.id !in state.ucloud.done } else 0
            val pct = if (todayTodos.isEmpty()) 100 else ((todayDone * 100f) / todayTodos.size).toInt().coerceIn(0, 100)
            val wk = today.dayOfWeek.getDisplayName(TextStyle.SHORT, Locale.CHINA)

            // 应用主题样式
            views.setInt(R.id.widget_root, "setBackgroundResource", palette.bgRes)
            views.setInt(R.id.widget_accent_bar, "setBackgroundColor", palette.accentColor)
            views.setTextColor(R.id.widget_title, palette.titleColor)
            views.setTextColor(R.id.widget_subtitle, palette.subColor)
            views.setTextColor(R.id.widget_btn_style, palette.subColor)
            views.setTextColor(R.id.widget_btn_refresh, palette.subColor)
            views.setTextColor(R.id.widget_empty, palette.subColor)

            views.setTextViewText(R.id.widget_title, "MU 工作台")
            val overrideTag = if (WidgetThemeHelper.getStyleOverride(context, appWidgetId) == "auto") "" else " · ${palette.styleLabel}"
            views.setTextViewText(
                R.id.widget_subtitle,
                "${today.monthValue}/${today.dayOfMonth} $wk · 今日 $todayDone/${todayTodos.size}$overrideTag"
            )
            views.setProgressBar(R.id.widget_progress, 100, pct, false)

            // 模式切换胶囊：今日 / 全部 / 云邮
            views.setTextViewText(R.id.widget_tab_today, "今日 $todayPending")
            views.setTextViewText(R.id.widget_tab_all, "全部 $allPending")
            views.setTextViewText(R.id.widget_tab_ucloud, "云邮 $ucPending")
            bindFilterTab(context, views, appWidgetId, R.id.widget_tab_today, "today", filterMode == "today", palette)
            bindFilterTab(context, views, appWidgetId, R.id.widget_tab_all, "all", filterMode == "all", palette)
            bindFilterTab(context, views, appWidgetId, R.id.widget_tab_ucloud, "ucloud", filterMode == "ucloud", palette)

            // 下一节 / 正在上的课
            val tt = state.timetable.data ?: AssetsLoader.loadBuiltinTimetable(context)
            val wkStatus = ScheduleEngine.weekStatus(tt, today)
            val classes = if (wkStatus.inRange) {
                ScheduleEngine.classesForDay(tt, wkStatus.week, today.dayOfWeek.value, nowTime)
            } else emptyList()
            val liveOrNext = classes.firstOrNull { it.status == ScheduleEngine.ClassStatus.LIVE }
                ?: classes.firstOrNull { it.status == ScheduleEngine.ClassStatus.UPCOMING }
            if (liveOrNext != null) {
                val prefix = if (liveOrNext.status == ScheduleEngine.ClassStatus.LIVE) "上课中" else "下节"
                val room = liveOrNext.room.ifEmpty { "教室待定" }
                views.setViewVisibility(R.id.widget_class_line, View.VISIBLE)
                views.setInt(R.id.widget_class_line, "setBackgroundResource", palette.itemBgRes)
                views.setTextColor(R.id.widget_class_line, palette.classColor)
                views.setTextViewText(
                    R.id.widget_class_line,
                    "$prefix · ${liveOrNext.item.name} · ${liveOrNext.startTime} @ $room"
                )
            } else {
                views.setViewVisibility(R.id.widget_class_line, View.GONE)
            }

            // 点击标题打开 App
            val openAppIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            views.setOnClickPendingIntent(
                R.id.widget_header_area,
                PendingIntent.getActivity(context, 9001 + appWidgetId, openAppIntent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            )

            // 点击 + 打开新建待办
            val addIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra(MainActivity.EXTRA_OPEN_NEW_TODO, true)
            }
            views.setOnClickPendingIntent(
                R.id.widget_btn_add,
                PendingIntent.getActivity(context, 9100 + appWidgetId, addIntent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            )

            // 点击 ◐ 切换小组件外观风格
            val styleIntent = Intent(context, TodoWidgetProvider::class.java).apply {
                action = ACTION_CYCLE_STYLE
                putExtra(EXTRA_WIDGET_ID, appWidgetId)
            }
            views.setOnClickPendingIntent(
                R.id.widget_btn_style,
                PendingIntent.getBroadcast(context, 9200 + appWidgetId, styleIntent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            )

            // 点击 ↻ 刷新小组件
            val refIntent = Intent(context, TodoWidgetProvider::class.java).apply {
                action = ACTION_REFRESH
            }
            views.setOnClickPendingIntent(
                R.id.widget_btn_refresh,
                PendingIntent.getBroadcast(context, 9300 + appWidgetId, refIntent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            )

            // 绑定完整列表 RemoteViewsService（传入 appWidgetId，按此小组件的样式和筛选模式渲染）
            val svcIntent = Intent(context, TodoWidgetService::class.java).apply {
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
                data = Uri.parse("muwidget://list/$appWidgetId/$filterMode/${palette.styleKey}")
            }
            views.setRemoteAdapter(R.id.widget_list, svcIntent)
            views.setEmptyView(R.id.widget_list, R.id.widget_empty)

            // 列表项点击模板：直接切换完成态
            val toggleTemplate = Intent(context, TodoWidgetProvider::class.java).apply {
                action = ACTION_TOGGLE_ITEM
            }
            val togglePi = PendingIntent.getBroadcast(
                context, 9400 + appWidgetId, toggleTemplate,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE
            )
            views.setPendingIntentTemplate(R.id.widget_list, togglePi)

            mgr.updateAppWidget(appWidgetId, views)
        }

        private fun bindFilterTab(
            context: Context,
            views: RemoteViews,
            appWidgetId: Int,
            viewId: Int,
            mode: String,
            selected: Boolean,
            palette: WidgetThemeHelper.WidgetPalette
        ) {
            views.setInt(viewId, "setBackgroundResource", if (selected) R.drawable.widget_pill_on else palette.pillOffRes)
            views.setTextColor(viewId, if (selected) Color.WHITE else palette.subColor)
            val intent = Intent(context, TodoWidgetProvider::class.java).apply {
                action = ACTION_SET_FILTER
                putExtra(EXTRA_WIDGET_ID, appWidgetId)
                putExtra(EXTRA_FILTER_MODE, mode)
            }
            val req = 9500 + appWidgetId * 10 + WidgetThemeHelper.FILTER_ORDER.indexOf(mode).coerceAtLeast(0)
            views.setOnClickPendingIntent(
                viewId,
                PendingIntent.getBroadcast(context, req, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            )
        }
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) {
            updateSingleWidget(context, appWidgetManager, id)
        }
        appWidgetManager.notifyAppWidgetViewDataChanged(appWidgetIds, R.id.widget_list)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            ACTION_REFRESH -> requestUpdate(context)
            ACTION_CYCLE_STYLE -> {
                val wid = intent.getIntExtra(EXTRA_WIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
                if (wid != AppWidgetManager.INVALID_APPWIDGET_ID) {
                    WidgetThemeHelper.cycleStyleOverride(context, wid)
                    requestUpdate(context)
                }
            }
            ACTION_SET_FILTER -> {
                val wid = intent.getIntExtra(EXTRA_WIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
                val mode = intent.getStringExtra(EXTRA_FILTER_MODE).orEmpty()
                if (wid != AppWidgetManager.INVALID_APPWIDGET_ID && mode.isNotEmpty()) {
                    WidgetThemeHelper.setFilterMode(context, wid, mode)
                    requestUpdate(context)
                }
            }
            ACTION_TOGGLE_ITEM -> {
                val kind = intent.getStringExtra(EXTRA_ITEM_KIND).orEmpty()
                val itemId = intent.getStringExtra(EXTRA_ITEM_ID).orEmpty()
                if (itemId.isEmpty()) return
                try {
                    val repo = WorkbenchRepository(context)
                    val cur = repo.load()
                    val nowMs = System.currentTimeMillis()
                    val tk = TodoEngine.todayKey()
                    val next = if (kind == "ucloud") {
                        val set = cur.ucloud.done.toMutableSet()
                        if (itemId in set) set.remove(itemId) else set.add(itemId)
                        cur.copy(ucloud = cur.ucloud.copy(done = set))
                    } else {
                        cur.copy(
                            todos = cur.todos.map { t ->
                                if (t.id != itemId) t
                                else {
                                    val set = t.doneDates.toMutableSet()
                                    if (t.type == TodoType.ONCE) {
                                        if (set.isNotEmpty()) set.clear() else set.add(tk)
                                    } else {
                                        if (tk in set) set.remove(tk) else set.add(tk)
                                    }
                                    t.copy(doneDates = set, updatedAt = nowMs)
                                }
                            }
                        )
                    }
                    repo.save(next)
                    context.getSharedPreferences("mu_ext_sync", Context.MODE_PRIVATE)
                        .edit().putLong("last_write_ms", nowMs).apply()
                    if (kind != "ucloud") {
                        NotificationHelper.rescheduleAll(context, next, AssetsLoader.loadBuiltinHolidays(context))
                    }
                    requestUpdate(context)
                } catch (_: Throwable) {
                }
            }
        }
    }
}
