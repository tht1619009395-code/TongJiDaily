<div align="center">
  <img src="AppScope/resources/base/media/icon_round.png" width="120" height="120" alt="同济绳网图标" />
  <h1>同济绳网 · TJ Inter-Knot</h1>
  <p><strong>面向同济大学师生的 HarmonyOS NEXT & Android 双端原生开源校园客户端</strong></p>

  <p>
    <img src="https://img.shields.io/badge/Version-V1.1.4-0B4EA2?style=flat-square" alt="Version V1.1.4" />
    <img src="https://img.shields.io/badge/HarmonyOS-NEXT%20API%2018--23-0A59F7?style=flat-square" alt="HarmonyOS NEXT" />
    <img src="https://img.shields.io/badge/Android-8.0%2B%20Compose-3DDC84?style=flat-square" alt="Android Compose" />
    <img src="https://img.shields.io/badge/License-GPLv3-16A34A?style=flat-square" alt="GPLv3" />
  </p>

  <p>
    <a href="#安装与下载">安装与下载</a> ·
    <a href="#核心功能">核心功能</a> ·
    <a href="#隐私与安全">隐私与安全</a> ·
    <a href="#源码构建指南">源码构建指南</a> ·
    <a href="./ITERATIONS.md">版本迭代日志</a> ·
    <a href="#交流与反馈">交流与反馈</a>
  </p>
</div>

---

## 简介

**同济绳网（TJ Inter-Knot）** 是一款专为**同济大学**师生打造的 **HarmonyOS NEXT（ArkTS）+ Android（Kotlin / Jetpack Compose）** 双端原生开源校园助手，双端代码统一托管在 `main` 分支并共享同一版本号（当前 **`V1.1.4`**）。项目坚持**完全本地运行、零自建后端、无广告无追踪**的原则，将课表、考试、Canvas 课堂批量签到、待办、绩点计算、嘉定班车与硬件检测融合于一体，双端视觉质感与数据格式高度统一。

