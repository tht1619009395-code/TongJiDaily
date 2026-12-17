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
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.ContentPaste
import androidx.compose.material.icons.rounded.Delete
import androidx.compose.material.icons.rounded.History
import androidx.compose.material.icons.rounded.PhotoLibrary
import androidx.compose.material.icons.rounded.PushPin
import androidx.compose.material.icons.rounded.QrCodeScanner
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.VerifiedUser
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Checkbox
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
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
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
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
import com.tongji.daily.core.CanvasAccount
import com.tongji.daily.core.CanvasBatchClient
import com.tongji.daily.core.CanvasHistoryRecord
import com.tongji.daily.core.CanvasSignResult
import com.tongji.daily.core.exportBatchTjJson
import com.tongji.daily.core.normalizeCanvasCookie
import com.tongji.daily.core.validateCanvasQrUrl
import com.tongji.daily.data.AppStateViewModel
import com.tongji.daily.ui.components.EmptyMascotView
import com.tongji.daily.ui.components.NavActionButton
import com.tongji.daily.ui.components.TongjiCard
import com.tongji.daily.ui.components.TopNavBar
import com.tongji.daily.ui.theme.LocalTongjiColors
import kotlinx.coroutines.launch
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.concurrent.Executors

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun CanvasHomeScreen(
    vm: AppStateViewModel,
    onBack: () -> Unit,
    onStartScan: () -> Unit
) {
    val context = LocalContext.current
    val colors = LocalTongjiColors.current
    val scope = rememberCoroutineScope()
    val accounts by vm.canvasAccounts.collectAsState()
    val history by vm.canvasHistory.collectAsState()
    var showAddDialog by remember { mutableStateOf(false) }
    var showHistorySheet by remember { mutableStateOf(false) }

    val selectedCount = accounts.count { it.selected }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.pageBg)
            .navigationBarsPadding()
    ) {
        TopNavBar(
            title = "Canvas 课堂签到",
            subtitle = "已选 $selectedCount / 共 ${accounts.size} 个账号",
            onBack = onBack
        ) {
            NavActionButton(Icons.Rounded.ContentPaste, "剪贴板导入", colors.accent) {
                val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                val text = cm.primaryClip?.getItemAt(0)?.coerceToText(context)?.toString().orEmpty()
                val added = vm.importBatchTjFromText(text)
                Toast.makeText(
                    context,
                    if (added > 0) "已从剪贴板导入 $added 个账号" else "剪贴板未识别到有效 BatchTJ JSON 或 Cookie",
                    Toast.LENGTH_SHORT
                ).show()
            }
            NavActionButton(Icons.Rounded.ContentCopy, "导出", colors.textPrimary) {
                val json = exportBatchTjJson(accounts)
                val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                cm.setPrimaryClip(ClipData.newPlainText("BatchTJ", json))
                Toast.makeText(context, "已导出 ${accounts.size} 个账号至剪贴板", Toast.LENGTH_SHORT).show()
            }
            NavActionButton(Icons.Rounded.History, "签到记录", colors.textPrimary) {
                showHistorySheet = true
            }
            NavActionButton(Icons.Rounded.Add, "手动添加", colors.accent) {
                showAddDialog = true
            }
        }

        // 全选 / 取消全选栏
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp, vertical = 4.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            OutlinedButton(
                onClick = { vm.setAllCanvasSelected(true) },
                shape = RoundedCornerShape(999.dp),
                contentPadding = PaddingValues(horizontal = 14.dp, vertical = 6.dp),
                modifier = Modifier.height(34.dp)
            ) {
                Text("全选", fontSize = 12.sp, fontWeight = FontWeight.Medium)
            }
            OutlinedButton(
                onClick = { vm.setAllCanvasSelected(false) },
                shape = RoundedCornerShape(999.dp),
                contentPadding = PaddingValues(horizontal = 14.dp, vertical = 6.dp),
                modifier = Modifier.height(34.dp)
            ) {
                Text("取消全选", fontSize = 12.sp, fontWeight = FontWeight.Medium)
            }
            Spacer(Modifier.weight(1f))
            if (history.isNotEmpty()) {
                Text(
                    text = "最近：${history.first().summary}",
                    fontSize = 11.5.sp,
                    color = colors.textSecondary,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            }
        }

        if (accounts.isEmpty()) {
            Box(Modifier.weight(1f).fillMaxWidth(), contentAlignment = Alignment.Center) {
                EmptyMascotView("暂无签到账号\n点击右上角粘贴图标，可一键导入 BatchTJ JSON！")
            }
        } else {
            LazyColumn(
                modifier = Modifier.weight(1f),
                contentPadding = PaddingValues(16.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                items(accounts, key = { it.id }) { acc ->
                    TongjiCard(contentPadding = PaddingValues(12.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Checkbox(
                                checked = acc.selected,
                                onCheckedChange = { vm.toggleCanvasAccountSelected(acc.id) }
                            )
                            Column(modifier = Modifier.weight(1f)) {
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
                                            fontWeight = FontWeight.Bold,
                                            color = colors.accent,
                                            modifier = Modifier
                                                .clip(RoundedCornerShape(6.dp))
                                                .background(colors.accentSoft)
                                                .padding(horizontal = 6.dp, vertical = 1.dp)
                                        )
                                    }
                                }
                                Text(
                                    text = acc.accessToken.take(28) + "…",
                                    fontSize = 11.sp,
                                    color = colors.textSecondary,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                            }
                        }
                        Spacer(Modifier.height(8.dp))
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(start = 10.dp),
                            horizontalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            CanvasActionPill(
                                icon = Icons.Rounded.VerifiedUser,
                                label = "校验有效",
                                tint = colors.success,
                                bg = colors.successSoft
                            ) {
                                scope.launch {
                                    val (ok, msg) = CanvasBatchClient.verifyCookie(acc.accessToken)
                                    Toast.makeText(context, if (ok) "有效：$msg" else msg, Toast.LENGTH_SHORT).show()
                                }
                            }
                            CanvasActionPill(
                                icon = Icons.Rounded.PushPin,
                                label = if (acc.pinned) "取消置顶" else "置顶",
                                tint = if (acc.pinned) colors.accent else colors.textSecondary,
                                bg = if (acc.pinned) colors.accentSoft else colors.innerBg
                            ) {
                                vm.toggleCanvasAccountPinned(acc.id)
                            }
                            Spacer(Modifier.weight(1f))
                            CanvasActionPill(
                                icon = Icons.Rounded.Delete,
                                label = "删除",
                                tint = colors.danger,
                                bg = colors.dangerSoft
                            ) {
                                vm.deleteCanvasAccount(acc.id)
                            }
                        }
                    }
                }
            }
        }

        // 底部一键扫码签到栏
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .background(colors.cardBg)
        ) {
            HorizontalDivider(color = colors.border)
            Box(modifier = Modifier.fillMaxWidth().padding(16.dp)) {
                Button(
                    onClick = onStartScan,
                    enabled = selectedCount > 0,
                    modifier = Modifier.fillMaxWidth().height(48.dp),
                    shape = RoundedCornerShape(999.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = colors.accent)
                ) {
                    Icon(Icons.Rounded.QrCodeScanner, null, tint = Color.White, modifier = Modifier.size(18.dp))
                    Spacer(Modifier.width(8.dp))
                    Text("一键扫码批量签到 ($selectedCount)", fontSize = 15.sp, fontWeight = FontWeight.Bold, color = Color.White)
                }
            }
        }
    }

    if (showHistorySheet) {
        val fmt = remember { SimpleDateFormat("MM-dd HH:mm", Locale.CHINA) }
        ModalBottomSheet(onDismissRequest = { showHistorySheet = false }, containerColor = colors.cardBg) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .padding(horizontal = 16.dp, vertical = 6.dp)
            ) {
                Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Text("批量签到历史", fontSize = 18.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary, modifier = Modifier.weight(1f))
                    if (history.isNotEmpty()) {
                        TextButton(onClick = { vm.clearCanvasHistory() }) {
                            Text("清空", color = colors.danger)
                        }
                    }
                }
                if (history.isEmpty()) {
                    EmptyMascotView("暂无签到记录")
                } else {
                    LazyColumn(
                        contentPadding = PaddingValues(vertical = 8.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp),
                        modifier = Modifier.height(340.dp)
                    ) {
                        items(history, key = { it.id }) { rec ->
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(12.dp))
                                    .background(colors.innerBg)
                                    .border(0.6.dp, colors.border, RoundedCornerShape(12.dp))
                                    .padding(12.dp),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(rec.summary, fontSize = 14.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary)
                                    Text(
                                        fmt.format(Date(rec.timestampMs)),
                                        fontSize = 11.5.sp,
                                        color = colors.textSecondary
                                    )
                                }
                                Text(
                                    "${rec.successCount}/${rec.totalCount}",
                                    fontSize = 13.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = if (rec.successCount == rec.totalCount) colors.success else colors.warning
                                )
                            }
                        }
                    }
                }
                Spacer(Modifier.height(12.dp))
            }
        }
    }

    if (showAddDialog) {
        var name by remember { mutableStateOf("") }
        var cookie by remember { mutableStateOf("") }
        AlertDialog(
            onDismissRequest = { showAddDialog = false },
            containerColor = colors.cardBg,
            title = { Text("手动添加 Canvas 账号", fontWeight = FontWeight.Bold) },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    OutlinedTextField(
                        value = name,
                        onValueChange = { name = it },
                        label = { Text("备注名称*") },
                        singleLine = true,
                        modifier = Modifier.fillMaxWidth()
                    )
                    OutlinedTextField(
                        value = cookie,
                        onValueChange = { cookie = it },
                        label = { Text("_canvas_middle_session 或分享链接*") },
                        maxLines = 4,
                        modifier = Modifier.fillMaxWidth()
                    )
                }
            },
            confirmButton = {
                TextButton(onClick = {
                    val norm = normalizeCanvasCookie(cookie)
                    if (name.isNotBlank() && norm.isNotBlank()) {
                        vm.upsertCanvasAccount(CanvasAccount(displayName = name.trim(), accessToken = norm))
                        showAddDialog = false
                    }
                }) { Text("添加", fontWeight = FontWeight.Bold) }
            },
            dismissButton = { TextButton(onClick = { showAddDialog = false }) { Text("取消") } }
        )
    }
}

