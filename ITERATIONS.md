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
