package com.mu.workbench.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.widget.RemoteViews
import com.mu.workbench.MainActivity
import com.mu.workbench.R
import com.mu.workbench.data.AssetsLoader
import com.mu.workbench.data.WorkbenchRepository
import com.mu.workbench.domain.ScheduleEngine
import java.time.LocalDate
import java.time.LocalTime
import java.time.format.TextStyle
import java.util.Locale

class ScheduleWidgetProvider : AppWidgetProvider() {

    companion object {
        const val ACTION_REFRESH = "com.mu.workbench.widget.SCHED_REFRESH"
        const val ACTION_CYCLE_STYLE = "com.mu.workbench.widget.SCHED_CYCLE_STYLE"
        const val ACTION_SET_MODE = "com.mu.workbench.widget.SCHED_SET_MODE"
        const val ACTION_OPEN_APP = "com.mu.workbench.widget.SCHED_OPEN_APP"
        const val EXTRA_WIDGET_ID = "sched_widget_id"
        const val EXTRA_MODE = "sched_mode"
        const val EXTRA_ITEM_KIND = "sched_item_kind"
        const val EXTRA_ITEM_ID = "sched_item_id"
        private const val STYLE_PREF_OFFSET = 80000

        fun requestUpdate(context: Context) {
            try {
                val mgr = AppWidgetManager.getInstance(context)
                val ids = mgr.getAppWidgetIds(ComponentName(context, ScheduleWidgetProvider::class.java))
                for (id in ids) {
                    updateSingleWidget(context, mgr, id)
                }
                if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S && ids.isNotEmpty()) {
                    @Suppress("DEPRECATION")
                    mgr.notifyAppWidgetViewDataChanged(ids, R.id.sched_list)
                }
            } catch (_: Throwable) {
            }
        }

