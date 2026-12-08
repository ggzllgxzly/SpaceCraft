/**
 * Editor.ets —— 空间编辑页（核心）
 * 渲染方式：Canvas 画房间（墙 / 地 / 地毯 / 户型分区），家具用 Image 组件叠在上层。
 *   家具不走 Canvas 的原因：drawImage(PixelMap) 在部分环境画不出来，
 *   Image 组件既稳又清晰，位置、旋转、尺寸完全由数据驱动。
 * 能力：
 *   - 六种户型各有独立的地面分区结构
 *   - 家具只能摆在地面区域（画布上方是墙，不允许压墙）
 *   - 单指拖动、按钮缩放 / 旋转 / 置顶 / 删除
 *   - 撤销 / 重做（快照栈）、重叠冲突高亮
 *   - 装修风格切换：墙地颜色与家具素材整体联动
 */
import { router, promptAction } from '@kit.ArkUI';
import {
  SpacePlan,
  PlacedItem,
  ItemLib,
  ItemDef,
  BgLib,
  BgDef,
  ThemeLib,
  ThemeDef,
  DEFAULT_STYLE,
  CONFLICT_RATIO,
  WALL_H,
  FLOOR_TOP,
  newId,
  CANVAS_W,
  CANVAS_H
} from '../model/SpaceModel';
import { PlanStore } from '../common/PlanStore';
import { encodeItems, decodeItems } from '../common/SpaceCodec';
import { clampScale, clampToCanvas, detectConflicts } from '../common/SpaceRules';

/** 取某风格下某类家具的素材资源
 *  .ets 里 $r 的参数只能是字面量，所以只能一条条映射，不能拼字符串 */
function furniResOf(s: string, t: string): Resource {
  if (s === 'tech') {
    if (t === 'bed') {
      return $r('app.media.furni_tech_bed');
    }
    if (t === 'desk') {
      return $r('app.media.furni_tech_desk');
    }
    if (t === 'chair') {
      return $r('app.media.furni_tech_chair');
    }
    if (t === 'wardrobe') {
      return $r('app.media.furni_tech_wardrobe');
    }
    if (t === 'shelf') {
      return $r('app.media.furni_tech_shelf');
    }
    if (t === 'sofa') {
      return $r('app.media.furni_tech_sofa');
    }
    if (t === 'tea') {
      return $r('app.media.furni_tech_tea');
    }
    return $r('app.media.furni_tech_shelf');
  }
  if (s === 'forest') {
    if (t === 'bed') {
      return $r('app.media.furni_forest_bed');
    }
    if (t === 'desk') {
      return $r('app.media.furni_forest_desk');
    }
    if (t === 'chair') {
      return $r('app.media.furni_forest_chair');
    }
    if (t === 'wardrobe') {
      return $r('app.media.furni_forest_wardrobe');
    }
    if (t === 'shelf') {
      return $r('app.media.furni_forest_shelf');
    }
    if (t === 'sofa') {
      return $r('app.media.furni_forest_sofa');
    }
    if (t === 'tea') {
      return $r('app.media.furni_forest_tea');
    }
    return $r('app.media.furni_forest_shelf');
  }
  if (s === 'vintage') {
    if (t === 'bed') {
      return $r('app.media.furni_vintage_bed');
    }
    if (t === 'desk') {
      return $r('app.media.furni_vintage_desk');
    }
    if (t === 'chair') {
      return $r('app.media.furni_vintage_chair');
    }
    if (t === 'wardrobe') {
      return $r('app.media.furni_vintage_wardrobe');
    }
    if (t === 'shelf') {
      return $r('app.media.furni_vintage_shelf');
    }
    if (t === 'sofa') {
      return $r('app.media.furni_vintage_sofa');
    }
    if (t === 'tea') {
      return $r('app.media.furni_vintage_tea');
    }
    return $r('app.media.furni_vintage_shelf');
  }
  if (t === 'bed') {
    return $r('app.media.furni_ballet_bed');
  }
  if (t === 'desk') {
    return $r('app.media.furni_ballet_desk');
  }
  if (t === 'chair') {
    return $r('app.media.furni_ballet_chair');
  }
  if (t === 'wardrobe') {
    return $r('app.media.furni_ballet_wardrobe');
  }
  if (t === 'shelf') {
    return $r('app.media.furni_ballet_shelf');
  }
  if (t === 'sofa') {
    return $r('app.media.furni_ballet_sofa');
  }
  if (t === 'tea') {
    return $r('app.media.furni_ballet_tea');
  }
  return $r('app.media.furni_ballet_shelf');
}

