/**
 * Index.ets —— 方案列表页（首页）
 * 功能：列出已保存方案 / 新建方案（命名 + 选房型 + 选装修风格）/ 长按删除 / 上限校验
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
        fontColor: '#E4503E',
        action: () => {
          this.removePlan(p);
        }
      }
    });
  }

  @Builder
  deleteBtn(p: SpacePlan) {
    Row() {
      Text('删除')
        .fontSize(14)
        .fontColor('#FFFFFF')
        .fontWeight(FontWeight.Medium)
    }
    .width(72)
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor('#E4503E')
    .borderRadius(16)
    .onClick(() => {
      this.confirmDelete(p);
    })
  }

  removePlan(p: SpacePlan): void {
    PlanStore.get().remove(p.id);
    this.reload();
    this.toast('已删除「' + p.name + '」');
  }

  @Builder
  planCard(p: SpacePlan) {
    Row({ space: 12 }) {
      Stack() {
        Column()
          .width(58)
          .height(58)
          .backgroundColor(ThemeLib.find(p.style).wall)
          .borderRadius(12)
          .border({ width: 1, color: ThemeLib.find(p.style).rug })
        Column()
          .width(30)
          .height(6)
          .backgroundColor(ThemeLib.find(p.style).accent)
          .borderRadius(3)
          .margin({ top: 34 })
        Text(p.items.length.toString())
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor(ThemeLib.find(p.style).ink)
          .margin({ top: 8 })
      }
      .width(58)
      .height(58)

      Column({ space: 4 }) {
        Text(p.name)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor('#1F2937')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(BgLib.find(p.bg).name + ' · ' + ThemeLib.find(p.style).name + ' · ' +
          p.items.length.toString() + ' 件')
          .fontSize(12)
          .fontColor('#7A8595')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text('更新于 ' + formatTime(p.updatedAt))
          .fontSize(11)
          .fontColor('#A5AFBD')
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Text('›')
        .fontSize(20)
        .fontColor('#B8C1CD')
    }
    .width('100%')
    .padding(14)
    .backgroundColor(Color.White)
    .borderRadius(16)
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
        .fontColor('#1F2937')
      Text(b.desc)
        .fontSize(10)
        .fontColor('#7A8595')
    }
    .width(104)
    .height(70)
    .justifyContent(FlexAlign.Center)
    .backgroundColor(b.color)
    .borderRadius(12)
    .border({
      width: this.newBg === b.key ? 2.5 : 1,
      color: this.newBg === b.key ? '#3B6FE0' : b.wallColor
    })
    .onClick(() => {
      this.newBg = b.key;
    })
  }

  @Builder
  styleChip(t: ThemeDef) {
    Column({ space: 5 }) {
      Row({ space: 2 }) {
        Column().width(7).height(28).backgroundColor(t.wall).borderRadius(2)
        Column().width(7).height(28).backgroundColor(t.floor).borderRadius(2)
        Column().width(7).height(28).backgroundColor(t.rug).borderRadius(2)
        Column().width(7).height(28).backgroundColor(t.accent).borderRadius(2)
      }
      Text(t.name)
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor('#1F2937')
      Text(t.desc)
        .fontSize(9)
        .fontColor('#7A8595')
    }
    .width(96)
    .height(78)
    .justifyContent(FlexAlign.Center)
    .backgroundColor('#FFFFFF')
    .borderRadius(12)
    .border({
      width: this.newStyle === t.key ? 2.5 : 1,
      color: this.newStyle === t.key ? '#3B6FE0' : '#E2E6EC'
    })
    .onClick(() => {
      this.newStyle = t.key;
    })
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        // 顶部标题
        Column({ space: 6 }) {
          Text('空间造物局')
            .fontSize(26)
            .fontWeight(FontWeight.Bold)
            .fontColor('#1F2937')
          Text('摆一摆，把空间安排明白')
            .fontSize(13)
            .fontColor('#7A8595')
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%')
        .padding({ left: 20, right: 20, top: 24, bottom: 16 })

        // 方案列表：左滑露出删除按钮
        if (this.plans.length === 0) {
          Column({ space: 8 }) {
            Text('还没有方案')
              .fontSize(15)
              .fontColor('#8A94A6')
            Text('点下面的按钮，新建你的第一个空间')
              .fontSize(12)
              .fontColor('#A5AFBD')
          }
          .width('100%')
          .padding({ top: 60 })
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
          .padding({ left: 20, right: 20 })
          .layoutWeight(1)
          .scrollBar(BarState.Off)
        }

        // 底部按钮
        Button('＋ 新建方案')
          .width('100%')
          .height(48)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .backgroundColor('#3B6FE0')
          .borderRadius(24)
          .margin({ left: 20, right: 20, bottom: 20, top: 12 })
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
      .height('100%')
      .backgroundColor('#F5F6F8')

      // 新建面板
      if (this.showCreate) {
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor('#99000000')
          .onClick(() => {
            this.showCreate = false;
          })

        Column({ space: 12 }) {
          Text('新建空间方案')
            .fontSize(18)
            .fontWeight(FontWeight.Medium)
            .fontColor('#1F2937')
            .width('100%')

          Scroll() {
            Column({ space: 14 }) {
              TextInput({ placeholder: '给方案起个名字，比如「我的宿舍」', text: this.newName })
                .height(46)
                .fontSize(15)
                .borderRadius(12)
                .backgroundColor('#F2F4F7')
                .onChange((v: string) => {
                  this.newName = v;
                })

              Column({ space: 8 }) {
                Text('选择房型')
                  .fontSize(13)
                  .fontColor('#7A8595')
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

              Column({ space: 8 }) {
                Text('选择装修风格')
                  .fontSize(13)
                  .fontColor('#7A8595')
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
              .height(44)
              .fontColor('#5B6472')
              .backgroundColor('#F2F4F7')
              .borderRadius(22)
              .onClick(() => {
                this.showCreate = false;
              })
            Button('创建')
              .layoutWeight(1)
              .height(44)
              .backgroundColor('#3B6FE0')
              .borderRadius(22)
              .onClick(() => {
                this.createPlan();
              })
          }
        }
        .width('100%')
        .constraintSize({ maxHeight: '72%' })
        .padding(20)
        .backgroundColor(Color.White)
        .borderRadius({ topLeft: 20, topRight: 20 })
      }
    }
    .width('100%')
    .height('100%')
  }
}
