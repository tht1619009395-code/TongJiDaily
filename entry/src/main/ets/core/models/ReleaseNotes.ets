/**
 * 同济绳网（TJ Inter-Knot）版本更新日志与欢迎页内容（100% 自研）
 */

export interface ReleaseHighlight {
  badge: string;
  title: string;
  detail: string;
}

export interface ReleaseLogEntry {
  versionTag: string;
  dateLabel: string;
  headline: string;
  highlights: ReleaseHighlight[];
}

export const RELEASE_LOGS: ReleaseLogEntry[] = [
  {
    versionTag: 'V2.0.4',
    dateLabel: '2026-12-25',
    headline: 'Canvas 签到新协议适配 · 透明玻璃 · 头像与云同步',
    highlights: [
      {
        badge: '签到修复',
        title: '适配 2026-12 同济 Canvas 签到升级',
        detail: '支持三段式 rollCallToken 探测抓包、内置偶发 HTTP 404 {} 阶梯自动重试（最多 5 次），并优先判定统一身份认证跳转为「凭证失效」，杜绝误报二维码过期。'
      },
      {
        badge: '透明玻璃',
        title: '底部通透液态玻璃悬浮导航栏 & 曜石深色模式',
        detail: '重调底部悬浮胶囊透光率与光学折射高光，浅色/深色均呈现通透晶莹的悬浮液态玻璃质感。'
      },
      {
        badge: '个性头像',
        title: '新增相册自定义头像与内置角色头像',
        detail: '支持从系统相册直接挑选照片作为个人头像，也内置星见雅、芙宁娜、绫华、雷电将军与艾莲一键切换。'
      },
      {
        badge: '云端同步',
        title: '华为账号云凭据同步 & 1 系统三层课表导入',
        detail: '回归华为账号 AssetStoreKit 云密钥链与 .tjvault 加密云盘备份，重构 1 系统三层课表/考试提取引擎并修复全部弹窗遮挡。'
      }
    ]
  },
  {
    versionTag: 'V2.0.3',
    dateLabel: '2026-12-20',
    headline: 'Apple 级液态玻璃重构 & 更新欢迎页回归',
    highlights: [
      {
        badge: '视觉焕新',
        title: '原生 API 26 液态玻璃材质',
        detail: '引入 HarmonyOS 26 原生 uiMaterial.ImmersiveMaterial 与 HdsTabs EXQUISITE 材质，叠加高光倒角玻璃边缘、按压光感交互反馈与多层流光星云底景。'
      },
      {
        badge: '交互升级',
        title: '悬浮胶囊折射与镜面选中泡',
        detail: '重构底部悬浮毛玻璃胶囊，选中项配备独立液态透镜胶囊与底部安全留白，列表最后一行不再被遮挡。'
      },
      {
        badge: '全页精修',
        title: '13 个二级页面图标、交互与功能补全',
        detail: '全量二级页统一液态玻璃与鸿蒙矢量图标；新增课表选周/当前时刻红线、Canvas 网页登录抓 Cookie/分组/全检/编辑、考试一键导入与写入日历、待办优先级编辑、绩点从课表导入、嘉定 5 线全天班次展开与专注数据持久化。'
      },
      {
        badge: '体验回归',
        title: '每次更新自动弹出欢迎与说明',
        detail: '升级版本后首次打开自动展示欢迎与更新亮点，也可在「关于 → 更新日志」随时回顾历史版本。'
      }
    ]
  },
  {
    versionTag: 'V2.0.2',
    dateLabel: '2026-12-20',
    headline: 'API 26+ 基线重置 & 极客级硬件遥测',
    highlights: [
      {
        badge: '系统基线',
        title: '纯 HarmonyOS API 26+ 构建',
        detail: '移除旧版 API 兼容包袱，原生直调 HdsTabs、FormKit 与最新系统底层接口。'
      },
      {
        badge: '极客面板',
        title: '「我的手机」全面升级',
        detail: '新增 2 秒实时监控、电池实时充放电功率/电流/电压、温控等级、内核版本、开机次数、HDR 亮度净空、摄像头模组与全量传感器清单。'
      },
      {
        badge: '问题修复',
        title: '修复设置弹窗与工作台对比度',
        detail: '拆分多节点 bindSheet 修复「沉浸光感」等选项无法弹出问题，优化工作台蓝色快捷卡图标与文字对比度。'
      }
    ]
  },
  {
    versionTag: 'V2.0.0',
    dateLabel: '2026-12-20',
    headline: '100% 底层自主重写与架构焕新',
    highlights: [
      {
        badge: '纯自研',
        title: '零第三方代码依赖 · MIT 协议',
        detail: '彻底清理全部历史开源残留与第三方 HAR 模块，基于 ArkUI 状态管理 V2（@ComponentV2 / @ObservedV2 / @Trace）全新编写。'
      },
      {
        badge: '原生能力',
        title: '硬件加密与负一屏今明课表卡片',
        detail: '接入 AssetStoreKit 硬件安全库、FormKit 2×2/2×4/4×4 服务卡片、ScanKit 并发签到与自研双指缩放看图器。'
      }
    ]
  }
];
