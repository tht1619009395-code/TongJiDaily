# 济事通（TongJiDaily_HMOS）版本迭代记录

本项目基于开源项目 `Your-USTC/DailyNic_HMOS`（GNU GPLv3）改造为同济大学 HarmonyOS NEXT 客户端，并融合 `mmmlllnnn/TongJi_Canvas` 的 Canvas 课堂批量签到功能。所有版本迭代按 `V1`、`V2`、`V3`… 顺序管理并对应 Git Tag。

---

## V1（1.0.0）— 同济化基础架构与品牌重构

- **应用标识与合规重构**：
  - 包名由 `com.nic.dailynic` 迁移至 `com.tongji.daily`（同步更新 `AppScope/app.json5`、`entry/oh-package.json5`、`shortcuts_config.json`、`AddCard.ets`、`Webview.ets`、`WantAbility.ets`、`AppUpdate.ets`）。
  - 应用名称更名为「济事通」，更新用户协议与隐私政策、非官方开源免责声明、系统日历账户名称、数据备份归档格式（`TongJiDaily-DataArchive`）、课表导出文件名以及 5 月 20 日同济校庆签到词。
  - 保留 GNU GPLv3 开源许可协议及对上游项目作者的致谢声明，移除原中科大专属备案号、QQ 群与无效链接。
- **补齐可编译工程文件**：
  - 生成根级 `build-profile.json5`。
  - 实现 `entry/src/main/ets/utils/Encryption.ets`：采用 HarmonyOS `@kit.AssetStoreKit` + `@kit.CryptoArchitectureKit`（AES-128-CBC + 随机设备主密钥与独立随机 IV），取代原硬编码 RSA 占位方案。
- **同济大学 12 节次课表体系适配**：
  - 将 `ScheduleSources.ets` 更新为同济大学标准 12 节次作息时间表（08:00–21:35），新增 `PERIOD_COUNT = 12` 与 `clampPeriodIndex()` 边界保护。
  - 同步更新 `Schedule.ets`（12 行网格、时刻线、缩放行高计算、节次选择器）、`Index.ets`（今明课程卡片）、`Class_schedule_dailyCard.ets`（桌面服务卡片）与 `WriteCalendar.ets`（系统日历写入）。
- **同济校园导航与账号校验**：
  - 重写 `Links.ets` 与 `functions.json`，提供同济 1 系统、Canvas 平台、选课/课表/考试/成绩、本科生院/研究生院、图书馆、同济邮箱、同济云盘、WebVPN、统一身份认证、一卡通、正版软件、开源镜像、一网通办、校历、班车/报修/校医院/地图等快捷入口。
  - 更新 `PasswordDialog.ets` 校验规则以适配同济学号/工号格式（5~12 位数字）。
  - 隐藏原中科大专属“青春科大”首页卡片设置项，将设置页个人中心跳转切换为同济信息门户 `myportal.tongji.edu.cn`。

---

## V2（2.0.0）— 原生融合 `TongJi_Canvas` 课堂批量签到模块

- **协议与安全存储内核** (`entry/src/main/ets/utils/canvas/`):
  - `CanvasModels.ets`：完整定义账号、课程分组、9 种签到状态（`PENDING`、`SIGNING`、`SUCCESS`、`ALREADY_SIGNED`、`QR_EXPIRED`、`CREDENTIAL_EXPIRED`、`NOT_ENROLLED`、`FAILED`、`NETWORK_ERROR`）与历史模型。
  - `CanvasSessionCookie.ets`：移植 iOS/Android 规范化器，支持纯值、`Cookie:` 头、多 Cookie 串与 `handsome.eu.org` 分享链接，自动解双编码并规范 `%2B`/`%2F`/`%3D`；内置二维码 URL 严格校验、HTML 签到结果状态机及探针身份解析器。
  - `CanvasAccountStore.ets`：账号/分组/勾选/置顶持久化 + HarmonyOS `@kit.AssetStoreKit` 安全存储（含 AES 对称加密文件降级兜底）。
  - `CanvasAccountTransfer.ets`：100% 兼容 Android/iOS 版 `TongJi_Canvas` 的 `{ users, courses }` 与旧版数组 JSON 导入导出。
  - `CanvasSignInClient.ets`：基于 `@kit.RemoteCommunicationKit` (`rcp`)，为每个账号创建无状态、禁用 3xx 重定向（`autoRedirect: false`）的独立临时会话，实现真正无串 Cookie 的并发批量签到与探针身份验证。
  - `CanvasHistoryStore.ets`：保留最近 50 次签到明细，支持一键生成人类可读汇总与诊断日志。
- **HarmonyOS 原生界面** (`entry/src/main/ets/pages/canvas/`):
  - `CanvasHomePage.ets`（路由 `CanvasSignIn`）：账号与课程分组管理、全选/反选、置顶、手动粘贴 Cookie/分享链接、在线校验、剪贴板与 `.json` 文件备份导入导出、底部悬浮「登录添加 + 一键扫码签到」操作栏。
  - `CanvasLoginPage.ets`（路由 `CanvasLogin`）：ArkWeb 同济统一身份认证登录，登录前自动清理 Cookie，支持手机/电脑版 UA 切换与视口适配（支持微信扫码登录），回跳 Canvas 后自动轮询捕获并验证 `姓名(学号)`。
  - `CanvasBatchSignPage.ets`（路由 `CanvasBatchSign`）：集成 `@kit.ScanKit`（含相册识码），绿/红堆叠进度条、实时逐账号结果、离线只读 HTML 预览、**仅针对失败/过期/网络异常账号扫码补签**、复制汇总/诊断。
  - `CanvasHistoryPage.ets`（路由 `CanvasHistory`）：签到历史列表与详情查看、单条删除、清空全部。
- **主壳层与系统能力集成**：
  - 声明 `ohos.permission.CAMERA` 权限，注册 4 条 `router_map.json` 路由与桌面长按快捷方式 `menu_canvas_signin`。
  - 在「功能」页首位与「首页」新增 Canvas 课堂签到快捷卡片（含一键直接扫码）及设置开关。

---

## V1.0.3（原 V3）— 同济 1 系统课表/考试导入、Canvas 作业同步与统一认证适配

- **同济课表/考试与 Canvas 作业纯函数解析器** (`entry/src/main/ets/utils/tongji/TongjiScheduleParser.ets`):
  - `parseWeekExpression`：支持 `"1-16周"`、`"1-15单周"`、`"2-16双周"`、`"1,3,5-8周"` 等同济常见周次格式。
  - `normalizeTongjiWeekday` & `toSundayWeekStart`：将同济 `1..7`（周一至周日）与周一开学日期精确对齐至本地课表 `0..6` 网格，彻底杜绝 1 天偏移。
  - `parseTongjiTimetableItems`、`parseTongjiExamItems`、`parseCanvasTodoItems`：统一格式化为 `classAttribute[]`、`examAttribute[]`（`YYYY-MM-DD HH:mm~HH:mm`）与 `TodoItem[]`。
- **同济 1 系统在线导入** (`entry/src/main/ets/pages/GetSchedule.ets`、`Schedule.ets`、`ExamDetail.ets`):
  - 入口地址全面切换为 `https://1.tongji.edu.cn/myCourses` 与 `https://1.tongji.edu.cn/myExams`。
  - 采用同源接口优先 + DOM 表格兜底的双路径提取策略，支持新建学期与覆盖/追加已有学期。
