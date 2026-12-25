package com.tongji.daily.ui.components

import android.content.Context
import android.graphics.BitmapFactory
import android.net.Uri
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.tongji.daily.R
import com.tongji.daily.ui.theme.LocalTongjiColors
import java.io.File
import kotlin.math.PI
import kotlin.math.sin

enum class GlassVariant { CARD, THIN, HERO }

@Immutable
data class AvatarPresetOption(
    val id: String,
    val label: String,
    val drawableRes: Int
)

val AVATAR_PRESETS: List<AvatarPresetOption> = listOf(
    AvatarPresetOption("", "默认 · 雅", R.drawable.app_icon_round),
    AvatarPresetOption("preset:furina", "芙宁娜", R.drawable.mascot_furina),
    AvatarPresetOption("preset:ayaka", "神里绫华", R.drawable.tab0_selected),
    AvatarPresetOption("preset:raiden", "雷电将军", R.drawable.tab1_selected),
    AvatarPresetOption("preset:ellen", "艾莲", R.drawable.tab2_selected)
)

/**
 * 将相册选中的图片复制到应用私有目录，避免 URI 权限过期。
 */
fun copyGalleryAvatarToPrivateDir(context: Context, uri: Uri): String? {
    return runCatching {
        context.filesDir.listFiles()?.forEach { f ->
            if (f.name.startsWith("custom_avatar_")) runCatching { f.delete() }
        }
        val dest = File(context.filesDir, "custom_avatar_${System.currentTimeMillis()}.jpg")
        context.contentResolver.openInputStream(uri)?.use { input ->
            dest.outputStream().use { output -> input.copyTo(output) }
        } ?: return null
        dest.absolutePath
    }.getOrNull()
}

@Composable
fun UserAvatarImage(
    avatarUri: String,
    size: Dp,
    modifier: Modifier = Modifier,
    borderColor: Color? = null,
    borderWidth: Dp = 1.2.dp
) {
    val colors = LocalTongjiColors.current
    val preset = remember(avatarUri) { AVATAR_PRESETS.firstOrNull { it.id == avatarUri } }
    val customBitmap: ImageBitmap? = remember(avatarUri) {
        if (preset == null && avatarUri.isNotBlank()) {
            val file = File(avatarUri.removePrefix("file://"))
            if (file.exists()) {
                runCatching {
                    val opts = BitmapFactory.Options().apply { inSampleSize = 1 }
                    BitmapFactory.decodeFile(file.absolutePath, opts)?.asImageBitmap()
                }.getOrNull()
            } else null
        } else null
    }
    val ring = borderColor ?: if (colors.isDark) Color(0x4560A5FA) else Color(0xCCFFFFFF)
    val mod = modifier
        .size(size)
        .clip(CircleShape)
        .border(borderWidth, ring, CircleShape)

    if (customBitmap != null) {
        Image(
            bitmap = customBitmap,
            contentDescription = "个人头像",
            contentScale = ContentScale.Crop,
            modifier = mod
        )
    } else {
        Image(
            painter = painterResource(preset?.drawableRes ?: R.drawable.app_icon_round),
            contentDescription = "个人头像",
            contentScale = ContentScale.Crop,
            modifier = mod
        )
    }
}

/**
 * 统一主 Tab 页底部内容留白：自动叠加系统导航栏高度 + 悬浮液态玻璃胶囊高度。
 */
@Composable
fun mainTabContentPadding(top: Dp = 12.dp, horizontal: Dp = 16.dp): PaddingValues {
    val navBottom = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
    return PaddingValues(
        start = horizontal,
        end = horizontal,
        top = top,
        bottom = navBottom + 104.dp
    )
}

/**
 * 1:1 复刻鸿蒙 V2.0.4 全屏无缝流体星云环境光底景（AtmosphereBackdrop.ets）。
 */
