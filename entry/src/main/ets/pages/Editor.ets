/**
 * Editor.ets —— 空间编辑页（核心）
 * 用 Canvas 命令式绘制画布与物件：
 *   - 单指拖动摆放（带边界钳制与反馈）
 *   - 选中后用按钮缩放 / 旋转 / 置顶 / 删除（手势 + 按钮混合编辑）
 *   - 撤销 / 重做（快照栈）
 *   - 重叠冲突检测并高亮
 *   - 保存回 Preferences
 */
import { router, promptAction } from '@kit.ArkUI';
import {
  SpacePlan,
  PlacedItem,
  ItemLib,
  ItemDef,
  BgLib,
  newId,
  CANVAS_W,
  CANVAS_H,
  MIN_SCALE,
  MAX_SCALE
} from '../model/SpaceModel';
import { PlanStore, encodeItems, decodeItems } from '../common/PlanStore';

interface Box {
  w: number;
  h: number;
}

function clampNum(v: number, min: number, max: number): number {
  if (v < min) {
    return min;
  }
  if (v > max) {
    return max;
  }
  return v;
}

@Entry
@Component
struct Editor {
  @State planName: string = '未命名方案';
  @State bgKey: string = 'dorm';
  @State items: PlacedItem[] = [];
  @State selectedId: string = '';
  @State conflictCount: number = 0;
  @State canUndo: boolean = false;
  @State canRedo: boolean = false;

  private planId: string = '';
  private ctxReady: boolean = false;
  private history: string[] = [];
  private hIndex: number = -1;
  private conflictIds: string[] = [];