- **同济 Canvas 作业 DDL 导入** (`entry/src/main/ets/pages/GetHomework.ets`、`Todo.ets`、`TodoStorage.ets`):
  - 将原中科大 Blackboard 导入改造为同济 `https://canvas.tongji.edu.cn` 作业导入，支持单作业详情页提取以及通过 `/api/v1/users/self/todo`、`/api/v1/users/self/upcoming_events` 批量去重导入待办作业；待办渠道名称由「BB系统」更新为「Canvas」。
- **同济统一身份认证自动填充** (`entry/src/main/ets/utils/tools.ets`):
  - 升级 `fillInformationJS`，兼容同济 `iam.tongji.edu.cn` / `ids.tongji.edu.cn` 表单（通过原生 `HTMLInputElement.prototype.value` setter 触发 Vue/React 响应式更新），检测到验证码时仅填充不盲点提交。

---

## V1.0.4 — 同济企业微信「工作台」UI 重构与服务扩容

- **同济蓝视觉主题与工作台卡片**：
  - 将默认主题色升级为「同济蓝」（`#0B4EA2` / 浅底 `#EBF2FC` / 深底 `#0E203B`），页面底色调整为同济工作台浅冰蓝（`#EFF4FB`），底栏页签由「功能」更名为「工作台」。
  - 重构 `GridComponent.ets` 为标准 4 列工作台卡片布局，弱化分组标题、统一圆角图标底框（`46×46vp`）并支持 2 行居中标签完整展示。
- **34 组同济蓝矢量 SVG 图标**：
  - 新增 `scripts/generate_tj_icons.mjs`，生成 34 组浅色（`#0B4EA2`）与深色（`#64A8FF`）同济蓝矢量图标。
- **同济工作台 6 大分区服务**：
  - 重写 `Links.ets` 为 6 大分区：**快捷工具**（原生 Canvas 签到、本地课表、考试倒计时、待办与作业、机考自测）、**教学服务**（1 系统、Canvas、学生课表、课程成绩、考试安排、评教评学、四六级成绩、我的体锻、离校申请、电子证明、补办学生证、本科生院/研究生院）、**信息化服务**（同济同学、一卡通、自习教室查询、同济邮箱、5G专网/VPN、同济消息中心、同济云盘、统一身份认证、软件与镜像）、**图书资源服务**（书目查询、空间预约、我的图书、同心汇采）、**学工与行政服务**（成长档案、就业应用、创新创业、卓越星、济晓舍、师生出国境、一网通办）、**生活与实验服务**（体育场馆预约、班车预约、校医院/疫苗、实验室预约、校园地图、学习与计算工具）。

---

## V1.0.5 — 支持从 BatchTJ 导出账号一键导入（含实时预览与在线校验）

- **BatchTJ 全格式容错解析** (`entry/src/main/ets/utils/canvas/CanvasAccountTransfer.ets`、`CanvasAccountStore.ets`):
  - 新增 `parseBatchTjBackup()` 与 `importBatchTjWithOptions()`：完整兼容 Android/iOS BatchTJ 导出的 `{ users, courses }`、旧版数组 `[{ displayName|name, accessToken|token }]`、单条对象以及 `handsome.eu.org` 分享链接；自动清理 UTF-8 BOM 与聊天转发夹带的前后说明文字。
  - 新增 `mergeCourseMembers()`：课程分组导入时自动合并已有成员而非覆盖；支持可选并发在线校验 Cookie 并自动补全 `姓名(学号)`，精确统计新增/更新/跳过/校验失败数量。
- **醒目易用的导入界面** (`entry/src/main/ets/pages/canvas/CanvasHomePage.ets`):
  - 在 Canvas 签到页顶部快捷栏、空状态卡片、顶栏图标及底部「添加 / 导入」菜单均提供直达「从 BatchTJ 导入」的入口。
  - 新增专用 BatchTJ 导入面板：支持一键读取剪贴板、选择 `.json/.txt` 文件、直接粘贴文本框，实时展示待导入账号和课程分组预览，一键确认导入。

---

## V1.0.6 — 一级直达「剪贴板导入」（HarmonyOS `PasteButton` 安全控件）

- **精简交互、消除二级菜单** (`entry/src/main/ets/pages/canvas/CanvasHomePage.ets`):
  - 删除「从 BatchTJ 导入」入口及对应的二级导入弹窗与嵌套操作菜单。
  - 在 Canvas 签到主页顶部直接放置一级 **「剪贴板导入」** 栏，采用 HarmonyOS NEXT 官方安全控件 **`PasteButton`**，彻底解决真机直接调用 `getSystemPasteboard().getData()` 报 201 权限错误的问题；点击一次即可直接解析并导入 `{"users":[{"displayName":"...","accessToken":"_canvas_middle_session=..."}]}` 格式的全部账号并立即刷新列表。
  - 手动输入签到链接弹窗的粘贴按钮同样升级为 `PasteButton`。

---

## V1.0.7 — Canvas 签到页排版修复与深浅色 UI 精修

- **修复文字截断与顶部留白** (`entry/src/main/ets/pages/canvas/CanvasHomePage.ets`):
  - 将原 1×4 拥挤按钮行改为 **2×2 带图标圆角快捷格**（`剪贴板导出`、`新建课程分组`、`手动填 Cookie`、`输入签到链接`），彻底消除 `剪贴...`、`新建...` 截断问题。
  - 修复 `Scroll` 默认居中导致的标题栏下方大块留白（显式 `.align(Alignment.Top)`）。
- **深浅色质感全面升级**：
  - 深色模式下同济蓝文字与操作链接自动提亮为 `#5CA4FF`，主按钮升级为 `#2078F0 -> #0B4EA2` 同济蓝渐变胶囊。
  - 账号列表升级为无冗余套娃卡片的分组列表样式，新增首字圆形头像徽章、凭证状态圆点与浅蓝「管理」标签。

---

## V1.0.8 — 精简首页杂项 + 华为账号与华为云端凭据同步

- **移除杂项功能**：
  - 删除「每日签到」卡片、「图鉴」页面（`CheckinCollection.ets`、`CheckIn.ets`）、设置页对应开关以及关于页 7 连击彩蛋（`About.ets`），让首页与设置页更纯净专注。
- **华为账号登录与华为云端凭据同步** (`entry/src/main/ets/utils/HuaweiCloudVault.ets`、`entry/src/main/ets/pages/HuaweiAccountPage.ets`):
  - 在设置页顶部新增「华为账号与云同步」直达入口（路由 `HuaweiAccount`）。
  - 集成 `@kit.AccountKit` 华为账号登录/退出。
  - 基于 HarmonyOS `@kit.AssetStoreKit` (`SYNC_TYPE = TRUSTED_ACCOUNT`) 实现同济统一身份认证账号密码与 Canvas 课堂签到账号的端到端加密分片云同步与一键恢复，支持变更时自动同步。
  - 新增 AES-128-CBC 口令加密的 `.tjvault` 文件备份与恢复，可通过系统文件选择器直接存入华为云盘或跨设备还原。

---

## V1.0.9 — 修复华为账号登录 `client_id` 配置与云同步通道状态展示

