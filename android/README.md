<div align="center">
  <img src="app/src/main/res/drawable/app_icon_round.png" width="112" height="112" alt="同济绳网 Android 图标" />
  <h1>同济绳网 · TongJiDaily Android</h1>
  <p><strong>同济大学原生 Android（Kotlin + Jetpack Compose）校园客户端 · 1:1 复刻鸿蒙版体验</strong></p>
</div>

---

## 核心特性（与鸿蒙版 `V1.1.1` 保持高度一致）

- **统一视觉与交互**：三层浅/深色表面色板、顶部三档沉浸光感 + 120Hz 星光微粒特效、底部悬浮毛玻璃胶囊导航栏，完整迁移定制版星见雅分层图标、神里绫华 / 雷电将军 / 艾莲·乔三态导航小人与芙宁娜空状态看板娘。
- **同济 11 节次课表 & 官方校历**：内置 2024–2028 多学年校历自动识周、深浅模式高对比度课表网格、「课表总览」周数区间压缩，以及系统日历（`CalendarContract`）提醒同步。
- **Canvas 课堂批量扫码签到**：CameraX + ML Kit 实时扫码与相册识码、独立无状态 OkHttp 并发防串号签到、失败一键补签、100% 兼容 BatchTJ JSON 剪贴板导入导出。
- **同济工作台工具箱**：同济 5.0 绩点计算器（含目标 GPA 反推）、嘉定校区班车实时倒计时与高清时刻表、专注自习番茄钟、常用校园网页（默认开启网页自动深色模式 + 统一认证自动填充）。
- **我的手机硬件面板**：实时读取 Android SoC 处理器型号、CPU 核心与最高频、物理内存、存储空间、电池容量与温度/电压/电流、屏幕刷新率与内核版本。
- **安全与备份**：Android Keystore（AES-256-GCM）本地加密存储统一认证与 Canvas 凭据，支持 ZIP 备份与换机恢复，离线稳定打开隐私政策与 GPLv3 开源许可。

## 构建说明

### 方式一：本地 Android Studio 编译
1. 安装 **Android Studio Ladybug (2024.2+)** 与 Android SDK 35（JDK 17）。
2. 直接打开本目录 `TongJiDaily_Android`，等待 Gradle 同步完成后点击 **Run** 或执行 `Build -> Build APK(s)`。

### 方式二：GitHub Actions 自动云编译（免装本地 Android SDK）
- 将本目录推送至 GitHub 仓库后，内置工作流 `.github/workflows/build-android-apk.yml` 会自动执行单元测试并编译出可直接安装的 `TongJiDaily-Android-APK` 成品包！

## 交流与开源协议

- **开发者 GitHub**：[@tht1619009395-code](https://github.com/tht1619009395-code)
- **鸿蒙版主仓库**：https://github.com/tht1619009395-code/TongJiDaily
- **交流反馈 QQ**：`1619009395`
- **开源协议**：GNU GPLv3（致谢上游开源项目 `Your-USTC/DailyNic_HMOS` 与 `mmmlllnnn/TongJi_Canvas`）