/** 画布上的一件家具
 *  做成独立子组件 + @Prop 是为了让缩放 / 旋转能实时刷新：
 *  直接用 @Builder 画，属性变了 ArkUI 不会重新渲染（ForEach 只按 id 复用组件） */
@Component
struct FurniNode {
  // 直接持有数据对象的引用：位置、尺寸、角度变化时由 @Observed 通知本组件刷新
  @ObjectLink item: PlacedItem;
  @Prop styleKey: string = DEFAULT_STYLE;
  @Prop picked: boolean = false;
  @Prop conflict: boolean = false;
  @Prop frameColor: string = '#3B6FE0';

  build() {
    Image(furniResOf(this.styleKey, this.item.type))
      .width(ItemLib.find(this.item.type).w * this.item.scale)
      .height(ItemLib.find(this.item.type).h * this.item.scale)
      .objectFit(ImageFit.Contain)
      .position({ x: 0, y: 0 })
      .translate({
        x: this.item.x - ItemLib.find(this.item.type).w * this.item.scale / 2,
        y: this.item.y - ItemLib.find(this.item.type).h * this.item.scale / 2
      })
      .rotate({ angle: this.item.rotation, centerX: '50%', centerY: '50%' })
      .border({
        width: this.conflict || this.picked ? 2 : 0,
        color: this.conflict ? '#E4503E' : this.frameColor,
        radius: 4
      })
      .hitTestBehavior(HitTestMode.Transparent)
  }
}

@Entry
@Component
struct Editor {
  @State planName: string = '未命名方案';
  @State bgKey: string = 'studio';
  @State styleKey: string = DEFAULT_STYLE;
  @State items: PlacedItem[] = [];
  @State viewItems: PlacedItem[] = [];
  @State selectedId: string = '';
  @State conflictCount: number = 0;
  @State canUndo: boolean = false;
  @State canRedo: boolean = false;

  private planId: string = '';
  private ctxReady: boolean = false;
  // 历史栈本身参与观察，撤销按钮的可用性直接由它推导，避免派生状态漏刷
  @State history: string[] = [];
  @State hIndex: number = -1;
  // 撤销重做时递增，让家具层按新 key 整批重建，不依赖复用组件时的参数回填
  @State renderVersion: number = 0;
  @State conflictIds: string[] = [];

