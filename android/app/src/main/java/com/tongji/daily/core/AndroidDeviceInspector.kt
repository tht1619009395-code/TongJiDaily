package com.tongji.daily.core

import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import android.os.Build
import android.os.Environment
import android.os.StatFs
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.math.ceil
import kotlin.math.roundToInt

/**
 * Android 端「我的手机」硬件识别与实时遥测引擎（体验对齐鸿蒙版 V1.1.1，并利用 Android 底层能力读出更全数据）。
 */
data class AndroidPhoneTelemetry(
    val brand: String,
    val model: String,
    val deviceCode: String,
    val chipName: String,
    val rawSocModel: String,
    val cpuCores: Int,
    val cpuMaxFreqGhz: String,
    val abiList: String,
    val ramTierGb: Int,
    val ramTotalBytes: Long,
    val ramAvailBytes: Long,
    val ramUsedPercent: Int,
    val storageTierLabel: String,
    val storageTotalBytes: Long,
    val storageFreeBytes: Long,
    val storageUsedPercent: Int,
    val batterySoc: Int,
    val batteryDesignMah: Int,
    val chargingStatusText: String,
    val pluggedTypeText: String,
    val healthStatusText: String,
    val batteryTempC: Double,
    val batteryVoltageV: Double,
    val batteryCurrentMa: Int,
    val batteryTechnology: String,
    val screenResolution: String,
    val screenDpi: Int,
    val screenRefreshRate: Int,
    val androidVersion: String,
    val sdkInt: Int,
    val securityPatch: String,
    val kernelVersion: String,
    val refreshedAt: String
)

private val SOC_FRIENDLY_MAP: Map<String, String> = mapOf(
    "SM8750" to "高通骁龙 8 至尊版 (Snapdragon 8 Elite)",
    "SM8650" to "高通骁龙 8 Gen 3",
    "SM8635" to "高通骁龙 8s Gen 3",
    "SM8550" to "高通骁龙 8 Gen 2",
    "SM8475" to "高通骁龙 8+ Gen 1",
    "SM8450" to "高通骁龙 8 Gen 1",
    "SM7675" to "高通骁龙 7+ Gen 3",
    "SM7550" to "高通骁龙 7 Gen 3",
    "MT6991" to "联发科天玑 9400",
    "MT6989" to "联发科天玑 9300 / 9300+",
    "MT6985" to "联发科天玑 9200 / 9200+",
    "MT6983" to "联发科天玑 9000 / 9000+",
    "MT6897" to "联发科天玑 8300",
    "MT6896" to "联发科天玑 8200"
)

fun normalizeAndroidSocName(rawSoc: String, hardware: String): String {
    val combined = rawSoc.trim().ifBlank { hardware.trim() }
    if (combined.isBlank() || combined.equals("unknown", ignoreCase = true)) {
        return "未知处理器"
    }
    val upper = combined.uppercase(Locale.ROOT)
    for ((code, friendly) in SOC_FRIENDLY_MAP) {
        if (upper.contains(code)) return friendly
    }
    if (upper.startsWith("KIRIN")) {
        return "麒麟 ${combined.substring(5).trim()}"
    }
    return combined
}

fun snapRamTierGbFromBytes(totalBytes: Long): Int {
    if (totalBytes <= 0L) return 0
    val gib = totalBytes.toDouble() / (1024.0 * 1024.0 * 1024.0)
    val tiers = listOf(4, 6, 8, 12, 16, 20, 24, 32)
    for (t in tiers) {
        if (gib <= t + 0.4) return t
    }
    return ceil(gib).toInt()
}

fun snapStorageTierLabelFromBytes(totalBytes: Long): String {
    if (totalBytes <= 0L) return "未知"
    val gb = totalBytes.toDouble() / 1_000_000_000.0
    val tiers = listOf(64, 128, 256, 512, 1024, 2048)
    for (t in tiers) {
        if (gb <= t * 1.04) {
            return if (t >= 1024) "${t / 1024} TB" else "$t GB"
        }
    }
    return "${gb.roundToInt()} GB"
}

fun formatBytesToGb(bytes: Long): String {
    if (bytes < 0L) return "--"
    val gb = bytes.toDouble() / 1_000_000_000.0
    return if (gb >= 1000.0) String.format(Locale.US, "%.2f TB", gb / 1000.0)
    else String.format(Locale.US, "%.1f GB", gb)
}

