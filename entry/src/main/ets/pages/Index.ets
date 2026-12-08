/**
 * Index.ets —— 方案列表页（首页）
 * 功能：列出已保存方案 / 新建方案（命名 + 选房型 + 选装修风格）/ 左滑删除 / 上限校验
 * 视觉：梦幻渐变底色 + 柔光斑 + 玻璃感卡片
 */
import { promptAction, router } from '@kit.ArkUI';
import {
  SpacePlan,
  BgLib,
  BgDef,
  ThemeLib,
  ThemeDef,
  DEFAULT_STYLE,
  newId,
  formatTime,
  MAX_PLANS
} from '../model/SpaceModel';
import { PlanStore } from '../common/PlanStore';
import { isDuplicateName } from '../common/SpaceRules';

const C_TITLE: string = '#3B2F52';
const C_SUB: string = '#8B82A0';
const C_MUTED: string = '#AEA6BC';
const C_LINE: string = '#EFE9F6';
const C_CARD: string = '#FDFBFF';

@Entry
@Component
struct Index {
  @State plans: SpacePlan[] = [];
  @State showCreate: boolean = false;
  @State newName: string = '';
  @State newBg: string = 'studio';
  @State newStyle: string = DEFAULT_STYLE;

  aboutToAppear(): void {
    PlanStore.get().init(getContext(this));
    this.reload();
  }

  reload(): void {
    this.plans = PlanStore.get().loadAll();
  }

  toast(msg: string): void {
    promptAction.showToast({ message: msg, duration: 1500 });
  }

  createPlan(): void {
    const name: string = this.newName.trim();
    if (name.length === 0) {
      this.toast('先给方案起个名字');
      return;
    }
    // 方案名称不允许重复，避免列表里出现两个一样的名字分不清
    const names: string[] = [];
    for (let i = 0; i < this.plans.length; i++) {
      names.push(this.plans[i].name);
    }
    if (isDuplicateName(names, name)) {
      this.toast('已经有同名方案了，换个名字吧');
      return;
    }
    if (this.plans.length >= MAX_PLANS) {
      this.toast('最多保存 ' + MAX_PLANS + ' 份方案，请先删掉一份');
      return;
    }
    const plan: SpacePlan = new SpacePlan(newId('plan'), name, this.newBg, this.newStyle);
    PlanStore.get().upsert(plan);
    this.newName = '';
    this.showCreate = false;
    this.reload();
    this.toast('已创建「' + name + '」');
  }

