
/**
 * --- 同济大学工作台链接表（参考同济企业微信工作台分区与同济蓝视觉风格） ---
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
  // 1. 快捷工具（原生功能）
  {
    title: '快捷工具',
    set: [
      { title: 'Canvas 签到', url: [{ url: 'CanvasSignIn', subtitle: 'Canvas 课堂批量签到', notUrl: true }], icon: $r('app.media.tj_canvas_sign'), alias: ['扫码签到', '课堂签到', '点名', 'BatchTJ'] },
      { title: '本地课表', url: [{ url: 'Schedule', subtitle: '同济 12 节次本地课表', notUrl: true }], icon: $r('app.media.tj_schedule'), alias: ['课表', '课程表'] },
      { title: '考试倒计时', url: [{ url: 'ExamDetail', subtitle: '考试安排与倒计时', notUrl: true }], icon: $r('app.media.tj_exam'), alias: ['考试', '考场'] },
      { title: '待办与作业', url: [{ url: 'Todo', subtitle: 'Canvas 作业 DDL 与待办', notUrl: true }], icon: $r('app.media.tj_todo'), alias: ['作业', 'DDL', 'Todo'] },
      { title: '机考自测', url: [{ url: 'MockPracticeList', subtitle: '本地 CSV 题库刷题', notUrl: true }], icon: $r('app.media.tj_quiz'), alias: ['刷题', '题库', '自测'] }
    ]
  },
  // 2. 教学服务（对齐同济工作台「教学服务」）
  {
    title: '教学服务',
    set: [
      { title: '1 系统教务', url: [{ url: 'https://1.tongji.edu.cn' }], icon: $r('app.media.tj_one_system'), alias: ['一系统', '教务系统', '选课'] },
      { title: 'Canvas 平台', url: [{ url: 'https://canvas.tongji.edu.cn' }], icon: $r('app.media.tj_canvas'), alias: ['Canvas', '课程平台', '作业'] },
      { title: '学生课表', url: [{ url: 'https://1.tongji.edu.cn/myCourses' }], icon: $r('app.media.tj_schedule'), alias: ['在线课表', '1系统课表'] },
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
  // 3. 信息化服务（对齐同济工作台「信息化服务」）
  {
    title: '信息化服务',
    set: [
      { title: '同济同学', url: [{ url: 'https://myportal.tongji.edu.cn' }], icon: $r('app.media.tj_portal'), alias: ['信息门户', 'Portal', '智慧门户'] },
      { title: '一卡通', url: [{ url: 'https://ecard.tongji.edu.cn' }], icon: $r('app.media.tj_ecard'), alias: ['校园卡', '饭卡', '充值'] },
      { title: '自习教室查询', url: [{ url: 'https://1.tongji.edu.cn' }], icon: $r('app.media.tj_classroom'), alias: ['空教室', '教室查询'] },
      { title: '同济邮箱', url: [{ url: 'https://mail.tongji.edu.cn' }], icon: $r('app.media.tj_mail'), alias: ['邮箱密码修改', '学生邮箱'] },
      {
        title: '5G专网 / VPN',
        icon: $r('app.media.tj_5g_vpn'),
        url: [
          { url: 'https://webvpn.tongji.edu.cn', subtitle: '同济 WebVPN' },
          { url: 'https://vpn.tongji.edu.cn', subtitle: 'SSL VPN 入口' },
          { url: 'https://ehall.tongji.edu.cn', subtitle: '5G 校园专网申请' }
        ],
        alias: ['5G专网申请', '校外访问', '内网']
      },
      { title: '同济消息中心', url: [{ url: 'https://myportal.tongji.edu.cn' }], icon: $r('app.media.tj_notice'), alias: ['通知', '公告'] },
      { title: '同济云盘', url: [{ url: 'https://pan.tongji.edu.cn' }], icon: $r('app.media.tj_cloud'), alias: ['网盘', '文件同步'] },
      { title: '统一身份认证', url: [{ url: 'https://iam.tongji.edu.cn' }], icon: $r('app.media.tj_cert'), alias: ['IAM', 'IDS', '双身份激活', '密码'] },
      {
        title: '软件与镜像',
        icon: $r('app.media.tj_cloud'),
        url: [
          { url: 'https://software.tongji.edu.cn', subtitle: '正版软件平台' },
          { url: 'https://mirrors.tongji.edu.cn', subtitle: '同济开源镜像站' },
          { url: 'https://git.tongji.edu.cn', subtitle: '同济 GitLab' }
        ],
        alias: ['正版软件', '开源镜像', 'GitLab', 'MATLAB']
      }
    ]
  },
  // 4. 图书资源服务（对齐同济工作台「图书资源服务」）
  {
    title: '图书资源服务',
    set: [
      { title: '书目查询', url: [{ url: 'https://opac.tongji.edu.cn' }], icon: $r('app.media.tj_book_search'), alias: ['馆藏', 'OPAC', '找书'] },
      { title: '空间预约', url: [{ url: 'https://www.lib.tongji.edu.cn/index/fw/kjyy.htm' }], icon: $r('app.media.tj_space_book'), alias: ['研习室', '座位预约', '自习室'] },
      { title: '我的图书', url: [{ url: 'https://www.lib.tongji.edu.cn' }], icon: $r('app.media.tj_my_books'), alias: ['借阅', '续借', '图书馆'] },
      { title: '同心汇采', url: [{ url: 'https://www.lib.tongji.edu.cn' }], icon: $r('app.media.tj_book_search'), alias: ['图书荐购', '资源采购'] }
    ]
  },
  // 5. 学工与行政服务（对齐同济工作台「学工服务」「行政服务」）
  {
    title: '学工与行政服务',
    set: [
      { title: '学生成长档案', url: [{ url: 'https://ehall.tongji.edu.cn' }], icon: $r('app.media.tj_growth'), alias: ['成长档案', '成长相册'] },
      { title: '就业应用', url: [{ url: 'https://tj91.tongji.edu.cn' }], icon: $r('app.media.tj_career'), alias: ['实习', '招聘', '就业网'] },
      { title: '创新创业服务', url: [{ url: 'https://cxcy.tongji.edu.cn' }], icon: $r('app.media.tj_innov'), alias: ['大创', 'SITP', '国创'] },
      { title: '卓越星', url: [{ url: 'https://ehall.tongji.edu.cn' }], icon: $r('app.media.tj_star_planet'), alias: ['第二课堂', '活动'] },
      { title: '济晓舍', url: [{ url: 'https://ehall.tongji.edu.cn' }], icon: $r('app.media.tj_dorm'), alias: ['宿舍', '寝室', '社区'] },
      { title: '师生出国境', url: [{ url: 'https://fao.tongji.edu.cn' }], icon: $r('app.media.tj_abroad'), alias: ['交换', '外办', '国际交流'] },
      { title: '一网通办', url: [{ url: 'https://ehall.tongji.edu.cn' }], icon: $r('app.media.tj_notice'), alias: ['办事大厅', '辅导员系统'] }
    ]
  },
  // 6. 生活与实验服务（对齐同济工作台「生活服务」「资产实验服务」「学院专区」）
  {
    title: '生活与实验服务',
    set: [
      { title: '体育场馆预约', url: [{ url: 'https://ty.tongji.edu.cn' }], icon: $r('app.media.tj_gym'), alias: ['羽毛球', '游泳馆', '健身房', '智慧体育'] },
      { title: '班车预约', url: [{ url: 'https://hq.tongji.edu.cn' }], icon: $r('app.media.tj_bus'), alias: ['校车', '四平', '嘉定', '北安跨线'] },
      { title: '校医院 / 疫苗', url: [{ url: 'https://hospital.tongji.edu.cn' }], icon: $r('app.media.tj_medical'), alias: ['疫苗预约', '挂号', '医保'] },
      { title: '实验室预约', url: [{ url: 'https://lab.tongji.edu.cn' }], icon: $r('app.media.tj_lab'), alias: ['大仪共享', '设备预约', '工位预约'] },
      { title: '校园地图', url: [{ url: 'https://map.tongji.edu.cn' }], icon: $r('app.media.tj_map'), alias: ['四平路校区', '嘉定校区', '导览'] },
      {
        title: '学习与计算工具',
        icon: $r('app.media.tj_quiz'),
        url: [
          { url: 'https://www.wolframalpha.com', subtitle: 'Wolfram Alpha' },
          { url: 'https://www.desmos.com/?lang=zh-CN', subtitle: 'Desmos 绘图' },
          { url: 'https://www.geogebra.org/calculator', subtitle: 'GeoGebra 计算器' },
          { url: 'https://onlineweb.zhihuishu.com', subtitle: '智慧树' },
          { url: 'https://i.chaoxing.com', subtitle: '学习通' },
          { url: 'https://www.icourse163.org/university/TONGJI#/c', subtitle: '中国大学 MOOC（同济）' }
        ],
        alias: ['慕课', '网课', '计算器']
      }
    ]
  }
];