- **修复 `Invalid clientId or profile (1001502003)`** (`entry/src/main/module.json5`、`entry/src/main/ets/utils/HuaweiCloudVault.ets`):
  - 在 `entry/src/main/module.json5` 的 `module.metadata` 中补齐 Account Kit 所需的 `client_id` 元数据（与当前签名 Profile 的 `app-identifier` 对齐）。
  - 规范 `LoginWithHuaweiIDRequest` 标准参数（`PS256`、`util.generateRandomUUID()` 生成 `state` / `nonce`），并使用当前页面的 `UIAbilityContext`。
  - 完善全部 Account Kit 错误码（`1001502003`、`1001500001`、`1001502014`、`1001502012`、`1001502001`、`1001502005`、`1001500002`、`1001502009`）的清晰中文说明。
- **云同步状态透明化** (`entry/src/main/ets/pages/HuaweiAccountPage.ets`):
  - 在「华为云凭据同步」卡片中新增「同步通道」显示（如 `华为账号云同步 (TRUSTED_ACCOUNT)`）与错误/成功语义着色提示横幅。

---

## V1.0.10 — 绑定正式华为 AGC OAuth 2.0 Client ID

- **正式 Account Kit 配置** (`entry/src/main/module.json5`):
  - 将 `module.metadata` 中的 `client_id` 更新为华为 AppGallery Connect 后台正式 OAuth 2.0 Client ID（`6917624410127454818`），并递增 `versionCode` 至 `1000010` 以刷新系统 Account Kit 鉴权缓存。

---

## V1.0.11 — 精简华为云同步页 + 同济蓝第三方网页加载界面全面美化

- **精简华为云凭据同步** (`entry/src/main/ets/pages/HuaweiAccountPage.ets`、`entry/src/main/ets/utils/HuaweiCloudVault.ets`):
  - 移除依赖 AGC 手动证书签名的独立 Account Kit 登录按钮及冗余 `client_id` 配置，页面聚焦于直接复用本机系统华为账号的 `AssetStoreKit (TRUSTED_ACCOUNT)` 云密钥链同步与华为云盘 `.tjvault` 加密文件备份，清爽零报错。
  - 设置页入口更名为「华为云凭据同步」。
- **第三方网站加载体验重构** (`entry/src/main/ets/pages/Webview.ets`):
  - 移除原粗粉红进度条与左上角大号粉红加载圈，彻底统一为深浅色自适应的「同济蓝」现代视觉风格。
  - 新增**首屏沉浸式同济蓝加载过渡卡片**（双层光晕动效环 + 网站标题 + 安全域名胶囊 + 渐进式线性进度条与连接阶段文字），在 `onFirstContentfulPaint` 或进度达标后平滑淡出，告别白屏闪烁。
  - 顶栏升级为「标题 + 当前域名」双行显示；页内二次跳转仅展示顶部 3vp 同济蓝渐变细进度条与右上角非阻塞悬浮小胶囊。
  - 重构网络加载失败界面为现代卡片样式，统一下载进度胶囊配色为同济蓝。

---

## V1.0.12 — 工作台深度精简与现代同济蓝 UI 重构

- **精准移除 17 项冗余服务并重组 4 大高频分区** (`entry/src/main/ets/constants/Links.ets`、`entry/src/main/ets/utils/FunctionOrder.ets`):
  - 删除：考试倒计时、机考自测、学生课表、同济同学、5G专网 / VPN、软件与镜像、书目查询、同心汇采、学生成长档案、就业应用、创新创业服务、济晓舍、师生出国境、一网通办、校医院 / 疫苗、实验室预约、学习与计算工具。
  - 重组为 4 大清爽分区：**快捷工具**（3 项）、**教学服务**（11 项）、**信息化服务**（6 项）、**图书与生活**（6 项，整合空间预约、我的图书、体育场馆预约、班车预约、校园地图、卓越星）。
  - 为 `FunctionOrder.refreshFunc()` 增加旧索引越界自动过滤保护，避免删减入口后历史统计异常。
- **工作台视觉全面重构** (`entry/src/main/ets/view/GridComponent.ets`、`entry/src/main/ets/pages/Index.ets`):
  - 顶部分区导航由旧版下划线文字升级为**同济蓝渐变圆角胶囊标签**（带平滑联动滚动）。
  - 「快捷工具」升级为**专属 3 列精选大卡**（微描边浅蓝卡片 + 悬浮图标块 + 标题与副标题），彻底消除 4 列空位。
  - 其余分区卡片统一新增左侧同济蓝竖向强调条、右侧数量徽章、48×48vp 圆角微描边图标底框、柔光投影与按压缩放反馈；优化「最常访问」无记录时的友好引导文案。

---

## V1.0.13 — 极简 Bento 工作台重构 + 移除「最常访问」与 9 项低频入口

- **再精简 9 项入口 & 移除「最常访问」** (`entry/src/main/ets/constants/Links.ets`、`entry/src/main/ets/pages/Index.ets`):
  - 删除：考试安排、评教评学、学生离校申请、学生电子证明、教务与院系、同济消息中心、统一身份认证、校园地图、卓越星；彻底移除「最常访问」功能区与顶栏标签。
  - 保留 17 项核心高频服务，组成 **3 + 6 + 4 + 4** 全满行零空位结构，并为全部 17 项补充功能副标题。
- **旗舰级 Bento 视觉重构** (`entry/src/main/ets/view/GridComponent.ets`、`Index.ets`、`tj_cet.svg`):
  - 顶部分区栏重构为 **全宽 4 等分胶囊导航**，文字不再被右边界裁切。
  - 「快捷工具」升级为**同济蓝渐变主卡 + 3 列浮白小卡**；「教学服务」升级为 **3×2 带副标题卡片矩阵**；「信息化服务」与「图书与生活」升级为 **2×2 横排 Bento 卡片**。
  - 修复 `tj_cet.svg` 中 `<text>` 在 ArkUI 下不显示的问题，重写为纯 `<path>` 矢量 `CET` 图标。

---

## V1.0.14 — 再精简 3 项入口 + 实测修复全部同济服务网址与 WebView 兼容性

- **精简工作台为 14 项（3 + 4 + 3 + 4 全满行）** (`entry/src/main/ets/constants/Links.ets`):
  - 删除「课程成绩」「补办学生证」「自习教室查询」。
- **全量实测修复失效/错配的同济服务网址** (`Links.ets`、`Index.ets`):
  - **一卡通**：失效域名 `ecard.tongji.edu.cn` → **`https://yikatong.tongji.edu.cn/`**
  - **空间预约**：失效旧路径 `www.lib.tongji.edu.cn/index/fw/kjyy.htm` → 原生 H5 **`https://space.tongji.edu.cn/h5/`**
  - **我的图书**：切换为图书馆官网真实个人看板 **`https://www.lib.tongji.edu.cn/my/home/dashboard`**
  - **班车预约**：失效域名 `hq.tongji.edu.cn` → 双入口（**同济一网通办 `https://all.tongji.edu.cn`** + **嘉定校区时刻表 `https://jiading.tongji.edu.cn`**）
  - **同济云盘**：失效域名 `pan.tongji.edu.cn` → **`https://yunpan.tongji.edu.cn/anyshare/`**
  - **体育场馆预约**：错指体锻 `ty.tongji.edu.cn` → **`https://stadium.tongji.edu.cn/`**
  - **个人中心**：证书已过期的 `myportal.tongji.edu.cn` → **`https://all.tongji.edu.cn`**
- **WebView 校园门户兼容性升级** (`entry/src/main/ets/pages/Webview.ets`):
  - 开启 `mixedMode(MixedMode.All)`、`databaseAccess`、`fileAccess` 与 `multiWindowAccess` + `onWindowNew`，解决同济校内站点混载资源被拦截以及 `target="_blank"` / `window.open()` 点击无响应的问题。

