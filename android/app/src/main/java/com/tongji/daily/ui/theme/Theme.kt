package com.tongji.daily.ui.theme

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color

/**
 * 严格对齐鸿蒙版「同济绳网」V1.1.1 三层浅/深色表面色板。
 */
@Immutable
data class TongjiColors(
    val isDark: Boolean,
    val pageBg: Color,
    val cardBg: Color,
    val innerBg: Color,
    val border: Color,
    val textPrimary: Color,
    val textSecondary: Color,
    val accent: Color,
    val accentSoft: Color,
    val danger: Color,
    val success: Color,
    val pillBg: Color
)

val LightTongjiColors = TongjiColors(
    isDark = false,
    pageBg = Color(0xFFF2F5FA),
    cardBg = Color(0xFFFFFFFF),
    innerBg = Color(0xFFF4F7FC),
    border = Color(0xFFE5EBF3),
    textPrimary = Color(0xFF111827),
    textSecondary = Color(0x99111827),
    accent = Color(0xFF0B4EA2),
    accentSoft = Color(0x180B4EA2),
    danger = Color(0xFFE11D48),
    success = Color(0xFF16A34A),
    pillBg = Color(0xEEFFFFFF)
)

val DarkTongjiColors = TongjiColors(
    isDark = true,
    pageBg = Color(0xFF0A0E17),
    cardBg = Color(0xFF141C2B),
    innerBg = Color(0xFF192335),
    border = Color(0xFF26344C),
    textPrimary = Color(0xFFF1F5F9),
    textSecondary = Color(0xB3CBD5E1),
    accent = Color(0xFF60A5FA),
    accentSoft = Color(0x2A60A5FA),
    danger = Color(0xFFFB7185),
    success = Color(0xFF4ADE80),
    pillBg = Color(0xEB141C2B)
)

val LocalTongjiColors = staticCompositionLocalOf { LightTongjiColors }

@Composable
fun TongjiDailyTheme(
    darkModeSetting: Int = 0, // 0=跟随系统, 1=浅色, 2=深色
    content: @Composable () -> Unit
) {
    val isDark = when (darkModeSetting) {
        1 -> false
        2 -> true
        else -> isSystemInDarkTheme()
    }
    val tjColors = if (isDark) DarkTongjiColors else LightTongjiColors
    val m3Scheme = if (isDark) {
        darkColorScheme(
            primary = tjColors.accent,
            background = tjColors.pageBg,
            surface = tjColors.cardBg,
            onBackground = tjColors.textPrimary,
            onSurface = tjColors.textPrimary,
            error = tjColors.danger
        )
    } else {
        lightColorScheme(
            primary = tjColors.accent,
            background = tjColors.pageBg,
            surface = tjColors.cardBg,
            onBackground = tjColors.textPrimary,
            onSurface = tjColors.textPrimary,
            error = tjColors.danger
        )
    }

    CompositionLocalProvider(LocalTongjiColors provides tjColors) {
        MaterialTheme(colorScheme = m3Scheme, content = content)
    }
}
