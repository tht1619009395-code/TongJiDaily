
/**
 * --- 同济大学工作台链接表（极简高颜值 Bento 布局：3 + 6 + 4 + 4 全满行无空位） ---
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
  // 1. 快捷工具（顶部同济蓝渐变 Bento 主卡 · 3×1 满行）
  {
    title: '快捷工具',
    set: [
      { title: 'Canvas 签到', url: [{ url: 'CanvasSignIn', subtitle: '批量扫码签到', notUrl: true }], icon: $r('app.media.tj_canvas_sign'), alias: ['扫码签到', '课堂签到', '点名', 'BatchTJ'] },
      { title: '本地课表', url: [{ url: 'Schedule', subtitle: '12 节次课表', notUrl: true }], icon: $r('app.media.tj_schedule'), alias: ['课表', '课程表'] },
      { title: '待办与作业', url: [{ url: 'Todo', subtitle: 'Canvas DDL', notUrl: true }], icon: $r('app.media.tj_todo'), alias: ['作业', 'DDL', 'Todo'] }
    ]
  },
  // 2. 教学服务（3×2 精致图文卡片 · 6/6 满行）
  {
    title: '教学服务',
    set: [
      { title: '1 系统教务', url: [{ url: 'https://1.tongji.edu.cn', subtitle: '选课与综合教务' }], icon: $r('app.media.tj_one_system'), alias: ['一系统', '教务系统', '选课'] },
      { title: 'Canvas 平台', url: [{ url: 'https://canvas.tongji.edu.cn', subtitle: '课程与作业平台' }], icon: $r('app.media.tj_canvas'), alias: ['Canvas', '课程平台', '作业'] },
      { title: '课程成绩', url: [{ url: 'https://1.tongji.edu.cn/myGrades', subtitle: 'GPA 与成绩单' }], icon: $r('app.media.tj_grades'), alias: ['绩点', 'GPA', '分数'] },
      { title: '四六级成绩', url: [{ url: 'https://cjcx.neea.edu.cn/html1/folder/21033/653-1.htm', subtitle: 'CET 成绩查询' }], icon: $r('app.media.tj_cet'), alias: ['CET', '四级', '六级'] },
      { title: '我的体锻', url: [{ url: 'https://ty.tongji.edu.cn', subtitle: '体测与阳光长跑' }], icon: $r('app.media.tj_sports'), alias: ['体测', '跑步', '体育'] },
      { title: '补办学生证', url: [{ url: 'https://ehall.tongji.edu.cn', subtitle: '线上挂失补办' }], icon: $r('app.media.tj_ecard'), alias: ['学生证', '火车票磁条'] }
    ]
  },
  // 3. 信息化服务（2×2 横排 Bento 卡片 · 4/4 满行）
  {
    title: '信息化服务',
    set: [
      { title: '一卡通', url: [{ url: 'https://ecard.tongji.edu.cn', subtitle: '余额查询与充值' }], icon: $r('app.media.tj_ecard'), alias: ['校园卡', '饭卡', '充值'] },
      { title: '自习教室查询', url: [{ url: 'https://1.tongji.edu.cn', subtitle: '空教室实时查看' }], icon: $r('app.media.tj_classroom'), alias: ['空教室', '教室查询'] },
      { title: '同济邮箱', url: [{ url: 'https://mail.tongji.edu.cn', subtitle: '同济学生邮箱' }], icon: $r('app.media.tj_mail'), alias: ['邮箱密码修改', '学生邮箱'] },
      { title: '同济云盘', url: [{ url: 'https://pan.tongji.edu.cn', subtitle: '校园云端存储' }], icon: $r('app.media.tj_cloud'), alias: ['网盘', '文件同步'] }
    ]
  },
  // 4. 图书与生活（2×2 横排 Bento 卡片 · 4/4 满行）
  {
    title: '图书与生活',
    set: [
      { title: '空间预约', url: [{ url: 'https://www.lib.tongji.edu.cn/index/fw/kjyy.htm', subtitle: '研习室与座位' }], icon: $r('app.media.tj_space_book'), alias: ['研习室', '座位预约', '自习室'] },
      { title: '我的图书', url: [{ url: 'https://www.lib.tongji.edu.cn', subtitle: '借阅记录与续借' }], icon: $r('app.media.tj_my_books'), alias: ['借阅', '续借', '图书馆'] },
      { title: '体育场馆预约', url: [{ url: 'https://ty.tongji.edu.cn', subtitle: '运动场馆在线约' }], icon: $r('app.media.tj_gym'), alias: ['羽毛球', '游泳馆', '健身房', '智慧体育'] },
      { title: '班车预约', url: [{ url: 'https://hq.tongji.edu.cn', subtitle: '四平嘉定跨校区' }], icon: $r('app.media.tj_bus'), alias: ['校车', '四平', '嘉定', '北安跨线'] }
    ]
  }
];