@Composable
private fun CanvasActionPill(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    label: String,
    tint: Color,
    bg: Color,
    onClick: () -> Unit
) {
    Row(
        modifier = Modifier
            .clip(RoundedCornerShape(999.dp))
            .background(bg)
            .clickable { onClick() }
            .padding(horizontal = 10.dp, vertical = 5.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(4.dp)
    ) {
        Icon(icon, contentDescription = label, tint = tint, modifier = Modifier.size(14.dp))
        Text(label, fontSize = 11.5.sp, fontWeight = FontWeight.Medium, color = tint, maxLines = 1)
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
            vm.addCanvasHistory(
                CanvasHistoryRecord(
                    qrUrl = url,
                    successCount = okCount,
                    totalCount = merged.size,
                    summary = "成功 $okCount / ${merged.size}"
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

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.pageBg)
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
                        // 居中四角扫描框叠加层
                        ScannerViewfinderOverlay(accentColor = colors.accent)
                        Text(
                            text = "对准同济 Canvas 课堂签到二维码",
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
                    TongjiCard {
                        Text(
                            "未获得相机权限，可点击右上角「相册识码」或在下方粘贴签到链接。",
                            fontSize = 13.sp,
                            color = colors.textSecondary
                        )
                    }
                }

                // 手动粘贴签到链接兜底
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
                        colors = ButtonDefaults.buttonColors(containerColor = colors.accent),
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
                TongjiCard {
                    Text(
                        if (isSigning) "正在并发为 ${selectedAccounts.size} 个账号签到..."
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
                        TongjiCard(contentPadding = PaddingValues(14.dp)) {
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
                        shape = RoundedCornerShape(999.dp),
                        border = BorderStroke(1.dp, colors.border),
                        modifier = Modifier.weight(1f).height(44.dp)
                    ) { Text("重新扫码", fontWeight = FontWeight.SemiBold) }

                    if (failedAccounts.isNotEmpty()) {
                        Button(
                            onClick = { executeBatchSign(scannedUrl, failedAccounts) },
                            shape = RoundedCornerShape(999.dp),
                            colors = ButtonDefaults.buttonColors(containerColor = colors.accent),
                            modifier = Modifier.weight(1f).height(44.dp)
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

        // 四角高亮瞄准线
        drawLine(accentColor, Offset(left, top), Offset(left + corner, top), stroke, StrokeCap.Round)
        drawLine(accentColor, Offset(left, top), Offset(left, top + corner), stroke, StrokeCap.Round)
        drawLine(accentColor, Offset(right, top), Offset(right - corner, top), stroke, StrokeCap.Round)
        drawLine(accentColor, Offset(right, top), Offset(right, top + corner), stroke, StrokeCap.Round)
        drawLine(accentColor, Offset(left, bottom), Offset(left + corner, bottom), stroke, StrokeCap.Round)
        drawLine(accentColor, Offset(left, bottom), Offset(left, bottom - corner), stroke, StrokeCap.Round)
        drawLine(accentColor, Offset(right, bottom), Offset(right - corner, bottom), stroke, StrokeCap.Round)
        drawLine(accentColor, Offset(right, bottom), Offset(right, bottom - corner), stroke, StrokeCap.Round)
    }
}