@Composable
fun ImmersiveAtmosphere(
    immersionLevel: Int = 1, // 0=弱, 1=均衡, 2=强
    particlesEnabled: Boolean = true,
    modifier: Modifier = Modifier
) {
    val colors = LocalTongjiColors.current
    val strength = when (immersionLevel) {
        0 -> 0.55f
        2 -> 1.30f
        else -> 1.0f
    }

    val infinite = rememberInfiniteTransition(label = "stars")
    val phase by infinite.animateFloat(
        initialValue = 0f,
        targetValue = (2 * PI).toFloat(),
        animationSpec = infiniteRepeatable(
            animation = tween(durationMillis = 5400, easing = LinearEasing),
            repeatMode = RepeatMode.Restart
        ),
        label = "starPhase"
    )

    val starSpecs = remember {
        listOf(
            Triple(0.11f, 0.08f, 3.6f),
            Triple(0.27f, 0.05f, 2.8f),
            Triple(0.45f, 0.11f, 3.2f),
            Triple(0.68f, 0.06f, 4.0f),
            Triple(0.84f, 0.10f, 3.0f),
            Triple(0.20f, 0.17f, 2.5f),
            Triple(0.76f, 0.16f, 3.4f),
            Triple(0.56f, 0.04f, 2.6f),
            Triple(0.91f, 0.06f, 2.4f),
            Triple(0.36f, 0.19f, 2.7f),
            Triple(0.62f, 0.21f, 2.9f)
        )
    }

    Box(
        modifier = modifier
            .fillMaxSize()
            .background(
                Brush.linearGradient(
                    colors = if (colors.isDark) {
                        listOf(Color(0xFF0A0E17), Color(0xFF0D1526), Color(0xFF0A0E17))
                    } else {
                        listOf(Color(0xFFEBF2FD), Color(0xFFF4F7FE), Color(0xFFECF3FC))
                    }
                )
            )
    ) {
        Canvas(modifier = Modifier.fillMaxSize()) {
            val w = size.width
            val h = size.height
            val baseR = maxOf(w, h) * 0.62f

            fun drawGlow(cxFrac: Float, cyFrac: Float, radiusScale: Float, color: Color, baseAlpha: Float) {
                val a = (baseAlpha * strength).coerceIn(0f, 0.65f)
                val center = Offset(w * cxFrac, h * cyFrac)
                val radius = baseR * radiusScale
                drawCircle(
                    brush = Brush.radialGradient(
                        colors = listOf(color.copy(alpha = a), Color.Transparent),
                        center = center,
                        radius = radius
                    ),
                    radius = radius,
                    center = center
                )
            }

            if (colors.isDark) {
                drawGlow(0.12f, 0.06f, 1.00f, Color(0xFF1E40AF), 0.22f)
                drawGlow(0.88f, 0.16f, 0.94f, Color(0xFF0C4A6E), 0.16f)
                drawGlow(0.82f, 0.48f, 0.90f, Color(0xFF312E81), 0.13f)
                drawGlow(0.16f, 0.84f, 0.96f, Color(0xFF0F2A5F), 0.18f)
            } else {
                drawGlow(0.12f, 0.06f, 1.00f, Color(0xFF2B7AF0), 0.27f)
                drawGlow(0.88f, 0.16f, 0.94f, Color(0xFF38BDF8), 0.26f)
                drawGlow(0.82f, 0.48f, 0.90f, Color(0xFF818CF8), 0.18f)
                drawGlow(0.16f, 0.84f, 0.96f, Color(0xFF60A5FA), 0.24f)
            }

            if (particlesEnabled) {
                val count = when (immersionLevel) {
                    0 -> 5
                    2 -> starSpecs.size
                    else -> 8
                }
                for (i in 0 until count) {
                    val (rx, ry, rDp) = starSpecs[i]
                    val cx = w * rx
                    val cy = h * ry
                    val twinkle = (0.30f + 0.70f * ((sin(phase + i * 1.15f) + 1f) / 2f))
                    val r = rDp.dp.toPx() * (0.85f + 0.25f * twinkle)
                    val starColor = if (colors.isDark) {
                        Color(0xFF93C5FD).copy(alpha = 0.50f * twinkle)
                    } else {
                        Color(0xFFFFFFFF).copy(alpha = 0.78f * twinkle)
                    }
                    val path = Path().apply {
                        moveTo(cx, cy - r * 1.4f)
                        lineTo(cx + r * 0.34f, cy - r * 0.34f)
                        lineTo(cx + r * 1.4f, cy)
                        lineTo(cx + r * 0.34f, cy + r * 0.34f)
                        lineTo(cx, cy + r * 1.4f)
                        lineTo(cx - r * 0.34f, cy + r * 0.34f)
                        lineTo(cx - r * 1.4f, cy)
                        lineTo(cx - r * 0.34f, cy - r * 0.34f)
                        close()
                    }
                    drawPath(path, color = starColor)
                }
            }
        }
    }
}

