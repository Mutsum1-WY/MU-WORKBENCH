package com.mu.workbench.widget

import android.content.Context
import android.content.res.Configuration
import android.graphics.Color
import com.mu.workbench.R
import com.mu.workbench.data.ThemeStyle
import com.mu.workbench.data.WorkbenchState

object WidgetThemeHelper {

    private const val PREFS = "mu_widget_prefs"

    val STYLE_ORDER = listOf("auto", "light", "dark", "glass", "p5r", "p3r", "brutal", "clay", "construct", "oled")
    val FILTER_ORDER = listOf("today", "course", "all", "ucloud")
    val SCHEDULE_MODE_ORDER = listOf("today", "tomorrow", "week")

    data class WidgetPalette(
        val styleKey: String,
        val styleLabel: String,
        val isLight: Boolean,
        val bgRes: Int,
        val itemBgRes: Int,
        val pillOffRes: Int,
        val titleColor: Int,
        val subColor: Int,
        val itemTitleColor: Int,
        val itemMetaColor: Int,
        val itemDoneColor: Int,
        val accentColor: Int,
        val classColor: Int
    )

    fun getStyleOverride(ctx: Context, widgetId: Int): String =
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString("style_$widgetId", "auto") ?: "auto"

    fun cycleStyleOverride(ctx: Context, widgetId: Int): String {
        val cur = getStyleOverride(ctx, widgetId)
        val idx = STYLE_ORDER.indexOf(cur).coerceAtLeast(0)
        val next = STYLE_ORDER[(idx + 1) % STYLE_ORDER.size]
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putString("style_$widgetId", next).commit()
        return next
    }

    fun getFilterMode(ctx: Context, widgetId: Int): String =
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString("filter_$widgetId", "today")
            ?.takeIf { it in FILTER_ORDER } ?: "today"

    fun setFilterMode(ctx: Context, widgetId: Int, mode: String) {
        val valid = if (mode in FILTER_ORDER) mode else "today"
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putString("filter_$widgetId", valid).commit()
    }

    fun getScheduleMode(ctx: Context, widgetId: Int): String =
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString("sched_mode_$widgetId", "today")
            ?.takeIf { it in SCHEDULE_MODE_ORDER } ?: "today"

    fun setScheduleMode(ctx: Context, widgetId: Int, mode: String) {
        val valid = if (mode in SCHEDULE_MODE_ORDER) mode else "today"
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putString("sched_mode_$widgetId", valid).commit()
    }

    fun clearWidgetPrefs(ctx: Context, widgetId: Int) {
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .remove("style_$widgetId")
            .remove("filter_$widgetId")
            .remove("sched_mode_$widgetId")
            .apply()
    }