  /** 删除前先弹确认框，避免误触 */
  confirmDelete(p: SpacePlan): void {
    AlertDialog.show({
      title: '删除方案',
      message: '确定删除「' + p.name + '」吗？删除后无法恢复。',
      autoCancel: true,
      alignment: DialogAlignment.Center,
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '确定删除',
        fontColor: '#FF6B7D',
        action: () => {
          this.removePlan(p);
        }
      }
    });
  }

  removePlan(p: SpacePlan): void {
    PlanStore.get().remove(p.id);
    this.reload();
    this.toast('已删除「' + p.name + '」');
  }

  @Builder
  deleteBtn(p: SpacePlan) {
    Row() {
      Text('删除')
        .fontSize(14)
        .fontColor('#FFFFFF')
        .fontWeight(FontWeight.Medium)
    }
    .width(76)
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .borderRadius(20)
    .linearGradient({
      angle: 135,
      colors: [['#FFB1AE', 0.0], ['#FF6B7D', 1.0]]
    })
    .onClick(() => {
      this.confirmDelete(p);
    })
  }

  @Builder
  planCard(p: SpacePlan) {
    Row({ space: 14 }) {
      // 缩略块：按装修风格取色，做成柔光小窗
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column()
          .width(62)
          .height(62)
          .borderRadius(20)
          .linearGradient({
            angle: 150,
            colors: [[ThemeLib.find(p.style).wall, 0.0], [ThemeLib.find(p.style).rug, 1.0]]
          })
        Column()
          .width(22)
          .height(4)
          .borderRadius(2)
          .backgroundColor(ThemeLib.find(p.style).accent)
          .opacity(0.85)
          .margin({ bottom: 12 })
        Text(p.items.length.toString())
          .fontSize(11)
          .fontWeight(FontWeight.Bold)
          .fontColor(ThemeLib.find(p.style).ink)
          .backgroundColor('#F2FFFFFF')
          .borderRadius(9)
          .padding({ left: 6, right: 6, top: 1, bottom: 1 })
          .margin({ right: 5, bottom: 5 })
      }
      .width(62)
      .height(62)

      Column({ space: 5 }) {
        Text(p.name)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(C_TITLE)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(BgLib.find(p.bg).name + ' · ' + ThemeLib.find(p.style).name + ' · ' +
          p.items.length.toString() + ' 件')
          .fontSize(12)
          .fontColor(C_SUB)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text('更新于 ' + formatTime(p.updatedAt))
          .fontSize(11)
          .fontColor(C_MUTED)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Text('›')
        .fontSize(20)
        .fontColor('#CFC6DE')
        .margin({ right: 2 })
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 14, bottom: 14 })
    .backgroundColor(C_CARD)
    .borderRadius(20)
    .border({ width: 1, color: '#F4EFFB' })
    .shadow({ radius: 20, color: '#142B1B4D', offsetX: 0, offsetY: 8 })
    .onClick(() => {
      AppStorage.setOrCreate<string>('editPlanId', p.id);
      router.pushUrl({ url: 'pages/Editor' });
    })
  }

  @Builder
  bgChip(b: BgDef) {
    Column({ space: 3 }) {
      Text(b.name)
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor(C_TITLE)
      Text(b.desc)
        .fontSize(10)
        .fontColor('#7E7590')
    }
    .width(104)
    .height(72)
    .justifyContent(FlexAlign.Center)
    .backgroundColor(b.color)
    .borderRadius(16)
    .border({
      width: this.newBg === b.key ? 2.5 : 1,
      color: this.newBg === b.key ? '#B49BFF' : '#FFFFFF'
    })
    .shadow({
      radius: this.newBg === b.key ? 14 : 6,
      color: this.newBg === b.key ? '#3DB49BFF' : '#10000000',
      offsetX: 0,
      offsetY: 4
    })
    .onClick(() => {
      this.newBg = b.key;
    })
  }

  @Builder
  styleChip(t: ThemeDef) {
    Column({ space: 5 }) {
      Row({ space: 3 }) {
        Column().width(7).height(26).backgroundColor(t.wall).borderRadius(3)
        Column().width(7).height(26).backgroundColor(t.floor).borderRadius(3)
        Column().width(7).height(26).backgroundColor(t.rug).borderRadius(3)
        Column().width(7).height(26).backgroundColor(t.accent).borderRadius(3)
      }
      Text(t.name)
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor(C_TITLE)
      Text(t.desc)
        .fontSize(9)
        .fontColor('#8B82A0')
    }
    .width(96)
    .height(80)
    .justifyContent(FlexAlign.Center)
    .backgroundColor('#FFFFFF')
    .borderRadius(16)
    .border({
      width: this.newStyle === t.key ? 2.5 : 1,
      color: this.newStyle === t.key ? '#B49BFF' : C_LINE
    })
    .shadow({
      radius: this.newStyle === t.key ? 14 : 6,
      color: this.newStyle === t.key ? '#3DB49BFF' : '#0F000000',
      offsetX: 0,
      offsetY: 4
    })
    .onClick(() => {
      this.newStyle = t.key;
    })
  }

  /** 背景光斑，纯矢量渐变，不依赖位图 */
  @Builder
  glow(size: number, color1: string, dx: number, dy: number) {
    Column()
      .width(size)
      .height(size)
      .radialGradient({
        center: ['50%', '50%'],
        radius: size / 2,
        colors: [[color1, 0.0], ['#00' + color1.substring(1), 1.0]]
      })
      .offset({ x: dx, y: dy })
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      // ---------- 梦幻底色 ----------
      Column()
        .width('100%')
        .height('100%')
        .linearGradient({
          angle: 165,
          colors: [['#FFF7FB', 0.0], ['#F7F2FF', 0.42], ['#EFF6FF', 1.0]]
        })

      Stack({ alignContent: Alignment.TopStart }) {
        this.glow(260, '#FFD2E2', -60, -70)
        this.glow(300, '#DCD2FF', 150, 30)
        this.glow(240, '#CFE8FF', 30, 330)
      }
      .width('100%')
      .height('100%')
      .clip(true)

      // ---------- 内容 ----------
      Column() {
        // 标题区
        Column({ space: 7 }) {
          Row({ space: 6 }) {
            Column()
              .width(6)
              .height(6)
              .borderRadius(3)
              .backgroundColor('#C9AEFF')
            Text('SPACE NOTEBOOK')
              .fontSize(10)
              .fontColor('#A794C9')
              .letterSpacing(2)
          }

          Text('我的房间布置师')
            .fontSize(24)
            .fontWeight(FontWeight.Bold)
            .fontColor(C_TITLE)
            .letterSpacing(1)
            .textShadow({ radius: 10, color: '#33C0A6FF', offsetX: 0, offsetY: 2 })

          Row({ space: 8 }) {
            Text('摆一摆，把每个角落都安排明白')
              .fontSize(12)
              .fontColor(C_SUB)
            Text(this.plans.length.toString() + ' / ' + MAX_PLANS.toString())
              .fontSize(10)
              .fontColor('#9B7FE0')
              .backgroundColor('#E9E1FF')
              .borderRadius(8)
              .padding({ left: 6, right: 6, top: 2, bottom: 2 })
          }
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%')
        .padding({ left: 22, right: 22, top: 26, bottom: 14 })

        // 方案列表：左滑露出删除按钮
        if (this.plans.length === 0) {
          Column({ space: 14 }) {
            Stack() {
              Column()
                .width(124)
                .height(124)
                .radialGradient({
                  center: ['50%', '50%'],
                  radius: 62,
                  colors: [['#FFE1EE', 0.0], ['#F1E8FF', 0.6], ['#F1E8FF00', 1.0]]
                })
              Column()
                .width(84)
                .height(84)
                .borderRadius(42)
                .backgroundColor('#F8F3FF')
                .border({ width: 1, color: '#EADFFF' })
              Text('✦')
                .fontSize(30)
                .fontColor('#C0A6FF')
            }
            .width(124)
            .height(124)

            Text('还没有布置过空间')
              .fontSize(15)
              .fontColor(C_SUB)
            Text('点下面的按钮，从一间空房开始')
              .fontSize(12)
              .fontColor(C_MUTED)
          }
          .width('100%')
          .padding({ top: 40 })
          .layoutWeight(1)
        } else {
          List({ space: 12 }) {
            ForEach(this.plans, (p: SpacePlan) => {
              ListItem() {
                this.planCard(p)
              }
              .swipeAction({
                end: {
                  builder: () => {
                    this.deleteBtn(p)
                  }
                },
                edgeEffect: SwipeEdgeEffect.Spring
              })
            }, (p: SpacePlan) => p.id + '_' + p.updatedAt.toString())
          }
          .width('100%')
          .padding({ left: 20, right: 20, top: 2, bottom: 6 })
          .layoutWeight(1)
          .scrollBar(BarState.Off)
        }

        // 底部按钮
        Row() {
          Button('＋ 新建方案')
            .width('100%')
            .height(50)
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .borderRadius(25)
            .linearGradient({
              angle: 100,
              colors: [['#FFA9C6', 0.0], ['#B49BFF', 1.0]]
            })
            .shadow({ radius: 20, color: '#40B49BFF', offsetX: 0, offsetY: 8 })
            .onClick(() => {
              if (this.plans.length >= MAX_PLANS) {
                this.toast('最多保存 ' + MAX_PLANS + ' 份方案，请先删掉一份');
                return;
              }
              this.newName = '';
              this.newBg = 'studio';
              this.newStyle = DEFAULT_STYLE;
              this.showCreate = true;
            })
        }
        .width('100%')
        .padding({ left: 22, right: 22, top: 8, bottom: 22 })
      }
      .width('100%')
      .height('100%')

      // ---------- 新建面板 ----------
      if (this.showCreate) {
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor('#5C4A3D6B')
          .onClick(() => {
            this.showCreate = false;
          })

        Column({ space: 14 }) {
          Column()
            .width(38)
            .height(4)
            .borderRadius(2)
            .backgroundColor('#E6DDF5')

          Column({ space: 4 }) {
            Text('新建一个空间')
              .fontSize(18)
              .fontWeight(FontWeight.Medium)
              .fontColor(C_TITLE)
              .width('100%')
            Text('先起个名字，再挑房型和装修风格')
              .fontSize(11)
              .fontColor(C_MUTED)
              .width('100%')
          }

          Scroll() {
            Column({ space: 16 }) {
              TextInput({ placeholder: '比如「朝南的小屋」', text: this.newName })
                .height(48)
                .fontSize(15)
                .fontColor(C_TITLE)
                .placeholderColor('#BDB3CE')
                .borderRadius(14)
                .backgroundColor('#F8F4FD')
                .caretColor('#B49BFF')
                .onChange((v: string) => {
                  this.newName = v;
                })

              Column({ space: 10 }) {
                Text('房型')
                  .fontSize(12)
                  .fontColor('#9B90AE')
                  .letterSpacing(1)
                  .width('100%')
                Scroll() {
                  Row({ space: 10 }) {
                    ForEach(BgLib.ALL, (b: BgDef) => {
                      this.bgChip(b)
                    }, (b: BgDef) => b.key)
                  }
                }
                .scrollable(ScrollDirection.Horizontal)
                .scrollBar(BarState.Off)
                .width('100%')
              }
              .alignItems(HorizontalAlign.Start)

              Column({ space: 10 }) {
                Text('装修风格')
                  .fontSize(12)
                  .fontColor('#9B90AE')
                  .letterSpacing(1)
                  .width('100%')
                Scroll() {
                  Row({ space: 10 }) {
                    ForEach(ThemeLib.ALL, (t: ThemeDef) => {
                      this.styleChip(t)
                    }, (t: ThemeDef) => t.key)
                  }
                }
                .scrollable(ScrollDirection.Horizontal)
                .scrollBar(BarState.Off)
                .width('100%')
              }
              .alignItems(HorizontalAlign.Start)
            }
            .width('100%')
            .padding({ bottom: 4 })
          }
          .layoutWeight(1)
          .scrollBar(BarState.Off)
          .align(Alignment.Top)

          Row({ space: 12 }) {
            Button('取消')
              .layoutWeight(1)
              .height(46)
              .fontSize(15)
              .fontColor('#8B82A0')
              .backgroundColor('#F5F1FB')
              .borderRadius(23)
              .onClick(() => {
                this.showCreate = false;
              })
            Button('创建')
              .layoutWeight(1)
              .height(46)
              .fontSize(15)
              .fontColor('#FFFFFF')
              .borderRadius(23)
              .linearGradient({
                angle: 100,
                colors: [['#FFA9C6', 0.0], ['#B49BFF', 1.0]]
              })
              .shadow({ radius: 14, color: '#33B49BFF', offsetX: 0, offsetY: 6 })
              .onClick(() => {
                this.createPlan();
              })
          }
        }
        .width('100%')
        .constraintSize({ maxHeight: '76%' })
        .padding({ left: 20, right: 20, top: 12, bottom: 20 })
        .backgroundColor('#FFFCFE')
        .borderRadius({ topLeft: 26, topRight: 26 })
        .shadow({ radius: 30, color: '#33000000', offsetX: 0, offsetY: -6 })
      }
    }
    .width('100%')
    .height('100%')
  }
}