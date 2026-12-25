<div align="center">
  <img src="AppScope/resources/base/media/icon_round.png" width="120" height="120" alt="同济绳网图标" />
  <h1>同济绳网 · TJ Inter-Knot</h1>
  <p><strong>面向同济大学师生的 HarmonyOS NEXT（ArkUI V2 全栈自研）& Android 双端原生校园助手</strong></p>

  <p>
    <img src="https://img.shields.io/badge/Version-V2.0.4-0B4EA2?style=flat-square" alt="Version V2.0.4" />
    <img src="https://img.shields.io/badge/HarmonyOS-API%2026%2B%20ArkUI%20V2-0A59F7?style=flat-square" alt="HarmonyOS API 26+" />
    <img src="https://img.shields.io/badge/Android-8.0%2B%20Compose-3DDC84?style=flat-square" alt="Android Compose" />
    <img src="https://img.shields.io/badge/License-MIT-16A34A?style=flat-square" alt="MIT License" />
  </p>

  <p>
    <a href="#安装与下载">安装与下载</a> ·
    <a href="#v200-鸿蒙底层全栈重构亮点">V2.0.0 重构亮点</a> ·
    <a href="#核心功能">核心功能</a> ·
    <a href="#隐私与安全">隐私与安全</a> ·
    <a href="#源码构建指南">源码构建指南</a> ·
    <a href="./ITERATIONS.md">版本迭代日志</a>
  </p>
</div>

---

## 简介

**同济绳网（TJ Inter-Knot）** 是一款专为**同济大学**师生打造的 **HarmonyOS NEXT（ArkTS / ArkUI V2）+ Android（Kotlin / Jetpack Compose）** 双端原生开源校园助手，双端统一托管在 `main` 分支并共享同一版本号（当前 **`V2.0.4`**），遵循 **MIT License** 开源。

项目坚持**100% 自主研发、零第三方源码依赖、零自建后台、无广告无追踪**的原则，将同济 11 节次本地课表、桌面与负一屏今明课程服务卡片、Canvas 课堂无状态并发批量签到、考试倒计时、待办作业、同济 5.0 绩点、嘉定班车与硬件遥测融合于一体。

---

## V2.0.0 鸿蒙底层全栈重构亮点

- **100% Clean-Room 自主重写**：彻底移除所有历史开源残留与第三方代码（含 `jsencrypt` 与第三方 `module_imagepreview` HAR），`oh-package.json5` 实现零第三方依赖，升级为 **MIT License**。
- **ArkUI 状态管理 V2（`@ComponentV2` / `@ObservedV2` / `@Trace`）**：以精准属性级订阅的 `AppStateStore` 与清晰的 `core/ → ui/ → ability/ → widgets/` 分层架构，彻底取代旧版 2,753 行单体入口页面。
- **HarmonyOS NEXT 深度原生特性**：
  - **`HdsTabs` 悬浮毛玻璃胶囊底栏** + **原生 `Particle` 星光微粒沉浸氛围背景**
  - **`@kit.AssetStoreKit` 硬件安全加密库**：统一身份认证密码与 Canvas 令牌硬件级隔离保护
  - **`@kit.FormKit` 桌面与负一屏服务卡片**：支持 `2×2` / `2×4`（卡片内切换今/明）与 `4×4`（负一屏今明双栏同屏），深色负一屏专属 `#131B2B` 质感表面
  - **自研原生手势看图器**：基于 `PinchGesture` / `PanGesture` / 双击 `TapGesture` 实现嘉定班车高清时刻表双指缩放
  - **`@kit.ScanKit` + `@kit.NetworkKit` 无状态并发签到** & **`@kit.CalendarKit` 课表/考试日历同步**

---

## 安装与下载

前往仓库 **[Releases 页面](https://github.com/tht1619009395-code/TongJiDaily/releases)** 在最新版本的 **Assets** 中获取安装包：

| 平台 | 文件名 | 安装说明 |
| :--- | :--- | :--- |
| **Android（8.0+）** | `TJInterKnot_Android_V2.0.4.apk` | 由 GitHub Actions 云端自动测试并编译，下载后即可直接安装。 |
| **HarmonyOS（API 26+）** | `TJInterKnot_HarmonyOS_V2.0.4-unsigned.hap` | 基于 HarmonyOS API 26+ 原生特性构建，仅申请 5 项普通权限（无受限 ACL），下载后可直接通过**小白调试助手**等重签名工具一键签名安装，或拉取源码使用 DevEco Studio 构建安装。 |

---

## 核心功能

1. **同济 11 节次本地课表 & 官方校历自动识周**：严格对齐 `08:00–20:55` 11 节次与 2024–2028 同济校历，支持 1 系统在线一键提取、空白格快捷添加、全学期课程总览与系统日历提醒同步。
2. **桌面与负一屏「今明课程」服务卡片**：支持 `2×2` / `2×4` / `4×4` 三种规格，数据变更自动通过 FormKit 实时推送刷新。
3. **Canvas 课堂无状态并发批量签到**：兼容 BatchTJ / BatchTJ Web 的 `{"users":[...]}` JSON 导入导出，每个账号独立会话防串号，支持仅重试失败账号与签到历史留存。
4. **考试倒计时 & 待办作业**：紧急度颜色标识、待完成/全部/已完成三态筛选，配套独立服务卡片。
5. **同济 5.0 绩点测算 & 目标绩点倒推**：支持 5.0 制与 4.0 换算及后续拟修学分均绩反推。
6. **嘉定校区出行时刻表 & 专注自习室 & 我的手机**：嘉定短驳车/112路/北安跨线实时发车倒计时 + 高清原图双指缩放、25/45/60 分钟番茄钟、华为麒麟机型实时硬件遥测。

---

## 隐私与安全

- **无自建后端服务器**：所有网络请求均由本机直接向同济大学官方站点发起。
- **硬件级本地加密**：HarmonyOS 端采用 `@kit.AssetStoreKit`，Android 端采用 Android Keystore + `EncryptedSharedPreferences`（AES-256-GCM）。
- **纯净数据备份**：设置页支持一键导出/导入本地 JSON/ZIP 备份，不含任何明文密码。

---

## 源码构建指南

### HarmonyOS NEXT（仓库根目录）
- 环境：DevEco Studio 5.1.0+（HarmonyOS SDK API 26+）、Node.js 18+
```powershell
copy build-profile.json5.example build-profile.json5
# 在 DevEco Studio 打开本目录配置自动签名后：
node scripts/verify.mjs
.\build.ps1
```

### Android（`android/` 目录）
- 环境：Android Studio + JDK 17 + Android SDK 35
```bash
cd android
./gradlew testDebugUnitTest assembleDebug
```

---

## 交流与反馈

- **开发者 GitHub**：[@tht1619009395-code](https://github.com/tht1619009395-code)
- **项目地址**：[https://github.com/tht1619009395-code/TongJiDaily](https://github.com/tht1619009395-code/TongJiDaily)
- **交流反馈 QQ**：`1619009395`

---

## 开源协议与免责声明

- 本项目遵循 **[MIT License](./LICENSE)** 开源发布。
- 本项目为同济学生自研非官方工具，与同济大学官方无任何隶属关系；应用内米哈游相关角色 Q 版二创视觉素材仅作个人非商用交流，角色版权归属上海米哈游网络科技股份有限公司（miHoYo / HoYoverse）。
