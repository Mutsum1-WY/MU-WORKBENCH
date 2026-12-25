package com.mu.workbench.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import com.mu.workbench.MainActivity
import com.mu.workbench.R
import com.mu.workbench.data.AssetsLoader
import com.mu.workbench.data.TodoType
import com.mu.workbench.data.WorkbenchRepository
import com.mu.workbench.domain.ScheduleEngine
import com.mu.workbench.domain.TodoEngine
import java.time.LocalDate
import java.time.LocalTime
import java.time.format.TextStyle
import java.util.Locale

class CompactWidgetProvider : AppWidgetProvider() {

    companion object {
        const val ACTION_CYCLE_STYLE = "com.mu.workbench.widget.COMPACT_CYCLE_STYLE"
        const val EXTRA_WIDGET_ID = "compact_widget_id"
        private const val STYLE_PREF_OFFSET = 50000

        fun requestUpdate(context: Context) {
            try {
                val mgr = AppWidgetManager.getInstance(context)
                val ids = mgr.getAppWidgetIds(ComponentName(context, CompactWidgetProvider::class.java))
                for (id in ids) {
                    updateSingle(context, mgr, id)
                }
            } catch (_: Throwable) {
            }
        }

        private fun updateSingle(context: Context, mgr: AppWidgetManager, appWidgetId: Int) {
            val views = RemoteViews(context.packageName, R.layout.widget_compact)
            val repo = WorkbenchRepository(context)
            val state = repo.load()
            val holidays = AssetsLoader.loadBuiltinHolidays(context)
            val today = LocalDate.now()
            val nowTime = LocalTime.now()
            val palette = WidgetThemeHelper.resolvePalette(context, state, appWidgetId + STYLE_PREF_OFFSET)

            val todayTodos = TodoEngine.todayItems(state, holidays, today)
            val pendingTodos = todayTodos.filter { !it.isDone }
            val doneCount = todayTodos.size - pendingTodos.size
            val ucPending = if (state.ucloud.on) state.ucloud.items.filter { it.id !in state.ucloud.done } else emptyList()
            val pct = if (todayTodos.isEmpty()) 100 else ((doneCount * 100f) / todayTodos.size).toInt().coerceIn(0, 100)
            val wk = today.dayOfWeek.getDisplayName(TextStyle.SHORT, Locale.CHINA)

            val tt = state.timetable.data ?: AssetsLoader.loadBuiltinTimetable(context)
            val wkStatus = ScheduleEngine.weekStatus(tt, today)
            val classes = if (wkStatus.inRange) ScheduleEngine.classesForDay(tt, wkStatus.week, today.dayOfWeek.value, nowTime) else emptyList()

            views.setInt(R.id.compact_root, "setBackgroundResource", palette.bgRes)
            views.setTextColor(R.id.compact_date, palette.subColor)
            views.setTextColor(R.id.compact_ratio, palette.titleColor)
            views.setTextColor(R.id.compact_btn_style, palette.subColor)
            views.setTextColor(R.id.compact_class, palette.classColor)
            views.setTextColor(R.id.compact_top1, palette.itemTitleColor)
            views.setTextColor(R.id.compact_top2, palette.itemMetaColor)

            views.setTextViewText(R.id.compact_date, "${today.monthValue}/${today.dayOfMonth} $wk · ${palette.styleLabel}")
            views.setTextViewText(R.id.compact_ratio, "待办 ${pendingTodos.size} · 课 ${classes.size} · 云邮 ${ucPending.size}")
            views.setProgressBar(R.id.compact_progress, 100, pct, false)

            views.setTextViewText(
                R.id.compact_class,
                WidgetDataBuilder.nextCourseBanner(tt, today, nowTime) ?: "近期暂无排课"
            )

            val previewLines = buildList {
                pendingTodos.forEach { occ ->
                    val prefix = when {
                        occ.todo.starred -> "★ "
                        occ.todo.type == TodoType.SPAN -> "📆 "
                        else -> "• "
                    }
                    val tm = when {
                        occ.todo.type == TodoType.SPAN -> " (${TodoEngine.spanShortCountdown(occ.todo, today)})"
                        occ.todo.remindTime.isNotEmpty() -> " (${occ.todo.remindTime})"
                        else -> ""
                    }
                    add("$prefix${occ.todo.title}$tm")
                }
                ucPending.forEach { u ->
                    val ddl = if (u.endTime.isNotEmpty()) " (${u.endTime.take(16).drop(5)})" else ""
                    add("📌 [云邮] ${u.title}$ddl")
                }
            }
            if (previewLines.isEmpty()) {
                views.setTextViewText(R.id.compact_top1, "• 今日待办已全部完成 🎉")
                views.setViewVisibility(R.id.compact_top2, View.GONE)
            } else {
                views.setTextViewText(R.id.compact_top1, previewLines[0])
                if (previewLines.size > 1) {
                    val more = if (previewLines.size > 2) "（共 ${previewLines.size} 项）" else ""
                    views.setViewVisibility(R.id.compact_top2, View.VISIBLE)
                    views.setTextViewText(R.id.compact_top2, "${previewLines[1]}$more")
                } else {
                    views.setViewVisibility(R.id.compact_top2, View.GONE)
                }
            }

            val baseReq = 20000 + appWidgetId * 16
            val openIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val openPi = PendingIntent.getActivity(
                context,
                baseReq + 0,
                openIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.compact_open_area, openPi)
            views.setOnClickPendingIntent(R.id.compact_root, openPi)

            val addIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra(MainActivity.EXTRA_OPEN_NEW_TODO, true)
            }
            views.setOnClickPendingIntent(
                R.id.compact_btn_add,
                PendingIntent.getActivity(
                    context,
                    baseReq + 1,
                    addIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            )
            val styleIntent = Intent(context, CompactWidgetProvider::class.java).apply {
                action = ACTION_CYCLE_STYLE
                putExtra(EXTRA_WIDGET_ID, appWidgetId)
                data = Uri.parse("muwidget://compact/style/$appWidgetId")
            }
            views.setOnClickPendingIntent(
                R.id.compact_btn_style,
                PendingIntent.getBroadcast(
                    context,
                    baseReq + 2,
                    styleIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            )

            mgr.updateAppWidget(appWidgetId, views)
        }
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) updateSingle(context, appWidgetManager, id)
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        super.onDeleted(context, appWidgetIds)
        for (id in appWidgetIds) {
            WidgetThemeHelper.clearWidgetPrefs(context, id + STYLE_PREF_OFFSET)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_CYCLE_STYLE) {
            val wid = intent.getIntExtra(EXTRA_WIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
            if (wid != AppWidgetManager.INVALID_APPWIDGET_ID) {
                WidgetThemeHelper.cycleStyleOverride(context, wid + STYLE_PREF_OFFSET)
                try {
                    updateSingle(context, AppWidgetManager.getInstance(context), wid)
                } catch (_: Throwable) {
                }
            }
        }
    }
}
