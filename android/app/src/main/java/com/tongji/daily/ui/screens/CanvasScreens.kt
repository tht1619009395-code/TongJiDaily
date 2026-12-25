package com.tongji.daily.ui.screens

import android.Manifest
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.Preview
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.CloudDownload
import androidx.compose.material.icons.rounded.Delete
import androidx.compose.material.icons.rounded.Description
import androidx.compose.material.icons.rounded.Edit
import androidx.compose.material.icons.rounded.GridView
import androidx.compose.material.icons.rounded.History
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.PhotoLibrary
import androidx.compose.material.icons.rounded.PushPin
import androidx.compose.material.icons.rounded.QrCodeScanner
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Checkbox
import androidx.compose.material3.CheckboxDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.core.content.ContextCompat
import androidx.lifecycle.compose.LocalLifecycleOwner
import com.google.mlkit.vision.barcode.BarcodeScanning
import com.google.mlkit.vision.common.InputImage
import com.tongji.daily.core.CANVAS_LOGIN_PROBE_URL
import com.tongji.daily.core.CanvasAccount
import com.tongji.daily.core.CanvasBatchClient
import com.tongji.daily.core.CanvasHistoryRecord
import com.tongji.daily.core.CanvasSignResult
import com.tongji.daily.core.exportBatchTjJson
import com.tongji.daily.core.normalizeCanvasCookie
import com.tongji.daily.core.validateCanvasQrUrl
import com.tongji.daily.data.AppStateViewModel
import com.tongji.daily.ui.components.EmptyMascotView
import com.tongji.daily.ui.components.GlassActionPill
import com.tongji.daily.ui.components.GlassVariant
import com.tongji.daily.ui.components.ImmersiveAtmosphere
import com.tongji.daily.ui.components.LiquidGlassCard
import com.tongji.daily.ui.components.NavActionButton
import com.tongji.daily.ui.components.SectionHeader
import com.tongji.daily.ui.components.SheetHeaderBar
import com.tongji.daily.ui.components.TopNavBar
import com.tongji.daily.ui.theme.LocalTongjiColors
import kotlinx.coroutines.launch
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.concurrent.Executors