---

## V1.0.15 — 删除「我的图书」+ 原生离线高清「时刻表」页面

- **工作台再精简为 13 项（3 + 4 + 3 + 3 全满行）** (`entry/src/main/ets/constants/Links.ets`、`entry/src/main/ets/utils/PageRouter.ets`):
  - 删除「我的图书」，第四分区精简为「校园生活」（空间预约、体育场馆预约、班车预约）。
  - 将班车预约二级项「嘉定校区时刻表」更名为「时刻表」，并美化多入口选择弹窗为同济蓝圆角卡片风格。
- **原生离线「时刻表」页面** (`entry/src/main/ets/pages/BusSchedulePage.ets`、`router_map.json`、`bus_schedule_1/2/3.png`):
  - 精准裁切三张出行时刻表顶部二维码与原作者信息，按严格顺序内嵌：**① 轨交 11 号线 → ② 轨交 14 号线 → ③ 四平路校区**。
  - 顶部提供 3 等分同济蓝胶囊快速跳转栏，每张卡片配置线路色强调条、线路列表、出行提示与纯白内框；点击任意时刻表可进入**全屏高清查看器**（支持双指缩放、双击放大/还原、拖拽平移与底部一键切换）。

---

## V1.0.16 — 删除「我的体锻」+ 个性化外观重构 + 沉浸光感三档 + 鸿蒙原生粒子特效

- **工作台 3+3+3+3 全对称精简** (`entry/src/main/ets/constants/Links.ets`):
  - 删除「我的体锻」，工作台 4 大分区全部为 3 项满行（共 12 项核心服务）。
- **个性化外观 UI 全面重构** (`entry/src/main/ets/pages/ThemeSetting.ets`、`entry/src/main/ets/utils/BgImageManager.ets`):
  - 删除旧版「更改主题色」色环与取色浮层，全局锁定统一「同济蓝」配色体系，清除自定义背景中的旧占位图。
  - 按全应用 Bento 卡片语言重绘外观模式（3 列卡片）、自定义背景图、分栏布局（2 列卡片）与顶部实时光感预览舞台。
- **沉浸光感三档调节 + 鸿蒙原生粒子特效** (`entry/src/main/ets/view/ImmersiveAtmosphere.ets`、`entry/src/main/ets/pages/Index.ets`):
  - 新增「沉浸光感强度」**强 / 均衡 / 弱** 三档，同步联动 HarmonyOS 原生 `hdsMaterial.MaterialType.IMMERSIVE`（`EXQUISITE` / `GENTLE` / `SMOOTH`）与双层同济蓝径向环境光晕。
  - 新增基于 ArkUI 原生 **`Particle`** 组件的 GPU 光点粒子特效（支持独立开关），发射率、粒径与透明度随沉浸光感三档实时联动。

---

## V1.0.17 — 修复顶部状态栏分割线与蓝色圆点遮挡问题

- **状态栏零接缝沉浸融合** (`entry/src/main/ets/view/ImmersiveAtmosphere.ets`、`entry/src/main/ets/pages/Index.ets`):
  - 为 `ImmersiveAtmosphere` 及其顶部柔光层补齐 `expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])` 并移除截断安全区的 `.clip(true)`，使顶部同济蓝光感从状态栏顶端无缝过渡至正文，彻底消除状态栏下方水平分割线。
  - 将 `ImmersiveAtmosphere` 下沉至 `HdsNavigation` 之后，并将 `TabContent` 与 `HdsNavigation` 背景设为透明，避免卡片发灰泛蓝或被前景元素遮挡。
- **消除蓝色大圆点，升级为细腻星光微粒** (`particle_star.png`、`ImmersiveAtmosphere.ets`):
  - 移除导致粒子越变越大的 `scale.updater: ParticleUpdater.RANDOM` 与硬边蓝色 `ParticleType.POINT`，改用自定义柔光冰白四芒星 `particle_star.png`（`ParticleType.IMAGE` + 固定细腻尺寸），仅在顶部背景光感区微光闪烁。

---

## V1.0.18 — 全应用液态毛玻璃通透自定义背景 + 移除分栏模式 + 全组件自适应高度

- **移除「分栏布局模式」与全界面自适应高度** (`ThemeSetting.ets`、`GridComponent.ets`、`Index.ets`、`BusSchedulePage.ets`):
  - 删除「分栏布局模式」配置项（主导航固定自动响应）。
  - 移除工作台 Bento 卡片、外观预览舞台与选项卡片的写死固定高度，全部改为内容驱动的自适应高度与最小高度约束，彻底杜绝大字号或不同屏幕下的截断。
- **全应用液态毛玻璃自定义背景架构** (`BgImageManager.ets`、`CardContainer.ets`、`GridComponent.ets`、`ThemeSetting.ets`、`Index.ets`、`Schedule.ets`、`Todo.ets`、`Canvas*.ets`、`HuaweiAccountPage.ets`、`BusSchedulePage.ets`、`About.ets`):
  - 移除旧版前景盖图假透明方案，升级为 HarmonyOS NEXT 原生 **液态玻璃架构**：`backgroundBlurStyle` 背景模糊 + 可调透明度玻璃底色 + `0.8vp` 玻璃高光描边。
  - 在「个性化外观」提供 4 个一键透明风格预设（**晶莹全透 / 轻薄液态 / 柔和磨砂 / 护眼暗透**）及「卡片通透度」「毛玻璃模糊强度」「背景亮度」三滑块实时预览。
  - 贯通首页、工作台、设置、课表、待办、Canvas 签到、时刻表、华为云同步与关于页，开启背景图后所有页面卡片均通透呈现底层壁纸且前景文字清晰锐利。

---

## V1.0.19 — 修复壁纸模式下子页面透视叠影与「帮助」页布局溢出

- **子页面独立不透明壁纸底层** (`entry/src/main/ets/view/NavWallpaperBackdrop.ets`、`BgImageManager.ets` 及全部 `NavDestination` 页面):
  - 修复开启自定义壁纸后打开「帮助」等子页面时，因 `NavDestination` 设为 `Color.Transparent` 导致底层设置页/主页/浮岛 TabBar 透视叠影、侧滑残影及毛玻璃采样串色的问题。
  - 全部 24 个 `NavDestination` 子页面统一升级为 100% 不透明底色 (`BackgroundImage.pageBgColor`) + 独立全屏壁纸底层 (`NavWallpaperBackdrop()`) + 上下安全区扩展 (`expandSafeArea(TOP, BOTTOM)`)。
  - 新增 `titleBarBlurStyle` 标题栏磨砂保底，即使在 0 模糊「晶莹全透」预设下，滚动页面内容也不会与标题文字重影。
- **「帮助」页面布局修复** (`entry/src/main/ets/pages/Help.ets`):
  - 移除 `List` 上 `width('100%') + margin({ left: 12, right: 12 })` 导致的卡片右侧溢出裁切问题。
  - 标题文本补齐 `layoutWeight(1)` 避免长标题将右侧箭头挤出卡片，并补充底部安全区扩展与弹性回弹。

---

## V1.0.20 — 二级页面壁纸 0ms 秒开防掉帧优化 + 精简锁定晶莹通透参数

