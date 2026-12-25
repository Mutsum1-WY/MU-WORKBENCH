package com.mu.workbench.widget

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import com.mu.workbench.R
import com.mu.workbench.data.AssetsLoader
import com.mu.workbench.data.WorkbenchRepository
import java.time.LocalDate
import java.time.LocalTime

class ScheduleWidgetService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory {
        val widgetId = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
        return ScheduleWidgetFactory(applicationContext, widgetId)
    }
}

private class ScheduleWidgetFactory(
    private val ctx: Context,
    private val widgetId: Int
) : RemoteViewsService.RemoteViewsFactory {

    @Volatile
    private var rows: List<WidgetDataBuilder.WidgetRowItem> = emptyList()

    @Volatile
    private var palette: WidgetThemeHelper.WidgetPalette? = null

    private val stylePrefOffset = 80000

    override fun onCreate() {
        reload()
    }

    override fun onDataSetChanged() {
        reload()
    }

    private fun reload() {
        try {
            val repo = WorkbenchRepository(ctx)
            val state = repo.load()
            val tt = state.timetable.data ?: AssetsLoader.loadBuiltinTimetable(ctx)
            val pal = WidgetThemeHelper.resolvePalette(ctx, state, widgetId + stylePrefOffset)
            val mode = WidgetThemeHelper.getScheduleMode(ctx, widgetId)
            val fresh = WidgetDataBuilder.buildScheduleWidgetRows(
                timetable = tt,
                today = LocalDate.now(),
                nowTime = LocalTime.now(),
                mode = mode,
                accentColor = pal.accentColor,
                classColor = pal.classColor
            )
            palette = pal
            rows = fresh
        } catch (_: Throwable) {
            // 保留上次有效数据，避免瞬时异常导致列表被清空
        }
    }

    override fun onDestroy() {
        rows = emptyList()
    }

    override fun getCount(): Int = rows.size

    override fun getViewAt(position: Int): RemoteViews {
        val item = rows.getOrNull(position) ?: return RemoteViews(ctx.packageName, R.layout.widget_todo_item)
        return WidgetDataBuilder.bindRowView(
            ctx = ctx,
            item = item,
            pal = palette,
            clickActionExtraKindKey = ScheduleWidgetProvider.EXTRA_ITEM_KIND,
            clickActionExtraIdKey = ScheduleWidgetProvider.EXTRA_ITEM_ID
        )
    }

    override fun getLoadingView(): RemoteViews? = null
    override fun getViewTypeCount(): Int = 1
    override fun getItemId(position: Int): Long = rows.getOrNull(position)?.stableId ?: position.toLong()
    override fun hasStableIds(): Boolean = true
}