本项目基于以下两个优秀开源项目融合与深度重构：
- **[Your-USTC/DailyNic_HMOS](https://github.com/Your-USTC/DailyNic_HMOS)**（GNU GPLv3）：提供 HarmonyOS 多端 UI 架构、本地课表、考试倒计时、待办事项、桌面服务卡片、系统日历同步与数据备份恢复底座。
- **[mmmlllnnn/TongJi_Canvas](https://github.com/mmmlllnnn/TongJi_Canvas)**：提供同济 Canvas 课堂批量扫码签到协议、Cookie 规范化、身份探针校验与跨平台 JSON 备份格式。

---

## 安装与下载

前往仓库 **[Releases 页面](https://github.com/tht1619009395-code/TongJiDaily/releases)** 在最新版本的 **Assets** 中获取安装包：

| 平台 | 文件名 | 安装说明 |
| :--- | :--- | :--- |
| **Android（8.0+）** | `TJInterKnot_Android_V1.1.4.apk` | 由 GitHub Actions 云端自动测试并编译，下载后即可在任意安卓手机直接安装。 |
| **HarmonyOS NEXT（API 18–23）** | `TJInterKnot_HarmonyOS_V1.1.4-unsigned.hap` | 无受限 ACL 权限，下载后可直接通过**小白调试助手**等手机重签名工具一键签名安装，或拉源码用 DevEco Studio 安装。 |

---

## 核心功能

### 1. 同济 11 节次本地课表 & 官方校历自动识周
- **现行作息精准对齐**：严格适配同济大学现行 11 节次作息时间表（上午 1–4 节 `08:00–11:35`、下午 5–8 节 `13:30–17:05`、晚上 9–11 节 `18:30–20:55`）。
- **官方校历自动识周**：内置 2024–2028 多学年同济大学官方校历，自动识别当前教学周、期末考试周与寒暑假倒计时。
- **课表总览与系统联动**：支持「课表总览」（总课程数、总学分、压缩周数区间与状态筛选）、深浅模式高对比度课程色块、系统日历上课提醒同步，鸿蒙端支持桌面服务卡片与同济 1 系统在线导入。

### 2. Canvas 课堂批量扫码签到（原生融合 `TongJi_Canvas`）
- **多账号管理 & BatchTJ 互通**：支持剪贴板一键导入导出标准 `{"users":[...]}` JSON 与单条 Cookie，鸿蒙版、安卓版与原版 BatchTJ 100% 格式互通。
- **无状态并发防串号签到**：鸿蒙端集成 `ScanKit` + `rcp`，安卓端集成 `CameraX + ML Kit` + 无状态 `OkHttp`（禁用重定向与共享 CookieJar），支持相机/相册识码与**仅对失败/过期账号一键补签**。

### 3. 考试倒计时 & Canvas 作业待办
- 支持考试天/时/分实时倒计时、待办清单管理与悬浮 `+` 快捷新建，鸿蒙端支持同济 1 系统考试与 Canvas API 作业去重导入。

### 4. 同济工作台与实用工具
- **同济 5.0 绩点计算器**：严格遵循同济五分制绩点换算，同步展示标准 4.0 换算与**目标 GPA 剩余均绩反推**。
- **嘉定校区出行时刻表**：内置短驳车 / 嘉定 112 / 嘉定 132 / DZ1 / 北安跨线实时发车倒计时（区分工作日/双休日）与高清时刻表。
- **专注自习番茄钟**：25 / 45 / 60 分钟倒计时，助力图书馆沉浸复习。
- **校园高频服务直达**：同济 1 系统、Canvas、四六级、一卡通、同济邮箱、同济云盘、空间预约、体育场馆预约与班车预约，内置网页全局开启自动深色模式与统一身份认证自动填充。

### 5. 「我的手机」硬件与实时状态面板
- **鸿蒙端**：对接 `deviceInfo`（含 API 21+ `chipType`、API 26+ `kernelVersion`）、`hidebug`、`storageStatistics`、`batteryInfo` 并内置华为麒麟机型硬件规格库（支持 Mate 80 / Pura 80 / Mate 70 / Pura 70 / Mate 60 / Mate X / nova / MatePad 系列）。
- **安卓端**：实时读取 `Build.SOC_MODEL`、CPU 核心数与最高频、物理内存、机身存储、电池容量与温度/电压/电流、屏幕刷新率与 Linux 内核版本。

### 6. 原生美学与米哈游 Q 版深度定制
- **三层浅/深色模式** + **顶部三档沉浸光感与星光微粒特效** + **底部悬浮胶囊导航栏**。
- 双端共享定制版星见雅分层图标、神里绫华 / 雷电将军 / 艾莲·乔三态导航小人与芙宁娜空状态看板娘。

---

## 隐私与安全

- **无自建后端服务器**：所有请求均由本机直接向同济大学官方域名发起，无任何第三方统计或追踪 SDK。
- **硬件级本地加密**：鸿蒙端使用 `@kit.AssetStoreKit` + AES-128-CBC，安卓端使用 Android Keystore + `EncryptedSharedPreferences`（AES-256-GCM）。
- **跨设备备份与迁移**：双端均支持设置页一键导出/导入本地数据 `.zip` 备份包；鸿蒙端额外支持「华为云凭据同步」。

---

## 源码构建指南

### 一、HarmonyOS NEXT 端（仓库根目录）
- **环境**：DevEco Studio 5.1.0+（HarmonyOS SDK API 18–23）、Node.js 18+
1. 克隆仓库并复制构建配置模板：
   ```bash
   git clone https://github.com/tht1619009395-code/TongJiDaily.git
   cd TongJiDaily
   cp build-profile.json5.example build-profile.json5
   ```
2. 使用 DevEco Studio 打开根目录，在 `File -> Project Structure -> Signing Configs` 配置自动签名。
3. 运行 19 项配置与核心算法自动化校验并编译输出 `.hap`：
   ```powershell
   node scripts/verify.mjs
   .\build.ps1   # macOS/Linux 使用 ./build.sh
   ```

### 二、Android 端（`android/` 目录）
- **环境**：Android Studio Ladybug (2024.2+) + JDK 17 + Android SDK 35
- **本地编译**：用 Android Studio 打开 `android/` 目录，或运行：
  ```bash
  cd android
  ./gradlew testDebugUnitTest assembleDebug
  ```
- **GitHub Actions 自动云编译**：每次推送 `android/` 改动或打 `V*` 标签时，[.github/workflows/build-android-apk.yml](./.github/workflows/build-android-apk.yml) 会自动运行单元测试并输出 `.apk` 至 Actions 与 Releases Assets。

---

## 目录结构

```text
TongJiDaily/
├── AppScope/                         # [HarmonyOS] 应用级配置、包名 (com.tongji.daily) 与分层图标
├── entry/                            # [HarmonyOS] ArkTS 页面、Canvas 签到、校历/课表/绩点/班车/设备引擎
├── scripts/verify.mjs                # [HarmonyOS] 19 项自动化配置与核心算法单元测试
├── build-profile.json5.example       # [HarmonyOS] 干净的构建配置模板
├── build.ps1 / build.sh              # [HarmonyOS] 一键编译打包 .hap 脚本
├── android/                          # [Android] Kotlin + Jetpack Compose 完整原生工程
│   ├── app/src/main/java/com/tongji/daily/
│   │   ├── core/                     # 校历、课表、Canvas 批量签到、绩点、班车、硬件遥测核心
│   │   ├── data/                     # Keystore 加密存储、ViewModel、ZIP 备份与系统日历同步
│   │   └── ui/                       # Compose 主题、悬浮胶囊导航、全量页面与 WebView
│   └── app/src/test/                 # JUnit 核心算法单元测试
├── .github/workflows/                # GitHub Actions Android APK 自动测试与 Release 发布流水线
└── ITERATIONS.md                     # 完整版本迭代日志（V1 ~ V1.1.2）
```

---

## 交流与反馈

- **开发者 GitHub**：[@tht1619009395-code](https://github.com/tht1619009395-code)
- **项目地址**：[https://github.com/tht1619009395-code/TongJiDaily](https://github.com/tht1619009395-code/TongJiDaily)
- **交流反馈 QQ**：`1619009395`（欢迎同济同学反馈 Bug、提出建议或交流鸿蒙/安卓开发！）
- 也欢迎直接在仓库提交 [Issues](https://github.com/tht1619009395-code/TongJiDaily/issues) 或 Pull Request。

---

## 开源协议与免责声明

- 本项目遵循 **[GNU General Public License v3.0 (GPLv3)](./LICENSE)** 开源发布。
- 衷心感谢上游项目 **[Your-USTC/DailyNic_HMOS](https://github.com/Your-USTC/DailyNic_HMOS)** 与 **[mmmlllnnn/TongJi_Canvas](https://github.com/mmmlllnnn/TongJi_Canvas)** 的开源贡献。
- 本项目为非官方开源客户端，与同济大学官方无任何隶属或合作关系；应用内米哈游相关角色 Q 版二创视觉素材仅作个人非商用同好交流，角色版权归属上海米哈游网络科技股份有限公司（miHoYo / HoYoverse）。