/**
 * 1:1 复刻鸿蒙 V2.0.4 底部绝对居中透明液态玻璃悬浮胶囊 Dock（288dp × 62dp + 镜面选中泡）。
 */
@Composable
fun FloatingNavPill(
    selectedTab: Int,
    onSelect: (Int) -> Unit,
    modifier: Modifier = Modifier
) {
    val colors = LocalTongjiColors.current
    val items = remember {
        listOf(
            Triple("首页", R.drawable.tab0_selected, R.drawable.tab0_unselected),
            Triple("工作台", R.drawable.tab1_selected, R.drawable.tab1_unselected),
            Triple("设置", R.drawable.tab2_selected, R.drawable.tab2_unselected)
        )
    }
    val pillShape = RoundedCornerShape(31.dp)

    Box(
        modifier = modifier
            .fillMaxWidth()
            .navigationBarsPadding()
            .padding(bottom = 12.dp),
        contentAlignment = Alignment.Center
    ) {
        Box(
            modifier = Modifier
                .width(288.dp)
                .height(62.dp)
                .shadow(
                    elevation = if (colors.isDark) 18.dp else 12.dp,
                    shape = pillShape,
                    ambientColor = if (colors.isDark) Color(0x66000510) else Color(0x1E0B4EA2),
                    spotColor = if (colors.isDark) Color(0x70000510) else Color(0x260B4EA2)
                )
                .clip(pillShape)
                .background(
                    Brush.verticalGradient(
                        colors = if (colors.isDark) {
                            listOf(Color(0xA816233B), Color(0x94101A2E))
                        } else {
                            listOf(Color(0xC8FFFFFF), Color(0x9EF4F8FF))
                        }
                    )
                )
                .border(
                    width = 1.dp,
                    brush = Brush.verticalGradient(
                        colors = if (colors.isDark) {
                            listOf(Color(0x66B8DBFF), Color(0x266090CC))
                        } else {
                            listOf(Color(0xF5FFFFFF), Color(0x88FFFFFF))
                        }
                    ),
                    shape = pillShape
                )
                .padding(5.dp)
        ) {
            Row(
                modifier = Modifier.fillMaxSize(),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(4.dp)
            ) {
                items.forEachIndexed { idx, (label, selRes, unselRes) ->
                    val active = selectedTab == idx
                    val interaction = remember { MutableInteractionSource() }
                    val iconScale by animateFloatAsState(
                        targetValue = if (active) 1.06f else 0.96f,
                        animationSpec = tween(220),
                        label = "tabScale"
                    )
                    val labelColor by animateColorAsState(
                        targetValue = if (active) colors.accent else colors.textSecondary,
                        animationSpec = tween(200),
                        label = "tabColor"
                    )
                    val bubbleShape = RoundedCornerShape(25.dp)

                    Box(
                        modifier = Modifier
                            .weight(1f)
                            .fillMaxSize()
                            .clip(bubbleShape)
                            .then(
                                if (active) {
                                    Modifier
                                        .background(
                                            Brush.verticalGradient(
                                                colors = if (colors.isDark) {
                                                    listOf(Color(0x4593C5FD), Color(0x222563EB))
                                                } else {
                                                    listOf(Color(0xE0FFFFFF), Color(0x66DCEEFF))
                                                }
                                            )
                                        )
                                        .border(
                                            width = 0.85.dp,
                                            brush = Brush.verticalGradient(
                                                colors = if (colors.isDark) {
                                                    listOf(Color(0x78BFDBFE), Color(0x283B82F6))
                                                } else {
                                                    listOf(Color(0xFFFFFFFF), Color(0x75FFFFFF))
                                                }
                                            ),
                                            shape = bubbleShape
                                        )
                                } else {
                                    Modifier
                                }
                            )
                            .clickable(
                                interactionSource = interaction,
                                indication = null
                            ) { onSelect(idx) },
                        contentAlignment = Alignment.Center
                    ) {
                        Column(
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.Center
                        ) {
                            Image(
                                painter = painterResource(if (active) selRes else unselRes),
                                contentDescription = label,
                                modifier = Modifier
                                    .size(25.dp)
                                    .scale(iconScale),
                                contentScale = ContentScale.Fit
                            )
                            Spacer(Modifier.height(2.dp))
                            Text(
                                text = label,
                                fontSize = 10.5.sp,
                                lineHeight = 12.sp,
                                fontWeight = if (active) FontWeight.Bold else FontWeight.Medium,
                                color = labelColor,
                                maxLines = 1
                            )
                        }
                    }
                }
            }
        }
    }
}