- **共享内存 `PixelMap` 预解码零延迟引擎** (`BgImageManager.ets`、`NavWallpaperBackdrop.ets`、`Index.ets`、`ThemeSetting.ets`):
  - 启动及换图时将静态壁纸一次性下采样预解码至最长边 ≤ 1440px 的共享内存 `image.PixelMap`（动图自动回退 URI 播放动画），主页与所有 `NavDestination` 子页面统一绑定 `BackgroundImage.displayPic` + `.syncLoad(true)`。
  - 彻底消除打开「帮助」「存储空间管理」等二级页面时重复从磁盘解码大图造成的短暂空白无背景与切页掉帧卡顿，实现 0ms 首帧直出与 120fps 流畅过渡。
- **锁定精修最佳晶莹通透参数并简化「个性化外观」UI** (`BgImageManager.ets`、`ThemeSetting.ets`、`Help.ets`):
  - 移除冗余的 4 档预设按钮与多组滑块，直接锁定最佳观感组合：**卡片通透度 30%（`0.70` 晶莹玻璃底色） / 无模糊 / 基础亮度 87% / 深色模式自动降亮**，并以简洁的参数胶囊展示。
  - 取消子页面标题栏的 GPU 实时模糊（彻底消除顶部暗蓝/灰紫横条与切页渲染开销），改为与卡片高度统一的清透玻璃标题栏（浅色 `#B8FFFFFF` / 深色 `#C20E192B`）与 `0.85vp` 晶莹高光玻璃边框。

---

## V1.0.21 — 修复课表/考试在线导入「没有权限」+ 重构同济 1 系统三层网页提取引擎

- **修复同济 1 系统「没有权限」报错** (`Schedule.ets`、`ExamDetail.ets`、`GetSchedule.ets`):
  - 移除直连无效深度路由 `1.tongji.edu.cn/myCourses` 与 `/myExams`，统一跳转同济 1 系统正式入口 `https://1.tongji.edu.cn/`，并显式传递导入模式（`schedule` / `exam`）。
  - 为 `GetSchedule.ets` 补齐 `databaseAccess`、`fileAccess`、`MixedMode.All` 与 `onWindowNew` 新窗口站内承接，支持在同济 1 系统内自由切换至「我的课表」「我的考试」页面。
- **三层网页提取引擎 + 真实异步回调桥接** (`GetSchedule.ets`、`TongjiScheduleParser.ets`):
  - 通过 `javaScriptProxy` (`infoProvider.onExtractResult`) 替代无法等待 Promise 的 `runJavaScript` 返回值，彻底解决异步抓取返回空对象的问题。
  - 层 1：无侵入式 XHR/Fetch 响应被动观测（进入课表/考试页时自动缓存真实 JSON）；层 2：自动携带 `sessionStorage` Token 与 `currentTermCalendar` 调取同济 1 系统真实 `findStudentTimetab` 与考试接口；层 3：兼容 ElementUI 分离表头 `.el-table`、`rowspan` 合并行周课表网格及课程列表的智能 DOM 提取。
  - 增强 `formatExamRangeString` 对中文日期（`YYYY年MM月DD日`）及日期时间合并字段的解析能力。

---

## V1.0.22 — 消除考试/课表页底部白条 + 修复待办导入 Canvas 课程作业失败

- **彻底消除高标题栏子页面底部白条** (`entry/src/main/ets/view/NavWallpaperBackdrop.ets`):
  - 修复 `NavDestination.background()` 按内容区高度（屏幕高度减去标题栏高度）布局导致「考试信息」「本地课表」等页面底部出现与标题栏等高白条的问题：通过 `display.getDefaultDisplaySync()` 计算真实全屏 vp 高度并从 `(0, 0)` 铺满至屏幕底端，随窗口尺寸变化自动同步，与首页壁纸 100% 像素对齐。
- **重构 Canvas 课程作业多源异步导入引擎** (`entry/src/main/ets/pages/GetHomework.ets`):
  - 改用 `javaScriptProxy` (`infoProvider.onHomeworkResult`) 替代无法等待 Promise 的 `runJavaScript` 回调，并统一剥离 Canvas API 的 `while(1);` 防劫持前缀。
  - 并发覆盖 Canvas `/api/v1/planner/items`、`/users/self/todo`、`/users/self/upcoming_events`、`/users/self/missing_submissions`、在修课程近期/未交作业、单作业/课程作业页及页面 DOM 兜底，导入成功后自动返回待办页并刷新列表。

---

## V1.0.23 — 根治子页面底部 80px 白条 + 修复 Canvas 作业重复写入 + 毛玻璃可读性精调

- **彻底根除全部 25 个子页面底部白条** (`NavWallpaperBackdrop.ets`、`Index.ets` 及全部 `NavDestination` 页面):
  - 使用 HarmonyOS ArkUI API 20+ 官方 `BackgroundOptions.ignoresLayoutSafeAreaEdges: [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM]`（导出 `NAV_WALLPAPER_BG_OPTIONS`）并同步补齐 `HdsNavigation` 的上下安全区忽略，彻底解决 `.background(CustomBuilder)` 被系统底部安全区裁切 79~80px 露出白条的问题。
- **修复 Canvas 作业重复导入并自动清理已有重复项** (`GetHomework.ets`、`TodoStorage.ets`):
  - 修复 `TodoStorage.getItems()` 返回共享缓存数组引用、`addItem(candidate)` 后又重复 `existing.push(candidate)` 导致每条作业被写入两次的缺陷。
  - 在 JS 提取与 ArkTS 入库双端均改为按 **Canvas 资源唯一 URL（`/courses/<id>/assignments/<id>`）+ 分钟级 UTC 截止时间** 严格去重，并在 `TodoStorage.loadTodo()` 启动时自动去重清理已有重复条目。
- **按 HarmonyOS NEXT 最佳实践微调毛玻璃透明度与可读性** (`BgImageManager.ets`、`ThemeSetting.ets`):
  - 恢复最轻量级系统柔焦 `BlurStyle.COMPONENT_ULTRA_THIN` 柔化卡片后方锐利插画线条，搭配 `75%` 奶白通透玻璃底色（`25%` 透度，深色模式 `72%`）、`82%` 壁纸基础亮度与 `0.9vp` 晶莹亮边，标题栏继续保持无暗色横条的清透玻璃配色。

---

## V1.0.24 — 移除全部自定义背景功能 + 首页右上角卡片设置 + 抬高底部悬浮胶囊

- **彻底移除所有自定义背景相关功能** (`BgImageManager.ets`、`ThemeSetting.ets`、`CleanStorage.ets`、`NavWallpaperBackdrop.ets`、`Index.ets`):
  - 删除「个性化外观」中的自定义背景图片卡片与图片选择器，删除「存储空间管理」中的「删除背景图片」项，并在启动初始化时自动清理历史壁纸文件。
  - 全应用回归纯净稳定的 HarmonyOS 原生浅/深色卡片 + 同济蓝沉浸光感与星光粒子特效。
- **首页卡片开关迁移至首页右上角** (`SettingsSources.ets`、`Index.ets`):
  - 从「设置」页删除「显示今明两日课程」「显示考试信息」「显示待办事项」「显示 Canvas 课堂签到卡片」四项。
  - 在「首页」右上角菜单栏新增设置按钮，点击弹出半模态面板（`homeSettingsSheet`）即可即时开启或关闭对应首页卡片。
- **抬高底部悬浮胶囊** (`Index.ets`):
  - 参考华为应用市场底部悬浮栏高度，恢复 `HdsNavigation` 底部安全区留白并将 `barFloatingStyle.barBottomMargin` 由 `5vp` 抬高至 `18vp`。

