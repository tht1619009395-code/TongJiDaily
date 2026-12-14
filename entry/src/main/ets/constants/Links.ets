
/**
 * --- 同济大学工作台链接表（极简 Bento 布局：3 + 4 + 3 + 3 全满行 · 全部网址经实测验证） ---
 */

export interface LinkAddress {
  url: string | Resource;
  subtitle?: string;
  notUrl?: boolean;
}

export interface MultiLink {
  title: ResourceStr;
  url: LinkAddress[];
  icon: ResourceStr;
  /** 拼音（供工作台搜索匹配） */
  pinyin?: string[];
  /** 别名（供工作台搜索匹配） */
  alias?: string[];
}

export interface SimpleLink {
  title: ResourceStr;
  url: string | Resource;
}

export interface LinkSet {
  title: ResourceStr;
  set: MultiLink[];
}

export const LINK: LinkSet[] = [
  // 1. 快捷工具（顶部同济蓝渐变 Bento 主卡 · 3×2 满行）
  {
    title: '快捷工具',
    set: [
      { title: 'Canvas 签到', url: [{ url: 'CanvasSignIn', subtitle: '批量扫码签到', notUrl: true }], icon: $r('app.media.tj_canvas_sign'), alias: ['扫码签到', '课堂签到', '点名', 'BatchTJ'] },
      { title: '本地课表', url: [{ url: 'Schedule', subtitle: '12 节次课表', notUrl: true }], icon: $r('app.media.tj_schedule'), alias: ['课表', '课程表'] },
      { title: '待办与作业', url: [{ url: 'Todo', subtitle: 'Canvas DDL', notUrl: true }], icon: $r('app.media.tj_todo'), alias: ['作业', 'DDL', 'Todo'] },
      { title: '同济绩点', url: [{ url: 'GpaCalculator', subtitle: '5.0 绩点测算', notUrl: true }], icon: $r('app.media.tj_gpa'), alias: ['GPA', '绩点', '计算器', '保研'] },
      { title: '专注自习', url: [{ url: 'StudyFocus', subtitle: '期末番茄计时', notUrl: true }], icon: $r('app.media.tj_focus'), alias: ['番茄钟', '自习', '倒计时', '复习'] },
      { title: '嘉定时刻表', url: [{ url: 'BusSchedule', subtitle: '班车实时倒计时', notUrl: true }], icon: $r('app.media.tj_bus'), alias: ['班车', '短驳车', '112路', '822路', '北安跨线'] }
    ]
  },
  // 2. 教学服务（3×1 精致图文卡片 · 3/3 满行）
  {
    title: '教学服务',
    set: [
      { title: '1 系统教务', url: [{ url: 'https://1.tongji.edu.cn', subtitle: '选课与综合教务' }], icon: $r('app.media.tj_one_system'), alias: ['一系统', '教务系统', '选课'] },
      { title: 'Canvas 平台', url: [{ url: 'https://canvas.tongji.edu.cn', subtitle: '课程与作业平台' }], icon: $r('app.media.tj_canvas'), alias: ['Canvas', '课程平台', '作业'] },
      { title: '四六级成绩', url: [{ url: 'https://cjcx.neea.edu.cn/html1/folder/21033/653-1.htm', subtitle: 'CET 成绩查询' }], icon: $r('app.media.tj_cet'), alias: ['CET', '四级', '六级'] }
    ]
  },
  // 3. 信息化服务（3×1 精致图文卡片 · 3/3 满行）
  {
    title: '信息化服务',
    set: [
      { title: '一卡通', url: [{ url: 'https://yikatong.tongji.edu.cn/', subtitle: '余额查询与充值' }], icon: $r('app.media.tj_ecard'), alias: ['校园卡', '饭卡', '充值'] },
      { title: '同济邮箱', url: [{ url: 'https://mail.tongji.edu.cn', subtitle: '同济学生邮箱' }], icon: $r('app.media.tj_mail'), alias: ['邮箱密码修改', '学生邮箱'] },
      { title: '同济云盘', url: [{ url: 'https://yunpan.tongji.edu.cn/anyshare/', subtitle: '校园云端存储' }], icon: $r('app.media.tj_cloud'), alias: ['网盘', '文件同步', 'AnyShare'] }
    ]
  },
  // 4. 校园生活（3×1 精致图文卡片 · 3/3 满行）
  {
    title: '校园生活',
    set: [
      { title: '空间预约', url: [{ url: 'https://space.tongji.edu.cn/h5/', subtitle: '研习室与座位' }], icon: $r('app.media.tj_space_book'), alias: ['研习室', '座位预约', '自习室', '图书馆'] },
      { title: '体育场馆预约', url: [{ url: 'https://stadium.tongji.edu.cn/', subtitle: '运动场馆在线约' }], icon: $r('app.media.tj_gym'), alias: ['羽毛球', '游泳馆', '健身房', '智慧体育'] },
      {
        title: '班车预约',
        icon: $r('app.media.tj_bus'),
        url: [
          { url: 'https://all.tongji.edu.cn', subtitle: '一网通办预约' },
          { url: 'BusSchedule', subtitle: '时刻表', notUrl: true }
        ],
        alias: ['校车', '四平', '嘉定', '北安跨线', '短驳车', '时刻表', '11号线', '14号线']
      }
    ]
  }
];
