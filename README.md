<div align="center">
  <img src="AppScope/resources/base/media/icon_round.png" width="120" height="120" alt="济事通图标" />
  <h1>济事通 · TongJiDaily</h1>
  <p><strong>面向同济大学师生的 HarmonyOS NEXT（API 18–23）原生开源校园客户端</strong></p>

  <p>
    <img src="https://img.shields.io/badge/Version-V1.1.1-0B4EA2?style=flat-square" alt="Version V1.1.1" />
    <img src="https://img.shields.io/badge/HarmonyOS-NEXT%20API%2018--23-0A59F7?style=flat-square" alt="HarmonyOS NEXT" />
    <img src="https://img.shields.io/badge/Language-ArkTS-3178C6?style=flat-square" alt="ArkTS" />
    <img src="https://img.shields.io/badge/License-GPLv3-16A34A?style=flat-square" alt="GPLv3" />
  </p>

  <p>
    <a href="#主要功能">主要功能</a> ·
    <a href="#构建与安装">构建与安装</a> ·
    <a href="#隐私与安全">隐私与安全</a> ·
    <a href="./ITERATIONS.md">版本迭代日志</a> ·
    <a href="#交流与反馈">交流与反馈</a>
  </p>
</div>

---

## 简介

**济事通（TongJiDaily）** 是一款专为**同济大学**师生打造的 HarmonyOS NEXT 原生校园助手（Stage Model / ArkTS）。项目坚持**完全本地运行、零自建后端、无广告无追踪**的原则，将日常课表、考试倒计时、Canvas 课堂批量签到、作业待办、嘉定班车与绩点计算等高频校园刚需融合在一个轻量流畅的鸿蒙应用中。