---

## V1.0.25 — 全应用操作逻辑与现代 UI 视觉体系全面升级

- **全局色彩与卡片层级规范升级** (`color.json`、`dark/color.json`、`CardContainer.ets`):
  - 更新浅/深色语义色板（浅色 `#F2F5FA` 画布 + `#111827` 炭灰主字、深色 `#0D111A` + `#171E2E` 层次卡面），`CardContainer` 升级为 22vp 圆角 + 0.6vp 极细描边 + 浅色轻投影。
- **首页仪表盘与操作流重构** (`Index.ets`):
  - 新增顶部「今日概览」四联快捷直达条（日期/教学周 + 今日课程 / 待考 / 待办 / 扫码签到 1 键直达）。
  - 所有卡片升级为左对齐同济蓝竖条标题栏；在首页设置中关闭任意卡片后彻底隐藏不再残留空标题栏。
  - 待办卡片支持直接在首页一键勾选完成；考试与待办自动限高预览并附带「查看全部」入口；紧凑化空状态并附带直达导入按钮。
- **设置页、考试页与待办页精细化改造** (`Index.ets`、`ExamDetail.ets`、`Todo.ets`):
  - 设置页升级个人资料卡与明确「编辑账号」按钮，补齐分组标题与 52vp 舒适行高，三大主页列表统一 `contentEndOffset(118)` 避让底部悬浮胶囊。
  - 「考试信息」升级为左侧紧迫度倒计时徽章（≤3天红 / ≤7天橙 / >7天同济蓝），自动过滤无意义的 `TJ_EXAM_*` 内部占位编号并新增顶部待考统计条。
  - 「待办事项」将 Canvas 原始长链接收拢为可点击的「打开 Canvas 作业详情 ↗」按钮，一键在内置浏览器打开对应作业页。

---

## V1.0.26 — 同济高频实用功能矩阵全面拓展

- **同济 5.0 绩点计算器** (`TongjiGpaUtils.ets`、`GpaCalculatorPage.ets`、`tj_gpa.svg`):
  - 严格采用同济大学官方 5.0 制绩点换算体系（优 5.0 / 良 4.0 / 中 3.0 / 及格 2.0 / 不及格 0.0），同步实时输出标准 4.0 制换算、加权均分与总学分。
  - 支持从本地默认学期课表一键导入课程与学分，支持按等级或百分制双模式输入、0.5 学分微调与持久化保存，并内置「目标绩点反推器」辅助保研/奖学金规划。
- **嘉定班车实时下一班倒计时** (`TongjiBusSchedule.ets`、`BusSchedulePage.ets`):
  - 在「时刻表」顶部集成实时发车倒计时雷达，内置 11 号线（上海汽车城短驳车 / 嘉定 112 路 / 嘉定 132 路）与 14 号线（嘉定 DZ1 / 北安跨线 / 822 路）2026.09.14 VER 15.6 全量工作日/双休日时刻表。
  - 自动识别工作日与双休日，支持「学校出发 ↔ 地铁返回」与轨交线路一键切换，每 15 秒刷新并按最近发车时间自动排序，下方完整保留三张高清可缩放原图时刻表。
- **期末专注自习计时器** (`StudyFocusPage.ets`、`tj_focus.svg`):
  - 自动拉取本地已导入的期末考试科目与课表课程作为一键专注标签，支持 25/45/60 分钟番茄钟与自由正计时，提供圆环进度与本地今日/累计专注足迹持久化。
- **全局高频细节打磨** (`Index.ets`、`Todo.ets`、`Links.ets`、`GridComponent.ets`、`router_map.json`):
  - 工作台「快捷工具」升级为 3×2 对称六宫格（Canvas 签到、本地课表、待办与作业、同济绩点、专注自习、嘉定时刻表）。
  - 首页顶部日期/教学周升级为可点击「同济 12 节次作息时间表」半模态弹窗，实时展示学期进度条与「上课中 / 下一节」高亮。
  - 待办事项页右下角新增 54vp 同济蓝悬浮 `+` 按钮，方便单手快速新建待办。

---

## V1.0.27 — 深色模式全面精调 + 网页自动深色常驻隐藏 + 设置页架构重构

- **全局深色模式视觉体验深度优化** (`dark/color.json`、`BgImageManager.ets`、`CardContainer.ets`、`ImmersiveAtmosphere.ets`、`GridComponent.ets`、`Schedule.ets`、`BusSchedulePage.ets`、`GpaCalculatorPage.ets`、`CleanStorage.ets`、`ThemeSetting.ets`):
  - 建立清晰的三层 OLED 暗色表面层次（`#0A0E17` 深夜底色 / `#141C2B` 卡片 / `#1C273D` 内嵌卡片 / `#0F1624` 内凹信息区）与全应用统一 `0.6vp` 细描边（`#26344C`），新增自适应 `accentColor`（`#60A5FA`）与 `switchColor`（`#3B82F6`），消除深色下暗蓝开关与文字对比度不足问题。
  - 补齐 `dark/media/tj_gpa.svg` 与 `dark/media/tj_focus.svg`（`#64A8FF`），使工作台全部 15 枚同济矢量图标在深色模式下统一锐利明亮。
  - 为课表彩色课程块、嘉定班车时刻表图片内框增加深色护眼柔光亮度调节（`0.86–0.90`），优化深色顶部星光沉浸氛围梯度。
- **默认开启并隐藏「网页自动深色模式」** (`Webview.ets`、`GetSchedule.ets`、`GetHomework.ets`、`GetLibrary.ets`、`SyncFallbackPage.ets`、`CanvasLoginPage.ets`、`BgImageManager.ets`):
  - 全应用 6 处 WebView 统一无条件启用 `.darkMode(WebDarkMode.Auto)` 与 `.forceDarkAccess(true)`，并设置 `.backgroundColor(BackgroundImage.pageBgColor)` 消除深色模式下打开网页瞬间的白屏闪烁；在设置页彻底隐藏该选项。
- **设置页功能重构（去冗余 + 补刚需）** (`SettingsSources.ets`、`Index.ets`、`string.json`、`help.json`):
  - **精简移除**：隐藏「网页自动深色模式」、移除冗余的「默认浏览器标识」（内置浏览器已支持按站点自动匹配及页内切换）、移除过时的「退出应用」，并将 3 项零散日历条目收拢为单一「系统日历同步」半模态面板。
  - **新增刚需**：顶部账号卡新增「Canvas 签到账号」直达与实时数量状态；「外观与显示」顶部内置 1 键即时「浅色 / 深色 / 跟随系统」切换胶囊并增加「首页显示卡片」入口；「数据与关于」新增面向普通用户的「数据备份与恢复」（ZIP 一键导出与换机恢复）；同步更新「使用帮助」中已过时的条目。

---

## V1.0.28 — 更正同济大学现行 11 节次作息时间表 + 官方校历自动识周引擎

- **全面更正为同济大学现行 11 节次作息时间表** (`ScheduleSources.ets`、`Schedule.ets`、`Index.ets`、`Links.ets`、`About.ets`、`help.json`):
  - 依据同济大学 2025–2026 学年起执行的新作息时间表（45 分钟/节，小课间 5 分钟，大课间 25 分钟，晚课自第 9 节 `18:30` 起）：
    - 上午（1–4 节）：`08:00-08:45`、`08:50-09:35`、`10:00-10:45`、`10:50-11:35`
    - 下午（5–8 节）：`13:30-14:15`、`14:20-15:05`、`15:30-16:15`、`16:20-17:05`
    - 晚上（9–11 节）：`18:30-19:15`、`19:20-20:05`、`20:10-20:55`
  - 同步修正 `Schedule.ets` 课表页左侧上午/下午/晚上比例为 `4:4:3` 与 11 行网格，更新首页「同济作息时间表」弹窗及桌面服务卡片时间引用。