/**
 * 1:1 复刻鸿蒙 LiquidGlassCard（支持 CARD / THIN / HERO 三种材质 + 迎光高光描边）。
 */
@Composable
fun LiquidGlassCard(
    modifier: Modifier = Modifier,
    radius: Dp = 22.dp,
    contentPadding: PaddingValues = PaddingValues(16.dp),
    variant: GlassVariant = GlassVariant.CARD,
    onClick: (() -> Unit)? = null,
    content: @Composable ColumnScope.() -> Unit
) {
    val colors = LocalTongjiColors.current
    val shape = RoundedCornerShape(radius)

    val bgBrush = when (variant) {
        GlassVariant.HERO -> Brush.linearGradient(
            colors = if (colors.isDark) {
                listOf(Color(0xEB153B7A), Color(0xEB0B2046))
            } else {
                listOf(Color(0xE82171D8), Color(0xEA0B4EA2))
            }
        )
        GlassVariant.THIN -> Brush.verticalGradient(
            colors = if (colors.isDark) {
                listOf(Color(0xBD18263E), Color(0xA6131D30))
            } else {
                listOf(Color(0xC8FFFFFF), Color(0x9EFFFFFF))
            }
        )
        GlassVariant.CARD -> Brush.verticalGradient(
            colors = if (colors.isDark) {
                listOf(Color(0xD4172236), Color(0xC2121A2A))
            } else {
                listOf(Color(0xDEFFFFFF), Color(0xBDFFFFFF))
            }
        )
    }

    val borderBrush = Brush.verticalGradient(
        colors = when {
            variant == GlassVariant.HERO && colors.isDark -> listOf(Color(0x5260A5FA), Color(0x1F3B82F6))
            variant == GlassVariant.HERO -> listOf(Color(0x66FFFFFF), Color(0x22FFFFFF))
            colors.isDark -> listOf(Color(0x40466494), Color(0x1E26344C))
            else -> listOf(Color(0xF5FFFFFF), Color(0x70FFFFFF))
        }
    )

    val shadowElev = when {
        variant == GlassVariant.HERO -> if (colors.isDark) 10.dp else 8.dp
        colors.isDark -> 0.dp
        else -> 3.dp
    }

    Column(
        modifier = modifier
            .fillMaxWidth()
            .shadow(
                elevation = shadowElev,
                shape = shape,
                ambientColor = if (colors.isDark) Color(0x50000510) else Color(0x1A0B4EA2),
                spotColor = if (colors.isDark) Color(0x66000510) else Color(0x220B4EA2)
            )
            .clip(shape)
            .background(bgBrush)
            .border(0.85.dp, borderBrush, shape)
            .let { if (onClick != null) it.clickable { onClick() } else it }
            .padding(contentPadding),
        content = content
    )
}

@Composable
fun TongjiCard(
    modifier: Modifier = Modifier,
    contentPadding: PaddingValues = PaddingValues(16.dp),
    onClick: (() -> Unit)? = null,
    content: @Composable ColumnScope.() -> Unit
) {
    LiquidGlassCard(
        modifier = modifier,
        radius = 22.dp,
        contentPadding = contentPadding,
        variant = GlassVariant.CARD,
        onClick = onClick,
        content = content
    )
}

/**
 * 1:1 复刻鸿蒙 GlassIconButton（图标 + 文案液态玻璃胶囊按钮）。
 */
