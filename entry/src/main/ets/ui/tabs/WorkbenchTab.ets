import { WebPageParam } from '../../core/models/AppModels';
import { MascotEmptyView, SectionTitleBar } from '../components/CommonWidgets';

interface ServiceEntry {
  title: string;
  subtitle: string;
  icon: Resource;
  route?: string;
  url?: string;
  aliases: string[];
  isBusDual?: boolean;
}

interface ServiceGroup {
  title: string;
  items: ServiceEntry[];
}

const NATIVE_TOOLS: ServiceEntry[] = [
  { title: 'Canvas签到', subtitle: '批量扫码点名', icon: $r('app.media.tj_canvas_sign'), route: 'CanvasAccounts', aliases: ['点名', 'BatchTJ', 'canvas'] },
  { title: '本地课表', subtitle: '11节次课表', icon: $r('app.media.tj_schedule'), route: 'Schedule', aliases: ['课程表', '课表'] },
  { title: '待办作业', subtitle: 'DDL 清单', icon: $r('app.media.tj_todo'), route: 'Todos', aliases: ['作业', '待办'] },
  { title: '同济绩点', subtitle: '5.0绩点测算', icon: $r('app.media.tj_gpa'), route: 'Gpa', aliases: ['GPA', '保研', '绩点'] },
  { title: '专注自习', subtitle: '沉浸番茄钟', icon: $r('app.media.tj_focus'), route: 'Focus', aliases: ['番茄钟', '自习'] },
  { title: '嘉定时刻表', subtitle: '班车倒计时', icon: $r('app.media.tj_bus'), route: 'Bus', aliases: ['班车', '112路', '短驳车', '北安跨线'] }
];

const CAMPUS_GROUPS: ServiceGroup[] = [
  {
    title: '教学服务',
    items: [
      { title: '1系统教务', subtitle: '选课与教务', icon: $r('app.media.tj_one_system'), url: 'https://1.tongji.edu.cn', aliases: ['一系统', '教务'] },
      { title: 'Canvas平台', subtitle: '课程与作业', icon: $r('app.media.tj_canvas'), url: 'https://canvas.tongji.edu.cn', aliases: ['课程平台'] },
      { title: '四六级成绩', subtitle: 'CET 查询', icon: $r('app.media.tj_cet'), url: 'https://cjcx.neea.edu.cn/html1/folder/21033/653-1.htm', aliases: ['CET', '英语'] }
    ]
  },
  {
    title: '信息化服务',
    items: [
      { title: '一卡通', subtitle: '余额与充值', icon: $r('app.media.tj_ecard'), url: 'https://yikatong.tongji.edu.cn/', aliases: ['饭卡', '校园卡'] },
      { title: '同济邮箱', subtitle: '学生邮箱', icon: $r('app.media.tj_mail'), url: 'https://mail.tongji.edu.cn', aliases: ['邮箱', 'mail'] },
      { title: '同济云盘', subtitle: '云端存储', icon: $r('app.media.tj_cloud'), url: 'https://yunpan.tongji.edu.cn/anyshare/', aliases: ['网盘', 'AnyShare'] }
    ]
  },
  {
    title: '校园生活',
    items: [
      { title: '空间预约', subtitle: '研习室座位', icon: $r('app.media.tj_space_book'), url: 'https://space.tongji.edu.cn/h5/', aliases: ['图书馆', '研习室'] },
      { title: '体育场馆', subtitle: '场馆在线约', icon: $r('app.media.tj_gym'), url: 'https://stadium.tongji.edu.cn/', aliases: ['羽毛球', '游泳馆'] },
      { title: '班车预约', subtitle: '预约/时刻表', icon: $r('app.media.tj_bus'), aliases: ['校车', '嘉定', '四平'], isBusDual: true }
    ]
  }
];

@ComponentV2
export struct WorkbenchTab {
  @Param pathStack: NavPathStack = new NavPathStack();
  @Local searchText: string = '';

  private triggerService(item: ServiceEntry): void {
    if (item.isBusDual) {
      this.getUIContext().showAlertDialog({
        title: '班车预约与时刻表',
        message: '请选择前往同济一网通办预约校车，或查看嘉定校区班车实时倒计时与时刻表。',
        primaryButton: {
          value: '一网通办预约',
          action: () => {
            const param: WebPageParam = { title: '一网通办预约', url: 'https://all.tongji.edu.cn' };
            this.pathStack.pushPath({ name: 'CampusWeb', param: param });
          }
        },
        secondaryButton: {
          value: '实时时刻表',
          action: () => {
            this.pathStack.pushPath({ name: 'Bus' });
          }
        }
      });
      return;
    }
    if (item.route) {
      this.pathStack.pushPath({ name: item.route });
    } else if (item.url) {
      const param: WebPageParam = { title: item.title, url: item.url };
      this.pathStack.pushPath({ name: 'CampusWeb', param: param });
    }
  }

  private searchResults(): ServiceEntry[] {
    const q = this.searchText.trim().toLowerCase();
    if (q === '') {
      return [];
    }
    const all: ServiceEntry[] = [...NATIVE_TOOLS];
    for (let i = 0; i < CAMPUS_GROUPS.length; i++) {
      for (let k = 0; k < CAMPUS_GROUPS[i].items.length; k++) {
        all.push(CAMPUS_GROUPS[i].items[k]);
      }
    }
    return all.filter((it: ServiceEntry) => {
      if (it.title.toLowerCase().includes(q) || it.subtitle.toLowerCase().includes(q)) {
        return true;
      }
      for (let j = 0; j < it.aliases.length; j++) {
        if (it.aliases[j].toLowerCase().includes(q)) {
          return true;
        }
      }
      return false;
    });
  }

