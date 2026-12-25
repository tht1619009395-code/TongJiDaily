package com.tongji.daily.ui.screens

import android.Manifest
import android.os.Build
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.HelpOutline
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Backup
import androidx.compose.material.icons.rounded.CalendarMonth
import androidx.compose.material.icons.rounded.CameraAlt
import androidx.compose.material.icons.rounded.Info
import androidx.compose.material.icons.rounded.Language
import androidx.compose.material.icons.rounded.QrCodeScanner
import androidx.compose.material.icons.rounded.Smartphone
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.tongji.daily.BuildConfig
import com.tongji.daily.data.AppStateViewModel
import com.tongji.daily.ui.components.AVATAR_PRESETS
import com.tongji.daily.ui.components.SegmentedControl
import com.tongji.daily.ui.components.SheetHeaderBar
import com.tongji.daily.ui.components.TongjiCard
import com.tongji.daily.ui.components.UserAvatarImage
import com.tongji.daily.ui.components.copyGalleryAvatarToPrivateDir
import com.tongji.daily.ui.components.mainTabContentPadding
import com.tongji.daily.ui.theme.LocalTongjiColors

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SettingsScreen(
    vm: AppStateViewModel,
    listState: LazyListState = rememberLazyListState(),
    onNavigate: (String) -> Unit
) {
    val context = LocalContext.current
    val colors = LocalTongjiColors.current
    val settings by vm.settings.collectAsState()
    val studentId by vm.studentId.collectAsState()
    val canvasAccounts by vm.canvasAccounts.collectAsState()

    var showAuthSheet by remember { mutableStateOf(false) }
    var showImmersionSheet by remember { mutableStateOf(false) }
    var showCalendarSheet by remember { mutableStateOf(false) }
    var showBackupSheet by remember { mutableStateOf(false) }
    var pendingCalendarMode by remember { mutableStateOf("course") }

    val deviceModelLabel = remember {
        "${Build.BRAND.replaceFirstChar { it.uppercase() }} ${Build.MODEL}"
    }

    val avatarPickerLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.GetContent()
    ) { uri ->
        if (uri != null) {
            val savedPath = copyGalleryAvatarToPrivateDir(context, uri)
            if (savedPath != null) {
                vm.updateSettings { it.copy(avatarUri = savedPath) }
                Toast.makeText(context, "已更换自定义相册头像", Toast.LENGTH_SHORT).show()
            } else {
                Toast.makeText(context, "读取相册图片失败", Toast.LENGTH_SHORT).show()
            }
        }
    }

    val exportZipLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.CreateDocument("application/zip")
    ) { uri ->
        if (uri != null) {
            runCatching {
                context.contentResolver.openOutputStream(uri)?.use { vm.exportZip(it) }
                Toast.makeText(context, "备份已成功导出", Toast.LENGTH_SHORT).show()
            }.onFailure {
                Toast.makeText(context, "导出失败：${it.message}", Toast.LENGTH_SHORT).show()
            }
        }
    }

    val importZipLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.OpenDocument()
    ) { uri ->
        if (uri != null) {
            runCatching {
                val count = context.contentResolver.openInputStream(uri)?.use { vm.importZip(it) } ?: 0
                Toast.makeText(context, "已恢复 $count 个数据模块", Toast.LENGTH_SHORT).show()
            }.onFailure {
                Toast.makeText(context, "恢复失败：${it.message}", Toast.LENGTH_SHORT).show()
            }
        }
    }

    val calendarPermLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestMultiplePermissions()
    ) { perms ->
        val granted = perms[Manifest.permission.WRITE_CALENDAR] == true
        if (granted) {
            val n = if (pendingCalendarMode == "exam") vm.syncExamsToSystemCalendar() else vm.syncCoursesToSystemCalendar()
            val label = if (pendingCalendarMode == "exam") "考试提醒" else "上课日程"
            Toast.makeText(context, if (n >= 0) "已写入 $n 条$label" else "未找到系统日历账户", Toast.LENGTH_SHORT).show()
        } else {
            Toast.makeText(context, "请授予日历读写权限后再试", Toast.LENGTH_SHORT).show()
        }
    }

    val modeValues = remember { listOf(1, 2, 0) }
    val modeIndex = modeValues.indexOf(settings.darkMode).coerceAtLeast(0)

    LazyColumn(
        state = listState,
        modifier = Modifier
            .fillMaxSize()
            .statusBarsPadding(),
        contentPadding = mainTabContentPadding(top = 14.dp, horizontal = 16.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        item {
            Text(
                text = "设置",
                fontSize = 23.sp,
                lineHeight = 28.sp,
                fontWeight = FontWeight.Bold,
                color = colors.textPrimary
            )
        }

        // 1. 顶部头像、昵称、统一认证与 Canvas 账号卡（1:1 对齐鸿蒙 V2.0.4）
        item {
            TongjiCard {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(14.dp))
                        .clickable { showAuthSheet = true }
                        .padding(vertical = 4.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Box(contentAlignment = Alignment.BottomEnd) {
                        UserAvatarImage(
                            avatarUri = settings.avatarUri,
                            size = 54.dp,
                            borderColor = colors.border
                        )
                        Box(
                            modifier = Modifier
                                .size(20.dp)
                                .clip(CircleShape)
                                .background(colors.accentSolid)
                                .border(1.4.dp, colors.cardBg, CircleShape),
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(Icons.Rounded.CameraAlt, contentDescription = null, tint = Color.White, modifier = Modifier.size(11.dp))
                        }
                    }
                    Spacer(Modifier.width(12.dp))
                    Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                        Text(
                            settings.nickname.ifBlank { "同济人" },
                            fontSize = 18.sp,
                            fontWeight = FontWeight.Bold,
                            color = colors.textPrimary,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                        Text(
                            if (studentId.isNotBlank()) "学号：$studentId · 点击换头像或改认证" else "点击自定义头像、昵称与统一身份认证",
                            fontSize = 12.sp,
                            color = colors.textSecondary,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                    }
                    Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, tint = colors.textSecondary, modifier = Modifier.size(20.dp))
                }
                HorizontalDivider(color = colors.border, modifier = Modifier.padding(vertical = 10.dp))
                SettingRow(
                    icon = Icons.Rounded.QrCodeScanner,
                    title = "Canvas 签到账号",
                    trailingText = if (canvasAccounts.isEmpty()) "去添加" else "已选 ${canvasAccounts.count { it.selected }}/${canvasAccounts.size}",
                    onClick = { onNavigate("canvas_home") }
                )
            }
        }

        // 2. 外观与显示
        item {
            TongjiCard {
                Text("外观模式", fontSize = 12.5.sp, fontWeight = FontWeight.SemiBold, color = colors.textSecondary)
                Spacer(Modifier.height(8.dp))
                SegmentedControl(
                    options = listOf("浅色", "深色", "跟随系统"),
                    selectedIndex = modeIndex,
                    onSelect = { idx -> vm.updateSettings { it.copy(darkMode = modeValues[idx]) } }
                )
                HorizontalDivider(color = colors.border, modifier = Modifier.padding(vertical = 10.dp))
                SettingRow(
                    icon = Icons.Rounded.AutoAwesome,
                    title = "沉浸光感与粒子",
                    trailingText = listOf("弱", "均衡", "强")[settings.immersionLevel.coerceIn(0, 2)],
                    onClick = { showImmersionSheet = true }
                )
            }
        }

        // 3. 效率与浏览
        item {
            TongjiCard {
                SettingRow(
                    icon = Icons.Rounded.CalendarMonth,
                    title = "系统日历同步",
                    trailingText = "写入 / 清理",
                    onClick = { showCalendarSheet = true }
                )
                HorizontalDivider(color = colors.border, modifier = Modifier.padding(vertical = 6.dp))
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .defaultMinSize(minHeight = 48.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Box(
                        modifier = Modifier
                            .size(34.dp)
                            .clip(RoundedCornerShape(10.dp))
                            .background(colors.accentSoft),
                        contentAlignment = Alignment.Center
                    ) {
                        Icon(Icons.Rounded.Language, null, tint = colors.accent, modifier = Modifier.size(19.dp))
                    }
                    Spacer(Modifier.width(12.dp))
                    Text("网页中返回直接回首页", fontSize = 14.5.sp, fontWeight = FontWeight.Medium, color = colors.textPrimary, modifier = Modifier.weight(1f))
                    Switch(
                        checked = settings.webBackPressHome,
                        onCheckedChange = { v -> vm.updateSettings { it.copy(webBackPressHome = v) } }
                    )
                }
            }
        }

        // 4. 数据、设备与关于
        item {
            TongjiCard {
                SettingRow(
                    icon = Icons.Rounded.Backup,
                    title = "数据备份与恢复",
                    trailingText = "ZIP",
                    onClick = { showBackupSheet = true }
                )
                HorizontalDivider(color = colors.border, modifier = Modifier.padding(vertical = 6.dp))
                SettingRow(
                    icon = Icons.Rounded.Smartphone,
                    title = "我的手机",
                    trailingText = deviceModelLabel,
                    onClick = { onNavigate("my_phone") }
                )
                HorizontalDivider(color = colors.border, modifier = Modifier.padding(vertical = 6.dp))
                SettingRow(
                    icon = Icons.AutoMirrored.Rounded.HelpOutline,
                    title = "使用帮助",
                    onClick = { onNavigate("help") }
                )
                HorizontalDivider(color = colors.border, modifier = Modifier.padding(vertical = 6.dp))
                SettingRow(
                    icon = Icons.Rounded.Info,
                    title = "关于「同济绳网」",
                    trailingText = "V${BuildConfig.VERSION_NAME}",
                    onClick = { onNavigate("about") }
                )
            }
        }
    }

    // 昵称、自定义头像与统一身份认证底部弹窗（1:1 复刻鸿蒙 V2.0.4）
    if (showAuthSheet) {
        var nick by remember { mutableStateOf(settings.nickname) }
        var uid by remember { mutableStateOf(studentId) }
        var pwd by remember { mutableStateOf(vm.loadUnifiedPassword()) }

        ModalBottomSheet(onDismissRequest = { showAuthSheet = false }, containerColor = colors.cardBg) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .imePadding()
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 20.dp, vertical = 6.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                SheetHeaderBar(title = "昵称、头像与统一认证", onClose = { showAuthSheet = false })

                // 自定义头像预览与相册选择
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(14.dp))
                        .background(colors.innerBg)
                        .padding(10.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    UserAvatarImage(
                        avatarUri = settings.avatarUri,
                        size = 56.dp,
                        borderColor = colors.accent
                    )
                    Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(5.dp)) {
                        Text("个人头像", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary)
                        Text(
                            text = "从系统相册选择照片",
                            fontSize = 12.sp,
                            fontWeight = FontWeight.SemiBold,
                            color = colors.accent,
                            modifier = Modifier
                                .clip(RoundedCornerShape(999.dp))
                                .background(colors.accentSoft)
                                .clickable { avatarPickerLauncher.launch("image/*") }
                                .padding(horizontal = 12.dp, vertical = 6.dp)
                        )
                    }
                }

                // 内置 5 款角色头像快捷切换
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    AVATAR_PRESETS.forEach { preset ->
                        val active = settings.avatarUri == preset.id
                        Column(
                            modifier = Modifier
                                .weight(1f)
                                .clip(RoundedCornerShape(10.dp))
                                .clickable {
                                    vm.updateSettings { it.copy(avatarUri = preset.id) }
                                    Toast.makeText(context, "已切换头像：${preset.label}", Toast.LENGTH_SHORT).show()
                                }
                                .padding(vertical = 4.dp),
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.spacedBy(4.dp)
                        ) {
                            Image(
                                painter = painterResource(preset.drawableRes),
                                contentDescription = preset.label,
                                contentScale = ContentScale.Crop,
                                modifier = Modifier
                                    .size(40.dp)
                                    .clip(CircleShape)
                                    .border(if (active) 2.dp else 0.7.dp, if (active) colors.accent else colors.border, CircleShape)
                            )
                            Text(
                                text = preset.label,
                                fontSize = 10.sp,
                                fontWeight = if (active) FontWeight.Bold else FontWeight.Normal,
                                color = if (active) colors.accent else colors.textSecondary,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis
                            )
                        }
                    }
                }

                Text(
                    "账号与密码通过 Android Keystore（AES-256-GCM）仅加密保存在本机，用于内置校园网页自动填充。",
                    fontSize = 11.5.sp,
                    color = colors.textSecondary
                )

                OutlinedTextField(value = nick, onValueChange = { nick = it }, label = { Text("首页显示昵称") }, singleLine = true, shape = RoundedCornerShape(12.dp), modifier = Modifier.fillMaxWidth())
                OutlinedTextField(value = uid, onValueChange = { uid = it }, label = { Text("同济学号 / 工号") }, singleLine = true, shape = RoundedCornerShape(12.dp), modifier = Modifier.fillMaxWidth())
                OutlinedTextField(
                    value = pwd,
                    onValueChange = { pwd = it },
                    label = { Text("统一身份认证密码（仅本地加密存储）") },
                    visualTransformation = PasswordVisualTransformation(),
                    singleLine = true,
                    shape = RoundedCornerShape(12.dp),
                    modifier = Modifier.fillMaxWidth()
                )

                Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                    if (studentId.isNotBlank()) {
                        OutlinedButton(
                            onClick = {
                                vm.clearUnifiedAuth()
                                uid = ""
                                pwd = ""
                                Toast.makeText(context, "已清除本地凭据", Toast.LENGTH_SHORT).show()
                            },
                            modifier = Modifier.weight(1f).height(46.dp),
                            shape = RoundedCornerShape(14.dp),
                            border = BorderStroke(1.dp, colors.danger.copy(alpha = 0.5f))
                        ) { Text("清除凭据", color = colors.danger, fontWeight = FontWeight.SemiBold) }
                    }
                    Button(
                        onClick = {
                            vm.updateSettings { it.copy(nickname = nick.trim().ifBlank { "同济人" }) }
                            if (uid.isNotBlank() && pwd.isNotBlank()) {
                                vm.saveUnifiedAuth(uid, pwd)
                            }
                            showAuthSheet = false
                            Toast.makeText(context, "已安全保存至本地加密库", Toast.LENGTH_SHORT).show()
                        },
                        modifier = Modifier.weight(1f).height(46.dp),
                        shape = RoundedCornerShape(14.dp),
                        colors = ButtonDefaults.buttonColors(containerColor = colors.accentSolid)
                    ) { Text("安全保存", color = Color.White, fontWeight = FontWeight.Bold) }
                }
                Spacer(Modifier.height(14.dp))
            }
        }
    }

    // 沉浸光感与粒子设置面板
    if (showImmersionSheet) {
        ModalBottomSheet(onDismissRequest = { showImmersionSheet = false }, containerColor = colors.cardBg) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .padding(horizontal = 20.dp, vertical = 8.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                SheetHeaderBar(title = "沉浸光感与粒子特效", onClose = { showImmersionSheet = false })
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                    listOf(
                        Triple(0, "弱", "轻柔省电"),
                        Triple(1, "均衡", "柔和舒适"),
                        Triple(2, "强", "璀璨流光")
                    ).forEach { (lv, title, sub) ->
                        val active = settings.immersionLevel == lv
                        Column(
                            modifier = Modifier
                                .weight(1f)
                                .clip(RoundedCornerShape(14.dp))
                                .background(if (active) colors.accentSolid else colors.innerBg)
                                .border(0.7.dp, if (active) colors.accentSolid else colors.border, RoundedCornerShape(14.dp))
                                .clickable { vm.updateSettings { it.copy(immersionLevel = lv) } }
                                .padding(vertical = 12.dp, horizontal = 6.dp),
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.spacedBy(2.dp)
                        ) {
                            Text(title, fontSize = 14.sp, fontWeight = FontWeight.Bold, color = if (active) Color.White else colors.textPrimary, textAlign = TextAlign.Center)
                            Text(sub, fontSize = 11.sp, color = if (active) Color.White.copy(alpha = 0.85f) else colors.textSecondary, textAlign = TextAlign.Center)
                        }
                    }
                }
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(12.dp))
                        .background(colors.innerBg)
                        .padding(horizontal = 14.dp, vertical = 6.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("顶部星光微粒特效", fontSize = 14.5.sp, fontWeight = FontWeight.Medium, color = colors.textPrimary, modifier = Modifier.weight(1f))
                    Switch(checked = settings.particleEnabled, onCheckedChange = { v -> vm.updateSettings { it.copy(particleEnabled = v) } })
                }
                Spacer(Modifier.height(14.dp))
            }
        }
    }

    // 系统日历同步面板（课程 + 考试 + 清理）
    if (showCalendarSheet) {
        ModalBottomSheet(onDismissRequest = { showCalendarSheet = false }, containerColor = colors.cardBg) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .padding(horizontal = 20.dp, vertical = 8.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                SheetHeaderBar(title = "系统日历同步", onClose = { showCalendarSheet = false })
                Text("将本学期 11 节次课表与考试安排一键写入系统日历提醒，或清除全部「[同济绳网]」日程。", fontSize = 13.sp, color = colors.textSecondary)
                Button(
                    onClick = {
                        pendingCalendarMode = "course"
                        calendarPermLauncher.launch(arrayOf(Manifest.permission.READ_CALENDAR, Manifest.permission.WRITE_CALENDAR))
                    },
                    modifier = Modifier.fillMaxWidth().height(46.dp),
                    shape = RoundedCornerShape(14.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = colors.accentSolid)
                ) { Text("写入本学期上课日程", color = Color.White, fontWeight = FontWeight.SemiBold) }
                OutlinedButton(
                    onClick = {
                        pendingCalendarMode = "exam"
                        calendarPermLauncher.launch(arrayOf(Manifest.permission.READ_CALENDAR, Manifest.permission.WRITE_CALENDAR))
                    },
                    modifier = Modifier.fillMaxWidth().height(46.dp),
                    shape = RoundedCornerShape(14.dp),
                    border = BorderStroke(1.dp, colors.accent.copy(alpha = 0.45f))
                ) { Text("写入考试提醒日程", color = colors.accent, fontWeight = FontWeight.SemiBold) }
                OutlinedButton(
                    onClick = {
                        val n = vm.clearTongjiCalendarEvents()
                        Toast.makeText(context, "已清理 $n 条日程", Toast.LENGTH_SHORT).show()
                    },
                    modifier = Modifier.fillMaxWidth().height(46.dp),
                    shape = RoundedCornerShape(14.dp),
                    border = BorderStroke(1.dp, colors.danger.copy(alpha = 0.45f))
                ) { Text("清除所有同济绳网提醒日程", color = colors.danger, fontWeight = FontWeight.SemiBold) }
                Spacer(Modifier.height(14.dp))
            }
        }
    }

    // ZIP 数据备份与恢复面板
    if (showBackupSheet) {
        ModalBottomSheet(onDismissRequest = { showBackupSheet = false }, containerColor = colors.cardBg) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .padding(horizontal = 20.dp, vertical = 8.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                SheetHeaderBar(title = "本地数据备份与恢复", onClose = { showBackupSheet = false })
                Text("支持导出/导入包含课表、考试、待办与绩点记录的 ZIP 归档包，换机迁移零门槛。", fontSize = 13.sp, color = colors.textSecondary)
                Button(
                    onClick = { exportZipLauncher.launch("TongJiDaily_Backup.zip") },
                    modifier = Modifier.fillMaxWidth().height(46.dp),
                    shape = RoundedCornerShape(14.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = colors.accentSolid)
                ) { Text("导出全部数据 (.zip)", color = Color.White, fontWeight = FontWeight.SemiBold) }
                OutlinedButton(
                    onClick = { importZipLauncher.launch(arrayOf("application/zip", "application/octet-stream")) },
                    modifier = Modifier.fillMaxWidth().height(46.dp),
                    shape = RoundedCornerShape(14.dp),
                    border = BorderStroke(1.dp, colors.accent.copy(alpha = 0.45f))
                ) { Text("从备份包导入恢复", color = colors.accent, fontWeight = FontWeight.SemiBold) }
                Spacer(Modifier.height(14.dp))
            }
        }
    }
}

@Composable
private fun SettingRow(
    icon: ImageVector,
    title: String,
    trailingText: String = "",
    onClick: () -> Unit
) {
    val colors = LocalTongjiColors.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .defaultMinSize(minHeight = 48.dp)
            .clip(RoundedCornerShape(12.dp))
            .clickable { onClick() }
            .padding(vertical = 4.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Box(
            modifier = Modifier
                .size(34.dp)
                .clip(RoundedCornerShape(10.dp))
                .background(colors.accentSoft),
            contentAlignment = Alignment.Center
        ) {
            Icon(icon, null, tint = colors.accent, modifier = Modifier.size(19.dp))
        }
        Spacer(Modifier.width(12.dp))
        Text(
            text = title,
            fontSize = 14.5.sp,
            fontWeight = FontWeight.Medium,
            color = colors.textPrimary,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f)
        )
        if (trailingText.isNotBlank()) {
            Spacer(Modifier.width(8.dp))
            Text(
                text = trailingText,
                fontSize = 12.sp,
                color = colors.textSecondary,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.padding(end = 4.dp)
            )
        }
        Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, tint = colors.textSecondary, modifier = Modifier.size(20.dp))
    }
}