  // 拖动状态
  private dragId: string = '';
  private dragStartX: number = 0;
  private dragStartY: number = 0;
  private touchStartX: number = 0;
  private touchStartY: number = 0;
  private dragging: boolean = false;

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);

  aboutToAppear(): void {
    PlanStore.get().init(getContext(this));
    const id: string | undefined = AppStorage.get<string>('editPlanId');
    if (id !== undefined) {
      const plan: SpacePlan | null = PlanStore.get().findById(id);
      if (plan !== null) {
        this.planId = plan.id;
        this.planName = plan.name;
        this.bgKey = plan.bg;
        this.items = plan.items;
      }
    }
    if (this.planId.length === 0) {
      // 直接从预览器打开本页时的演示模式
      this.planId = newId('temp');
      this.planName = '演示方案';
    }
    this.resetHistory();
  }

  // ==================== 绘制 ====================

  draw(): void {
    if (!this.ctxReady) {
      return;
    }
    const c: CanvasRenderingContext2D = this.ctx;
    const bg = BgLib.find(this.bgKey);
    c.clearRect(0, 0, CANVAS_W, CANVAS_H);
    c.fillStyle = bg.color;
    c.fillRect(0, 0, CANVAS_W, CANVAS_H);

    // 网格
    c.strokeStyle = '#00000012';
    c.lineWidth = 1;
    c.setLineDash([]);
    let gx: number = 40;
    while (gx < CANVAS_W) {
      c.beginPath();
      c.moveTo(gx, 0);
      c.lineTo(gx, CANVAS_H);
      c.stroke();
      gx += 40;
    }
    let gy: number = 40;
    while (gy < CANVAS_H) {
      c.beginPath();
      c.moveTo(0, gy);
      c.lineTo(CANVAS_W, gy);
      c.stroke();
      gy += 40;
    }

    // 底图轮廓
    c.strokeStyle = bg.wallColor;
    c.lineWidth = 2;
    c.setLineDash([8, 6]);
    c.strokeRect(10, 10, CANVAS_W - 20, CANVAS_H - 20);
    c.setLineDash([]);

    // 物件（按 z 从低到高）
    const sorted: PlacedItem[] = this.items.slice();
    sorted.sort((a: PlacedItem, b: PlacedItem): number => a.z - b.z);
    for (let i = 0; i < sorted.length; i++) {
      this.drawItem(sorted[i]);
    }

    // 底图名称水印
    c.fillStyle = '#00000035';
    c.font = '11vp sans-serif';
    c.textAlign = 'left';
    c.textBaseline = 'top';
    c.fillText(bg.name, 16, 16);
  }

  drawItem(it: PlacedItem): void {
    const c: CanvasRenderingContext2D = this.ctx;
    const def: ItemDef = ItemLib.find(it.type);
    const isSel: boolean = this.selectedId === it.id;
    const isConflict: boolean = this.conflictIds.indexOf(it.id) >= 0;

    c.save();
    c.translate(it.x, it.y);
    c.rotate(it.rotation * Math.PI / 180);
    c.scale(it.scale, it.scale);

    // 投影
    c.fillStyle = '#00000018';
    c.fillRect(-def.w / 2 + 3, -def.h / 2 + 3, def.w, def.h);

    // 实体
    c.fillStyle = def.color;
    c.fillRect(-def.w / 2, -def.h / 2, def.w, def.h);

    // 描边：选中蓝 / 冲突红
    c.setLineDash([]);
    if (isConflict) {
      c.strokeStyle = '#E4503E';
      c.lineWidth = 2.5 / it.scale;
      c.strokeRect(-def.w / 2, -def.h / 2, def.w, def.h);
    } else if (isSel) {
      c.strokeStyle = '#3B6FE0';
      c.lineWidth = 2.5 / it.scale;
      c.strokeRect(-def.w / 2, -def.h / 2, def.w, def.h);
    }

    // 文字
    c.fillStyle = '#FFFFFF';
    c.font = '12vp sans-serif';
    c.textAlign = 'center';
    c.textBaseline = 'middle';
    c.fillText(def.name, 0, 0);

    c.restore();
  }

  // ==================== 几何 ====================

  getItem(id: string): PlacedItem | null {
    for (let i = 0; i < this.items.length; i++) {
      if (this.items[i].id === id) {
        return this.items[i];
      }
    }
    return null;
  }

  nextZ(): number {
    let z: number = 0;
    for (let i = 0; i < this.items.length; i++) {
      if (this.items[i].z > z) {
        z = this.items[i].z;
      }
    }
    return z + 1;
  }

  /** 旋转后的外接矩形半宽半高 */
  halfBox(it: PlacedItem): Box {
    const w: number = it.getW();
    const h: number = it.getH();
    const rad: number = it.rotation * Math.PI / 180;
    const bw: number = Math.abs(w * Math.cos(rad)) + Math.abs(h * Math.sin(rad));
    const bh: number = Math.abs(w * Math.sin(rad)) + Math.abs(h * Math.cos(rad));
    const box: Box = { w: bw / 2, h: bh / 2 };
    return box;
  }

  /** 命中检测：从最上层往下找 */
  hitTest(px: number, py: number): string {
    const sorted: PlacedItem[] = this.items.slice();
    sorted.sort((a: PlacedItem, b: PlacedItem): number => b.z - a.z);
    for (let i = 0; i < sorted.length; i++) {
      const it: PlacedItem = sorted[i];
      const def: ItemDef = ItemLib.find(it.type);
      const rad: number = it.rotation * Math.PI / 180;
      const cos: number = Math.cos(rad);
      const sin: number = Math.sin(rad);
      const dx: number = px - it.x;
      const dy: number = py - it.y;
      const lx: number = (dx * cos + dy * sin) / it.scale;
      const ly: number = (-dx * sin + dy * cos) / it.scale;
      if (Math.abs(lx) <= def.w / 2 && Math.abs(ly) <= def.h / 2) {
        return it.id;
      }
    }
    return '';
  }

  /** 两个物件的 AABB 重叠比例 */
  overlapRatio(a: PlacedItem, b: PlacedItem): number {
    const ba: Box = this.halfBox(a);
    const bb: Box = this.halfBox(b);
    const ox: number = (ba.w + bb.w) - Math.abs(a.x - b.x);
    const oy: number = (ba.h + bb.h) - Math.abs(a.y - b.y);
    if (ox <= 0 || oy <= 0) {
      return 0;
    }
    const overlap: number = ox * oy;
    const areaA: number = ba.w * 2 * ba.h * 2;
    const areaB: number = bb.w * 2 * bb.h * 2;
    const minArea: number = areaA < areaB ? areaA : areaB;
    if (minArea <= 0) {
      return 0;
    }
    return overlap / minArea;
  }

  checkConflicts(showTip: boolean): void {
    const ids: string[] = [];
    for (let i = 0; i < this.items.length; i++) {
      for (let j = i + 1; j < this.items.length; j++) {
        if (this.overlapRatio(this.items[i], this.items[j]) > 0.12) {
          if (ids.indexOf(this.items[i].id) < 0) {
            ids.push(this.items[i].id);
          }
          if (ids.indexOf(this.items[j].id) < 0) {
            ids.push(this.items[j].id);
          }
        }
      }
    }
    this.conflictIds = ids;
    this.conflictCount = ids.length;
    if (showTip && ids.length > 0) {
      promptAction.showToast({
        message: '有 ' + ids.length.toString() + ' 件物件明显重叠，挪一挪吧',
        duration: 1500
      });
    }
    this.draw();
  }

  // ==================== 交互 ====================

  handleTouch(e: TouchEvent): void {
    if (e.touches.length === 0) {
      return;
    }
    const tx: number = e.touches[0].x;
    const ty: number = e.touches[0].y;

    if (e.type === TouchType.Down) {
      const hitId: string = this.hitTest(tx, ty);
      this.selectedId = hitId;
      this.touchStartX = tx;
      this.touchStartY = ty;
      if (hitId.length > 0) {
        const it: PlacedItem | null = this.getItem(hitId);
        if (it !== null) {
          this.dragId = hitId;
          this.dragStartX = it.x;
          this.dragStartY = it.y;
          it.z = this.nextZ();
          this.dragging = true;
        }
      } else {
        this.dragging = false;
      }
      this.draw();
    } else if (e.type === TouchType.Move) {
      if (!this.dragging) {
        return;
      }
      const it: PlacedItem | null = this.getItem(this.dragId);
      if (it === null) {
        return;
      }
      const half: Box = this.halfBox(it);
      const nx: number = this.dragStartX + (tx - this.touchStartX);
      const ny: number = this.dragStartY + (ty - this.touchStartY);
      it.x = clampNum(nx, half.w, CANVAS_W - half.w);
      it.y = clampNum(ny, half.h, CANVAS_H - half.h);
      this.draw();
    } else {
      if (this.dragging) {
        this.dragging = false;
        this.commit();
        this.checkConflicts(true);
      }
    }
  }

  addItem(type: string): void {
    const n: number = this.items.length;
    const off: number = (n % 4) * 14;
    const it: PlacedItem = new PlacedItem(newId('it'), type, 170 + off, 220 + off, this.nextZ());
    this.items.push(it);
    this.selectedId = it.id;
    this.commit();
    this.checkConflicts(false);
  }

  deleteSelected(): void {
    if (this.selectedId.length === 0) {
      return;
    }
    const keep: PlacedItem[] = [];
    for (let i = 0; i < this.items.length; i++) {
      if (this.items[i].id !== this.selectedId) {
        keep.push(this.items[i]);
      }
    }
    this.items = keep;
    this.selectedId = '';
    this.commit();
    this.checkConflicts(false);
  }

  scaleSelected(k: number): void {
    const it: PlacedItem | null = this.getItem(this.selectedId);
    if (it === null) {
      return;
    }
    it.scale = clampNum(it.scale * k, MIN_SCALE, MAX_SCALE);
    // 缩放后可能越界，重新钳制位置
    const half: Box = this.halfBox(it);
    it.x = clampNum(it.x, half.w, CANVAS_W - half.w);
    it.y = clampNum(it.y, half.h, CANVAS_H - half.h);
    this.commit();
    this.checkConflicts(false);
  }

  rotateSelected(deg: number): void {
    const it: PlacedItem | null = this.getItem(this.selectedId);
    if (it === null) {
      return;
    }
    it.rotation = (it.rotation + deg) % 360;
    if (it.rotation < 0) {
      it.rotation = it.rotation + 360;
    }
    const half: Box = this.halfBox(it);
    it.x = clampNum(it.x, half.w, CANVAS_W - half.w);
    it.y = clampNum(it.y, half.h, CANVAS_H - half.h);
    this.commit();
    this.checkConflicts(false);
  }

  bringToFront(): void {
    const it: PlacedItem | null = this.getItem(this.selectedId);
    if (it === null) {
      return;
    }
    it.z = this.nextZ();
    this.commit();
  }

  // ==================== 历史 ====================

  resetHistory(): void {
    this.history = [encodeItems(this.items)];
    this.hIndex = 0;
    this.canUndo = false;
    this.canRedo = false;
  }

  commit(): void {
    const snap: string = encodeItems(this.items);
    if (this.hIndex >= 0 && this.hIndex < this.history.length) {
      if (this.history[this.hIndex] === snap) {
        return;
      }
    }
    this.history = this.history.slice(0, this.hIndex + 1);
    this.history.push(snap);
    if (this.history.length > 30) {
      this.history.shift();
    }
    this.hIndex = this.history.length - 1;
    this.canUndo = this.hIndex > 0;
    this.canRedo = false;
    this.items = this.items.slice(); // 同步 UI 上的件数
  }

  undo(): void {
    if (this.hIndex <= 0) {
      return;
    }
    this.hIndex = this.hIndex - 1;
    this.items = decodeItems(this.history[this.hIndex]);
    this.selectedId = '';
    this.canUndo = this.hIndex > 0;
    this.canRedo = this.hIndex < this.history.length - 1;
    this.conflictIds = [];
    this.conflictCount = 0;
    this.checkConflicts(false);
  }

  redo(): void {
    if (this.hIndex >= this.history.length - 1) {
      return;
    }
    this.hIndex = this.hIndex + 1;
    this.items = decodeItems(this.history[this.hIndex]);
    this.selectedId = '';
    this.canUndo = this.hIndex > 0;
    this.canRedo = this.hIndex < this.history.length - 1;
    this.conflictIds = [];
    this.conflictCount = 0;
    this.checkConflicts(false);
  }

  // ==================== 保存 ====================

  saveAndBack(): void {
    const exist: SpacePlan | null = PlanStore.get().findById(this.planId);
    if (exist !== null) {
      exist.items = this.items;
      exist.name = this.planName;
      exist.bg = this.bgKey;
      PlanStore.get().upsert(exist);
    } else {
      const p: SpacePlan = new SpacePlan(this.planId, this.planName, this.bgKey);
      p.items = this.items;
      PlanStore.get().upsert(p);
    }
    promptAction.showToast({ message: '已保存「' + this.planName + '」', duration: 1200 });
    router.back();
  }

  // ==================== UI ====================

  @Builder
  barButton(text: string, enabled: boolean, action: () => void) {
    Text(text)
      .fontSize(13)
      .fontColor(enabled ? '#3C4A5E' : '#B8C1CD')
      .padding({ left: 12, right: 12, top: 6, bottom: 6 })
      .backgroundColor('#FFFFFF')
      .borderRadius(8)
      .onClick(() => {
        if (enabled) {
          action();
        }
      })
  }

  @Builder
  topBar() {
    Row({ space: 8 }) {
      Text('‹')
        .fontSize(26)
        .fontColor('#3C4A5E')
        .width(32)
        .textAlign(TextAlign.Center)
        .onClick(() => {
          router.back();
        })

      Column({ space: 2 }) {
        Text(this.planName)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor('#1F2937')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(BgLib.find(this.bgKey).name + ' · ' + this.items.length.toString() + ' 件物件')
          .fontSize(11)
          .fontColor('#7A8595')
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Button('保存')
        .height(32)
        .fontSize(14)
        .backgroundColor('#3B6FE0')
        .borderRadius(16)
        .onClick(() => {
          this.saveAndBack();
        })
    }
    .width('100%')
    .padding({ left: 8, right: 16, top: 8, bottom: 8 })
  }

  @Builder
  actionBar() {
    Row({ space: 8 }) {
      this.barButton('↶ 撤销', this.canUndo, () => {
        this.undo();
      })
      this.barButton('↷ 重做', this.canRedo, () => {
        this.redo();
      })
      Blank()
      if (this.conflictCount > 0) {
        Text('⚠ ' + this.conflictCount.toString() + ' 处重叠')
          .fontSize(12)
          .fontColor('#E4503E')
      }
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 4, bottom: 4 })
  }

  @Builder
  selectedBar() {
    Row({ space: 6 }) {
      Text('已选中')
        .fontSize(11)
        .fontColor('#7A8595')
      this.barButton('−', true, () => {
        this.scaleSelected(0.85);
      })
      this.barButton('＋', true, () => {
        this.scaleSelected(1.18);
      })
      this.barButton('左转', true, () => {
        this.rotateSelected(-15);
      })
      this.barButton('右转', true, () => {
        this.rotateSelected(15);
      })
      this.barButton('置顶', true, () => {
        this.bringToFront();
      })
      this.barButton('删除', true, () => {
        this.deleteSelected();
      })
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 2, bottom: 2 })
  }

  @Builder
  toolBar() {
    Column({ space: 6 }) {
      Text('点一下物件，添加到画布（拖动可移动，选中后可缩放旋转）')
        .fontSize(11)
        .fontColor('#9AA5B1')
      Scroll() {
        Row({ space: 10 }) {
          ForEach(ItemLib.ALL, (d: ItemDef) => {
            Column({ space: 4 }) {
              Text(d.name)
                .fontSize(12)
                .fontColor('#FFFFFF')
                .fontWeight(FontWeight.Medium)
            }
            .width(64)
            .height(46)
            .justifyContent(FlexAlign.Center)
            .backgroundColor(d.color)
            .borderRadius(10)
            .onClick(() => {
              this.addItem(d.type);
            })
          }, (d: ItemDef) => d.type)
        }
        .padding({ left: 16, right: 16 })
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .width('100%')
    }
    .width('100%')
    .padding({ top: 8, bottom: 12 })
    .backgroundColor('#FFFFFF')
  }

  build() {
    Column() {
      this.topBar()
      this.actionBar()

      if (this.selectedId.length > 0) {
        this.selectedBar()
      }

      Canvas(this.ctx)
        .width(CANVAS_W)
        .height(CANVAS_H)
        .borderRadius(14)
        .border({ width: 1, color: '#DCE1E8' })
        .clip(true)
        .margin({ top: 8, bottom: 8 })
        .onReady(() => {
          this.ctxReady = true;
          this.draw();
        })
        .onTouch((e: TouchEvent) => {
          this.handleTouch(e);
        })

      Blank()

      this.toolBar()
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F5F6F8')
  }
}