/**
 * 1:1 复刻鸿蒙版 V2.0.4 CanvasAccountsPage.ets：
 * - 顶部同济蓝液态玻璃英雄卡（网页登录抓取 / 粘贴导入 / 手动添加）
 * - 分组筛选胶囊 + 快捷管理条（全选 / 全不选 / 全检 / 导出 / 历史）
 * - 本地硬件加密账号池（Keystore），每条支持 验活 / 置顶 / 编辑 / 删除 + 实时有效/失效徽标
 * - 底部粘性液态玻璃主操作栏「前往扫码签到（已选 X 个）」
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun CanvasHomeScreen(
    vm: AppStateViewModel,
    onBack: () -> Unit,
    onStartScan: () -> Unit,
    onOpenWebLogin: (title: String, url: String) -> Unit
) {
    val context = LocalContext.current
    val colors = LocalTongjiColors.current
    val scope = rememberCoroutineScope()
    val settings by vm.settings.collectAsState()
    val accounts by vm.canvasAccounts.collectAsState()
    val history by vm.canvasHistory.collectAsState()

    var activeGroup by remember { mutableStateOf("全部") }
    var showAddSheet by remember { mutableStateOf(false) }
    var showImportSheet by remember { mutableStateOf(false) }
    var showHistorySheet by remember { mutableStateOf(false) }
    var editingAccount by remember { mutableStateOf<CanvasAccount?>(null) }

    var verifyingId by remember { mutableStateOf("") }
    var batchVerifying by remember { mutableStateOf(false) }
    var verifyBadges by remember { mutableStateOf<Map<String, String>>(emptyMap()) }

    val selectedCount = accounts.count { it.selected }
    val groupOptions = remember(accounts) {
        val list = mutableListOf("全部")
        accounts.forEach { acc ->
            val g = acc.groupName.ifBlank { "默认分组" }
            if (g !in list) list.add(g)
        }
        list
    }
    val visibleAccounts = remember(accounts, activeGroup) {
        if (activeGroup == "全部") accounts
        else accounts.filter { it.groupName.ifBlank { "默认分组" } == activeGroup }
    }

    fun verifySingle(acc: CanvasAccount) {
        if (verifyingId.isNotEmpty() || batchVerifying) return
        verifyingId = acc.id
        scope.launch {
            val (ok, msg) = CanvasBatchClient.verifyCookie(acc.accessToken)
            verifyingId = ""
            verifyBadges = verifyBadges + (acc.id to if (ok) "有效" else "已失效")
            Toast.makeText(context, "${acc.displayName}：${if (ok) "有效 - " else ""}$msg", Toast.LENGTH_SHORT).show()
        }
    }

    fun verifyAll() {
        if (batchVerifying || accounts.isEmpty()) return
        batchVerifying = true
        scope.launch {
            val next = mutableMapOf<String, String>()
            var okCount = 0
            for (acc in accounts) {
                val (ok, _) = CanvasBatchClient.verifyCookie(acc.accessToken)
                next[acc.id] = if (ok) "有效" else "已失效"
                if (ok) okCount++
            }
            verifyBadges = next
            batchVerifying = false
            Toast.makeText(context, "批量校验完成：$okCount/${accounts.size} 个账号有效", Toast.LENGTH_SHORT).show()
        }
    }

    Box(modifier = Modifier.fillMaxSize()) {
        ImmersiveAtmosphere(
            immersionLevel = settings.immersionLevel,
            particlesEnabled = settings.particleEnabled
        )

        Column(modifier = Modifier.fillMaxSize()) {
            TopNavBar(title = "Canvas 批量签到", onBack = onBack)

            LazyColumn(
                modifier = Modifier.weight(1f),
                contentPadding = PaddingValues(start = 16.dp, end = 16.dp, top = 6.dp, bottom = 20.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                // 1. 顶部液态玻璃同济蓝操作英雄卡
                item {
                    LiquidGlassCard(radius = 22.dp, contentPadding = PaddingValues(14.dp), variant = GlassVariant.HERO) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(10.dp),
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Box(
                                modifier = Modifier
                                    .size(42.dp)
                                    .clip(RoundedCornerShape(13.dp))
                                    .background(colors.cardBg),
                                contentAlignment = Alignment.Center
                            ) {
                                Icon(Icons.Rounded.GridView, contentDescription = null, tint = colors.accent, modifier = Modifier.size(24.dp))
                            }
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                Text(
                                    text = "已选 $selectedCount / ${accounts.size} 个签到账号",
                                    fontSize = 15.5.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = Color.White
                                )
                                Text(
                                    text = "支持网页登录一键提取 Cookie、BatchTJ JSON 批量导入导出",
                                    fontSize = 11.5.sp,
                                    lineHeight = 16.sp,
                                    color = Color(0xE6FFFFFF)
                                )
                            }
                        }

                        Spacer(Modifier.height(12.dp))
                        Row(
                            horizontalArrangement = Arrangement.spacedBy(7.dp),
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            GlassActionPill(
                                label = "网页登录抓取",
                                icon = Icons.Rounded.Person,
                                tint = if (colors.isDark) Color.White else colors.accent,
                                bgColor = if (colors.isDark) Color(0xFF2563EB) else Color(0xF5FFFFFF),
                                borderColor = Color.Transparent,
                                height = 35.dp,
                                modifier = Modifier.weight(1.25f)
                            ) {
                                onOpenWebLogin("登录获取 Canvas Cookie", CANVAS_LOGIN_PROBE_URL)
                            }
                            GlassActionPill(
                                label = "粘贴导入",
                                icon = Icons.Rounded.CloudDownload,
                                tint = Color.White,
                                bgColor = if (colors.isDark) Color(0x2E60A5FA) else Color(0x36FFFFFF),
                                borderColor = Color(0x45FFFFFF),
                                height = 35.dp,
                                modifier = Modifier.weight(1f)
                            ) {
                                showImportSheet = true
                            }
                            GlassActionPill(
                                label = "手动添加",
                                icon = Icons.Rounded.Add,
                                tint = Color.White,
                                bgColor = if (colors.isDark) Color(0x2E60A5FA) else Color(0x36FFFFFF),
                                borderColor = Color(0x45FFFFFF),
                                height = 35.dp,
                                modifier = Modifier.weight(1f)
                            ) {
                                editingAccount = null
                                showAddSheet = true
                            }
                        }
                    }
                }

                // 2. 分组筛选条（当存在多个分组时展示）
                if (groupOptions.size > 2) {
                    item {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .horizontalScroll(rememberScrollState()),
                            horizontalArrangement = Arrangement.spacedBy(7.dp)
                        ) {
                            groupOptions.forEach { grp ->
                                val active = activeGroup == grp
                                Text(
                                    text = grp,
                                    fontSize = 12.sp,
                                    fontWeight = if (active) FontWeight.Bold else FontWeight.Medium,
                                    color = if (active) Color.White else colors.textPrimary,
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(999.dp))
                                        .background(if (active) colors.accentSolid else if (colors.isDark) Color(0x4214223B) else Color(0xB8FFFFFF))
                                        .clickable { activeGroup = grp }
                                        .padding(horizontal = 12.dp, vertical = 6.dp)
                                )
                            }
                        }
                    }
                }

                // 3. 快捷管理条（全选 / 全不选 / 全检 / 导出 / 历史）
                item {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .horizontalScroll(rememberScrollState()),
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        GlassActionPill(label = "全选", icon = Icons.Rounded.Check, height = 32.dp) {
                            vm.setAllCanvasSelected(true)
                        }
                        GlassActionPill(
                            label = "全不选",
                            icon = Icons.Rounded.Close,
                            tint = colors.textSecondary,
                            height = 32.dp
                        ) {
                            vm.setAllCanvasSelected(false)
                        }
                        GlassActionPill(
                            label = if (batchVerifying) "校验中..." else "全检",
                            icon = Icons.Rounded.Refresh,
                            height = 32.dp
                        ) {
                            verifyAll()
                        }
                        GlassActionPill(
                            label = "导出",
                            icon = Icons.Rounded.Description,
                            tint = colors.textPrimary,
                            height = 32.dp
                        ) {
                            if (accounts.isEmpty()) {
                                Toast.makeText(context, "当前没有可导出的账号", Toast.LENGTH_SHORT).show()
                            } else {
                                val json = exportBatchTjJson(accounts)
                                val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                                cm.setPrimaryClip(ClipData.newPlainText("BatchTJ", json))
                                Toast.makeText(context, "已复制 ${accounts.size} 个账号的 BatchTJ JSON", Toast.LENGTH_SHORT).show()
                            }
                        }
                        GlassActionPill(label = "历史", icon = Icons.Rounded.History, height = 32.dp) {
                            showHistorySheet = true
                        }
                    }
                }

                // 4. 本地硬件加密账号池卡片
                item {
                    LiquidGlassCard(radius = 22.dp, contentPadding = PaddingValues(16.dp)) {
                        SectionHeader(
                            title = "本地硬件加密账号池",
                            badge = "Keystore",
                            icon = Icons.Rounded.Lock
                        )
                        if (visibleAccounts.isEmpty()) {
                            EmptyMascotView("还没有 Canvas 账号，点击上方「网页登录抓取」或「粘贴导入」即可开始使用~")
                        } else {
                            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                                visibleAccounts.forEach { acc ->
                                    val badge = verifyBadges[acc.id]
                                    Column(
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .clip(RoundedCornerShape(15.dp))
                                            .background(if (colors.isDark) Color(0x401A263C) else Color(0xB8FFFFFF))
                                            .border(0.6.dp, if (colors.isDark) Color(0x2CB8D8FF) else Color(0xDDFFFFFF), RoundedCornerShape(15.dp))
                                            .padding(12.dp),
                                        verticalArrangement = Arrangement.spacedBy(8.dp)
                                    ) {
                                        Row(verticalAlignment = Alignment.CenterVertically) {
                                            Checkbox(
                                                checked = acc.selected,
                                                onCheckedChange = { vm.toggleCanvasAccountSelected(acc.id) },
                                                colors = CheckboxDefaults.colors(checkedColor = colors.accentSolid)
                                            )
                                            Column(
                                                modifier = Modifier
                                                    .weight(1f)
                                                    .clickable {
                                                        editingAccount = acc
                                                        showAddSheet = true
                                                    },
                                                verticalArrangement = Arrangement.spacedBy(3.dp)
                                            ) {
                                                Row(
                                                    verticalAlignment = Alignment.CenterVertically,
                                                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                                                ) {
                                                    Text(
                                                        text = acc.displayName,
                                                        fontSize = 15.sp,
                                                        fontWeight = FontWeight.Bold,
                                                        color = colors.textPrimary,
                                                        maxLines = 1,
                                                        overflow = TextOverflow.Ellipsis,
                                                        modifier = Modifier.weight(1f, fill = false)
                                                    )
                                                    if (acc.pinned) {
                                                        Text(
                                                            text = "置顶",
                                                            fontSize = 10.sp,
                                                            fontWeight = FontWeight.SemiBold,
                                                            color = colors.accent,
                                                            modifier = Modifier
                                                                .clip(RoundedCornerShape(6.dp))
                                                                .background(colors.accentSoft)
                                                                .padding(horizontal = 6.dp, vertical = 1.dp)
                                                        )
                                                    }
                                                    Text(
                                                        text = acc.groupName.ifBlank { "默认分组" },
                                                        fontSize = 10.5.sp,
                                                        color = colors.textSecondary,
                                                        modifier = Modifier
                                                            .clip(RoundedCornerShape(6.dp))
                                                            .background(colors.cardBg)
                                                            .padding(horizontal = 6.dp, vertical = 1.dp)
                                                    )
                                                    if (badge != null) {
                                                        val isOk = badge == "有效"
                                                        Text(
                                                            text = badge,
                                                            fontSize = 10.sp,
                                                            fontWeight = FontWeight.Bold,
                                                            color = if (isOk) colors.success else colors.danger,
                                                            modifier = Modifier
                                                                .clip(RoundedCornerShape(6.dp))
                                                                .background(if (isOk) colors.successSoft else colors.dangerSoft)
                                                                .padding(horizontal = 6.dp, vertical = 1.dp)
                                                        )
                                                    }
                                                }
                                                Text(
                                                    text = acc.accessToken.take(34) + "...",
                                                    fontSize = 11.sp,
                                                    color = colors.textSecondary,
                                                    maxLines = 1,
                                                    overflow = TextOverflow.Ellipsis
                                                )
                                            }
                                        }

                                        Row(
                                            modifier = Modifier.fillMaxWidth(),
                                            horizontalArrangement = Arrangement.spacedBy(6.dp),
                                            verticalAlignment = Alignment.CenterVertically
                                        ) {
                                            GlassActionPill(
                                                label = if (verifyingId == acc.id) "校验中" else "验活",
                                                icon = Icons.Rounded.Check,
                                                tint = colors.accent,
                                                bgColor = colors.accentSoft,
                                                borderColor = Color.Transparent,
                                                height = 30.dp
                                            ) {
                                                verifySingle(acc)
                                            }
                                            GlassActionPill(
                                                label = if (acc.pinned) "已置顶" else "置顶",
                                                icon = Icons.Rounded.PushPin,
                                                tint = if (acc.pinned) colors.accent else colors.textPrimary,
                                                bgColor = colors.cardBg,
                                                height = 30.dp
                                            ) {
                                                vm.toggleCanvasAccountPinned(acc.id)
                                            }
                                            GlassActionPill(
                                                label = "编辑",
                                                icon = Icons.Rounded.Edit,
                                                tint = colors.textPrimary,
                                                bgColor = colors.cardBg,
                                                height = 30.dp
                                            ) {
                                                editingAccount = acc
                                                showAddSheet = true
                                            }
                                            Spacer(Modifier.weight(1f))
                                            GlassActionPill(
                                                icon = Icons.Rounded.Delete,
                                                tint = colors.danger,
                                                bgColor = colors.dangerSoft,
                                                borderColor = Color.Transparent,
                                                height = 30.dp
                                            ) {
                                                vm.deleteCanvasAccount(acc.id)
                                                Toast.makeText(context, "已移除账号与加密凭据", Toast.LENGTH_SHORT).show()
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // 5. 底部液态玻璃扫码主按钮栏
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .background(if (colors.isDark) Color(0xCC131D30) else Color(0xD9FFFFFF))
            ) {
                HorizontalDivider(color = if (colors.isDark) Color(0x2EB8D8FF) else Color(0xDDFFFFFF))
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .navigationBarsPadding()
                        .padding(horizontal = 16.dp, vertical = 10.dp)
                ) {
                    Button(
                        onClick = {
                            if (selectedCount == 0) {
                                Toast.makeText(context, "请先勾选至少一个账号", Toast.LENGTH_SHORT).show()
                            } else {
                                onStartScan()
                            }
                        },
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(48.dp)
                            .shadow(8.dp, RoundedCornerShape(16.dp), ambientColor = colors.accent.copy(alpha = 0.25f)),
                        shape = RoundedCornerShape(16.dp),
                        colors = ButtonDefaults.buttonColors(containerColor = colors.accentSolid)
                    ) {
                        Icon(Icons.Rounded.QrCodeScanner, null, tint = Color.White, modifier = Modifier.size(19.dp))
                        Spacer(Modifier.width(8.dp))
                        Text("前往扫码签到（已选 $selectedCount 个）", fontSize = 15.sp, fontWeight = FontWeight.Bold, color = Color.White)
                    }
                }
            }
        }
    }

    // 手动添加 / 编辑账号底部弹窗
    if (showAddSheet) {
        val target = editingAccount
        var name by remember(target) { mutableStateOf(target?.displayName ?: "") }
        var group by remember(target) { mutableStateOf(target?.groupName ?: if (activeGroup == "全部") "默认分组" else activeGroup) }
        var cookie by remember(target) { mutableStateOf(target?.accessToken ?: "") }

        ModalBottomSheet(
            onDismissRequest = { showAddSheet = false },
            containerColor = colors.cardBg
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .imePadding()
                    .padding(horizontal = 20.dp, vertical = 6.dp),
                verticalArrangement = Arrangement.spacedBy(11.dp)
            ) {
                SheetHeaderBar(
                    title = if (target != null) "编辑 Canvas 账号" else "手动添加 Canvas 账号",
                    onClose = { showAddSheet = false }
                )
                Text(
                    "令牌通过 Android Keystore（AES-256-GCM）硬件安全库加密保存，绝不明文落盘。",
                    fontSize = 12.sp,
                    color = colors.textSecondary
                )
                OutlinedTextField(
                    value = name,
                    onValueChange = { name = it },
                    label = { Text("备注名称（如 张三 / 我的主号）") },
                    singleLine = true,
                    shape = RoundedCornerShape(12.dp),
                    modifier = Modifier.fillMaxWidth()
                )
                OutlinedTextField(
                    value = group,
                    onValueChange = { group = it },
                    label = { Text("分组名称（如 默认分组 / 高数班）") },
                    singleLine = true,
                    shape = RoundedCornerShape(12.dp),
                    modifier = Modifier.fillMaxWidth()
                )
                OutlinedTextField(
                    value = cookie,
                    onValueChange = { cookie = it },
                    label = { Text("_canvas_middle_session=... 或完整 Cookie") },
                    maxLines = 4,
                    shape = RoundedCornerShape(12.dp),
                    modifier = Modifier.fillMaxWidth()
                )
                Button(
                    onClick = {
                        val norm = normalizeCanvasCookie(cookie)
                        if (norm.isBlank()) {
                            Toast.makeText(context, "请粘贴有效的 _canvas_middle_session Cookie", Toast.LENGTH_SHORT).show()
                            return@Button
                        }
                        vm.upsertCanvasAccount(
                            CanvasAccount(
                                id = target?.id ?: java.util.UUID.randomUUID().toString(),
                                displayName = name.trim().ifBlank { "账号 ${accounts.size + 1}" },
                                accessToken = norm,
                                selected = target?.selected ?: true,
                                pinned = target?.pinned ?: false,
                                groupName = group.trim().ifBlank { "默认分组" }
                            )
                        )
                        showAddSheet = false
                        Toast.makeText(context, if (target != null) "已更新账号信息" else "已安全入库", Toast.LENGTH_SHORT).show()
                    },
                    modifier = Modifier.fillMaxWidth().height(46.dp),
                    shape = RoundedCornerShape(14.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = colors.accentSolid)
                ) {
                    Text(if (target != null) "保存修改" else "加密保存", color = Color.White, fontWeight = FontWeight.Bold)
                }
                Spacer(Modifier.height(14.dp))
            }
        }
    }

    // 粘贴导入 BatchTJ JSON 底部弹窗
    if (showImportSheet) {
        var importRaw by remember { mutableStateOf("") }
        LaunchedEffect(Unit) {
            val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
            val clip = cm.primaryClip?.getItemAt(0)?.coerceToText(context)?.toString().orEmpty()
            if (clip.contains("accessToken") || clip.contains("_canvas_middle_session")) {
                importRaw = clip
            }
        }
        ModalBottomSheet(
            onDismissRequest = { showImportSheet = false },
            containerColor = colors.cardBg
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .imePadding()
                    .padding(horizontal = 20.dp, vertical = 6.dp),
                verticalArrangement = Arrangement.spacedBy(11.dp)
            ) {
                SheetHeaderBar(title = "粘贴导入 BatchTJ JSON", onClose = { showImportSheet = false })
                Text(
                    "100% 兼容 BatchTJ、同济绳网鸿蒙版、BatchTJ Web 导出的 {\"users\":[...]} 格式，自动按 Token 去重。",
                    fontSize = 12.sp,
                    color = colors.textSecondary
                )
                OutlinedTextField(
                    value = importRaw,
                    onValueChange = { importRaw = it },
                    placeholder = { Text("在此粘贴 {\"users\":[{\"displayName\":\"...\",\"accessToken\":\"...\"}]}") },
                    minLines = 4,
                    maxLines = 6,
                    shape = RoundedCornerShape(12.dp),
                    modifier = Modifier.fillMaxWidth()
                )
                Button(
                    onClick = {
                        val added = vm.importBatchTjFromText(importRaw)
                        showImportSheet = false
                        Toast.makeText(
                            context,
                            if (added > 0) "成功导入 $added 个新账号" else "未识别到新账号或账号均已存在",
                            Toast.LENGTH_SHORT
                        ).show()
                    },
                    modifier = Modifier.fillMaxWidth().height(46.dp),
                    shape = RoundedCornerShape(14.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = colors.accentSolid)
                ) {
                    Text("解析并加密导入", color = Color.White, fontWeight = FontWeight.Bold)
                }
                Spacer(Modifier.height(14.dp))
            }
        }
    }

    // 历史记录弹窗
    if (showHistorySheet) {
        val fmt = remember { SimpleDateFormat("MM-dd HH:mm", Locale.CHINA) }
        ModalBottomSheet(onDismissRequest = { showHistorySheet = false }, containerColor = colors.cardBg) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .padding(horizontal = 18.dp, vertical = 6.dp)
            ) {
                SheetHeaderBar(
                    title = "最近签到记录",
                    actionLabel = if (history.isNotEmpty()) "清空" else "",
                    actionDanger = true,
                    onAction = {
                        vm.clearCanvasHistory()
                        Toast.makeText(context, "已清空记录", Toast.LENGTH_SHORT).show()
                    },
                    onClose = { showHistorySheet = false }
                )
                if (history.isEmpty()) {
                    EmptyMascotView("还没有签到记录，扫码点名后会自动保存在这里~")
                } else {
                    LazyColumn(
                        contentPadding = PaddingValues(vertical = 8.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp),
                        modifier = Modifier.height(360.dp)
                    ) {
                        items(history, key = { it.id }) { rec ->
                            Column(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(12.dp))
                                    .background(colors.innerBg)
                                    .padding(12.dp),
                                verticalArrangement = Arrangement.spacedBy(4.dp)
                            ) {
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    Text(
                                        "${rec.successCount}/${rec.totalCount} 成功",
                                        fontSize = 14.sp,
                                        fontWeight = FontWeight.Bold,
                                        color = if (rec.successCount == rec.totalCount) colors.success else colors.warning,
                                        modifier = Modifier.weight(1f)
                                    )
                                    Text(fmt.format(Date(rec.timestampMs)), fontSize = 11.5.sp, color = colors.textSecondary)
                                }
                                Text(rec.summary, fontSize = 12.sp, color = colors.textPrimary)
                            }
                        }
                    }
                }
                Spacer(Modifier.height(12.dp))
            }
        }
    }
}

@androidx.annotation.OptIn(androidx.camera.core.ExperimentalGetImage::class)
@Composable
fun CanvasBatchSignScreen(
    vm: AppStateViewModel,
    onBack: () -> Unit
) {
    val context = LocalContext.current
    val lifecycleOwner = LocalLifecycleOwner.current
    val colors = LocalTongjiColors.current
    val scope = rememberCoroutineScope()
    val settings by vm.settings.collectAsState()
    val accounts by vm.canvasAccounts.collectAsState()
    val selectedAccounts = remember(accounts) { accounts.filter { it.selected } }

    var hasCameraPerm by remember { mutableStateOf(false) }
    var scanning by remember { mutableStateOf(true) }
    var scannedUrl by remember { mutableStateOf("") }
    var manualUrl by remember { mutableStateOf("") }
    var isSigning by remember { mutableStateOf(false) }
    var results by remember { mutableStateOf<List<CanvasSignResult>>(emptyList()) }

    val cameraPermLauncher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        hasCameraPerm = granted
    }

    LaunchedEffect(Unit) {
        cameraPermLauncher.launch(Manifest.permission.CAMERA)
    }

    fun executeBatchSign(url: String, targets: List<CanvasAccount>) {
        if (!validateCanvasQrUrl(url)) {
            Toast.makeText(context, "非有效的同济 Canvas 课堂签到二维码", Toast.LENGTH_SHORT).show()
            return
        }
        scannedUrl = url
        scanning = false
        isSigning = true
        scope.launch {
            val batch = CanvasBatchClient.signBatch(targets, url)
            val merged = if (results.isEmpty() || targets.size == selectedAccounts.size) {
                batch
            } else {
                val map = batch.associateBy { it.accountId }
                results.map { map[it.accountId] ?: it }
            }
            results = merged
            isSigning = false
            val okCount = merged.count { it.status.isPositive }
            val detailSummary = merged.joinToString("、") { "${it.displayName}:${it.status.label}" }
            vm.addCanvasHistory(
                CanvasHistoryRecord(
                    qrUrl = url,
                    successCount = okCount,
                    totalCount = merged.size,
                    summary = detailSummary
                )
            )
        }
    }

    val galleryPicker = rememberLauncherForActivityResult(ActivityResultContracts.GetContent()) { uri ->
        if (uri != null) {
            runCatching {
                val img = InputImage.fromFilePath(context, uri)
                BarcodeScanning.getClient().process(img).addOnSuccessListener { barcodes ->
                    val hit = barcodes.firstOrNull { !it.rawValue.isNullOrBlank() }?.rawValue
                    if (hit != null) {
                        executeBatchSign(hit, selectedAccounts)
                    } else {
                        Toast.makeText(context, "图片中未识别到二维码", Toast.LENGTH_SHORT).show()
                    }
                }
            }
        }
    }

    val okCount = results.count { it.status.isPositive }
    val failedAccounts = remember(results, selectedAccounts) {
        val failedIds = results.filterNot { it.status.isPositive }.map { it.accountId }.toSet()
        selectedAccounts.filter { it.id in failedIds }
    }

    Box(modifier = Modifier.fillMaxSize()) {
        ImmersiveAtmosphere(
            immersionLevel = settings.immersionLevel,
            particlesEnabled = settings.particleEnabled
        )

        Column(
            modifier = Modifier
                .fillMaxSize()
                .navigationBarsPadding()
                .imePadding()
        ) {
            TopNavBar(title = "扫码批量签到", subtitle = "已选 ${selectedAccounts.size} 个账号 · 无状态并发", onBack = onBack) {
                NavActionButton(Icons.Rounded.PhotoLibrary, "相册识码", colors.accent) {
                    galleryPicker.launch("image/*")
                }
            }

            if (scanning) {
                Column(
                    modifier = Modifier
                        .fillMaxSize()
                        .padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    if (hasCameraPerm) {
                        Box(
                            modifier = Modifier
                                .fillMaxWidth()
                                .weight(1f)
                                .clip(RoundedCornerShape(24.dp))
                                .border(1.5.dp, colors.accent.copy(alpha = 0.6f), RoundedCornerShape(24.dp))
                        ) {
                            AndroidView(
                                factory = { ctx ->
                                    val previewView = PreviewView(ctx)
                                    val cameraProviderFuture = ProcessCameraProvider.getInstance(ctx)
                                    val executor = Executors.newSingleThreadExecutor()
                                    val scanner = BarcodeScanning.getClient()

                                    cameraProviderFuture.addListener({
                                        val cameraProvider = cameraProviderFuture.get()
                                        val preview = Preview.Builder().build().also {
                                            it.surfaceProvider = previewView.surfaceProvider
                                        }
                                        val analysis = ImageAnalysis.Builder()
                                            .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                                            .build()
                                        analysis.setAnalyzer(executor) { imageProxy ->
                                            val mediaImage = imageProxy.image
                                            if (mediaImage != null && scanning) {
                                                val inputImage = InputImage.fromMediaImage(mediaImage, imageProxy.imageInfo.rotationDegrees)
                                                scanner.process(inputImage)
                                                    .addOnSuccessListener { codes ->
                                                        val raw = codes.firstOrNull { !it.rawValue.isNullOrBlank() }?.rawValue
                                                        if (raw != null && scanning && validateCanvasQrUrl(raw)) {
                                                            executeBatchSign(raw, selectedAccounts)
                                                        }
                                                    }
                                                    .addOnCompleteListener { imageProxy.close() }
                                            } else {
                                                imageProxy.close()
                                            }
                                        }
                                        runCatching {
                                            cameraProvider.unbindAll()
                                            cameraProvider.bindToLifecycle(lifecycleOwner, CameraSelector.DEFAULT_BACK_CAMERA, preview, analysis)
                                        }
                                    }, ContextCompat.getMainExecutor(ctx))
                                    previewView
                                },
                                modifier = Modifier.fillMaxSize()
                            )
                            ScannerViewfinderOverlay(accentColor = colors.accent)
                            Text(
                                text = "对准同济 Canvas 课堂实时签到二维码",
                                fontSize = 12.sp,
                                fontWeight = FontWeight.Medium,
                                color = Color.White,
                                modifier = Modifier
                                    .align(Alignment.BottomCenter)
                                    .padding(bottom = 18.dp)
                                    .clip(RoundedCornerShape(999.dp))
                                    .background(Color.Black.copy(alpha = 0.56f))
                                    .padding(horizontal = 14.dp, vertical = 6.dp)
                            )
                        }
                    } else {
                        LiquidGlassCard {
                            Text(
                                "未获得相机权限，可点击右上角「相册识码」或在下方粘贴签到链接。",
                                fontSize = 13.sp,
                                color = colors.textSecondary
                            )
                        }
                    }

                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                        OutlinedTextField(
                            value = manualUrl,
                            onValueChange = { manualUrl = it },
                            placeholder = { Text("或粘贴 Canvas 签到二维码链接", fontSize = 12.sp) },
                            singleLine = true,
                            shape = RoundedCornerShape(14.dp),
                            modifier = Modifier.weight(1f)
                        )
                        Button(
                            onClick = { executeBatchSign(manualUrl, selectedAccounts) },
                            shape = RoundedCornerShape(14.dp),
                            colors = ButtonDefaults.buttonColors(containerColor = colors.accentSolid),
                            modifier = Modifier.height(52.dp)
                        ) {
                            Text("签到", color = Color.White, fontWeight = FontWeight.Bold)
                        }
                    }
                }
            } else {
                Column(
                    modifier = Modifier
                        .fillMaxSize()
                        .padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    LiquidGlassCard {
                        Text(
                            if (isSigning) "正在并发为 ${selectedAccounts.size} 个账号签到（含 404 自动重试）..."
                            else "批量签到完成：成功 $okCount / 共 ${results.size}",
                            fontSize = 16.sp,
                            fontWeight = FontWeight.Bold,
                            color = colors.textPrimary
                        )
                        Spacer(Modifier.height(10.dp))
                        if (isSigning) {
                            LinearProgressIndicator(
                                modifier = Modifier.fillMaxWidth().height(6.dp).clip(RoundedCornerShape(3.dp)),
                                color = colors.accent,
                                trackColor = colors.border
                            )
                        } else if (results.isNotEmpty()) {
                            LinearProgressIndicator(
                                progress = { okCount.toFloat() / results.size.toFloat() },
                                modifier = Modifier.fillMaxWidth().height(7.dp).clip(RoundedCornerShape(4.dp)),
                                color = colors.success,
                                trackColor = colors.danger.copy(alpha = 0.22f),
                                gapSize = 0.dp,
                                drawStopIndicator = {}
                            )
                        }
                    }

                    LazyColumn(
                        modifier = Modifier.weight(1f),
                        verticalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        items(results, key = { it.accountId }) { r ->
                            LiquidGlassCard(radius = 18.dp, contentPadding = PaddingValues(14.dp)) {
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text(r.displayName, fontSize = 15.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary)
                                        Text(r.detail, fontSize = 12.sp, color = colors.textSecondary)
                                    }
                                    Spacer(Modifier.width(8.dp))
                                    Text(
                                        text = r.status.label,
                                        fontSize = 11.5.sp,
                                        fontWeight = FontWeight.Bold,
                                        color = if (r.status.isPositive) colors.success else colors.danger,
                                        modifier = Modifier
                                            .clip(RoundedCornerShape(8.dp))
                                            .background(if (r.status.isPositive) colors.successSoft else colors.dangerSoft)
                                            .padding(horizontal = 8.dp, vertical = 3.dp)
                                    )
                                }
                            }
                        }
                    }

                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        OutlinedButton(
                            onClick = {
                                results = emptyList()
                                scanning = true
                            },
                            shape = RoundedCornerShape(16.dp),
                            border = BorderStroke(1.dp, colors.border),
                            modifier = Modifier.weight(1f).height(46.dp)
                        ) { Text("重新扫码", fontWeight = FontWeight.SemiBold) }

                        if (failedAccounts.isNotEmpty()) {
                            Button(
                                onClick = { executeBatchSign(scannedUrl, failedAccounts) },
                                shape = RoundedCornerShape(16.dp),
                                colors = ButtonDefaults.buttonColors(containerColor = colors.accentSolid),
                                modifier = Modifier.weight(1f).height(46.dp)
                            ) {
                                Icon(Icons.Rounded.Refresh, null, modifier = Modifier.size(16.dp), tint = Color.White)
                                Spacer(Modifier.width(4.dp))
                                Text("补签失败 (${failedAccounts.size})", color = Color.White, fontWeight = FontWeight.SemiBold)
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun ScannerViewfinderOverlay(accentColor: Color) {
    Canvas(modifier = Modifier.fillMaxSize()) {
        val boxSize = size.minDimension * 0.62f
        val left = (size.width - boxSize) / 2f
        val top = (size.height - boxSize) / 2f
        val right = left + boxSize
        val bottom = top + boxSize
        val corner = 26.dp.toPx()
        val stroke = 3.5.dp.toPx()

        drawLine(accentColor, Offset(left, top), Offset(left + corner, top), stroke, androidx.compose.ui.graphics.StrokeCap.Round)
        drawLine(accentColor, Offset(left, top), Offset(left, top + corner), stroke, androidx.compose.ui.graphics.StrokeCap.Round)
        drawLine(accentColor, Offset(right, top), Offset(right - corner, top), stroke, androidx.compose.ui.graphics.StrokeCap.Round)
        drawLine(accentColor, Offset(right, top), Offset(right, top + corner), stroke, androidx.compose.ui.graphics.StrokeCap.Round)
        drawLine(accentColor, Offset(left, bottom), Offset(left + corner, bottom), stroke, androidx.compose.ui.graphics.StrokeCap.Round)
        drawLine(accentColor, Offset(left, bottom), Offset(left, bottom - corner), stroke, androidx.compose.ui.graphics.StrokeCap.Round)
        drawLine(accentColor, Offset(right, bottom), Offset(right - corner, bottom), stroke, androidx.compose.ui.graphics.StrokeCap.Round)
        drawLine(accentColor, Offset(right, bottom), Offset(right, bottom - corner), stroke, androidx.compose.ui.graphics.StrokeCap.Round)
    }
}
