/**
 * Index.ets —— 方案列表页（首页）
 * 功能：列出已保存方案 / 新建方案（命名 + 选底图）/ 长按删除 / 上限校验
 */
import { promptAction, router } from '@kit.ArkUI';
import {
  SpacePlan,
  BgLib,
  BgDef,
  newId,
  formatTime,
  MAX_PLANS
} from '../model/SpaceModel';
import { PlanStore } from '../common/PlanStore';

@Entry
@Component
struct Index {
  @State plans: SpacePlan[] = [];
  @State showCreate: boolean = false;
  @State newName: string = '';
  @State newBg: string = 'dorm';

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
    if (this.plans.length >= MAX_PLANS) {
      this.toast('最多保存 ' + MAX_PLANS + ' 份方案，请先删掉一份');
      return;
    }
    const plan: SpacePlan = new SpacePlan(newId('plan'), name, this.newBg);
    PlanStore.get().upsert(plan);
    this.newName = '';
    this.showCreate = false;
    this.reload();
    this.toast('已创建「' + name + '」');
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
          .backgroundColor(BgLib.find(p.bg).color)
          .borderRadius(12)
          .border({ width: 1, color: BgLib.find(p.bg).wallColor })
        Text(p.items.length.toString())
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor('#3C4A5E')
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
        Text(BgLib.find(p.bg).name + ' · ' + p.items.length.toString() + ' 件物件')
          .fontSize(12)
          .fontColor('#7A8595')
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
    .gesture(
      LongPressGesture({ repeat: false, duration: 600 })
        .onAction(() => {
          this.removePlan(p);
        })
    )
    .onClick(() => {
      AppStorage.setOrCreate<string>('editPlanId', p.id);
      router.pushUrl({ url: 'pages/Editor' });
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

        // 方案列表
        Scroll() {
          Column({ space: 12 }) {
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
            } else {
              ForEach(this.plans, (p: SpacePlan) => {
                this.planCard(p)
              }, (p: SpacePlan) => p.id)
            }
          }
          .width('100%')
          .padding({ left: 20, right: 20 })
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)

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
            this.newBg = 'dorm';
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

        Column({ space: 16 }) {
          Text('新建空间方案')
            .fontSize(18)
            .fontWeight(FontWeight.Medium)
            .fontColor('#1F2937')
            .width('100%')

          TextInput({ placeholder: '给方案起个名字，比如「我的宿舍」', text: this.newName })
            .height(46)
            .fontSize(15)
            .borderRadius(12)
            .backgroundColor('#F2F4F7')
            .onChange((v: string) => {
              this.newName = v;
            })

          Column({ space: 8 }) {
            Text('选择底图')
              .fontSize(13)
              .fontColor('#7A8595')
              .width('100%')
            Row({ space: 12 }) {
              ForEach(BgLib.ALL, (b: BgDef) => {
                Column({ space: 6 }) {
                  Text(b.name)
                    .fontSize(14)
                    .fontWeight(FontWeight.Medium)
                    .fontColor('#1F2937')
                  Text(b.desc)
                    .fontSize(11)
                    .fontColor('#7A8595')
                }
                .layoutWeight(1)
                .height(76)
                .justifyContent(FlexAlign.Center)
                .backgroundColor(b.color)
                .borderRadius(12)
                .border({
                  width: this.newBg === b.key ? 2 : 1,
                  color: this.newBg === b.key ? '#3B6FE0' : b.wallColor
                })
                .onClick(() => {
                  this.newBg = b.key;
                })
              }, (b: BgDef) => b.key)
            }
          }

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
        .padding(20)
        .backgroundColor(Color.White)
        .borderRadius({ topLeft: 20, topRight: 20 })
      }
    }
    .width('100%')
    .height('100%')
  }
}
