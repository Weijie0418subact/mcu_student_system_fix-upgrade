package tw.edu.mcu.portalhelper.ui

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.Color
import tw.edu.mcu.portalhelper.data.AppPreferences

data class ThemePreset(
    val name: String,
    val hex: String,
    val subtitle: String
)

enum class AppearanceMode(val key: String, val label: String) {
    SYSTEM("system", "跟隨系統"),
    LIGHT("light", "淺色模式"),
    DARK("dark", "深色模式");

    companion object {
        fun fromKey(key: String): AppearanceMode = entries.firstOrNull { it.key == key } ?: SYSTEM
    }
}

fun parseHexColor(hex: String, fallback: Color = Color(0xFF157F63)): Color {
    val cleaned = hex.trim().removePrefix("#")
    return runCatching {
        val value = cleaned.toLong(16)
        when (cleaned.length) {
            6 -> Color(0xFF000000L or value)
            8 -> Color(value)
            else -> fallback
        }
    }.getOrDefault(fallback)
}

class ThemeState(private val prefs: AppPreferences) {
    companion object {
        val presets = listOf(
            ThemePreset("銘傳經典綠", "#157F63", "經典穩重"),
            ThemePreset("薄荷蘇打", "#06B6D4", "清爽透亮"),
            ThemePreset("電光紫羅蘭", "#8B5CF6", "潮流活力"),
            ThemePreset("蜜桃珊瑚", "#FB7185", "溫柔亮眼"),
            ThemePreset("落日暖橘", "#F97316", "元氣滿點"),
            ThemePreset("海鹽晴空藍", "#3B82F6", "俐落清新"),
            ThemePreset("青檸萊姆", "#65A30D", "鮮活自然"),
            ThemePreset("莓果氣泡粉", "#EC4899", "甜酷撞色")
        )
    }

    var primaryHex by mutableStateOf(prefs.primaryHex)
        private set

    var appearanceMode by mutableStateOf(AppearanceMode.fromKey(prefs.appearanceMode))
        private set

    val primaryColor: Color
        get() = parseHexColor(primaryHex)

    fun selectPreset(preset: ThemePreset) {
        primaryHex = preset.hex
        prefs.primaryHex = preset.hex
    }

    fun updateAppearance(mode: AppearanceMode) {
        appearanceMode = mode
        prefs.appearanceMode = mode.key
    }

    fun resetToDefault() {
        primaryHex = "#157F63"
        prefs.primaryHex = "#157F63"
        appearanceMode = AppearanceMode.SYSTEM
        prefs.appearanceMode = AppearanceMode.SYSTEM.key
    }
}