- **内置同济大学多学年官方校历与自动教学周识别引擎** (`TongjiCalendar.ets`、`ScheduleManager.ets`、`Index.ets`、`Schedule.ets`、`GetSchedule.ets`、`EntryFormAbility.ets`):
  - 内置 2024–2028 学年同济官方校历（含 2026–2027 第一学期 `2026-09-14` 开学、共 18 周、第 17–18 周为期末考试周，以及第二学期 `2027-02-22` 开学），严格按周一至周日计算当前教学周（例如 `2026-12-14` 自动识别为 **第 14 周**）。
  - 首次启动与旧版默认占位学期自动按同济校历初始化；在线课表导入缺省开学日期时自动回退至同济官方校历，确保首页概览、作息进度条、本地课表与桌面服务卡片始终精准显示当前周次。

---

## V1.0.29 — 本地课表新增「课表总览」入口与每门课周数展示

- **课表总览引擎** (`TongjiScheduleOverview.ets`):
  - 实现 `formatWeekRanges()` 智能周数区间压缩（自动识别连续周 `1-16 周`、纯单周 `1-15 单周`、纯双周 `2-16 双周` 与离散多段 `1-3、5-7、10 周`）及 `buildSemesterCourseOverview()` 按课程名归并多时段排课、汇总总周数与上课状态（`active / upcoming / finished`）。
- **本地课表页「课表总览」入口与半模态面板** (`Schedule.ets`):
  - 在课表顶部工具栏与右上角菜单同步新增「课表总览」入口。
  - 面板顶部展示本学期总门数与总学分，支持搜索（课程名/教师/教室/周数）与 4 档状态筛选（全部 / 本周有课 / 未结课 / 已结课）；每张课程卡片醒目标注总上课周数与共几周、授课教师、各时段对应节次/具体时间/教室/周数，支持一键跳至未在本周的课程首周或点击时段直接进入课程详情编辑。


---

## V1.0.30 — 修复深色模式下课表课程块发暗与黑字看不清问题

- **深色模式课表视觉重构** (`Schedule.ets`、`TongjiScheduleParser.ets`):
  - 新增 `extractCourseRgb` / `courseTileBg` / `courseTileBorder` / `courseSolidAccent` 配色适配函数，自动兼容历史 `#80XXXXXX` 半透明配色与新配色。
  - 深色模式下移除 `.brightness(0.86)`，课程块采用鲜明微透彩色底（`#42RRGGBB`）+ 高亮彩色描边（`#99RRGGBB`）+ 纯白标题（`#F8FAFC`）与柔和白副标题（`#DCE6F5`），彻底解决深色模式下课程块灰暗与黑字难读问题；浅色模式保持柔和粉彩（`#D9RRGGBB`）+ 深墨文字。
  - 课程块增加 `1.5vp` 呼吸间距与居中文字排版；顶部 4 枚工具按钮微调为 `36vp`，为学期标题留出更多展示空间。

---

## V1.0.31 — 米哈游角色 Q 版深度定制（桌面图标 + 底部导航 + 空状态看板娘）

- **桌面与启动图标深度定制（A19 ·《绝区零》星见雅）** (`AppScope/resources/base/media/`、`entry/src/main/resources/base/media/startIcon.jpg`):
  - 全面替换 `icon.png`（972×972）、`icon_round.png`（圆形裁切）、`startIcon.jpg`（1024×1024）以及鸿蒙原生 `layered_image` 分层图标前景 `foreground.png` 与匹配渐变背景 `background.png`。
- **底部悬浮导航三态角色小人定制** (`entry/src/main/resources/base/media/tab0~2_*.png`):
  - **首页 (`tab0`)**：`B07`《原神》神里绫华（比心）；
  - **工作台 (`tab1`)**：`C06`《原神》雷电将军（放大镜）；
  - **设置 (`tab2`)**：`D16`《绝区零》艾莲·乔（课桌 + 彩色齿轮）；
  - 均完成透明抠图（含艾莲齿轮镂空与桌椅间隙精抠）、居中对齐及柔和去饱和未选中态生成，深浅色模式下均无白边杂色。
- **应用内空状态与异常提示看板娘全量替换（E05 ·《原神》芙宁娜草莓蛋糕）** (`entry/src/main/resources/base/media/*.png`):
  - 全量替换课表、考试、待办、叠课与恢复模式等 17 处插画（含清理旧 `.webp` 避免同名冲突与移除底面灰影，深色模式通透贴合）。

---

## V1.1.0 — GitHub 首个正式开源里程碑发布

- **「关于」页面与开源信息完善** (`About.ets`、`WantAbility.ets`、`string.json`、`TermsOfUse.html`、`IconThumbnail.png`):
  - 新增结构化「开发者与交流」卡片，展示开发者 GitHub 名称 `tht1619009395-code`、开源项目地址 `https://github.com/tht1619009395-code/TongJiDaily`（支持点击打开与一键复制），以及交流反馈 QQ 号 `1619009395`（点击一键复制并弹窗提示）。
  - 统一将「项目主页」「GitHub 点星」「联系开发者」与系统分享卡片链接指向本仓库，并更新分享缩略图 `IconThumbnail.png` 为新版星见雅图标。
- **GitHub 开源工程化整理** (`README.md`、`build-profile.json5.example`、`.gitignore`、`.github/workflows/automate-issue.yaml`、`GitHub Page.url`):
  - 撰写面向同济师生与鸿蒙开发者的完整 `README.md`（功能全览、隐私安全、构建步骤、目录结构、交流方式与 GPLv3 致谢）。
  - 提供无敏感信息的 `build-profile.json5.example` 模板并加固 `.gitignore`，清理上游残留链接与维护者指派配置，正式以 `V1.1.0` 发布。

---

## V1.1.1 — 设置新增「我的手机」硬件信息面板 + 修复隐私协议闪退

- **新增「我的手机」设备信息页** (`HuaweiDeviceSpecs.ets`、`MyPhonePage.ets`、`SettingsSources.ets`、`Index.ets`、`router_map.json`):
  - 在设置页新增「我的手机」入口（右侧实时显示当前设备商用型号）。
  - 集成 HarmonyOS 原生 `deviceInfo`（含 API 19+ `performanceClass`、API 21+ `chipType`、API 26+ `deviceColor`/`kernelVersion` 安全兜底）、`hidebug.getSystemMemInfo()`、`hidebug.getSystemCpuUsage()`、`storageStatistics`/`statfs`、`batteryInfo` 与 `display` 实时接口，并内置覆盖 Mate 80 / Pura 80 / Pura X / Mate 70 / Pura 70 / Mate 60 / Mate X / Pocket / nova / MatePad 的华为机型处理器与电池容量知识库（支持按实测内存区分 Mate 80 Pro 12GB/16GB 芯片版本）。
  - 展示 2×2 核心速览、处理器与性能详情、RAM/ROM 实时进度条、电池容量与温度/电压/电流遥测、屏幕与系统内核参数，支持一键刷新与一键复制参数摘要。