fun formatRamBytesToGib(bytes: Long): String {
    if (bytes < 0L) return "--"
    val gib = bytes.toDouble() / (1024.0 * 1024.0 * 1024.0)
    return String.format(Locale.US, "%.2f GB", gib)
}

object AndroidDeviceInspector {

    fun collect(context: Context): AndroidPhoneTelemetry {
        val brand = Build.BRAND.replaceFirstChar { it.uppercase() }
        val model = Build.MODEL ?: "Android Device"
        val deviceCode = Build.DEVICE ?: "--"
        val rawSoc = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            Build.SOC_MODEL.orEmpty().ifBlank { readCpuHardwareLine() }
        } else {
            readCpuHardwareLine()
        }
        val chipName = normalizeAndroidSocName(rawSoc, Build.HARDWARE.orEmpty())
        val cpuCores = Runtime.getRuntime().availableProcessors()
        val maxKhz = readMaxCpuFreqKhz(cpuCores)
        val cpuMaxFreqGhz = if (maxKhz > 0) String.format(Locale.US, "%.2f GHz", maxKhz / 1_000_000.0) else "--"
        val abiList = Build.SUPPORTED_ABIS.joinToString(", ").ifBlank { "arm64-v8a" }

        // RAM
        val am = context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        val memInfo = ActivityManager.MemoryInfo()
        am.getMemoryInfo(memInfo)
        val ramTotal = memInfo.totalMem
        val ramAvail = memInfo.availMem
        val ramTier = snapRamTierGbFromBytes(ramTotal)
        val ramUsedPct = if (ramTotal > 0L) {
            (((ramTotal - ramAvail).toDouble() / ramTotal) * 100.0).roundToInt().coerceIn(0, 100)
        } else 0

        // Storage
        val stat = StatFs(Environment.getDataDirectory().path)
        val storageTotal = stat.totalBytes
        val storageFree = stat.availableBytes
        val storageTier = snapStorageTierLabelFromBytes(storageTotal)
        val storageUsedPct = if (storageTotal > 0L) {
            (((storageTotal - storageFree).toDouble() / storageTotal) * 100.0).roundToInt().coerceIn(0, 100)
        } else 0

