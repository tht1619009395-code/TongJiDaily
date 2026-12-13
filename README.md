# 济事通（TongJiDaily_HMOS）

面向**同济大学**师生的 HarmonyOS NEXT（API 18–23 / Stage Model）原生开源校园客户端。

本项目基于以下两个优秀开源项目融合与重构：
- **[Your-USTC/DailyNic_HMOS](https://github.com/Your-USTC/DailyNic_HMOS)**（GNU GPLv3）：提供 HarmonyOS 多端 UI 架构、本地课表、考试倒计时、待办事项、桌面服务卡片、系统日历同步、机考自测、自定义背景主题与数据备份恢复底座。
- **[mmmlllnnn/TongJi_Canvas](https://github.com/mmmlllnnn/TongJi_Canvas)**：提供同济 Canvas 课堂批量扫码签到协议、Cookie 规范化、身份探针校验与跨平台 JSON 备份格式。

## 版本迭代路线

详细变更请见 [ITERATIONS.md](./ITERATIONS.md)（每次迭代均按 `V1`、`V2`、`V3`… 顺序打 Git Tag）：

- **V1 (1.0.0)**：同济化基础架构、12 节次课表、校园导航、AssetStoreKit 本地加密与品牌合规重构。
- **V2 (2.0.0)**：原生集成 `TongJi_Canvas` 课堂批量签到模块（多账号管理、课程分组、ArkWeb 统一身份认证登录 + 微信扫码 UA 适配、ScanKit 扫码、并发隔离直连签到、失败补签、历史记录、跨平台 JSON 导入导出）。
- **V3 (3.0.0)**：同济 1 系统（`1.tongji.edu.cn`）课表/考试导入适配、Canvas 作业 DDL 导入至待办、同济统一身份认证（`iam.tongji.edu.cn` / `ids.tongji.edu.cn`）自动填充与全面自检验证。

## 构建说明

1. 使用 **DevEco Studio 5.1.0+**（HarmonyOS SDK API 18–23）打开本项目根目录 `TongJiDaily_HMOS`。
2. 在 DevEco Studio 的 `File -> Project Structure -> Signing Configs` 中配置调试签名（会写入 `build-profile.json5`）。
3. 连接 HarmonyOS NEXT 真机或模拟器运行 `entry` 模块即可。

## 开源协议与免责声明

本项目遵循 **GNU General Public License v3.0 (GPLv3)** 开源。本项目为非官方开源客户端，与同济大学官方无任何隶属或合作关系。所有账号密码与 Canvas Cookie 仅在设备本地加密保存，不经由任何第三方服务器中转。
