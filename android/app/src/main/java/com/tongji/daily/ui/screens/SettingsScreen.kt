package com.tongji.daily.ui.screens

import android.Manifest
import android.os.Build
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.HelpOutline
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Backup
import androidx.compose.material.icons.rounded.CalendarMonth
import androidx.compose.material.icons.rounded.Info
import androidx.compose.material.icons.rounded.Key
import androidx.compose.material.icons.rounded.Language
import androidx.compose.material.icons.rounded.QrCodeScanner
import androidx.compose.material.icons.rounded.Smartphone
import androidx.compose.material.icons.rounded.Tune
import androidx.compose.material3.AlertDialog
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
import androidx.compose.material3.TextButton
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
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.tongji.daily.BuildConfig
import com.tongji.daily.R
import com.tongji.daily.data.AppStateViewModel
import com.tongji.daily.ui.components.TongjiCard
import com.tongji.daily.ui.theme.LocalTongjiColors

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SettingsScreen(
    vm: AppStateViewModel,
    onNavigate: (String) -> Unit
) {
    val context = LocalContext.current
    val colors = LocalTongjiColors.current
    val settings by vm.settings.collectAsState()
    val studentId by vm.studentId.collectAsState()
    val canvasAccounts by vm.canvasAccounts.collectAsState()

    var showAuthDialog by remember { mutableStateOf(false) }
    var showImmersionSheet by remember { mutableStateOf(false) }
    var showCalendarSheet by remember { mutableStateOf(false) }
    var showBackupSheet by remember { mutableStateOf(false) }

    val deviceModelLabel = remember {
        "${Build.BRAND.replaceFirstChar { it.uppercase() }} ${Build.MODEL}"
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
            val n = vm.syncCoursesToSystemCalendar()
            Toast.makeText(context, if (n >= 0) "已写入 $n 条上课日程" else "未找到系统日历账户", Toast.LENGTH_SHORT).show()
        } else {
            Toast.makeText(context, "请授予日历读写权限后再试", Toast.LENGTH_SHORT).show()
        }
    }

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .statusBarsPadding(),
        contentPadding = PaddingValues(start = 16.dp, end = 16.dp, top = 12.dp, bottom = 108.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        item {
            Text("设置", fontSize = 24.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary)
        }

        // 1. 顶部账号与 Canvas 签到卡
        item {
            TongjiCard {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clickable { showAuthDialog = true },
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Image(
                        painter = painterResource(R.drawable.app_icon_round),
                        contentDescription = null,
                        modifier = Modifier
                            .size(52.dp)
                            .clip(CircleShape)
                    )
                    Spacer(Modifier.width(12.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text(settings.nickname.ifBlank { "同济人" }, fontSize = 18.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary)
                        Text(
                            if (studentId.isNotBlank()) "学号：$studentId · 已本地加密" else "点击配置同济统一身份认证自动填充",
                            fontSize = 12.sp,
                            color = colors.textSecondary
                        )
                    }
                    Icon(Icons.Rounded.Key, null, tint = colors.accent)
                }
                HorizontalDivider(color = colors.border, modifier = Modifier.padding(vertical = 12.dp))
                SettingRow(
                    icon = Icons.Rounded.QrCodeScanner,
                    title = "Canvas 签到账号",
                    trailingText = if (canvasAccounts.isEmpty()) "去添加" else "已选 ${canvasAccounts.count { it.selected }}/${canvasAccounts.size}",
                    onClick = { onNavigate("canvas_home") }
                )
            }
        }

        // 2. 外观与显示（内置 1 键 浅色 / 深色 / 跟随系统 切换条）
        item {
            TongjiCard {
                Text("外观模式", fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = colors.textSecondary)
                Spacer(Modifier.height(8.dp))
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(14.dp))
                        .background(colors.innerBg)
                        .padding(4.dp),
                    horizontalArrangement = Arrangement.spacedBy(4.dp)
                ) {
                    listOf(1 to "浅色", 2 to "深色", 0 to "跟随系统").forEach { (mode, label) ->
                        val active = settings.darkMode == mode
                        Box(
                            modifier = Modifier
                                .weight(1f)
                                .clip(RoundedCornerShape(11.dp))
                                .background(if (active) colors.accent else Color.Transparent)
                                .clickable { vm.updateSettings { it.copy(darkMode = mode) } }
                                .padding(vertical = 8.dp),
                            contentAlignment = Alignment.Center
                        ) {
                            Text(
                                text = label,
                                fontSize = 13.sp,
                                fontWeight = FontWeight.SemiBold,
                                color = if (active) Color.White else colors.textPrimary
                            )
                        }
                    }
                }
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
                    trailingText = "写入/清理",
                    onClick = { showCalendarSheet = true }
                )
                HorizontalDivider(color = colors.border, modifier = Modifier.padding(vertical = 8.dp))
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Icon(Icons.Rounded.Language, null, tint = colors.accent, modifier = Modifier.size(22.dp))
                    Spacer(Modifier.width(12.dp))
                    Text("网页中返回直接回首页", fontSize = 15.sp, color = colors.textPrimary, modifier = Modifier.weight(1f))
                    Switch(
                        checked = settings.webBackPressHome,
                        onCheckedChange = { v -> vm.updateSettings { it.copy(webBackPressHome = v) } }
                    )
                }
            }
        }

        // 4. 数据、设备与关于（含「我的手机」）
        item {
            TongjiCard {
                SettingRow(
                    icon = Icons.Rounded.Backup,
                    title = "数据备份与恢复",
                    trailingText = "ZIP",
                    onClick = { showBackupSheet = true }
                )
                HorizontalDivider(color = colors.border, modifier = Modifier.padding(vertical = 8.dp))
                SettingRow(
                    icon = Icons.Rounded.Smartphone,
                    title = "我的手机",
                    trailingText = deviceModelLabel,
                    onClick = { onNavigate("my_phone") }
                )
                HorizontalDivider(color = colors.border, modifier = Modifier.padding(vertical = 8.dp))
                SettingRow(
                    icon = Icons.AutoMirrored.Rounded.HelpOutline,
                    title = "使用帮助",
                    onClick = { onNavigate("help") }
                )
                HorizontalDivider(color = colors.border, modifier = Modifier.padding(vertical = 8.dp))
                SettingRow(
                    icon = Icons.Rounded.Info,
                    title = "关于「同济绳网」App",
                    trailingText = "V${BuildConfig.VERSION_NAME}",
                    onClick = { onNavigate("about") }
                )
            }
        }
    }

    // 统一身份认证与昵称弹窗
    if (showAuthDialog) {
        var nick by remember { mutableStateOf(settings.nickname) }
        var uid by remember { mutableStateOf(studentId) }
        var pwd by remember { mutableStateOf(vm.loadUnifiedPassword()) }
        AlertDialog(
            onDismissRequest = { showAuthDialog = false },
            title = { Text("设置昵称与同济统一身份认证") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(value = nick, onValueChange = { nick = it }, label = { Text("首页昵称") }, singleLine = true)
                    OutlinedTextField(value = uid, onValueChange = { uid = it }, label = { Text("同济学号/工号") }, singleLine = true)
                    OutlinedTextField(
                        value = pwd,
                        onValueChange = { pwd = it },
                        label = { Text("统一认证密码（仅本地加密存储）") },
                        visualTransformation = PasswordVisualTransformation(),
                        singleLine = true
                    )
                }
            },
            confirmButton = {
                TextButton(onClick = {
                    vm.updateSettings { it.copy(nickname = nick.trim().ifBlank { "同济人" }) }
                    if (uid.isNotBlank() && pwd.isNotBlank()) {
                        vm.saveUnifiedAuth(uid, pwd)
                    }
                    showAuthDialog = false
                    Toast.makeText(context, "已安全保存至本地加密库", Toast.LENGTH_SHORT).show()
                }) { Text("保存") }
            },
            dismissButton = {
                TextButton(onClick = { showAuthDialog = false }) { Text("取消") }
            }
        )
    }

    // 沉浸光感与粒子设置面板
    if (showImmersionSheet) {
        ModalBottomSheet(onDismissRequest = { showImmersionSheet = false }, containerColor = colors.cardBg) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp, vertical = 10.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                Text("沉浸光感与粒子特效", fontSize = 18.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary)
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                    listOf(0 to "弱\n轻柔省电", 1 to "均衡\n柔和舒适", 2 to "强\n璀璨流光").forEach { (lv, text) ->
                        val active = settings.immersionLevel == lv
                        Column(
                            modifier = Modifier
                                .weight(1f)
                                .clip(RoundedCornerShape(14.dp))
                                .background(if (active) colors.accent else colors.innerBg)
                                .clickable { vm.updateSettings { it.copy(immersionLevel = lv) } }
                                .padding(vertical = 12.dp),
                            horizontalAlignment = Alignment.CenterHorizontally
                        ) {
                            Text(text, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = if (active) Color.White else colors.textPrimary)
                        }
                    }
                }
                Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Text("顶部星光微粒特效", fontSize = 15.sp, color = colors.textPrimary, modifier = Modifier.weight(1f))
                    Switch(checked = settings.particleEnabled, onCheckedChange = { v -> vm.updateSettings { it.copy(particleEnabled = v) } })
                }
                Spacer(Modifier.height(24.dp))
            }
        }
    }

    // 系统日历同步面板
    if (showCalendarSheet) {
        ModalBottomSheet(onDismissRequest = { showCalendarSheet = false }, containerColor = colors.cardBg) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp, vertical = 10.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Text("系统日历同步", fontSize = 18.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary)
                Text("将本地课表一键写入手机系统日历提醒，或清除所有「[同济绳网]」创建的日程。", fontSize = 13.sp, color = colors.textSecondary)
                Button(
                    onClick = {
                        calendarPermLauncher.launch(arrayOf(Manifest.permission.READ_CALENDAR, Manifest.permission.WRITE_CALENDAR))
                    },
                    modifier = Modifier.fillMaxWidth(),
                    colors = ButtonDefaults.buttonColors(containerColor = colors.accent)
                ) { Text("写入本学期上课日程", color = Color.White) }
                OutlinedButton(
                    onClick = {
                        val n = vm.clearTongjiCalendarEvents()
                        Toast.makeText(context, "已清理 $n 条日程", Toast.LENGTH_SHORT).show()
                    },
                    modifier = Modifier.fillMaxWidth()
                ) { Text("清除所有同济绳网提醒日程", color = colors.danger) }
                Spacer(Modifier.height(24.dp))
            }
        }
    }

    // ZIP 数据备份与恢复面板
    if (showBackupSheet) {
        ModalBottomSheet(onDismissRequest = { showBackupSheet = false }, containerColor = colors.cardBg) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp, vertical = 10.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Text("本地数据备份与恢复", fontSize = 18.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary)
                Text("支持导出/导入包含课表、考试、待办与绩点记录的 ZIP 归档包，换机迁移零门槛。", fontSize = 13.sp, color = colors.textSecondary)
                Button(
                    onClick = { exportZipLauncher.launch("TongJiDaily_Backup.zip") },
                    modifier = Modifier.fillMaxWidth(),
                    colors = ButtonDefaults.buttonColors(containerColor = colors.accent)
                ) { Text("导出全部数据 (.zip)", color = Color.White) }
                OutlinedButton(
                    onClick = { importZipLauncher.launch(arrayOf("application/zip", "application/octet-stream")) },
                    modifier = Modifier.fillMaxWidth()
                ) { Text("从备份包导入恢复", color = colors.accent) }
                Spacer(Modifier.height(24.dp))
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
            .clickable { onClick() }
            .padding(vertical = 4.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Icon(icon, null, tint = colors.accent, modifier = Modifier.size(22.dp))
        Spacer(Modifier.width(12.dp))
        Text(title, fontSize = 15.sp, color = colors.textPrimary, modifier = Modifier.weight(1f))
        if (trailingText.isNotBlank()) {
            Text(
                text = trailingText,
                fontSize = 12.sp,
                color = colors.textSecondary,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.padding(end = 4.dp)
            )
        }
        Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, tint = colors.textSecondary)
    }
}