  // 拖动状态
  private dragId: string = '';
  private dragStartX: number = 0;
  private dragStartY: number = 0;
  private touchStartX: number = 0;
  private touchStartY: number = 0;
  private dragging: boolean = false;
  private lastSyncAt: number = 0;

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
        this.styleKey = plan.style;
        this.items = plan.items;
      }
    }
    if (this.planId.length === 0) {
      // 直接从预览器打开本页时的演示模式
      this.planId = newId('temp');
      this.planName = '演示方案';
    }
    this.resetHistory();
    this.syncView();
  }

  // 家具素材映射见文件顶部的 furniResOf()：家具节点是独立子组件，也要用它，
  // 所以不能放在 struct 内部当方法


  /** 把 items 同步给渲染层（按 z 升序，保证上层盖住下层） */
  syncView(): void {
    const arr: PlacedItem[] = this.items.slice();
    arr.sort((a: PlacedItem, b: PlacedItem): number => a.z - b.z);
    this.viewItems = arr;
  }

  // ==================== 绘制房间 ====================

  draw(): void {
    if (!this.ctxReady) {
      this.syncView();
      return;
    }
    const c: CanvasRenderingContext2D = this.ctx;
    const bg: BgDef = BgLib.find(this.bgKey);
    const th: ThemeDef = ThemeLib.find(this.styleKey);

    c.clearRect(0, 0, CANVAS_W, CANVAS_H);

    // 1) 地面
    c.fillStyle = th.floor;
    c.fillRect(0, 0, CANVAS_W, CANVAS_H);

    // 2) 地面木纹
    c.strokeStyle = '#00000010';
    c.lineWidth = 1;
    c.setLineDash([]);
    let fy: number = FLOOR_TOP + 22;
    while (fy < CANVAS_H) {
      c.beginPath();
      c.moveTo(0, fy);
      c.lineTo(CANVAS_W, fy);
      c.stroke();
      fy += 24;
    }

    // 3) 墙面
    c.fillStyle = th.wall;
    c.fillRect(0, 0, CANVAS_W, WALL_H);

    // 4) 踢脚线
    c.fillStyle = th.rug;
    c.fillRect(0, WALL_H - 6, CANVAS_W, 6);

    // 5) 墙上挂画与挂钟
    this.drawFrame(c, 34, 30, 46, 34, th.accent);
    this.drawFrame(c, 96, 48, 38, 52, th.rug);
    this.drawFrame(c, 148, 26, 56, 40, th.accent);
    c.fillStyle = th.rug;
    c.beginPath();
    c.arc(300, 46, 17, 0, Math.PI * 2);
    c.fill();
    c.strokeStyle = th.accent;
    c.lineWidth = 2;
    c.beginPath();
    c.moveTo(300, 46);
    c.lineTo(300, 36);
    c.moveTo(300, 46);
    c.lineTo(308, 50);
    c.stroke();

    // 6) 户型结构（每种户型不同）
    this.drawLayout(c, th, bg);

    // 7) 可摆放区域虚线
    c.strokeStyle = this.alpha(th.accent, 0.75);
    c.lineWidth = 1.5;
    c.setLineDash([8, 6]);
    c.strokeRect(8, FLOOR_TOP, CANVAS_W - 16, CANVAS_H - FLOOR_TOP - 8);
    c.setLineDash([]);

    // 8) 水印
    c.fillStyle = this.alpha(th.ink, 0.45);
    c.font = '11vp sans-serif';
    c.textAlign = 'left';
    c.textBaseline = 'top';
    c.fillText(bg.name + ' · ' + th.name, 16, CANVAS_H - 20);

    c.textAlign = 'center';
    c.textBaseline = 'middle';
    this.syncView();
  }

  /** 六种户型各自的内部结构 */
  drawLayout(c: CanvasRenderingContext2D, th: ThemeDef, bg: BgDef): void {
    const midX: number = CANVAS_W / 2;
    const midY: number = (FLOOR_TOP + CANVAS_H) / 2;

    if (bg.layout === 'twin') {
      // 双人房：左右两个铺位区
      c.strokeStyle = this.alpha(th.accent, 0.55);
      c.lineWidth = 2;
      c.setLineDash([]);
      c.beginPath();
      c.moveTo(midX, FLOOR_TOP + 10);
      c.lineTo(midX, CANVAS_H - 10);
      c.stroke();
      this.drawZone(c, th, 24, FLOOR_TOP + 16, midX - 34, 130, 'A 区');
      this.drawZone(c, th, midX + 10, FLOOR_TOP + 16, midX - 34, 130, 'B 区');
    } else if (bg.layout === 'quad') {
      // 四人合住：田字四铺位
      c.strokeStyle = this.alpha(th.accent, 0.5);
      c.lineWidth = 1.5;
      c.setLineDash([]);
      c.beginPath();
      c.moveTo(midX, FLOOR_TOP + 8);
      c.lineTo(midX, CANVAS_H - 8);
      c.moveTo(8, midY);
      c.lineTo(CANVAS_W - 8, midY);
      c.stroke();
      this.drawZone(c, th, 16, FLOOR_TOP + 12, midX - 24, midY - FLOOR_TOP - 20, '1 号铺位');
      this.drawZone(c, th, midX + 8, FLOOR_TOP + 12, midX - 24, midY - FLOOR_TOP - 20, '2 号铺位');
      this.drawZone(c, th, 16, midY + 8, midX - 24, CANVAS_H - midY - 18, '3 号铺位');
      this.drawZone(c, th, midX + 8, midY + 8, midX - 24, CANVAS_H - midY - 18, '4 号铺位');
    } else if (bg.layout === 'hexa') {
      // 六人通铺：两列三排
      const h1: number = FLOOR_TOP + (CANVAS_H - FLOOR_TOP) / 3;
      const h2: number = FLOOR_TOP + (CANVAS_H - FLOOR_TOP) * 2 / 3;
      c.strokeStyle = this.alpha(th.accent, 0.5);
      c.lineWidth = 1.5;
      c.setLineDash([]);
      c.beginPath();
      c.moveTo(midX, FLOOR_TOP + 8);
      c.lineTo(midX, CANVAS_H - 8);
      c.moveTo(8, h1);
      c.lineTo(CANVAS_W - 8, h1);
      c.moveTo(8, h2);
      c.lineTo(CANVAS_W - 8, h2);
      c.stroke();
      this.drawZone(c, th, 16, FLOOR_TOP + 10, midX - 24, h1 - FLOOR_TOP - 18, '1');
      this.drawZone(c, th, midX + 8, FLOOR_TOP + 10, midX - 24, h1 - FLOOR_TOP - 18, '2');
      this.drawZone(c, th, 16, h1 + 8, midX - 24, h2 - h1 - 16, '3');
      this.drawZone(c, th, midX + 8, h1 + 8, midX - 24, h2 - h1 - 16, '4');
      this.drawZone(c, th, 16, h2 + 8, midX - 24, CANVAS_H - h2 - 16, '5');
      this.drawZone(c, th, midX + 8, h2 + 8, midX - 24, CANVAS_H - h2 - 16, '6');
    } else if (bg.layout === 'alcove') {
      // 凹室开间：右侧墙面内凹出一间储物间，中间留门洞
      c.fillStyle = this.alpha(th.rug, 0.9);
      c.fillRect(232, 86, 96, 66);
      c.fillStyle = th.wall;
      c.fillRect(240, 92, 80, 54);
      c.strokeStyle = this.alpha(th.accent, 0.6);
      c.lineWidth = 2;
      c.setLineDash([]);
      c.strokeRect(240, 92, 80, 54);
      c.beginPath();
      c.moveTo(268, 92);
      c.lineTo(292, 92);
      c.stroke();
      c.fillStyle = this.alpha(th.ink, 0.5);
      c.font = '10vp sans-serif';
      c.textAlign = 'center';
      c.textBaseline = 'middle';
      c.fillText('储物间', 280, 120);
    } else if (bg.layout === 'dining') {
      // 会客空间：中央圆桌 + 四个座位位
      c.fillStyle = this.alpha(th.rug, 0.95);
      c.beginPath();
      c.arc(midX, midY + 40, 62, 0, Math.PI * 2);
      c.fill();
      c.strokeStyle = this.alpha(th.accent, 0.65);
      c.lineWidth = 2;
      c.beginPath();
      c.arc(midX, midY + 40, 62, 0, Math.PI * 2);
      c.stroke();
      c.beginPath();
      c.arc(midX, midY + 40, 42, 0, Math.PI * 2);
      c.stroke();
      for (let i = 0; i < 4; i++) {
        const ang: number = Math.PI / 4 + i * Math.PI / 2;
        c.fillStyle = this.alpha(th.accent, 0.35);
        c.beginPath();
        c.arc(midX + Math.cos(ang) * 96, midY + 40 + Math.sin(ang) * 96, 15, 0, Math.PI * 2);
        c.fill();
      }
      
    } else {
      // 单人套间：一块居中的活动区
      this.drawZone(c, th, 40, FLOOR_TOP + 24, CANVAS_W - 80, 200, '活动区');
    }
  }

  /** 画一块浅色分区并标注 */
  drawZone(c: CanvasRenderingContext2D, th: ThemeDef, x: number, y: number, w: number, h: number,
           label: string): void {
    if (w <= 0 || h <= 0) {
      return;
    }
    c.fillStyle = '#FFFFFF22';
    c.fillRect(x, y, w, h);
    c.strokeStyle = '#00000018';
    c.lineWidth = 1;
    c.setLineDash([]);
    c.strokeRect(x, y, w, h);
    c.fillStyle = this.alpha(th.ink, 0.38);
    c.font = '10vp sans-serif';
    c.textAlign = 'center';
    c.textBaseline = 'middle';
    c.fillText(label, x + w / 2, y + 12);
  }

  /** 十六进制色 + 透明度 -> rgba 字符串 */
  alpha(hex: string, a: number): string {
    if (hex.length !== 7) {
      return hex;
    }
    const r: number = parseInt(hex.substring(1, 3), 16);
    const g: number = parseInt(hex.substring(3, 5), 16);
    const b: number = parseInt(hex.substring(5, 7), 16);
    return 'rgba(' + r.toString() + ',' + g.toString() + ',' + b.toString() + ',' + a.toString() + ')';
  }

  drawFrame(c: CanvasRenderingContext2D, x: number, y: number, w: number, h: number, color: string): void {
    c.fillStyle = color;
    c.fillRect(x, y, w, h);
    c.fillStyle = '#00000022';
    c.fillRect(x + 4, y + 4, w - 8, h - 8);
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

  checkConflicts(showTip: boolean): void {
    const ids: string[] = detectConflicts(this.items, CONFLICT_RATIO);
    this.conflictIds = ids;
    this.conflictCount = ids.length;
    if (showTip && ids.length > 0) {
      promptAction.showToast({
        message: '有 ' + ids.length.toString() + ' 件家具明显重叠，挪一挪吧',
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
      it.x = this.dragStartX + (tx - this.touchStartX);
      it.y = this.dragStartY + (ty - this.touchStartY);
      clampToCanvas(it);
      // 拖动过程中房间背景是静止的，不必逐帧重绘 Canvas；
      // 家具层按屏幕刷新节奏（约 16ms）更新，避免触摸事件过快时堆积
      const now: number = Date.now();
      if (now - this.lastSyncAt >= 16) {
        this.lastSyncAt = now;
        this.syncView();
      }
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
    const it: PlacedItem = new PlacedItem(newId('it'), type, 170 + off, 330 + off, this.nextZ());
    clampToCanvas(it);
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
    it.scale = clampScale(it.scale * k);
    clampToCanvas(it);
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
    clampToCanvas(it);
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

  /** 循环切换装修风格 */
  nextStyle(): void {
    let idx: number = 0;
    for (let i = 0; i < ThemeLib.ALL.length; i++) {
      if (ThemeLib.ALL[i].key === this.styleKey) {
        idx = i;
      }
    }
    idx = (idx + 1) % ThemeLib.ALL.length;
    this.styleKey = ThemeLib.ALL[idx].key;
    this.draw();
    promptAction.showToast({ message: '已换成「' + ThemeLib.ALL[idx].name + '」', duration: 1200 });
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
    this.items = this.items.slice();
    this.syncView();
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
    // 渲染层读的是 viewItems，回退后必须同步，否则界面看不到变化
    this.syncView();
    this.renderVersion = this.renderVersion + 1;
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
    this.syncView();
    this.renderVersion = this.renderVersion + 1;
    this.checkConflicts(false);
  }

  // ==================== 保存 ====================

  saveAndBack(): void {
    const exist: SpacePlan | null = PlanStore.get().findById(this.planId);
    if (exist !== null) {
      exist.items = this.items;
      exist.name = this.planName;
      exist.bg = this.bgKey;
      exist.style = this.styleKey;
      PlanStore.get().upsert(exist);
    } else {
      const p: SpacePlan = new SpacePlan(this.planId, this.planName, this.bgKey, this.styleKey);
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
        Text(BgLib.find(this.bgKey).name + ' · ' + ThemeLib.find(this.styleKey).name + ' · ' +
          this.items.length.toString() + ' 件')
          .fontSize(11)
          .fontColor('#7A8595')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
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
      // 直达读取 this.canUndo：参数方式传入时状态变化不会重算按钮，指过去会出现点了没反应
      Text('↶ 撤销')
        .fontSize(13)
        .fontColor(this.hIndex > 0 ? '#3C4A5E' : '#C2C9D4')
        .padding({ left: 12, right: 12, top: 6, bottom: 6 })
        .backgroundColor(this.hIndex > 0 ? '#FFFFFF' : '#F1F3F6')
        .borderRadius(8)
        .onClick(() => {
          if (this.hIndex > 0) {
            this.undo();
          } else {
            promptAction.showToast({ message: '已经回到第一步了', duration: 1200 });
          }
        })
      Text('↷ 重做')
        .fontSize(13)
        .fontColor(this.hIndex < this.history.length - 1 ? '#3C4A5E' : '#C2C9D4')
        .padding({ left: 12, right: 12, top: 6, bottom: 6 })
        .backgroundColor(this.hIndex < this.history.length - 1 ? '#FFFFFF' : '#F1F3F6')
        .borderRadius(8)
        .onClick(() => {
          if (this.hIndex < this.history.length - 1) {
            this.redo();
          } else {
            promptAction.showToast({ message: '已经是最新一步了', duration: 1200 });
          }
        })
      this.barButton('换风格', true, () => {
        this.nextStyle();
      })
      Blank()
      if (this.conflictCount > 0) {
        Text(this.conflictCount.toString() + ' 处重叠')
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
    Column({ space: 4 }) {
      Text('点一下家具把它放到地面（画布上方是墙，家具不会压墙）')
        .fontSize(11)
        .fontColor('#9AA5B1')
      Scroll() {
        Row({ space: 10 }) {
          ForEach(ItemLib.ALL, (d: ItemDef) => {
            Column({ space: 2 }) {
              Image(furniResOf(this.styleKey, d.type))
                .width(38)
                .height(34)
                .objectFit(ImageFit.Contain)
              Text(d.name)
                .fontSize(11)
                .fontColor('#3C4A5E')
            }
            .width(64)
            .height(70)
            .justifyContent(FlexAlign.Center)
            .backgroundColor('#FFFFFF')
            .borderRadius(10)
            .border({ width: 1, color: '#E2E6EC' })
            .onClick(() => {
              this.addItem(d.type);
            })
          }, (d: ItemDef) => d.type + '_' + this.styleKey)
        }
        .padding({ left: 16, right: 16 })
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .width('100%')
    }
    .width('100%')
    .padding({ top: 6, bottom: 10 })
    .backgroundColor('#F7F8FA')
  }

  build() {
    Column() {
      this.topBar()
      this.actionBar()

      if (this.selectedId.length > 0) {
        this.selectedBar()
      }

      Stack() {
        Canvas(this.ctx)
          .width(CANVAS_W)
          .height(CANVAS_H)
          .onReady(() => {
            this.ctxReady = true;
            this.draw();
          })

        ForEach(this.viewItems, (it: PlacedItem) => {
          FurniNode({
            item: it,
            styleKey: this.styleKey,
            picked: this.selectedId === it.id,
            conflict: this.conflictIds.indexOf(it.id) >= 0,
            frameColor: ThemeLib.find(this.styleKey).accent
          })
        }, (it: PlacedItem) => it.id + '#' + this.renderVersion)
      }
      .width(CANVAS_W)
      .height(CANVAS_H)
      .borderRadius(14)
      .clip(true)
      .border({ width: 1, color: '#DCE1E8' })
      .margin({ top: 8, bottom: 8 })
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
