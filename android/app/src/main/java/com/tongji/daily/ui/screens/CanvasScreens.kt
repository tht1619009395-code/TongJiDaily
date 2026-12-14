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
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.ContentPaste
import androidx.compose.material.icons.rounded.Delete
import androidx.compose.material.icons.rounded.PhotoLibrary
import androidx.compose.material.icons.rounded.PushPin
import androidx.compose.material.icons.rounded.QrCodeScanner
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.VerifiedUser
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Checkbox
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.core.content.ContextCompat
import com.google.mlkit.vision.barcode.BarcodeScanning
import com.google.mlkit.vision.common.InputImage
import com.tongji.daily.core.CanvasAccount
import com.tongji.daily.core.CanvasBatchClient
import com.tongji.daily.core.CanvasHistoryRecord
import com.tongji.daily.core.CanvasSignResult
import com.tongji.daily.core.CanvasSignStatus
import com.tongji.daily.core.exportBatchTjJson
import com.tongji.daily.core.normalizeCanvasCookie
import com.tongji.daily.core.validateCanvasQrUrl
import com.tongji.daily.data.AppStateViewModel
import com.tongji.daily.ui.components.EmptyMascotView
import com.tongji.daily.ui.components.TongjiCard
import com.tongji.daily.ui.components.TopNavBar
import com.tongji.daily.ui.theme.LocalTongjiColors
import kotlinx.coroutines.launch
import java.util.concurrent.Executors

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
    var showAddDialog by remember { mutableStateOf(false) }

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
            // 剪贴板一键导入（兼容 BatchTJ JSON 与单条 Cookie）
            IconButton(
                onClick = {
                    val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                    val text = cm.primaryClip?.getItemAt(0)?.coerceToText(context)?.toString().orEmpty()
                    val added = vm.importBatchTjFromText(text)
                    Toast.makeText(
                        context,
                        if (added > 0) "已从剪贴板导入 $added 个账号" else "剪贴板未识别到有效 BatchTJ JSON 或 Cookie",
                        Toast.LENGTH_SHORT
                    ).show()
                },
                modifier = Modifier.size(36.dp).clip(CircleShape).background(colors.cardBg)
            ) {
                Icon(Icons.Rounded.ContentPaste, contentDescription = "剪贴板导入", tint = colors.accent)
            }
            // 导出 BatchTJ JSON 到剪贴板
            IconButton(
                onClick = {
                    val json = exportBatchTjJson(accounts)
                    val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                    cm.setPrimaryClip(ClipData.newPlainText("BatchTJ", json))
                    Toast.makeText(context, "已导出 ${accounts.size} 个账号至剪贴板", Toast.LENGTH_SHORT).show()
                },
                modifier = Modifier.size(36.dp).clip(CircleShape).background(colors.cardBg)
            ) {
                Icon(Icons.Rounded.ContentCopy, contentDescription = "导出", tint = colors.textPrimary)
            }
            IconButton(
                onClick = { showAddDialog = true },
                modifier = Modifier.size(36.dp).clip(CircleShape).background(colors.cardBg)
            ) {
                Icon(Icons.Rounded.Add, contentDescription = "手动添加", tint = colors.textPrimary)
            }
        }

        // 全选/清空栏
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp, vertical = 4.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            OutlinedButton(onClick = { vm.setAllCanvasSelected(true) }, shape = RoundedCornerShape(999.dp)) {
                Text("全选", fontSize = 12.sp)
            }
            OutlinedButton(onClick = { vm.setAllCanvasSelected(false) }, shape = RoundedCornerShape(999.dp)) {
                Text("取消全选", fontSize = 12.sp)
            }
        }

        if (accounts.isEmpty()) {
            Box(Modifier.weight(1f).fillMaxWidth(), contentAlignment = Alignment.Center) {
                EmptyMascotView("暂无签到账号\n点击右上角粘贴图标，可一键导入 BatchTJ 导出的 JSON！")
            }
        } else {
            LazyColumn(
                modifier = Modifier.weight(1f),
                contentPadding = PaddingValues(16.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                items(accounts, key = { it.id }) { acc ->
                    TongjiCard {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Checkbox(checked = acc.selected, onCheckedChange = { vm.toggleCanvasAccountSelected(acc.id) })
                            Column(modifier = Modifier.weight(1f)) {
                                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                    Text(acc.displayName, fontSize = 15.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary)
                                    if (acc.pinned) {
                                        Text("置顶", fontSize = 10.sp, color = colors.accent, modifier = Modifier.clip(RoundedCornerShape(6.dp)).background(colors.accentSoft).padding(horizontal = 6.dp, vertical = 1.dp))
                                    }
                                }
                                Text(
                                    acc.accessToken.take(42) + "...",
                                    fontSize = 11.sp,
                                    color = colors.textSecondary,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                            }
                            IconButton(onClick = {
                                scope.launch {
                                    val (ok, msg) = CanvasBatchClient.verifyCookie(acc.accessToken)
                                    Toast.makeText(context, if (ok) "有效：$msg" else msg, Toast.LENGTH_SHORT).show()
                                }
                            }) {
                                Icon(Icons.Rounded.VerifiedUser, contentDescription = "校验", tint = colors.success, modifier = Modifier.size(20.dp))
                            }
                            IconButton(onClick = { vm.toggleCanvasAccountPinned(acc.id) }) {
                                Icon(Icons.Rounded.PushPin, contentDescription = "置顶", tint = if (acc.pinned) colors.accent else colors.textSecondary, modifier = Modifier.size(19.dp))
                            }
                            IconButton(onClick = { vm.deleteCanvasAccount(acc.id) }) {
                                Icon(Icons.Rounded.Delete, contentDescription = "删除", tint = colors.danger, modifier = Modifier.size(19.dp))
                            }
                        }
                    }
                }
            }
        }

        // 底部一键扫码签到栏
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .background(colors.cardBg)
                .padding(16.dp)
        ) {
            Button(
                onClick = onStartScan,
                enabled = selectedCount > 0,
                modifier = Modifier.fillMaxWidth().height(48.dp),
                shape = RoundedCornerShape(999.dp),
                colors = ButtonDefaults.buttonColors(containerColor = colors.accent)
            ) {
                Icon(Icons.Rounded.QrCodeScanner, null, tint = Color.White)
                Spacer(Modifier.width(8.dp))
                Text("一键扫码批量签到 ($selectedCount)", fontSize = 15.sp, fontWeight = FontWeight.Bold, color = Color.White)
            }
        }
    }

    if (showAddDialog) {
        var name by remember { mutableStateOf("") }
        var cookie by remember { mutableStateOf("") }
        AlertDialog(
            onDismissRequest = { showAddDialog = false },
            title = { Text("手动添加 Canvas 账号") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(value = name, onValueChange = { name = it }, label = { Text("备注名称*") }, singleLine = true)
                    OutlinedTextField(value = cookie, onValueChange = { cookie = it }, label = { Text("_canvas_middle_session 或分享链接*") }, maxLines = 4)
                }
            },
            confirmButton = {
                TextButton(onClick = {
                    val norm = normalizeCanvasCookie(cookie)
                    if (name.isNotBlank() && norm.isNotBlank()) {
                        vm.upsertCanvasAccount(CanvasAccount(displayName = name.trim(), accessToken = norm))
                        showAddDialog = false
                    }
                }) { Text("添加") }
            },
            dismissButton = { TextButton(onClick = { showAddDialog = false }) { Text("取消") } }
        )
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
            // 若是补签，合并更新原有结果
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
    ) {
        TopNavBar(title = "扫码批量签到", subtitle = "独立无状态并发会话", onBack = onBack) {
            IconButton(
                onClick = { galleryPicker.launch("image/*") },
                modifier = Modifier.size(36.dp).clip(CircleShape).background(colors.cardBg)
            ) {
                Icon(Icons.Rounded.PhotoLibrary, contentDescription = "相册识码", tint = colors.accent)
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
                            .clip(RoundedCornerShape(22.dp))
                            .border(2.dp, colors.accent, RoundedCornerShape(22.dp))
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
                    }
                } else {
                    TongjiCard {
                        Text("未获得相机权限，可点击右上角「相册识码」或在下方粘贴签到链接。", fontSize = 13.sp, color = colors.textSecondary)
                    }
                }

                // 手动粘贴签到链接兜底
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                    OutlinedTextField(
                        value = manualUrl,
                        onValueChange = { manualUrl = it },
                        placeholder = { Text("或粘贴 Canvas 签到二维码链接", fontSize = 12.sp) },
                        singleLine = true,
                        modifier = Modifier.weight(1f)
                    )
                    Button(onClick = { executeBatchSign(manualUrl, selectedAccounts) }) {
                        Text("签到")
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
                    Spacer(Modifier.height(8.dp))
                    if (isSigning) {
                        LinearProgressIndicator(modifier = Modifier.fillMaxWidth(), color = colors.accent)
                    } else if (results.isNotEmpty()) {
                        LinearProgressIndicator(
                            progress = { okCount.toFloat() / results.size.toFloat() },
                            modifier = Modifier.fillMaxWidth().height(8.dp).clip(RoundedCornerShape(4.dp)),
                            color = colors.success,
                            trackColor = colors.danger.copy(alpha = 0.25f)
                        )
                    }
                }

                LazyColumn(
                    modifier = Modifier.weight(1f),
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    items(results, key = { it.accountId }) { r ->
                        TongjiCard {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(r.displayName, fontSize = 15.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary)
                                    Text(r.detail, fontSize = 12.sp, color = colors.textSecondary)
                                }
                                Text(
                                    text = r.status.label,
                                    fontSize = 12.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = if (r.status.isPositive) colors.success else colors.danger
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
                        modifier = Modifier.weight(1f)
                    ) { Text("重新扫码") }

                    if (failedAccounts.isNotEmpty()) {
                        Button(
                            onClick = { executeBatchSign(scannedUrl, failedAccounts) },
                            modifier = Modifier.weight(1f),
                            colors = ButtonDefaults.buttonColors(containerColor = colors.accent)
                        ) {
                            Icon(Icons.Rounded.Refresh, null, modifier = Modifier.size(16.dp), tint = Color.White)
                            Spacer(Modifier.width(4.dp))
                            Text("仅补签失败 (${failedAccounts.size})", color = Color.White)
                        }
                    }
                }
            }
        }
    }
}