本项目基于以下两个优秀开源项目融合与深度重构：
- **[Your-USTC/DailyNic_HMOS](https://github.com/Your-USTC/DailyNic_HMOS)**（GNU GPLv3）：提供 HarmonyOS 多端 UI 架构、本地课表、考试倒计时、待办事项、桌面服务卡片、系统日历同步与数据备份恢复底座。
- **[mmmlllnnn/TongJi_Canvas](https://github.com/mmmlllnnn/TongJi_Canvas)**：提供同济 Canvas 课堂批量扫码签到协议、Cookie 规范化、身份探针校验与跨平台 JSON 备份格式。

---

## 主要功能

### 1. 同济 11 节次本地课表 & 官方校历自动识周
- **现行作息精准对齐**：严格适配同济大学现行 11 节次作息时间表（上午 1–4 节 `08:00–11:35`、下午 5–8 节 `13:30–17:05`、晚上 9–11 节 `18:30–20:55`）。
- **官方校历自动识周**：内置 2024–2028 多学年同济大学官方校历，自动识别当前教学周、期末考试周与寒暑假倒计时。
- **同济 1 系统在线导入**：内置浏览器直连 `1.tongji.edu.cn`，自动/手动一键提取个人课表与考试安排，支持多学期管理、叠课优先级、课程编辑与**课表总览**（查看本学期全部课程、总学分与压缩周数区间）。
- **系统级生态联动**：支持一键写入/清理 HarmonyOS 系统日历上课与考试提醒，以及桌面服务卡片（今明课程 / 考试 / 待办）。

### 2. Canvas 课堂批量扫码签到（原生融合 `TongJi_Canvas`）
- **多账号与课程分组**：支持多账号保存、分组勾选、置顶排序、剪贴板一键导入（100% 兼容 Android / iOS 版 `BatchTJ` 导出 JSON 与分享链接）。
- **ArkWeb 快捷登录抓包**：登录前自动清理旧 Cookie，支持手机/电脑 UA 切换以兼容微信扫码，回跳 Canvas 后自动捕获并校验 `姓名(学号)`。
- **并发防串 Cookie 签到**：集成 `@kit.ScanKit`（相机与相册识码）与 `@kit.RemoteCommunicationKit`，为每个账号创建独立无状态会话并发直连签到，支持**仅针对失败/过期账号一键补签**与最近 50 次历史明细追溯。

### 3. 考试倒计时 & Canvas 作业待办
- **考试信息管理**：支持从同济 1 系统提取或手动增改考试，首页直观呈现天/时/分倒计时。
- **Canvas DDL 自动同步**：内置浏览器自动拉取同济 Canvas 作业与近期日程并去重写入待办，同时提供悬浮 `+` 按钮随时新增自定义任务。

### 4. 同济工作台与实用工具
- **同济 5.0 绩点计算器**：严格遵循同济五分制绩点换算（优/良/中/及格/不及格与百分制），支持与四分制同步显示及**目标 GPA 所需剩余均绩反推**。
- **嘉定校区出行时刻表**：内置短驳车 / 嘉定 112 / 嘉定 132 / 大润发线完整时刻表与**实时发车倒计时**（自动区分工作日/双休日）。
- **专注自习计时器**：支持番茄钟与正计时，助力图书馆沉浸学习。
- **校园高频入口**：一键直达同济 1 系统、Canvas、统一身份认证自动填充、一卡通、空间预约、校园地图等常用服务。

### 5. 原生视觉与个性化体验
- **三层深色模式**：精心调校深色表面层级、高亮课表色块配色，并全局默认开启内置网页自动深色模式，夜间浏览无白屏闪瞎。
- **沉浸光感与鸿蒙粒子特效**：支持强 / 均衡 / 弱三档沉浸光感与顶部星光微粒开关，配合底部悬浮毛玻璃导航胶囊。
- **米哈游角色 Q 版深度定制**：定制星见雅鸿蒙分层桌面图标，神里绫华 / 雷电将军 / 艾莲·乔三态导航小人及芙宁娜全场景透明立绘看板娘。
- **我的手机硬件信息**：设置页内置鸿蒙设备识别面板，结合系统 `chipType` / `hidebug` / `batteryInfo` / `storageStatistics` 与华为机型库，直观查看手机型号、麒麟处理器、电池容量与温度/电压、实时 RAM 与机身存储。

---

## 隐私与安全

- **无后端服务器**：所有网络请求均由本机直接向同济大学官方域名发起，不经由任何第三方中转。
- **硬件级本地加密**：统一身份认证密码与 Canvas Cookie 通过 HarmonyOS `@kit.AssetStoreKit` + `@kit.CryptoArchitectureKit`（AES-128-CBC + 随机设备主密钥）加密保存于本地。
- **跨设备迁移与备份**：支持通过「华为云凭据同步」跨设备安全同步账号凭据，并支持在设置页一键导出/导入本地数据 ZIP 备份包。

---

## 构建与安装

### 环境要求
- **DevEco Studio 5.1.0+**
- **HarmonyOS SDK API 18–23**（Compatible SDK `5.1.0(18)`，Target SDK `6.1.0(23)`）
- **Node.js 18+**（用于运行自动化校验脚本）

### 编译步骤
1. 克隆本仓库：
   ```bash
   git clone https://github.com/tht1619009395-code/TongJiDaily.git
   cd TongJiDaily
   ```
2. 复制构建配置模板（`build-profile.json5` 已加入 `.gitignore`，避免提交个人签名证书信息）：
   ```bash
   cp build-profile.json5.example build-profile.json5
   ```
3. 使用 **DevEco Studio** 打开项目根目录，在 `File -> Project Structure -> Signing Configs` 中勾选自动签名（调试真机）或配置发布签名。
4. 运行配置与核心解析器自检（18 项自动化测试）：
   ```bash
   node scripts/verify.mjs
   ```
5. 一键编译并输出签名 HAP（Windows PowerShell / macOS & Linux）：
   ```powershell
   # Windows
   .\build.ps1
   ```
   ```bash
   # macOS / Linux
   ./build.sh
   ```
   构建产物位于 `dist/TongJiDaily_V<版本号>-signed.hap`，可通过 `hdc install -r dist/TongJiDaily_V1.1.0-signed.hap` 安装到真机。

---

## 目录结构

```text
TongJiDaily/
├── AppScope/                         # 应用级配置、包名 (com.tongji.daily) 与分层图标资源
├── entry/src/main/
│   ├── ets/
│   │   ├── constants/                # 版本常量、11 节次作息表、同济导航链接与设置结构
│   │   ├── pages/                    # 首页/工作台/设置、课表、考试、待办、绩点、班车、自习、关于等页面
│   │   │   └── canvas/               # Canvas 课堂批量签到四页面（主页/登录/批量扫码/历史）
│   │   ├── utils/
│   │   │   ├── canvas/               # Cookie 规范化、状态机解析、无状态并发客户端与安全存储
│   │   │   └── tongji/               # 同济 1 系统解析器、官方校历引擎、课表总览、绩点与班车计算器
│   │   └── view/                     # 复用弹窗、更新日志、背景与导航组件
│   └── resources/                    # 中文字串、深浅双色板、矢量与定制 Q 版图标资源
├── scripts/verify.mjs                # 18 项配置完整性与核心解析器单元测试
├── build-profile.json5.example       # 干净的构建配置模板
├── build.ps1 / build.sh              # 一键命令行编译打包脚本
└── ITERATIONS.md                     # 完整版本迭代日志（V1 ~ V1.1.0）
```

---

## 交流与反馈

- **开发者 GitHub**：[@tht1619009395-code](https://github.com/tht1619009395-code)
- **项目地址**：[https://github.com/tht1619009395-code/TongJiDaily](https://github.com/tht1619009395-code/TongJiDaily)
- **交流反馈 QQ**：`1619009395`（欢迎反馈 Bug、交流使用体验或提出新功能想法！）
- 也欢迎直接在仓库提交 [Issues](https://github.com/tht1619009395-code/TongJiDaily/issues) 或 Pull Request。

---

## 开源协议与免责声明

- 本项目遵循 **[GNU General Public License v3.0 (GPLv3)](./LICENSE)** 开源发布。
- 衷心感谢上游项目 **[Your-USTC/DailyNic_HMOS](https://github.com/Your-USTC/DailyNic_HMOS)** 与 **[mmmlllnnn/TongJi_Canvas](https://github.com/mmmlllnnn/TongJi_Canvas)** 的开源贡献。
- 本项目为非官方开源客户端，与同济大学官方无任何隶属或合作关系；请遵守法律法规与校纪校规，合理使用各项功能。
- 应用内米哈游相关角色 Q 版二创视觉素材仅作个人非商用同好学习交流，角色版权归属上海米哈游网络科技股份有限公司（miHoYo / HoYoverse）。