        private fun updateSingleWidget(context: Context, mgr: AppWidgetManager, appWidgetId: Int) {
            val views = RemoteViews(context.packageName, R.layout.widget_schedule)
            val repo = WorkbenchRepository(context)
            val state = repo.load()
            val today = LocalDate.now()
            val nowTime = LocalTime.now()
            val tt = state.timetable.data ?: AssetsLoader.loadBuiltinTimetable(context)

            val palette = WidgetThemeHelper.resolvePalette(context, state, appWidgetId + STYLE_PREF_OFFSET)
            val mode = WidgetThemeHelper.getScheduleMode(context, appWidgetId)

            val wkStatus = ScheduleEngine.weekStatus(tt, today)
            val todayClasses = if (wkStatus.inRange) {
                ScheduleEngine.classesForDay(tt, wkStatus.week, today.dayOfWeek.value, nowTime)
            } else emptyList()
            val tomorrow = today.plusDays(1)
            val tmStatus = ScheduleEngine.weekStatus(tt, tomorrow)
            val tomorrowClasses = if (tmStatus.inRange) {
                ScheduleEngine.classesForDay(tt, tmStatus.week, tomorrow.dayOfWeek.value, LocalTime.MIDNIGHT)
            } else emptyList()

            val wk = today.dayOfWeek.getDisplayName(TextStyle.SHORT, Locale.CHINA)
            val weekTag = if (wkStatus.inRange) "第 ${wkStatus.week} 周" else "非教学周"
            val overrideTag = if (WidgetThemeHelper.getStyleOverride(context, appWidgetId + STYLE_PREF_OFFSET) == "auto") "" else " · ${palette.styleLabel}"

            views.setInt(R.id.sched_root, "setBackgroundResource", palette.bgRes)
            views.setInt(R.id.sched_accent_bar, "setBackgroundColor", palette.accentColor)
            views.setTextColor(R.id.sched_title, palette.titleColor)
            views.setTextColor(R.id.sched_subtitle, palette.subColor)
            views.setTextColor(R.id.sched_btn_style, palette.subColor)
            views.setTextColor(R.id.sched_btn_refresh, palette.subColor)
            views.setTextColor(R.id.sched_empty, palette.subColor)

            views.setTextViewText(R.id.sched_title, "MU 课程表")
            views.setTextViewText(
                R.id.sched_subtitle,
                "${today.monthValue}/${today.dayOfMonth} $wk · $weekTag$overrideTag"
            )

            // 标签：今日 / 明日 / 近7天
            views.setTextViewText(R.id.sched_tab_today, if (todayClasses.isNotEmpty()) "今日 ${todayClasses.size}" else "今日")
            views.setTextViewText(R.id.sched_tab_tomorrow, if (tomorrowClasses.isNotEmpty()) "明日 ${tomorrowClasses.size}" else "明日")
            views.setTextViewText(R.id.sched_tab_week, "近7天")
            bindModeTab(context, views, appWidgetId, R.id.sched_tab_today, "today", mode == "today", palette)
            bindModeTab(context, views, appWidgetId, R.id.sched_tab_tomorrow, "tomorrow", mode == "tomorrow", palette)
            bindModeTab(context, views, appWidgetId, R.id.sched_tab_week, "week", mode == "week", palette)

            val baseReq = 30000 + appWidgetId * 32
            val openAppIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            views.setOnClickPendingIntent(
                R.id.sched_header_area,
                PendingIntent.getActivity(
                    context,
                    baseReq + 0,
                    openAppIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            )

            val styleIntent = Intent(context, ScheduleWidgetProvider::class.java).apply {
                action = ACTION_CYCLE_STYLE
                putExtra(EXTRA_WIDGET_ID, appWidgetId)
                data = Uri.parse("muwidget://sched/style/$appWidgetId")
            }
            views.setOnClickPendingIntent(
                R.id.sched_btn_style,
                PendingIntent.getBroadcast(
                    context,
                    baseReq + 1,
                    styleIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            )

            val refIntent = Intent(context, ScheduleWidgetProvider::class.java).apply {
                action = ACTION_REFRESH
                putExtra(EXTRA_WIDGET_ID, appWidgetId)
                data = Uri.parse("muwidget://sched/refresh/$appWidgetId")
            }
            views.setOnClickPendingIntent(
                R.id.sched_btn_refresh,
                PendingIntent.getBroadcast(
                    context,
                    baseReq + 2,
                    refIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            )

            views.setTextViewText(R.id.sched_empty, WidgetDataBuilder.emptyHintForScheduleMode(mode))

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val rows = WidgetDataBuilder.buildScheduleWidgetRows(
                    timetable = tt,
                    today = today,
                    nowTime = nowTime,
                    mode = mode,
                    accentColor = palette.accentColor,
                    classColor = palette.classColor
                )
                val builder = RemoteViews.RemoteCollectionItems.Builder()
                    .setHasStableIds(true)
                    .setViewTypeCount(1)
                rows.take(WidgetDataBuilder.MAX_INLINE_ITEMS).forEach { row ->
                    builder.addItem(
                        row.stableId,
                        WidgetDataBuilder.bindRowView(
                            ctx = context,
                            item = row,
                            pal = palette,
                            clickActionExtraKindKey = EXTRA_ITEM_KIND,
                            clickActionExtraIdKey = EXTRA_ITEM_ID
                        )
                    )
                }
                views.setRemoteAdapter(R.id.sched_list, builder.build())
            } else {
                val svcIntent = Intent(context, ScheduleWidgetService::class.java).apply {
                    putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
                    data = Uri.parse("muwidget://sched/$appWidgetId")
                }
                @Suppress("DEPRECATION")
                views.setRemoteAdapter(R.id.sched_list, svcIntent)
            }
            views.setEmptyView(R.id.sched_list, R.id.sched_empty)

            val openTemplate = Intent(context, ScheduleWidgetProvider::class.java).apply {
                action = ACTION_OPEN_APP
                data = Uri.parse("muwidget://sched/open/$appWidgetId")
            }
            val openPi = PendingIntent.getBroadcast(
                context,
                baseReq + 3,
                openTemplate,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE
            )
            views.setPendingIntentTemplate(R.id.sched_list, openPi)

            mgr.updateAppWidget(appWidgetId, views)
        }

        private fun bindModeTab(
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
            val intent = Intent(context, ScheduleWidgetProvider::class.java).apply {
                action = ACTION_SET_MODE
                putExtra(EXTRA_WIDGET_ID, appWidgetId)
                putExtra(EXTRA_MODE, mode)
                data = Uri.parse("muwidget://sched/mode/$appWidgetId/$mode")
            }
            val idx = WidgetThemeHelper.SCHEDULE_MODE_ORDER.indexOf(mode).coerceAtLeast(0)
            val req = 30000 + appWidgetId * 32 + 10 + idx
            views.setOnClickPendingIntent(
                viewId,
                PendingIntent.getBroadcast(context, req, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            )
        }

        private fun updateOneWithCompatNotify(context: Context, widgetId: Int) {
            try {
                val mgr = AppWidgetManager.getInstance(context)
                updateSingleWidget(context, mgr, widgetId)
                if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
                    @Suppress("DEPRECATION")
                    mgr.notifyAppWidgetViewDataChanged(intArrayOf(widgetId), R.id.sched_list)
                }
            } catch (_: Throwable) {
            }
        }
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) {
            updateSingleWidget(context, appWidgetManager, id)
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S && appWidgetIds.isNotEmpty()) {
            @Suppress("DEPRECATION")
            appWidgetManager.notifyAppWidgetViewDataChanged(appWidgetIds, R.id.sched_list)
        }
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        super.onDeleted(context, appWidgetIds)
        for (id in appWidgetIds) {
            WidgetThemeHelper.clearWidgetPrefs(context, id)
            WidgetThemeHelper.clearWidgetPrefs(context, id + STYLE_PREF_OFFSET)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            ACTION_REFRESH -> requestUpdate(context)
            ACTION_CYCLE_STYLE -> {
                val wid = intent.getIntExtra(EXTRA_WIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
                if (wid != AppWidgetManager.INVALID_APPWIDGET_ID) {
                    WidgetThemeHelper.cycleStyleOverride(context, wid + STYLE_PREF_OFFSET)
                    updateOneWithCompatNotify(context, wid)
                }
            }
            ACTION_SET_MODE -> {
                val wid = intent.getIntExtra(EXTRA_WIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
                val mode = intent.getStringExtra(EXTRA_MODE).orEmpty()
                if (wid != AppWidgetManager.INVALID_APPWIDGET_ID && mode.isNotEmpty()) {
                    WidgetThemeHelper.setScheduleMode(context, wid, mode)
                    updateOneWithCompatNotify(context, wid)
                }
            }
            ACTION_OPEN_APP -> {
                try {
                    val openIntent = Intent(context, MainActivity::class.java).apply {
                        flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                    }
                    context.startActivity(openIntent)
                } catch (_: Throwable) {
                }
            }
        }
    }
}