@Composable
fun GlassActionPill(
    label: String = "",
    icon: ImageVector? = null,
    tint: Color = LocalTongjiColors.current.accent,
    bgColor: Color? = null,
    borderColor: Color? = null,
    height: Dp = 34.dp,
    modifier: Modifier = Modifier,
    onClick: () -> Unit
) {
    val colors = LocalTongjiColors.current
    val resolvedBg = bgColor ?: if (colors.isDark) Color(0x4A1A2842) else Color(0xC2FFFFFF)
    val resolvedBorder = borderColor ?: if (colors.isDark) Color(0x36B8D8FF) else Color(0xDDFFFFFF)
    Row(
        modifier = modifier
            .height(height)
            .clip(RoundedCornerShape(999.dp))
            .background(resolvedBg)
            .border(0.7.dp, resolvedBorder, RoundedCornerShape(999.dp))
            .clickable { onClick() }
            .padding(horizontal = if (label.isBlank()) 10.dp else 12.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.Center
    ) {
        if (icon != null) {
            Icon(
                imageVector = icon,
                contentDescription = label.ifBlank { null },
                tint = tint,
                modifier = Modifier.size(15.dp)
            )
        }
        if (icon != null && label.isNotBlank()) {
            Spacer(Modifier.width(5.dp))
        }
        if (label.isNotBlank()) {
            Text(
                text = label,
                fontSize = 12.sp,
                fontWeight = FontWeight.SemiBold,
                color = tint,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
        }
    }
}

/**
 * 底部弹窗统一标题栏（无重叠、高对比度关闭按钮）。
 */
@Composable
fun SheetHeaderBar(
    title: String,
    actionLabel: String = "",
    actionDanger: Boolean = false,
    onAction: (() -> Unit)? = null,
    onClose: () -> Unit
) {
    val colors = LocalTongjiColors.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(bottom = 8.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(
            text = title,
            fontSize = 18.sp,
            fontWeight = FontWeight.Bold,
            color = colors.textPrimary,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f)
        )
        if (actionLabel.isNotBlank() && onAction != null) {
            Text(
                text = actionLabel,
                fontSize = 12.5.sp,
                fontWeight = FontWeight.SemiBold,
                color = if (actionDanger) colors.danger else colors.accent,
                modifier = Modifier
                    .padding(end = 8.dp)
                    .clip(RoundedCornerShape(999.dp))
                    .background(if (actionDanger) colors.dangerSoft else colors.accentSoft)
                    .clickable { onAction() }
                    .padding(horizontal = 12.dp, vertical = 5.dp)
            )
        }
        Box(
            modifier = Modifier
                .size(32.dp)
                .clip(CircleShape)
                .background(colors.innerBg)
                .border(0.6.dp, colors.border, CircleShape)
                .clickable { onClose() },
            contentAlignment = Alignment.Center
        ) {
            Icon(Icons.Rounded.Close, contentDescription = "关闭", tint = colors.textSecondary, modifier = Modifier.size(16.dp))
        }
    }
}

@Composable
fun SectionHeader(
    title: String,
    badge: String = "",
    icon: ImageVector? = null,
    trailing: (@Composable RowScope.() -> Unit)? = null
) {
    val colors = LocalTongjiColors.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(bottom = 10.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        if (icon != null) {
            Icon(icon, contentDescription = null, tint = colors.accent, modifier = Modifier.size(17.dp))
        } else {
            Box(
                modifier = Modifier
                    .width(3.5.dp)
                    .height(16.dp)
                    .clip(RoundedCornerShape(2.dp))
                    .background(colors.accent)
            )
        }
        Spacer(Modifier.width(8.dp))
        Text(
            text = title,
            fontSize = 16.sp,
            fontWeight = FontWeight.Bold,
            color = colors.textPrimary,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f)
        )
        if (badge.isNotBlank()) {
            Spacer(Modifier.width(8.dp))
            Text(
                text = badge,
                fontSize = 11.sp,
                fontWeight = FontWeight.SemiBold,
                color = colors.accent,
                maxLines = 1,
                modifier = Modifier
                    .clip(RoundedCornerShape(999.dp))
                    .background(colors.accentSoft)
                    .padding(horizontal = 9.dp, vertical = 3.dp)
            )
        }
        if (trailing != null) {
            Spacer(Modifier.width(4.dp))
            trailing.invoke(this)
        }
    }
}

