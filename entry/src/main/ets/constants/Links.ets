
/**
 * --- 同济大学工作台链接表（精简高频版 · 同济蓝现代工作台） ---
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
  // 1. 快捷工具（顶部 3 列核心原生功能大卡）
  {
    title: '快捷工具',
    set: [
      { title: 'Canvas 签到', url: [{ url: 'CanvasSignIn', subtitle: '批量扫码签到', notUrl: true }], icon: $r('app.media.tj_canvas_sign'), alias: ['扫码签到', '课堂签到', '点名', 'BatchTJ'] },
      { title: '本地课表', url: [{ url: 'Schedule', subtitle: '12 节次课表', notUrl: true }], icon: $r('app.media.tj_schedule'), alias: ['课表', '课程表'] },
      { title: '待办与作业', url: [{ url: 'Todo', subtitle: 'Canvas DDL', notUrl: true }], icon: $r('app.media.tj_todo'), alias: ['作业', 'DDL', 'Todo'] }
    ]
  },
  // 2. 教学服务
  {
    title: '教学服务',
    set: [
      { title: '1 系统教务', url: [{ url: 'https://1.tongji.edu.cn' }], icon: $r('app.media.tj_one_system'), alias: ['一系统', '教务系统', '选课'] },
      { title: 'Canvas 平台', url: [{ url: 'https://canvas.tongji.edu.cn' }], icon: $r('app.media.tj_canvas'), alias: ['Canvas', '课程平台', '作业'] },
      { title: '课程成绩', url: [{ url: 'https://1.tongji.edu.cn/myGrades' }], icon: $r('app.media.tj_grades'), alias: ['绩点', 'GPA', '分数'] },
      { title: '考试安排', url: [{ url: 'https://1.tongji.edu.cn/myExams' }], icon: $r('app.media.tj_exam'), alias: ['期末考试', '考场查询'] },
      { title: '评教评学', url: [{ url: 'https://1.tongji.edu.cn' }], icon: $r('app.media.tj_eval'), alias: ['评教', '教学评价'] },
      { title: '四六级成绩', url: [{ url: 'https://cjcx.neea.edu.cn/html1/folder/21033/653-1.htm' }], icon: $r('app.media.tj_cet'), alias: ['CET', '四级', '六级'] },
      { title: '我的体锻', url: [{ url: 'https://ty.tongji.edu.cn' }], icon: $r('app.media.tj_sports'), alias: ['体测', '跑步', '体育'] },
      { title: '学生离校申请', url: [{ url: 'https://ehall.tongji.edu.cn' }], icon: $r('app.media.tj_leave'), alias: ['请假', '离校'] },
      { title: '学生电子证明', url: [{ url: 'https://ehall.tongji.edu.cn' }], icon: $r('app.media.tj_cert'), alias: ['在读证明', '成绩单证明', '学生电子证明文件'] },
      { title: '补办学生证', url: [{ url: 'https://ehall.tongji.edu.cn' }], icon: $r('app.media.tj_ecard'), alias: ['学生证', '火车票磁条'] },
      {
        title: '教务与院系',
        icon: $r('app.media.tj_notice'),
        url: [
          { url: 'https://bksy.tongji.edu.cn', subtitle: '本科生院' },
          { url: 'https://gs.tongji.edu.cn', subtitle: '研究生院' },
          { url: 'https://bksy.tongji.edu.cn/xl.htm', subtitle: '同济校历' }
        ],
        alias: ['本科生院', '研究生院', '校历']
      }
    ]
  },
  // 3. 信息化服务
  {
    title: '信息化服务',
    set: [
      { title: '一卡通', url: [{ url: 'https://ecard.tongji.edu.cn' }], icon: $r('app.media.tj_ecard'), alias: ['校园卡', '饭卡', '充值'] },
      { title: '自习教室查询', url: [{ url: 'https://1.tongji.edu.cn' }], icon: $r('app.media.tj_classroom'), alias: ['空教室', '教室查询'] },
      { title: '同济邮箱', url: [{ url: 'https://mail.tongji.edu.cn' }], icon: $r('app.media.tj_mail'), alias: ['邮箱密码修改', '学生邮箱'] },
      { title: '同济消息中心', url: [{ url: 'https://myportal.tongji.edu.cn' }], icon: $r('app.media.tj_notice'), alias: ['通知', '公告'] },
      { title: '同济云盘', url: [{ url: 'https://pan.tongji.edu.cn' }], icon: $r('app.media.tj_cloud'), alias: ['网盘', '文件同步'] },
      { title: '统一身份认证', url: [{ url: 'https://iam.tongji.edu.cn' }], icon: $r('app.media.tj_cert'), alias: ['IAM', 'IDS', '双身份激活', '密码'] }
    ]
  },
  // 4. 图书与生活（精简合并原图书、卓越星与高频生活服务）
  {
    title: '图书与生活',
    set: [
      { title: '空间预约', url: [{ url: 'https://www.lib.tongji.edu.cn/index/fw/kjyy.htm' }], icon: $r('app.media.tj_space_book'), alias: ['研习室', '座位预约', '自习室'] },
      { title: '我的图书', url: [{ url: 'https://www.lib.tongji.edu.cn' }], icon: $r('app.media.tj_my_books'), alias: ['借阅', '续借', '图书馆'] },
      { title: '体育场馆预约', url: [{ url: 'https://ty.tongji.edu.cn' }], icon: $r('app.media.tj_gym'), alias: ['羽毛球', '游泳馆', '健身房', '智慧体育'] },
      { title: '班车预约', url: [{ url: 'https://hq.tongji.edu.cn' }], icon: $r('app.media.tj_bus'), alias: ['校车', '四平', '嘉定', '北安跨线'] },
      { title: '校园地图', url: [{ url: 'https://map.tongji.edu.cn' }], icon: $r('app.media.tj_map'), alias: ['四平路校区', '嘉定校区', '导览'] },
      { title: '卓越星', url: [{ url: 'https://ehall.tongji.edu.cn' }], icon: $r('app.media.tj_star_planet'), alias: ['第二课堂', '活动'] }
    ]
  }
];
