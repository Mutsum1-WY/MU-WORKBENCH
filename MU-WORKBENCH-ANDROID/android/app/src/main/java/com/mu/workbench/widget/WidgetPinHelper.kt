package com.mu.workbench.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build

object WidgetPinHelper {

    const val ACTION_PIN_SUCCESS = "com.mu.workbench.widget.ACTION_PIN_SUCCESS"
    const val EXTRA_PIN_LABEL = "pin_widget_label"
    const val EXTRA_PIN_KEY = "pin_widget_key"

    const val MANUAL_GUIDE_TEXT =
        "手动添加步骤：\n" +
            "1. 返回手机桌面，双指捏合或长按桌面空白处\n" +
            "2. 点击「添加小组件 / 窗口小工具 / 卡片」（HyperOS / MIUI / HarmonyOS / ColorOS / OriginOS 名称略有不同）\n" +
            "3. 找到「MU WORKBENCH」，将喜欢的卡片拖到桌面\n" +
            "若点击按钮后未弹出确认框，请在系统权限管理中检查是否开启「创建桌面快捷方式」权限。"

    enum class WidgetKind(
        val key: String,
        val title: String,
        val sizeLabel: String,
        val subtitle: String,
        val providerClass: Class<out AppWidgetProvider>
    ) {
        TODO_FULL(
            key = "todo_full",
            title = "MU 待办与课表（完整）",
            sizeLabel = "4×3",
            subtitle = "可滚动列表，支持今日 / 课程 / 全部 / 云邮切换、跨度待办倒计时与 10 套皮肤",
            providerClass = TodoWidgetProvider::class.java
        ),
        COMPACT(
            key = "compact",
            title = "MU 快捷概览",
            sizeLabel = "4×2",
            subtitle = "今日进度条 + 下节课预告 + 置顶待办 + 一键快速新建",
            providerClass = CompactWidgetProvider::class.java
        ),
        SCHEDULE(
            key = "schedule",
            title = "MU 课程表",
            sizeLabel = "4×3",
            subtitle = "独立课表卡片，支持今日 / 明日 / 近7天 视图切换与多皮肤",
            providerClass = ScheduleWidgetProvider::class.java
        )
    }

    enum class PinOutcome {
        REQUESTED,
        UNSUPPORTED_API,
        UNSUPPORTED_LAUNCHER,
        LAUNCHER_REJECTED,
        ERROR
    }

    data class PinResult(
        val outcome: PinOutcome,
        val widget: WidgetKind,
        val message: String,
        val needsManualGuide: Boolean
    )

    fun totalInstalledCount(counts: Map<WidgetKind, Int>): Int = counts.values.sum()

    fun evaluatePinOutcome(
        sdkInt: Int,
        launcherSupported: Boolean,
        requestAccepted: Boolean,
        widget: WidgetKind
    ): PinResult = when {
        sdkInt < Build.VERSION_CODES.O -> PinResult(
            outcome = PinOutcome.UNSUPPORTED_API,
            widget = widget,
            message = "当前系统版本较低，不支持应用内一键添加，请按下方指引手动添加",
            needsManualGuide = true
        )
        !launcherSupported -> PinResult(
            outcome = PinOutcome.UNSUPPORTED_LAUNCHER,
            widget = widget,
            message = "当前桌面启动器不支持一键添加小组件，请按下方指引手动添加",
            needsManualGuide = true
        )
        !requestAccepted -> PinResult(
            outcome = PinOutcome.LAUNCHER_REJECTED,
            widget = widget,
            message = "桌面未能弹出添加确认框，请检查「创建桌面快捷方式」权限或手动添加",
            needsManualGuide = true
        )
        else -> PinResult(
            outcome = PinOutcome.REQUESTED,
            widget = widget,
            message = "已向桌面发起添加「${widget.title}」，请在弹窗中确认",
            needsManualGuide = false
        )
    }

    fun isPinSupported(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        return try {
            AppWidgetManager.getInstance(context).isRequestPinAppWidgetSupported
        } catch (_: Throwable) {
            false
        }
    }

    fun installedCounts(context: Context): Map<WidgetKind, Int> {
        val out = LinkedHashMap<WidgetKind, Int>()
        val mgr = try {
            AppWidgetManager.getInstance(context)
        } catch (_: Throwable) {
            null
        }
        for (kind in WidgetKind.entries) {
            val count = if (mgr == null) 0 else try {
                mgr.getAppWidgetIds(ComponentName(context, kind.providerClass)).size
            } catch (_: Throwable) {
                0
            }
            out[kind] = count
        }
        return out
    }

    fun requestPin(context: Context, widget: WidgetKind): PinResult {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            return evaluatePinOutcome(
                sdkInt = Build.VERSION.SDK_INT,
                launcherSupported = false,
                requestAccepted = false,
                widget = widget
            )
        }
        return try {
            val mgr = AppWidgetManager.getInstance(context)
            val supported = mgr.isRequestPinAppWidgetSupported
            if (!supported) {
                return evaluatePinOutcome(
                    sdkInt = Build.VERSION.SDK_INT,
                    launcherSupported = false,
                    requestAccepted = false,
                    widget = widget
                )
            }
            val callbackIntent = Intent(context, TodoWidgetProvider::class.java).apply {
                action = ACTION_PIN_SUCCESS
                putExtra(EXTRA_PIN_LABEL, widget.title)
                putExtra(EXTRA_PIN_KEY, widget.key)
                data = Uri.parse("muwidget://pin/${widget.key}")
            }
            val callbackPi = PendingIntent.getBroadcast(
                context,
                40000 + widget.ordinal,
                callbackIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val accepted = mgr.requestPinAppWidget(
                ComponentName(context, widget.providerClass),
                null,
                callbackPi
            )
            evaluatePinOutcome(
                sdkInt = Build.VERSION.SDK_INT,
                launcherSupported = true,
                requestAccepted = accepted,
                widget = widget
            )
        } catch (e: Throwable) {
            PinResult(
                outcome = PinOutcome.ERROR,
                widget = widget,
                message = "发起添加失败：${e.message?.takeIf { it.isNotBlank() } ?: "请按下方指引手动添加"}",
                needsManualGuide = true
            )
        }
    }
}