@Composable
fun NavActionButton(
    icon: ImageVector,
    contentDescription: String,
    tint: Color = LocalTongjiColors.current.textPrimary,
    onClick: () -> Unit
) {
    val colors = LocalTongjiColors.current
    IconButton(
        onClick = onClick,
        modifier = Modifier
            .size(38.dp)
            .clip(CircleShape)
            .background(if (colors.isDark) Color(0x88142034) else Color(0xCCFFFFFF))
            .border(0.8.dp, if (colors.isDark) Color(0x38B8D8FF) else Color(0xDDFFFFFF), CircleShape)
    ) {
        Icon(
            imageVector = icon,
            contentDescription = contentDescription,
            tint = tint,
            modifier = Modifier.size(19.dp)
        )
    }
}

@Composable
fun SegmentedControl(
    options: List<String>,
    selectedIndex: Int,
    onSelect: (Int) -> Unit,
    modifier: Modifier = Modifier
) {
    val colors = LocalTongjiColors.current
    Row(
        modifier = modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(14.dp))
            .background(if (colors.isDark) Color(0x99142034) else Color(0xB8FFFFFF))
            .border(0.7.dp, if (colors.isDark) Color(0x30B8D8FF) else Color(0xDDFFFFFF), RoundedCornerShape(14.dp))
            .padding(3.dp),
        horizontalArrangement = Arrangement.spacedBy(3.dp)
    ) {
        options.forEachIndexed { idx, label ->
            val active = selectedIndex == idx
            Box(
                modifier = Modifier
                    .weight(1f)
                    .clip(RoundedCornerShape(11.dp))
                    .background(if (active) colors.accentSolid else Color.Transparent)
                    .clickable { onSelect(idx) }
                    .padding(vertical = 8.dp, horizontal = 4.dp),
                contentAlignment = Alignment.Center
            ) {
                Text(
                    text = label,
                    fontSize = 12.5.sp,
                    fontWeight = if (active) FontWeight.Bold else FontWeight.Medium,
                    color = if (active) Color.White else colors.textPrimary,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            }
        }
    }
}

@Composable
fun EmptyMascotView(
    message: String,
    modifier: Modifier = Modifier
) {
    val colors = LocalTongjiColors.current
    Column(
        modifier = modifier
            .fillMaxWidth()
            .padding(vertical = 14.dp, horizontal = 12.dp),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Image(
            painter = painterResource(R.drawable.mascot_furina),
            contentDescription = "芙宁娜看板娘",
            modifier = Modifier.size(96.dp),
            contentScale = ContentScale.Fit
        )
        Spacer(Modifier.height(8.dp))
        Text(
            text = message,
            fontSize = 13.sp,
            color = colors.textSecondary,
            textAlign = TextAlign.Center,
            lineHeight = 19.sp
        )
    }
}

@Composable
fun TopNavBar(
    title: String,
    subtitle: String = "",
    onBack: () -> Unit,
    solidBg: Boolean = false,
    actions: @Composable RowScope.() -> Unit = {}
) {
    val colors = LocalTongjiColors.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .then(if (solidBg) Modifier.background(colors.cardBg) else Modifier)
            .statusBarsPadding()
            .padding(horizontal = 14.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        NavActionButton(
            icon = Icons.AutoMirrored.Rounded.ArrowBack,
            contentDescription = "返回",
            tint = colors.textPrimary,
            onClick = onBack
        )
        Spacer(Modifier.width(12.dp))
        Column(modifier = Modifier.weight(1f)) {
            Text(
                text = title,
                fontSize = 19.sp,
                lineHeight = 23.sp,
                fontWeight = FontWeight.Bold,
                color = colors.textPrimary,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
            if (subtitle.isNotBlank()) {
                Spacer(Modifier.height(1.dp))
                Text(
                    text = subtitle,
                    fontSize = 11.5.sp,
                    lineHeight = 15.sp,
                    color = colors.textSecondary,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            }
        }
        Spacer(Modifier.width(8.dp))
        Row(
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            verticalAlignment = Alignment.CenterVertically,
            content = actions
        )
    }
}