        // Battery
        val bm = context.getSystemService(Context.BATTERY_SERVICE) as BatteryManager
        val batIntent = context.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        val level = batIntent?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
        val scale = batIntent?.getIntExtra(BatteryManager.EXTRA_SCALE, 100) ?: 100
        val soc = if (level >= 0 && scale > 0) (level * 100) / scale else bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
        val status = batIntent?.getIntExtra(BatteryManager.EXTRA_STATUS, -1) ?: -1
        val statusText = when (status) {
            BatteryManager.BATTERY_STATUS_CHARGING -> "正在充电"
            BatteryManager.BATTERY_STATUS_FULL -> "已充满"
            BatteryManager.BATTERY_STATUS_DISCHARGING -> "放电中"
            BatteryManager.BATTERY_STATUS_NOT_CHARGING -> "未在充电"
            else -> "正常"
        }
        val plugged = batIntent?.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0) ?: 0
        val pluggedText = when (plugged) {
            BatteryManager.BATTERY_PLUGGED_AC -> "交流电源 (AC)"
            BatteryManager.BATTERY_PLUGGED_USB -> "USB 电源"
            BatteryManager.BATTERY_PLUGGED_WIRELESS -> "无线充电"
            else -> "电池供电"
        }
        val health = batIntent?.getIntExtra(BatteryManager.EXTRA_HEALTH, BatteryManager.BATTERY_HEALTH_GOOD) ?: BatteryManager.BATTERY_HEALTH_GOOD
        val healthText = when (health) {
            BatteryManager.BATTERY_HEALTH_GOOD -> "良好"
            BatteryManager.BATTERY_HEALTH_OVERHEAT -> "温度偏高"
            BatteryManager.BATTERY_HEALTH_OVER_VOLTAGE -> "电压偏高"
            BatteryManager.BATTERY_HEALTH_COLD -> "温度偏低"
            BatteryManager.BATTERY_HEALTH_DEAD -> "电池衰减"
            else -> "正常"
        }
        val tempC = (batIntent?.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, 0) ?: 0) / 10.0
        val voltageV = (batIntent?.getIntExtra(BatteryManager.EXTRA_VOLTAGE, 0) ?: 0) / 1000.0
        val currentUa = bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CURRENT_NOW)
        val currentMa = if (currentUa == Int.MIN_VALUE) 0 else currentUa / 1000
        val tech = batIntent?.getStringExtra(BatteryManager.EXTRA_TECHNOLOGY).orEmpty().ifBlank { "Li-ion" }
        val designMah = readBatteryDesignCapacityMah(context, bm, soc)

        // Screen
        val metrics = context.resources.displayMetrics
        val resolution = "${metrics.widthPixels} × ${metrics.heightPixels} px"
        val dpi = metrics.densityDpi
        val refreshRate = runCatching {
            @Suppress("DEPRECATION")
            val display = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) context.display else null
            display?.refreshRate?.roundToInt() ?: 60
        }.getOrDefault(60)

        val kernel = System.getProperty("os.version").orEmpty().ifBlank { "--" }
        val nowClock = SimpleDateFormat("HH:mm:ss", Locale.CHINA).format(Date())

        return AndroidPhoneTelemetry(
            brand = brand,
            model = model,
            deviceCode = deviceCode,
            chipName = chipName,
            rawSocModel = rawSoc,
            cpuCores = cpuCores,
            cpuMaxFreqGhz = cpuMaxFreqGhz,
            abiList = abiList,
            ramTierGb = ramTier,
            ramTotalBytes = ramTotal,
            ramAvailBytes = ramAvail,
            ramUsedPercent = ramUsedPct,
            storageTierLabel = storageTier,
            storageTotalBytes = storageTotal,
            storageFreeBytes = storageFree,
            storageUsedPercent = storageUsedPct,
            batterySoc = soc.coerceIn(0, 100),
            batteryDesignMah = designMah,
            chargingStatusText = statusText,
            pluggedTypeText = pluggedText,
            healthStatusText = healthText,
            batteryTempC = tempC,
            batteryVoltageV = voltageV,
            batteryCurrentMa = currentMa,
            batteryTechnology = tech,
            screenResolution = resolution,
            screenDpi = dpi,
            screenRefreshRate = refreshRate,
            androidVersion = "Android ${Build.VERSION.RELEASE}",
            sdkInt = Build.VERSION.SDK_INT,
            securityPatch = Build.VERSION.SECURITY_PATCH.orEmpty().ifBlank { "--" },
            kernelVersion = kernel,
            refreshedAt = nowClock
        )
    }

    private fun readCpuHardwareLine(): String {
        return runCatching {
            File("/proc/cpuinfo").useLines { lines ->
                lines.firstOrNull { it.startsWith("Hardware", ignoreCase = true) }
                    ?.substringAfter(":")
                    ?.trim()
                    .orEmpty()
            }
        }.getOrDefault("")
    }

    private fun readMaxCpuFreqKhz(cores: Int): Long {
        var maxFreq = 0L
        for (i in 0 until cores) {
            val f = runCatching {
                File("/sys/devices/system/cpu/cpu$i/cpufreq/cpuinfo_max_freq").readText().trim().toLong()
            }.getOrDefault(0L)
            if (f > maxFreq) maxFreq = f
        }
        return maxFreq
    }

    private fun readBatteryDesignCapacityMah(context: Context, bm: BatteryManager, soc: Int): Int {
        // 1. 尝试通过 PowerProfile 反射读取出厂电池设计容量
        val profileCap = runCatching {
            val powerProfileClass = Class.forName("com.android.internal.os.PowerProfile")
            val ctor = powerProfileClass.getConstructor(Context::class.java)
            val instance = ctor.newInstance(context)
            val method = powerProfileClass.getMethod("getBatteryCapacity")
            (method.invoke(instance) as? Double)?.roundToInt() ?: 0
        }.getOrDefault(0)
        if (profileCap in 1500..20000) return profileCap

        // 2. 兜底：通过 chargeCounter (μAh) / SOC 估算
        if (soc in 10..100) {
            val counterUah = bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CHARGE_COUNTER)
            if (counterUah > 0) {
                val est = ((counterUah / 1000.0) / (soc / 100.0)).roundToInt()
                if (est in 1500..20000) return est
            }
        }
        return 0
    }
}
