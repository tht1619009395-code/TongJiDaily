
/**
 * --- 同济大学功能页链接表 ---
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
  /** 拼音（供首页搜索匹配） */
  pinyin?: string[];
  /** 别名（供首页搜索匹配） */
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
  // 课程学习
  { title: '\udb82\udcbf 课程学习', set: [
    { title: $r('app.string.CanvasSignIn'), url: [{ url: 'CanvasSignIn', subtitle: 'Canvas 课堂批量签到', notUrl: true }], icon: $r('app.media.checkmark_clipboard'), alias: ['扫码签到', '课堂签到', '点名', 'BatchTJ', 'Canvas签到'] },
    { title: $r('app.string.OneTongji'), url: [{ url: 'https://1.tongji.edu.cn' }], icon: $r('app.media.JiaoWuXiTong'), alias: ['1系统', '一系统', '教务系统', '选课', '成绩', '课表'] },
    { title: $r('app.string.CanvasPlatform'), url: [{ url: 'https://canvas.tongji.edu.cn' }], icon: $r('app.media.bbJiaoXuePingTai'), alias: ['Canvas', '作业', '课程平台', '签到'] },
    { title: $r('app.string.KeChengBiao'), url: [{ url: 'https://1.tongji.edu.cn/myCourses' }], icon: $r('app.media.KeChengBiao'), alias: ['课表', '我的课表'] },
    { title: $r('app.string.KaoShiXinXi'), url: [{ url: 'https://1.tongji.edu.cn/myExams' }], icon: $r('app.media.KaoShiXinXi'), alias: ['考试', '考场'] },
    { title: $r('app.string.NiDeChengJi'), url: [{ url: 'https://1.tongji.edu.cn/myGrades' }], icon: $r('app.media.WoDeChengJi'), alias: ['分数', 'GPA', '绩点', '成绩单'] },
    { title: $r('app.string.Xuanke'), url: [{ url: 'https://1.tongji.edu.cn/stdElectCourse' }], icon: $r('app.media.GongGongChaXun'), alias: ['选课', '退课', '培养方案'] },
    { title: $r('app.string.JiaoWuChu'), url: [
      { url: 'https://bksy.tongji.edu.cn', subtitle: '本科生院' },
      { url: 'https://gs.tongji.edu.cn', subtitle: '研究生院' }
    ], icon: $r('app.media.JiaoWuChu'), alias: ['本科生院', '研究生院', '教务处'] },
    { title: $r('app.string.TuShuGuan'), url: [
      { url: 'https://www.lib.tongji.edu.cn', subtitle: '同济大学图书馆' },
      { url: 'https://opac.tongji.edu.cn', subtitle: '馆藏书目检索' }
    ], icon: $r('app.media.TuShuGuan'), alias: ['借书', '还书', '馆藏', '图书馆'] },
    { title: $r('app.string.XueXiKongJian'), icon: $r('app.media.XueXiKongJian'), url: [
      { url: 'https://www.lib.tongji.edu.cn/index/fw/kjyy.htm', subtitle: '图书馆空间与研习室预约' }
    ], alias: ['研习室', '自习室', '座位预约'] },
    { title: $r('app.string.KeChengPingTai'), icon: $r('app.media.KeChengPingTai'), url: [
      { url: 'https://canvas.tongji.edu.cn', subtitle: '同济 Canvas' },
      { url: 'https://onlineweb.zhihuishu.com', subtitle: '智慧树' },
      { url: 'https://i.chaoxing.com', subtitle: '学习通' },
      { url: 'https://www.icourse163.org/university/TONGJI#/c', subtitle: '中国大学 MOOC（同济）' }
    ], alias: ['慕课', '网课'] },
    { title: $r('app.string.JiKaoZiCe'), icon: $r('app.media.JiKaoZiCe'), url: [
      { url: 'MockPracticeList', subtitle: '本地题库自测', notUrl: true }
    ], alias: ['刷题', '题库', '自测', '思政'] },
    { title: $r('app.string.JiSuanGongJu'), icon: $r('app.media.JiSuanGongJu'), url: [
      { url: 'https://www.wolframalpha.com', subtitle: 'Wolfram Alpha' },
      { url: 'https://www.desmos.com/?lang=zh-CN', subtitle: 'Desmos' },
      { url: 'https://www.geogebra.org/calculator', subtitle: 'GeoGebra 计算器套件' }
    ], alias: ['微积分', '画图', '计算器'] }
  ]},
  // 网络资源
  { title: '\udb81\uddf1 网络资源', set: [
    { title: $r('app.string.TongJiMail'), url: [{ url: 'https://mail.tongji.edu.cn' }], icon: $r('app.media.KeDaYouXiang'), alias: ['邮件', '学生邮箱'] },
    { title: $r('app.string.TongJiCloud'), url: [{ url: 'https://pan.tongji.edu.cn' }], icon: $r('app.media.KeDaYunPan'), alias: ['网盘', '同济云盘'] },
    { title: $r('app.string.TongJiVPN'), url: [
      { url: 'https://webvpn.tongji.edu.cn', subtitle: '同济 WebVPN' },
      { url: 'https://vpn.tongji.edu.cn', subtitle: 'SSL VPN 入口' }
    ], icon: $r('app.media.KeDaVPN'), alias: ['校外访问', '内网'] },
    { title: $r('app.string.TongYiShenFenRenZheng'), url: [{ url: 'https://iam.tongji.edu.cn' }], icon: $r('app.media.WangLuoTong'), alias: ['IAM', 'IDS', '统一认证', '密码'] },
    { title: $r('app.string.YiKaTong'), url: [{ url: 'https://ecard.tongji.edu.cn' }], icon: $r('app.media.YiKaTong'), alias: ['校园卡', '饭卡', '充值'] },
    { title: $r('app.string.ZhengBanRuanJian'), url: [{ url: 'https://software.tongji.edu.cn' }], icon: $r('app.media.ZhengBanRuanJian'), alias: ['正版化', 'Office', 'MATLAB'] },
    { title: $r('app.string.KaiYuanJingXiang'), url: [{ url: 'https://mirrors.tongji.edu.cn' }], icon: $r('app.media.KaiYuanJingXiang'), alias: ['镜像站', '开源'] },
    { title: $r('app.string.Gitlab'), url: [{ url: 'https://git.tongji.edu.cn' }], icon: $r('app.media.GitLab'), alias: ['Git', '代码仓库'] }
  ]},
  // 办事服务
  { title: '\udb81\ude60 办事服务', set: [
    { title: $r('app.string.ZhiHuiMenHu'), url: [{ url: 'https://myportal.tongji.edu.cn' }], icon: $r('app.media.ZhiHuiMenHu'), alias: ['门户', '信息门户', 'Portal'] },
    { title: $r('app.string.TongJiEhall'), url: [{ url: 'https://ehall.tongji.edu.cn' }], icon: $r('app.media.XueGongYiTiHua'), alias: ['一网通办', '办事大厅', '请假', '证明'] },
    { title: $r('app.string.JiaoXueRiLi'), url: [{ url: 'https://bksy.tongji.edu.cn/xl.htm' }], icon: $r('app.media.JiaoShiChaXun'), alias: ['校历', '放假'] },
    { title: $r('app.string.GuoJiJiaoLiu'), url: [{ url: 'https://fao.tongji.edu.cn' }], icon: $r('app.media.GuoJiJiaoLiu'), alias: ['出国', '交换', '外办'] },
    { title: $r('app.string.LianXiFangShi'), url: [{ url: 'https://www.tongji.edu.cn' }], icon: $r('app.media.LianXiFangShi'), alias: ['同济官网', '电话'] }
  ]},
  // 校园生活
  { title: '\udb82\udc0d 校园生活', set: [
    { title: $r('app.string.XiaoYuanBanChe'), url: [{ url: 'https://hq.tongji.edu.cn' }], icon: $r('app.media.XiaoYuanBanChe'), alias: ['班车', '四平', '嘉定', '北安跨线'] },
    { title: $r('app.string.BaoXiuDaTing'), url: [{ url: 'https://hq.tongji.edu.cn' }], icon: $r('app.media.BaoXiuDaTing'), alias: ['宿舍报修', '后勤'] },
    { title: $r('app.string.XiaoYiYuan'), url: [{ url: 'https://hospital.tongji.edu.cn' }], icon: $r('app.media.XiaoYiYuan'), alias: ['医保', '挂号', '校医院'] },
    { title: $r('app.string.XiaoYuanDiTu'), url: [{ url: 'https://map.tongji.edu.cn' }], icon: $r('app.media.XiaoYuanDiTu'), alias: ['四平路校区', '嘉定校区', '地图'] },
    { title: $r('app.string.YingXinWang'), url: [{ url: 'https://hello.tongji.edu.cn' }], icon: $r('app.media.YingXinWang'), alias: ['迎新', '新生'] }
  ]}
];