  build() {
    Scroll() {
      Column({ space: 14 }) {
        Text('同济工作台')
          .fontSize(23)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .width('100%')

        Search({ value: this.searchText, placeholder: '搜索服务或别名（如 绩点、一卡通、112路）' })
          .width('100%')
          .height(42)
          .borderRadius(16)
          .backgroundColor($r('app.color.card_bg'))
          .onChange((val: string) => {
            this.searchText = val;
          })

        if (this.searchText.trim() !== '') {
          Column({ space: 8 }) {
            SectionTitleBar({ title: '搜索结果', badge: `${this.searchResults().length} 项` })
            if (this.searchResults().length === 0) {
              MascotEmptyView({ message: '未找到匹配服务，换个关键词试试吧~' })
            } else {
              ForEach(this.searchResults(), (it: ServiceEntry, idx: number) => {
                Row({ space: 12 }) {
                  Image(it.icon).width(26).height(26).objectFit(ImageFit.Contain)
                  Column({ space: 2 }) {
                    Text(it.title).fontSize(14.5).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
                    Text(it.subtitle).fontSize(12).fontColor($r('app.color.text_secondary'))
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)
                  Image($r('app.media.chevron_right')).width(15).height(15).opacity(0.6)
                }
                .width('100%')
                .padding(11)
                .borderRadius(13)
                .backgroundColor($r('app.color.inner_bg'))
                .onClick(() => this.triggerService(it))
              }, (it: ServiceEntry, idx: number) => `sr_${idx}_${it.title}`)
            }
          }
          .width('100%')
          .padding(16)
          .borderRadius(20)
          .backgroundColor($r('app.color.card_bg'))
          .border({ width: 0.7, color: $r('app.color.card_border') })
        } else {
          // 顶部同济蓝 3×2 原生快捷工具 Bento 卡
          Column({ space: 10 }) {
            Row() {
              Text('快捷工具')
                .fontSize(15.5)
                .fontWeight(FontWeight.Bold)
                .fontColor(Color.White)
                .layoutWeight(1)
              Text('原生直达')
                .fontSize(10.5)
                .fontColor('#E6FFFFFF')
                .backgroundColor('#28FFFFFF')
                .padding({ left: 8, right: 8, top: 2, bottom: 2 })
                .borderRadius(999)
            }
            .width('100%')

            Row({ space: 9 }) {
              ForEach(NATIVE_TOOLS.slice(0, 3), (item: ServiceEntry) => {
                this.heroToolTile(item)
              }, (item: ServiceEntry) => `ht1_${item.title}`)
            }
            .width('100%')

            Row({ space: 9 }) {
              ForEach(NATIVE_TOOLS.slice(3, 6), (item: ServiceEntry) => {
                this.heroToolTile(item)
              }, (item: ServiceEntry) => `ht2_${item.title}`)
            }
            .width('100%')
          }
          .width('100%')
          .padding(14)
          .borderRadius(22)
          .linearGradient({
            angle: 135,
            colors: [['#1967D2', 0.0], ['#0B4EA2', 1.0]]
          })

          // 3×1 分类服务卡
          ForEach(CAMPUS_GROUPS, (group: ServiceGroup) => {
            Column() {
              SectionTitleBar({ title: group.title })
              Row({ space: 9 }) {
                ForEach(group.items, (item: ServiceEntry) => {
                  Column({ space: 6 }) {
                    Column() {
                      Image(item.icon).width(24).height(24).objectFit(ImageFit.Contain)
                    }
                    .width(40)
                    .height(40)
                    .borderRadius(12)
                    .backgroundColor($r('app.color.accent_soft'))
                    .justifyContent(FlexAlign.Center)

                    Text(item.title)
                      .fontSize(12.5)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.text_primary'))
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                    Text(item.subtitle)
                      .fontSize(10)
                      .fontColor($r('app.color.text_secondary'))
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                  .layoutWeight(1)
                  .padding({ top: 12, bottom: 12, left: 4, right: 4 })
                  .borderRadius(14)
                  .backgroundColor($r('app.color.inner_bg'))
                  .border({ width: 0.6, color: $r('app.color.card_border') })
                  .onClick(() => this.triggerService(item))
                }, (item: ServiceEntry) => `cg_${group.title}_${item.title}`)
              }
              .width('100%')
            }
            .width('100%')
            .padding(16)
            .borderRadius(20)
            .backgroundColor($r('app.color.card_bg'))
            .border({ width: 0.7, color: $r('app.color.card_border') })
          }, (group: ServiceGroup) => `grp_${group.title}`)
        }
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 112 })
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }

  @Builder
  heroToolTile(item: ServiceEntry) {
    Column({ space: 5 }) {
      Column() {
        Image(item.icon)
          .width(22)
          .height(22)
          .objectFit(ImageFit.Contain)
      }
      .width(36)
      .height(36)
      .borderRadius(11)
      .backgroundColor('#28FFFFFF')
      .justifyContent(FlexAlign.Center)

      Text(item.title)
        .fontSize(12)
        .fontWeight(FontWeight.Bold)
        .fontColor(Color.White)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Text(item.subtitle)
        .fontSize(10)
        .fontColor('#CCFFFFFF')
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .layoutWeight(1)
    .padding({ top: 11, bottom: 11, left: 4, right: 4 })
    .borderRadius(15)
    .backgroundColor('#20FFFFFF')
    .border({ width: 0.6, color: '#28FFFFFF' })
    .onClick(() => this.triggerService(item))
  }
}