    fun resolvePalette(ctx: Context, state: WorkbenchState, widgetId: Int): WidgetPalette {
        val override = getStyleOverride(ctx, widgetId)
        val sysDark = (ctx.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
        val appAccent = Color.parseColor("#%06X".format(0xFFFFFF and state.settings.accent.previewHex(state.settings.theme).toInt()))

        val effective = if (override != "auto") override else when (state.settings.theme) {
            ThemeStyle.P5R -> "p5r"
            ThemeStyle.P3R -> "p3r"
            ThemeStyle.OLED -> "oled"
            ThemeStyle.GLASS -> "glass"
            ThemeStyle.BRUTAL -> "brutal"
            ThemeStyle.CLAY -> "clay"
            ThemeStyle.CONSTRUCT -> "construct"
            ThemeStyle.MINIMAL, ThemeStyle.BENTO -> if (sysDark) "dark" else "light"
            ThemeStyle.IOS -> if (sysDark) "dark" else "light"
        }

        return when (effective) {
            "p5r" -> WidgetPalette(
                styleKey = "p5r", styleLabel = "P5R红黑", isLight = false,
                bgRes = R.drawable.widget_bg_p5r, itemBgRes = R.drawable.widget_item_dark,
                pillOffRes = R.drawable.widget_pill_off_dark,
                titleColor = Color.WHITE, subColor = Color.parseColor("#D4D4DC"),
                itemTitleColor = Color.WHITE, itemMetaColor = Color.parseColor("#A8A8B4"),
                itemDoneColor = Color.parseColor("#71717A"),
                accentColor = Color.parseColor("#E4002B"), classColor = Color.parseColor("#FF8A99")
            )
            "p3r" -> WidgetPalette(
                styleKey = "p3r", styleLabel = "P3R深蓝", isLight = false,
                bgRes = R.drawable.widget_bg_p3r, itemBgRes = R.drawable.widget_item_dark,
                pillOffRes = R.drawable.widget_pill_off_dark,
                titleColor = Color.WHITE, subColor = Color.parseColor("#BAE6FD"),
                itemTitleColor = Color.WHITE, itemMetaColor = Color.parseColor("#93C5FD"),
                itemDoneColor = Color.parseColor("#64748B"),
                accentColor = Color.parseColor("#16CFFB"), classColor = Color.parseColor("#77FEFC")
            )
            "light" -> WidgetPalette(
                styleKey = "light", styleLabel = "清爽浅白", isLight = true,
                bgRes = R.drawable.widget_bg_light, itemBgRes = R.drawable.widget_item_light,
                pillOffRes = R.drawable.widget_pill_off_light,
                titleColor = Color.parseColor("#1C1C1E"), subColor = Color.parseColor("#6E6E73"),
                itemTitleColor = Color.parseColor("#1C1C1E"), itemMetaColor = Color.parseColor("#6E6E73"),
                itemDoneColor = Color.parseColor("#AEAEB2"),
                accentColor = appAccent, classColor = Color.parseColor("#007AFF")
            )
            "brutal" -> WidgetPalette(
                styleKey = "brutal", styleLabel = "新粗野", isLight = true,
                bgRes = R.drawable.widget_bg_brutal, itemBgRes = R.drawable.widget_item_light,
                pillOffRes = R.drawable.widget_pill_off_light,
                titleColor = Color.parseColor("#111111"), subColor = Color.parseColor("#444444"),
                itemTitleColor = Color.parseColor("#111111"), itemMetaColor = Color.parseColor("#555555"),
                itemDoneColor = Color.parseColor("#8E8E93"),
                accentColor = Color.parseColor("#FF3D7F"), classColor = Color.parseColor("#D94A1E")
            )
            "construct" -> WidgetPalette(
                styleKey = "construct", styleLabel = "构成主义", isLight = true,
                bgRes = R.drawable.widget_bg_construct, itemBgRes = R.drawable.widget_item_light,
                pillOffRes = R.drawable.widget_pill_off_light,
                titleColor = Color.parseColor("#111111"), subColor = Color.parseColor("#645D52"),
                itemTitleColor = Color.parseColor("#111111"), itemMetaColor = Color.parseColor("#554E44"),
                itemDoneColor = Color.parseColor("#8E8679"),
                accentColor = Color.parseColor("#D62828"), classColor = Color.parseColor("#9E1818")
            )
            "clay" -> WidgetPalette(
                styleKey = "clay", styleLabel = "柔光黏土", isLight = true,
                bgRes = R.drawable.widget_bg_clay, itemBgRes = R.drawable.widget_item_light,
                pillOffRes = R.drawable.widget_pill_off_light,
                titleColor = Color.parseColor("#2B244D"), subColor = Color.parseColor("#6B6296"),
                itemTitleColor = Color.parseColor("#2B244D"), itemMetaColor = Color.parseColor("#6B6296"),
                itemDoneColor = Color.parseColor("#9B95B8"),
                accentColor = Color.parseColor("#7C6CF2"), classColor = Color.parseColor("#5B32C9")
            )
            "glass" -> WidgetPalette(
                styleKey = "glass", styleLabel = "透明玻璃", isLight = false,
                bgRes = R.drawable.widget_bg_glass, itemBgRes = R.drawable.widget_item_dark,
                pillOffRes = R.drawable.widget_pill_off_dark,
                titleColor = Color.WHITE, subColor = Color.parseColor("#E2E8F0"),
                itemTitleColor = Color.WHITE, itemMetaColor = Color.parseColor("#CBD5E1"),
                itemDoneColor = Color.parseColor("#94A3B8"),
                accentColor = Color.parseColor("#38BDF8"), classColor = Color.parseColor("#7DD3FC")
            )
            "oled" -> WidgetPalette(
                styleKey = "oled", styleLabel = "OLED纯黑", isLight = false,
                bgRes = R.drawable.widget_bg_oled, itemBgRes = R.drawable.widget_item_dark,
                pillOffRes = R.drawable.widget_pill_off_dark,
                titleColor = Color.WHITE, subColor = Color.parseColor("#8E8E93"),
                itemTitleColor = Color.WHITE, itemMetaColor = Color.parseColor("#8E8E93"),
                itemDoneColor = Color.parseColor("#52525B"),
                accentColor = Color.parseColor("#0A84FF"), classColor = Color.parseColor("#38BDF8")
            )
            else -> WidgetPalette(
                styleKey = "dark", styleLabel = "深空暗夜", isLight = false,
                bgRes = R.drawable.widget_bg_dark, itemBgRes = R.drawable.widget_item_dark,
                pillOffRes = R.drawable.widget_pill_off_dark,
                titleColor = Color.WHITE, subColor = Color.parseColor("#AEAEB2"),
                itemTitleColor = Color.WHITE, itemMetaColor = Color.parseColor("#98989F"),
                itemDoneColor = Color.parseColor("#636366"),
                accentColor = appAccent, classColor = Color.parseColor("#64D2FF")
            )
        }
    }
}
