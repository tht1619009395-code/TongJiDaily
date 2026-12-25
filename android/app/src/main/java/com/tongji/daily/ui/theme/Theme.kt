package com.tongji.daily.ui.theme

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp

/**
 * 1:1 对齐鸿蒙版「同济绳网」V2.0.4 液态玻璃 + 曜石深色双主题色板。
 */
@Immutable
data class TongjiColors(
    val isDark: Boolean,
    val pageBg: Color,
    val cardBg: Color,
    val glassCardBg: Color,
    val glassThinBg: Color,
    val glassPillBg: Color,
    val glassBorderTop: Color,
    val glassBorderSide: Color,
    val innerBg: Color,
    val border: Color,
    val textPrimary: Color,
    val textSecondary: Color,
    val accent: Color,
    val accentSolid: Color,
    val accentSoft: Color,
    val danger: Color,
    val dangerSoft: Color,
    val success: Color,
    val successSoft: Color,
    val warning: Color,
    val warningSoft: Color,
    val pillBg: Color
)

val LightTongjiColors = TongjiColors(
    isDark = false,
    pageBg = Color(0xFFECF3FC),
    cardBg = Color(0xFFFFFFFF),
    glassCardBg = Color(0xC8FFFFFF),
    glassThinBg = Color(0xA6FFFFFF),
    glassPillBg = Color(0x6EFFFFFF),
    glassBorderTop = Color(0xF5FFFFFF),
    glassBorderSide = Color(0xB8FFFFFF),
    innerBg = Color(0xCCF4F7FC),
    border = Color(0xFFE3EAF3),
    textPrimary = Color(0xFF0F172A),
    textSecondary = Color(0xFF64748B),
    accent = Color(0xFF0B4EA2),
    accentSolid = Color(0xFF0B4EA2),
    accentSoft = Color(0x1C0B4EA2),
    danger = Color(0xFFE11D48),
    dangerSoft = Color(0x18E11D48),
    success = Color(0xFF16A34A),
    successSoft = Color(0x1816A34A),
    warning = Color(0xFFD97706),
    warningSoft = Color(0x1AD97706),
    pillBg = Color(0x70FFFFFF)
)

val DarkTongjiColors = TongjiColors(
    isDark = true,
    pageBg = Color(0xFF0A0E17),
    cardBg = Color(0xFF131B2B),
    glassCardBg = Color(0xCC141C2B),
    glassThinBg = Color(0xB3142034),
    glassPillBg = Color(0x52101A2E),
    glassBorderTop = Color(0x5560A5FA),
    glassBorderSide = Color(0x333B5580),
    innerBg = Color(0xCC1A2538),
    border = Color(0xFF26354D),
    textPrimary = Color(0xFFF1F5F9),
    textSecondary = Color(0xFF94A3B8),
    accent = Color(0xFF60A5FA),
    accentSolid = Color(0xFF2563EB),
    accentSoft = Color(0x2E60A5FA),
    danger = Color(0xFFFB7185),
    dangerSoft = Color(0x28FB7185),
    success = Color(0xFF4ADE80),
    successSoft = Color(0x264ADE80),
    warning = Color(0xFFFBBF24),
    warningSoft = Color(0x26FBBF24),
    pillBg = Color(0x52101A2E)
)

val LocalTongjiColors = staticCompositionLocalOf { LightTongjiColors }

private val TongjiTypography = Typography(
    titleLarge = TextStyle(fontSize = 22.sp, lineHeight = 28.sp, fontWeight = FontWeight.Bold),
    titleMedium = TextStyle(fontSize = 17.sp, lineHeight = 23.sp, fontWeight = FontWeight.Bold),
    titleSmall = TextStyle(fontSize = 14.sp, lineHeight = 20.sp, fontWeight = FontWeight.SemiBold),
    bodyLarge = TextStyle(fontSize = 15.sp, lineHeight = 22.sp, fontWeight = FontWeight.Normal),
    bodyMedium = TextStyle(fontSize = 13.5.sp, lineHeight = 20.sp, fontWeight = FontWeight.Normal),
    bodySmall = TextStyle(fontSize = 12.sp, lineHeight = 17.sp, fontWeight = FontWeight.Normal),
    labelMedium = TextStyle(fontSize = 12.sp, lineHeight = 16.sp, fontWeight = FontWeight.Medium)
)

@Composable
fun resolveIsDark(darkModeSetting: Int): Boolean = when (darkModeSetting) {
    1 -> false
    2 -> true
    else -> isSystemInDarkTheme()
}

@Composable
fun TongjiDailyTheme(
    darkModeSetting: Int = 0, // 0=跟随系统, 1=浅色, 2=深色
    content: @Composable () -> Unit
) {
    val isDark = resolveIsDark(darkModeSetting)
    val tjColors = if (isDark) DarkTongjiColors else LightTongjiColors
    val m3Scheme = if (isDark) {
        darkColorScheme(
            primary = tjColors.accent,
            onPrimary = Color(0xFF071A33),
            primaryContainer = Color(0xFF1A365D),
            onPrimaryContainer = Color(0xFFDBEAFE),
            secondary = Color(0xFF38BDF8),
            onSecondary = Color(0xFF082F49),
            secondaryContainer = Color(0xFF1B2B44),
            onSecondaryContainer = Color(0xFFE0F2FE),
            tertiary = tjColors.success,
            background = tjColors.pageBg,
            onBackground = tjColors.textPrimary,
            surface = tjColors.cardBg,
            onSurface = tjColors.textPrimary,
            surfaceVariant = tjColors.innerBg,
            onSurfaceVariant = tjColors.textSecondary,
            surfaceContainerLowest = tjColors.pageBg,
            surfaceContainerLow = tjColors.cardBg,
            surfaceContainer = tjColors.cardBg,
            surfaceContainerHigh = tjColors.innerBg,
            surfaceContainerHighest = Color(0xFF223049),
            outline = tjColors.border,
            outlineVariant = tjColors.border,
            error = tjColors.danger,
            onError = Color.White
        )
    } else {
        lightColorScheme(
            primary = tjColors.accent,
            onPrimary = Color.White,
            primaryContainer = Color(0xFFDBEAFE),
            onPrimaryContainer = Color(0xFF0B4EA2),
            secondary = Color(0xFF0284C7),
            onSecondary = Color.White,
            secondaryContainer = Color(0xFFE0EEFF),
            onSecondaryContainer = Color(0xFF0B4EA2),
            tertiary = tjColors.success,
            background = tjColors.pageBg,
            onBackground = tjColors.textPrimary,
            surface = tjColors.cardBg,
            onSurface = tjColors.textPrimary,
            surfaceVariant = tjColors.innerBg,
            onSurfaceVariant = tjColors.textSecondary,
            surfaceContainerLowest = Color.White,
            surfaceContainerLow = Color(0xFFF8FAFD),
            surfaceContainer = tjColors.cardBg,
            surfaceContainerHigh = tjColors.innerBg,
            surfaceContainerHighest = Color(0xFFEAF0F8),
            outline = tjColors.border,
            outlineVariant = tjColors.border,
            error = tjColors.danger,
            onError = Color.White
        )
    }

    CompositionLocalProvider(LocalTongjiColors provides tjColors) {
        MaterialTheme(
            colorScheme = m3Scheme,
            typography = TongjiTypography,
            content = content
        )
    }
}