- **修复「用户协议 & 隐私政策」点击闪退** (`Webview.ets`):
  - 修复 `Webview.ets` 将 `$rawfile('TermsOfUse.html')` / `$rawfile('OpenSourceLicense.html')` 的 `Resource` 对象强制当作 `string` 并调用 `.startsWith()` 引发运行时异常闪退的问题，现将 `url`/`title` 规范化为 `ResourceStr` 并安全区分本地离线文档与在线网页。

---

## V1.1.2 — HarmonyOS NEXT & Android 双端同仓统一版本发布

- **单主干（`main`）双端一体化仓库架构** (`android/`、`.github/workflows/build-android-apk.yml`):
  - 将原生 Android 客户端（Kotlin + Jetpack Compose）并入 `main` 分支的 `android/` 目录，移除独立分支，鸿蒙端与安卓端全面统一版本号为 **`V1.1.2`（`versionCode: 1001002`）**。
  - Android 端完整复刻鸿蒙版体验：三层深浅色板、顶部三档沉浸光感与 120Hz 星光粒子、米哈游 Q 版悬浮导航栏与看板娘、同济 11 节次课表 + 官方校历 + 课表总览、Canvas CameraX/ML Kit 批量扫码签到（兼容 BatchTJ JSON）、同济 5.0 绩点计算器、嘉定班车实时倒计时、专注自习、「我的手机」硬件识别、Android Keystore 加密与 ZIP 备份恢复。
- **GitHub Actions 云端出包与双端发行文档更新** (`README.md`、`build-android-apk.yml`):
  - 配置基于 `main/android` 的 GitHub Actions 自动测试与 `.apk` 云编译工作流，打 `V*` 标签时自动发布 GitHub Release 并附带 `.apk` 安装包。
  - 全面重写 `README.md` 为双端统一介绍、下载说明与构建指南。

---

## V1.1.3 — 正式品牌焕新：「同济绳网（TJ Inter-Knot）」

- **双端品牌全面升级** (`AppScope/resources/base/element/string.json`、`entry/src/main/resources/base/element/string.json`、`About.ets`、`android/app/src/main/res/values/strings.xml`、`AboutHelpScreens.kt`、`README.md`、`.github/workflows/build-android-apk.yml`):
  - HarmonyOS NEXT 与 Android 双端桌面应用名统一焕新为 **「同济绳网」**（英文副标 **TJ Inter-Knot**），与定制版星见雅图标及米哈游 Q 版角色生态完美契合。
  - 保留统一包名 `com.tongji.daily`，确保老版本覆盖升级零数据丢失；同步更新「关于」页、欢迎语、用户协议与隐私政策、系统日历事件前缀、分享卡片、README 及 GitHub Actions 自动 Release 产物命名（`TJInterKnot_Android_V1.1.3.apk` / `TJInterKnot_HarmonyOS_V1.1.3-signed.hap`）。

---

## V1.1.4 — 鸿蒙负一屏今明课程卡片升级 & 安卓版全站 UI 深度重构

- **HarmonyOS NEXT 负一屏 & 桌面「今明课程」服务卡片全面升级** (`FormCardManager.ets`、`EntryFormAbility.ets`、`Class_schedule_dailyCard.ets`、`AddCard.ets`、`form_config.json`、`ScheduleStorage.ets`、`EntryAbility.ets`):
  - 新增 `2×2`（内置「今 / 明」胶囊一键切换）、`2×4`（负一屏默认今明双栏常驻）与 `4×4`（含智能状态条、节次时间、教室与教师信息）三尺寸自适应布局，优化深色负一屏融合底色。
  - 修复 ArkUI `@Builder` 按值传参导致卡片列表不刷新及周日/开学前跨周边界问题；接入 `formProvider.getPublishedRunningFormInfos()` + 跨进程注册表，课表变更或切回桌面时自动向负一屏和桌面卡片主动推送最新课表；定时刷新升级为每小时自动刷新（`updateDuration: 2`）。
  - 「设置 → 桌面与负一屏服务卡片」支持实时预览个人今明课程、一键唤起系统卡片管理（`openFormManager`）与立即同步。
- **Android 客户端全站 13 个 UI 文件深度重构优化** (`Theme.kt`、`MainActivity.kt`、`TongjiComponents.kt`、`HomeScreen.kt`、`WorkbenchScreen.kt`、`ScheduleScreen.kt`、`CanvasScreens.kt`、`CampusToolsScreens.kt`、`ExamTodoScreens.kt`、`SettingsScreen.kt`、`MyPhoneScreen.kt`、`WebViewScreen.kt`、`AboutHelpScreens.kt`):
  - 补全完整 Material 3 同济蓝色彩系统（消除默认 M3 紫色残留），状态栏/导航栏图标随应用内深浅色切换动态反色，修复三键导航底部悬浮胶囊遮挡问题。
  - 首页补齐快捷入口条与完整今明两日课程展示；课表改为周一为首日并显示真实公历日期与今日高亮，支持空白格快速加课与可视化星期/周数/配色编辑器；Canvas 账号卡片重排并新增扫码瞄准框与历史记录；修复班车筛选栏与工作台卡片窄屏溢出，专注番茄钟新增动态进度圆环。


---

## V2.0.0（2000000）— HarmonyOS NEXT 100% 底层自主重写与架构焕新

- **彻底 Clean-Room 去依赖化**：
  - 删除全部旧版 `DailyNic_HMOS` / USTC 遗留源码、第三方 `jsencrypt`、第三方 `module_imagepreview` HAR 模块与冗余rawfile，全工程零第三方 OHPM 依赖，协议正式切换为 **MIT License**。
  - 去重整合 17 份重复看板娘图片为单一 `mascot_furina.png`，资源目录精简至 35 项纯净自定义视觉资产。
- **HarmonyOS NEXT ArkUI 状态管理 V2 全面升级**：
  - 构建清晰的 `core/ → ui/ → ability/ → widgets/` 分层架构，使用 `@ObservedV2` + `@Trace` 打造全局属性级响应式 `AppStateStore`，彻底取代旧版 2,753 行单体 `Index.ets`。
  - 根壳采用原生 `HdsTabs` 悬浮毛玻璃胶囊底栏 + `Particle` 星光微粒三档光感背景 + 13 个 `@ComponentV2` 独立子页面（通过 `router_map.json` 声明式路由注册）。
- **鸿蒙系统能力深度原生优化**：
  - `@kit.AssetStoreKit` 硬件安全加密库：独立保护统一身份认证密码与 Canvas 令牌。
  - `@kit.FormKit` 桌面与负一屏服务卡片：重构 `ScheduleCard`（`2×2`/`2×4`/`4×4`）、`ExamCard`、`TodoCard`，采用直接响应式绑定杜绝异步渲染丢数据，深色负一屏专属 `#131B2B` 质感表面。
  - `@kit.NetworkKit` + `@kit.ScanKit` 无状态并发批量签到内核，兼容 BatchTJ / BatchTJ Web JSON 互通。
  - 自研 `PinchGesture` + `PanGesture` + 双击 `TapGesture` 高清手势看图器（用于嘉定班车高清时刻表）。
  - 全新 V2 存储引擎（`filesDir/interknot_v2/`）、`@kit.CalendarKit` 日历同步与 JSON 本地备份恢复。
- **双端版本统一**：同步对齐 Android 端版本号至 `V2.0.0` (`2000000`) 与 MIT 协议。
