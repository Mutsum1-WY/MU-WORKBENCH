package com.mu.workbench

import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.widget.Toast
import com.mu.workbench.alarm.NotificationHelper
import com.mu.workbench.data.AssetsLoader
import com.mu.workbench.data.TodoType
import com.mu.workbench.data.WorkbenchRepository
import com.mu.workbench.domain.TodoEngine
import com.mu.workbench.widget.TodoWidgetProvider

class TodoAlarmReceiver : BroadcastReceiver() {

    companion object {
        const val ACTION_MARK_DONE = "com.mu.workbench.ACTION_TODO_MARK_DONE"
        const val ACTION_SNOOZE_1H = "com.mu.workbench.ACTION_TODO_SNOOZE_1H"
    }

    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action
        if (action == Intent.ACTION_BOOT_COMPLETED ||
            action == "android.app.action.SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED"
        ) {
            try {
                val repo = WorkbenchRepository(context)
                val holidays = AssetsLoader.loadBuiltinHolidays(context)
                NotificationHelper.rescheduleAll(context, repo.load(), holidays)
                TodoWidgetProvider.requestUpdate(context)
            } catch (_: Throwable) {
            }
            return
        }

        if (action == ACTION_MARK_DONE) {
            val notifId = intent.getIntExtra("id", 0)
            val todoId = intent.getStringExtra("todoId").orEmpty()
            val dateKey = intent.getStringExtra("dateKey").orEmpty().ifEmpty { TodoEngine.todayKey() }
            if (notifId != 0) {
                (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(notifId)
            }
            if (todoId.isNotEmpty()) {
                try {
                    val repo = WorkbenchRepository(context)
                    val cur = repo.load()
                    val nowMs = System.currentTimeMillis()
                    val next = cur.copy(
                        todos = cur.todos.map { t ->
                            if (t.id != todoId) t
                            else {
                                val set = t.doneDates.toMutableSet()
                                set.add(dateKey)
                                t.copy(doneDates = set, updatedAt = nowMs)
                            }
                        }
                    )
                    repo.save(next)
                    context.getSharedPreferences("mu_ext_sync", Context.MODE_PRIVATE)
                        .edit().putLong("last_write_ms", nowMs).apply()
                    val holidays = AssetsLoader.loadBuiltinHolidays(context)
                    NotificationHelper.rescheduleAll(context, next, holidays)
                    TodoWidgetProvider.requestUpdate(context)
                    Toast.makeText(context, "已标记待办完成", Toast.LENGTH_SHORT).show()
                } catch (_: Throwable) {
                }
            }
            return
        }

        if (action == ACTION_SNOOZE_1H) {
            val notifId = intent.getIntExtra("id", 2099)
            val todoId = intent.getStringExtra("todoId").orEmpty()
            val dateKey = intent.getStringExtra("dateKey").orEmpty().ifEmpty { TodoEngine.todayKey() }
            val title = intent.getStringExtra("title") ?: "MU WORKBENCH 提醒"
            val body = intent.getStringExtra("body") ?: "延后提醒"
            (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(notifId)
            val snoozeAt = System.currentTimeMillis() + 3_600_000L
            NotificationHelper.scheduleSnooze(context, 1085 + (notifId % 10), snoozeAt, title, body, todoId, dateKey)
            Toast.makeText(context, "已延后 1 小时提醒", Toast.LENGTH_SHORT).show()
            return
        }

        val id = intent.getIntExtra("id", 2001)
        val ch = intent.getStringExtra("ch") ?: NotificationHelper.CH_TODO
        val title = intent.getStringExtra("title") ?: "MU WORKBENCH 提醒"
        val body = intent.getStringExtra("body") ?: "你有一条待办到了设定时间"
        val todoId = intent.getStringExtra("todoId").orEmpty()
        val dateKey = intent.getStringExtra("dateKey").orEmpty()
        NotificationHelper.showNotification(context, id, ch, title, body, todoId, dateKey)
    }
}
