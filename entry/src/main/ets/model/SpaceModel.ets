/**
 * SpaceModel.ets —— 空间造物局：数据模型 + 静态素材库
 * 说明：所有坐标使用「逻辑坐标」（画布宽 360、高 560），与屏幕像素解耦，
 *      这样缩放/旋转换算简单，也不受不同设备分辨率影响。
 */

/** 底图定义：2 种空间底图 */
export interface BgDef {
  key: string;
  name: string;
  desc: string;
  color: string;
  wallColor: string;
}

/** 物件定义：6 种可摆放物件 */
export interface ItemDef {
  type: string;
  name: string;
  w: number;
  h: number;
  color: string;
  icon: string;
}

/** 逻辑画布尺寸（单位 vp） */
export const CANVAS_W: number = 360;
export const CANVAS_H: number = 520;

/** 方案数量上限（用于边界测试） */
export const MAX_PLANS: number = 5;

/** 缩放上下限 */
export const MIN_SCALE: number = 0.5;
export const MAX_SCALE: number = 2.0;

export class BgLib {
  static readonly ALL: BgDef[] = [
    {
      key: 'dorm',
      name: '四人宿舍',
      desc: '上床下桌 · 约 6㎡',
      color: '#EDF4FF',
      wallColor: '#D7E6F7'
    },
    {
      key: 'booth',
      name: '社团展位',
      desc: '3m × 3m 标准摊位',
      color: '#FFF5E9',
      wallColor: '#F6DFC4'
    }
  ];

  static find(key: string): BgDef {
    for (let i = 0; i < BgLib.ALL.length; i++) {
      if (BgLib.ALL[i].key === key) {
        return BgLib.ALL[i];
      }
    }
    return BgLib.ALL[0];
  }
}

export class ItemLib {
  static readonly ALL: ItemDef[] = [
    { type: 'bed', name: '单人床', w: 100, h: 66, color: '#7BA7D7', icon: 'B' },
    { type: 'desk', name: '书桌', w: 84, h: 50, color: '#C9A66B', icon: 'D' },
    { type: 'chair', name: '椅子', w: 38, h: 38, color: '#9AA5B1', icon: 'C' },
    { type: 'wardrobe', name: '衣柜', w: 62, h: 42, color: '#8E7CC3', icon: 'W' },
    { type: 'shelf', name: '书架', w: 74, h: 32, color: '#6FAE8E', icon: 'S' },
    { type: 'lamp', name: '台灯', w: 30, h: 30, color: '#E8B54D', icon: 'L' }
  ];

  static find(type: string): ItemDef {
    for (let i = 0; i < ItemLib.ALL.length; i++) {
      if (ItemLib.ALL[i].type === type) {
        return ItemLib.ALL[i];
      }
    }
    return ItemLib.ALL[0];
  }
}

/** 画布上的一个物件实例 */
export class PlacedItem {
  id: string = '';
  type: string = '';
  x: number = 0;        // 中心点 X（逻辑坐标）
  y: number = 0;        // 中心点 Y（逻辑坐标）
  scale: number = 1;    // 缩放系数 0.5 ~ 2.0
  rotation: number = 0; // 旋转角度，顺时针为正
  z: number = 0;        // 层级，越大越靠上

  constructor(id: string, type: string, x: number, y: number, z: number) {
    this.id = id;
    this.type = type;
    this.x = x;
    this.y = y;
    this.z = z;
  }

  /** 当前实际宽高（含缩放） */
  getW(): number {
    return ItemLib.find(this.type).w * this.scale;
  }

  getH(): number {
    return ItemLib.find(this.type).h * this.scale;
  }

  /** 深拷贝，供撤销/重做快照使用 */
  clone(): PlacedItem {
    const c = new PlacedItem(this.id, this.type, this.x, this.y, this.z);
    c.scale = this.scale;
    c.rotation = this.rotation;
    return c;
  }
}

/** 一份空间方案 */
export class SpacePlan {
  id: string = '';
  name: string = '';
  bg: string = 'dorm';
  items: PlacedItem[] = [];
  updatedAt: number = 0;

  constructor(id: string, name: string, bg: string) {
    this.id = id;
    this.name = name;
    this.bg = bg;
    this.updatedAt = Date.now();
  }

  cloneItems(): PlacedItem[] {
    const arr: PlacedItem[] = [];
    for (let i = 0; i < this.items.length; i++) {
      arr.push(this.items[i].clone());
    }
    return arr;
  }
}

/** 生成唯一 id */
export function newId(prefix: string): string {
  const t: number = Date.now();
  const r: number = Math.floor(Math.random() * 10000);
  return prefix + '_' + t.toString() + '_' + r.toString();
}

/** 时间戳 -> 友好文本 */
export function formatTime(ts: number): string {
  if (ts <= 0) {
    return '--';
  }
  const d = new Date(ts);
  const m: number = d.getMonth() + 1;
  const day: number = d.getDate();
  const hh: string = d.getHours().toString().padStart(2, '0');
  const mm: string = d.getMinutes().toString().padStart(2, '0');
  return m.toString() + '月' + day.toString() + '日 ' + hh + ':' + mm;
}
