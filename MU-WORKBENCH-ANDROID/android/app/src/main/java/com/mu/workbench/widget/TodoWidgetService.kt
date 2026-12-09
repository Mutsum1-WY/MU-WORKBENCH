package com.mu.workbench.widget

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.Paint
import android.view.View
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import com.mu.workbench.R
import com.mu.workbench.data.AssetsLoader
import com.mu.workbench.data.TodoItem
import com.mu.workbench.data.TodoPriority
import com.mu.workbench.data.TodoType
import com.mu.workbench.data.WorkbenchRepository
import com.mu.workbench.domain.TodoEngine
import java.time.LocalDate
import java.time.temporal.ChronoUnit

class TodoWidgetService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory {
        val widgetId = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
        return TodoWidgetFactory(applicationContext, widgetId)
    }
}

private class TodoWidgetFactory(
    private val ctx: Context,
    private val widgetId: Int
) : RemoteViewsService.RemoteViewsFactory {

    private data class RowItem(
        val kind: String,
        val id: String,
        val title: String,
        val meta: String,
        val badge: String,
        val done: Boolean,
        val stripeColor: Int
    )

    private var rows: List<RowItem> = emptyList()
    private var palette: WidgetThemeHelper.WidgetPalette? = null

    override fun onCreate() {}

    override fun onDataSetChanged() {
        try {
            val repo = WorkbenchRepository(ctx)
            val state = repo.load()
            val holidays = AssetsLoader.loadBuiltinHolidays(ctx)
            val today = LocalDate.now()
            val todayKey = TodoEngine.formatDate(today)
            val tomorrowKey = TodoEngine.formatDate(today.plusDays(1))
            val pal = WidgetThemeHelper.resolvePalette(ctx, state, widgetId)
            palette = pal
            val filter = WidgetThemeHelper.getFilterMode(ctx, widgetId)
            val out = mutableListOf<RowItem>()

            fun todoStripe(t: TodoItem, done: Boolean, overdueDays: Long): Int = when {
                done -> Color.parseColor("#22C55E")
                overdueDays > 0 -> Color.parseColor("#E4002B")
                t.priority == TodoPriority.HIGH -> Color.parseColor("#FF5D6C")
                t.priority == TodoPriority.MID -> Color.parseColor("#FF9F2E")
                else -> Color.parseColor("#12B981")
            }

            fun dateLabelOf(t: TodoItem): String = when {
                t.type != TodoType.ONCE -> t.type.label
                t.date.isBlank() && t.postponedUntil.isBlank() -> "收集箱"
                else -> {
                    val dk = t.postponedUntil.ifEmpty { t.date }
                    when (dk) {
                        todayKey -> "今天"
                        tomorrowKey -> "明天"
                        else -> {
                            val d = TodoEngine.parseDate(dk)
                            if (d != null && d.isBefore(today)) {
                                "逾期${ChronoUnit.DAYS.between(d, today)}天"
                            } else dk.drop(5)
                        }
                    }
                }
            }

            when (filter) {
                "ucloud" -> {
                    if (state.ucloud.on) {
                        val pending = state.ucloud.items.filter { it.id !in state.ucloud.done }
                        val doneList = state.ucloud.items.filter { it.id in state.ucloud.done }
                        for (u in pending + doneList) {
                            val isDone = u.id in state.ucloud.done
                            val meta = buildList {
                                if (u.siteName.isNotEmpty()) add(u.siteName)
                                if (u.endTime.isNotEmpty()) add("截止 ${u.endTime.take(16).drop(5)}")
                            }.joinToString(" · ")
                            out += RowItem(
                                kind = "ucloud",
                                id = u.id,
                                title = u.title,
                                meta = meta.ifEmpty { "云邮待办" },
                                badge = "云邮",
                                done = isDone,
                                stripeColor = if (isDone) Color.parseColor("#22C55E") else Color.parseColor("#F59E0B")
                            )
                        }
                    }
                }
                "all" -> {
                    // 全部待办（不限日期、不截断：含今日、未来计划、收集箱、重复任务 + 全部未完成云邮）
                    val pendingAll = state.todos
                        .filter { !TodoEngine.isDoneOnDate(it, todayKey) }
                        .sortedWith(
                            compareByDescending<TodoItem> { it.starred }
                                .thenBy {
                                    val dk = if (it.type == TodoType.ONCE) it.postponedUntil.ifEmpty { it.date } else todayKey
                                    dk.ifEmpty { "9999-99-99" }
                                }
                                .thenBy { it.priority.ordinal }
                                .thenBy { it.remindTime.ifEmpty { "99:99" } }
                        )
                    for (t in pendingAll) {
                        val dk = if (t.type == TodoType.ONCE) t.postponedUntil.ifEmpty { t.date } else todayKey
                        val overdue = if (t.type == TodoType.ONCE && dk.isNotEmpty()) {
                            val d = TodoEngine.parseDate(dk)
                            if (d != null && d.isBefore(today)) ChronoUnit.DAYS.between(d, today) else 0L
                        } else 0L
                        val meta = buildList {
                            if (t.starred) add("★")
                            add(dateLabelOf(t))
                            if (t.remindTime.isNotEmpty()) add(t.remindTime)
                            if (t.subSteps.isNotEmpty()) {
                                val subDone = t.subSteps.count { TodoEngine.isSubStepDoneOnDate(t, it, todayKey) }
                                add("步骤 $subDone/${t.subSteps.size}")
                            }
                        }.joinToString(" · ")
                        out += RowItem(
                            kind = "todo",
                            id = t.id,
                            title = t.title,
                            meta = meta,
                            badge = t.tag,
                            done = false,
                            stripeColor = todoStripe(t, false, overdue)
                        )
                    }
                    if (state.ucloud.on) {
                        for (u in state.ucloud.items.filter { it.id !in state.ucloud.done }) {
                            val meta = buildList {
                                if (u.siteName.isNotEmpty()) add(u.siteName)
                                if (u.endTime.isNotEmpty()) add("截止 ${u.endTime.take(16).drop(5)}")
                            }.joinToString(" · ")
                            out += RowItem(
                                kind = "ucloud",
                                id = u.id,
                                title = u.title,
                                meta = meta.ifEmpty { "云邮作业" },
                                badge = "云邮",
                                done = false,
                                stripeColor = Color.parseColor("#F59E0B")
                            )
                        }
                    }
                    // 当日已完成的附在底部，方便误触反选
                    val doneToday = state.todos.filter { TodoEngine.isDoneOnDate(it, todayKey) && TodoEngine.hitsOnDate(it, todayKey, state, holidays) }
                    for (t in doneToday) {
                        out += RowItem(
                            kind = "todo",
                            id = t.id,
                            title = t.title,
                            meta = "今日已完成",
                            badge = t.tag,
                            done = true,
                            stripeColor = Color.parseColor("#22C55E")
                        )
                    }
                }
                else -> {
                    // 今日模式：显示全部今日待办（不截断）+ 全部未完成云邮作业
                    val todos = TodoEngine.todayItems(state, holidays, today)
                    for (occ in todos) {
                        val t = occ.todo
                        val meta = buildList {
                            if (t.starred) add("★ 重要")
                            if (occ.overdueDays > 0 && !occ.isDone) add("逾期${occ.overdueDays}天")
                            if (t.type != TodoType.ONCE) add(t.type.label)
                            if (t.remindTime.isNotEmpty()) add(t.remindTime)
                            if (t.subSteps.isNotEmpty()) {
                                val subDone = t.subSteps.count { TodoEngine.isSubStepDoneOnDate(t, it, todayKey) }
                                add("步骤 $subDone/${t.subSteps.size}")
                            }
                        }.joinToString(" · ")
                        out += RowItem(
                            kind = "todo",
                            id = t.id,
                            title = t.title,
                            meta = meta.ifEmpty { t.priority.label + "优先级" },
                            badge = t.tag,
                            done = occ.isDone,
                            stripeColor = todoStripe(t, occ.isDone, occ.overdueDays)
                        )
                    }
                    if (state.ucloud.on) {
                        for (u in state.ucloud.items.filter { it.id !in state.ucloud.done }) {
                            val meta = buildList {
                                if (u.siteName.isNotEmpty()) add(u.siteName)
                                if (u.endTime.isNotEmpty()) add("截止 ${u.endTime.take(16).drop(5)}")
                            }.joinToString(" · ")
                            out += RowItem(
                                kind = "ucloud",
                                id = u.id,
                                title = u.title,
                                meta = meta.ifEmpty { "云邮作业" },
                                badge = "云邮",
                                done = false,
                                stripeColor = Color.parseColor("#F59E0B")
                            )
                        }
                    }
                }
            }
            rows = out
        } catch (_: Throwable) {
            rows = emptyList()
        }
    }

    override fun onDestroy() {
        rows = emptyList()
    }

    override fun getCount(): Int = rows.size

    override fun getViewAt(position: Int): RemoteViews {
        val rv = RemoteViews(ctx.packageName, R.layout.widget_todo_item)
        val item = rows.getOrNull(position) ?: return rv
        val pal = palette

        if (pal != null) {
            rv.setInt(R.id.widget_item_root, "setBackgroundResource", pal.itemBgRes)
            rv.setTextColor(R.id.widget_item_meta, pal.itemMetaColor)
            rv.setTextColor(R.id.widget_item_title, if (item.done) pal.itemDoneColor else pal.itemTitleColor)
            rv.setTextColor(R.id.widget_item_badge, if (item.kind == "ucloud") Color.parseColor("#F59E0B") else pal.accentColor)
        } else {
            rv.setTextColor(R.id.widget_item_title, if (item.done) Color.parseColor("#7A8499") else Color.WHITE)
        }

        rv.setInt(R.id.widget_item_stripe, "setBackgroundColor", item.stripeColor)
        rv.setTextViewText(R.id.widget_item_check, if (item.done) "✓" else "○")
        rv.setTextColor(R.id.widget_item_check, item.stripeColor)
        rv.setTextViewText(R.id.widget_item_title, item.title)
        rv.setInt(
            R.id.widget_item_title,
            "setPaintFlags",
            if (item.done) (Paint.ANTI_ALIAS_FLAG or Paint.STRIKE_THRU_TEXT_FLAG) else Paint.ANTI_ALIAS_FLAG
        )
        rv.setTextViewText(R.id.widget_item_meta, item.meta)

        if (item.badge.isNotEmpty()) {
            rv.setViewVisibility(R.id.widget_item_badge, View.VISIBLE)
            rv.setTextViewText(R.id.widget_item_badge, item.badge)
        } else {
            rv.setViewVisibility(R.id.widget_item_badge, View.GONE)
        }

        val fillIntent = Intent().apply {
            putExtra(TodoWidgetProvider.EXTRA_ITEM_KIND, item.kind)
            putExtra(TodoWidgetProvider.EXTRA_ITEM_ID, item.id)
        }
        rv.setOnClickFillInIntent(R.id.widget_item_root, fillIntent)
        return rv
    }

    override fun getLoadingView(): RemoteViews? = null
    override fun getViewTypeCount(): Int = 1
    override fun getItemId(position: Int): Long = rows.getOrNull(position)?.let { "${it.kind}_${it.id}".hashCode().toLong() } ?: position.toLong()
    override fun hasStableIds(): Boolean = true
}
