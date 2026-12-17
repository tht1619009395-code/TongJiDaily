package com.tongji.daily.ui.components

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
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.tongji.daily.R
import com.tongji.daily.ui.theme.LocalTongjiColors
import kotlin.math.PI
import kotlin.math.sin

/**
 * 统一主 Tab 页底部内容留白：自动叠加系统导航栏高度 + 悬浮胶囊高度，
 * 确保无论手势导航还是三键导航，底部卡片都能完整滚出不被胶囊遮挡。
 */
@Composable
fun mainTabContentPadding(top: Dp = 12.dp, horizontal: Dp = 16.dp): PaddingValues {
    val navBottom = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
    return PaddingValues(
        start = horizontal,
        end = horizontal,
        top = top,
        bottom = navBottom + 106.dp
    )
}

/**
 * 顶部三档沉浸光感 + 星光微粒特效（对应鸿蒙 ImmersiveAtmosphere.ets）。
 */
@Composable
fun ImmersiveAtmosphere(
    immersionLevel: Int, // 0=弱, 1=均衡, 2=强
    particlesEnabled: Boolean
) {
    val colors = LocalTongjiColors.current
    val glowAlpha = when (immersionLevel) {
        0 -> if (colors.isDark) 0.11f else 0.07f
        2 -> if (colors.isDark) 0.30f else 0.20f
        else -> if (colors.isDark) 0.19f else 0.13f
    }

    val infinite = rememberInfiniteTransition(label = "stars")
    val phase by infinite.animateFloat(
        initialValue = 0f,
        targetValue = (2 * PI).toFloat(),
        animationSpec = infiniteRepeatable(
            animation = tween(durationMillis = 5200, easing = LinearEasing),
            repeatMode = RepeatMode.Restart
        ),
        label = "starPhase"
    )

    val starSpecs = remember {
        listOf(
            Triple(0.11f, 0.22f, 3.6f),
            Triple(0.27f, 0.12f, 2.8f),
            Triple(0.45f, 0.28f, 3.2f),
            Triple(0.68f, 0.15f, 4.0f),
            Triple(0.84f, 0.25f, 3.0f),
            Triple(0.20f, 0.44f, 2.5f),
            Triple(0.76f, 0.42f, 3.4f),
            Triple(0.56f, 0.09f, 2.6f),
            Triple(0.91f, 0.14f, 2.4f)
        )
    }

    Box(
        modifier = Modifier
            .fillMaxWidth()
            .height(250.dp)
            .background(
                Brush.verticalGradient(
                    colors = listOf(
                        colors.accent.copy(alpha = glowAlpha),
                        colors.accent.copy(alpha = glowAlpha * 0.32f),
                        Color.Transparent
                    )
                )
            )
    ) {
        if (particlesEnabled) {
            val count = when (immersionLevel) {
                0 -> 4
                2 -> starSpecs.size
                else -> 7
            }
            Canvas(modifier = Modifier.fillMaxSize()) {
                for (i in 0 until count) {
                    val (rx, ry, rDp) = starSpecs[i]
                    val cx = size.width * rx
                    val cy = size.height * ry
                    val twinkle = (0.35f + 0.65f * ((sin(phase + i * 1.15f) + 1f) / 2f))
                    val r = rDp.dp.toPx() * (0.85f + 0.25f * twinkle)
                    val starColor = if (colors.isDark) {
                        Color(0xFF93C5FD).copy(alpha = 0.48f * twinkle)
                    } else {
                        Color(0xFF0B4EA2).copy(alpha = 0.28f * twinkle)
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
 * 底部悬浮毛玻璃胶囊导航栏（1:1 复刻鸿蒙版米哈游 Q 版三态小人：神里绫华 / 雷电将军 / 艾莲·乔）。
 * 精准控制图标与字号留白，避免裁切与文字拥挤，带平滑选中动画。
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

    Box(
        modifier = modifier
            .fillMaxWidth()
            .background(
                Brush.verticalGradient(
                    colors = listOf(
                        Color.Transparent,
                        colors.pageBg.copy(alpha = 0.72f),
                        colors.pageBg.copy(alpha = 0.94f)
                    )
                )
            )
            .navigationBarsPadding()
            .padding(horizontal = 24.dp, vertical = 12.dp),
        contentAlignment = Alignment.Center
    ) {
        Surface(
            modifier = Modifier
                .fillMaxWidth()
                .height(68.dp)
                .shadow(
                    elevation = if (colors.isDark) 16.dp else 10.dp,
                    shape = RoundedCornerShape(34.dp),
                    ambientColor = Color.Black.copy(alpha = if (colors.isDark) 0.36f else 0.10f),
                    spotColor = Color.Black.copy(alpha = if (colors.isDark) 0.42f else 0.14f)
                ),
            shape = RoundedCornerShape(34.dp),
            color = colors.pillBg,
            border = BorderStroke(0.9.dp, colors.border)
        ) {
            Row(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(horizontal = 7.dp, vertical = 5.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(4.dp)
            ) {
                items.forEachIndexed { idx, (label, selRes, unselRes) ->
                    val active = selectedTab == idx
                    val interaction = remember { MutableInteractionSource() }
                    val bgColor by animateColorAsState(
                        targetValue = if (active) colors.accentSoft else Color.Transparent,
                        animationSpec = tween(220),
                        label = "tabBg"
                    )
                    val iconScale by animateFloatAsState(
                        targetValue = if (active) 1.06f else 0.96f,
                        animationSpec = tween(220),
                        label = "tabScale"
                    )
                    Column(
                        modifier = Modifier
                            .weight(1f)
                            .fillMaxSize()
                            .clip(RoundedCornerShape(28.dp))
                            .background(bgColor)
                            .clickable(
                                interactionSource = interaction,
                                indication = null
                            ) { onSelect(idx) },
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.Center
                    ) {
                        Image(
                            painter = painterResource(if (active) selRes else unselRes),
                            contentDescription = label,
                            modifier = Modifier
                                .size(31.dp)
                                .scale(iconScale),
                            contentScale = ContentScale.Fit
                        )
                        Spacer(Modifier.height(2.dp))
                        Text(
                            text = label,
                            fontSize = 11.sp,
                            lineHeight = 13.sp,
                            fontWeight = if (active) FontWeight.Bold else FontWeight.Medium,
                            color = if (active) colors.accent else colors.textSecondary,
                            maxLines = 1
                        )
                    }
                }
            }
        }
    }
}

@Composable
fun TongjiCard(
    modifier: Modifier = Modifier,
    contentPadding: PaddingValues = PaddingValues(16.dp),
    onClick: (() -> Unit)? = null,
    content: @Composable ColumnScope.() -> Unit
) {
    val colors = LocalTongjiColors.current
    val shape = RoundedCornerShape(20.dp)
    val baseMod = modifier
        .fillMaxWidth()
        .shadow(
            elevation = if (colors.isDark) 0.dp else 2.dp,
            shape = shape,
            ambientColor = Color(0xFF0B4EA2).copy(alpha = 0.05f),
            spotColor = Color(0xFF0B4EA2).copy(alpha = 0.07f)
        )
        .clip(shape)
        .background(colors.cardBg)
        .border(0.8.dp, colors.border, shape)
        .let { if (onClick != null) it.clickable { onClick() } else it }
        .padding(contentPadding)
    Column(modifier = baseMod, content = content)
}

@Composable
fun SectionHeader(
    title: String,
    badge: String = "",
    trailing: (@Composable RowScope.() -> Unit)? = null
) {
    val colors = LocalTongjiColors.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(bottom = 12.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Box(
            modifier = Modifier
                .width(3.5.dp)
                .height(16.dp)
                .clip(RoundedCornerShape(2.dp))
                .background(colors.accent)
        )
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
            .background(colors.cardBg)
            .border(0.8.dp, colors.border, CircleShape)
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
            .background(colors.innerBg)
            .border(0.7.dp, colors.border, RoundedCornerShape(14.dp))
            .padding(3.dp),
        horizontalArrangement = Arrangement.spacedBy(3.dp)
    ) {
        options.forEachIndexed { idx, label ->
            val active = selectedIndex == idx
            Box(
                modifier = Modifier
                    .weight(1f)
                    .clip(RoundedCornerShape(11.dp))
                    .background(if (active) colors.accent else Color.Transparent)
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
    actions: @Composable RowScope.() -> Unit = {}
) {
    val colors = LocalTongjiColors.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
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
                fontSize = 18.sp,
                lineHeight = 22.sp,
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
