/**
 * SpaceRules.ets —— 可单测的业务规则（纯函数，不依赖 UI / Context）
 * 页面只负责交互，判定逻辑全部集中在这里，便于测试与复用。
 */
import { PlacedItem, CANVAS_W, CANVAS_H, FLOOR_TOP, MIN_SCALE, MAX_SCALE, MAX_PLANS } from '../model/SpaceModel';

export interface Box {
  w: number;
  h: number;
}

/** 通用数值钳制 */
export function clampNum(v: number, min: number, max: number): number {
  if (v < min) {
    return min;
  }
  if (v > max) {
    return max;
  }
  return v;
}

/** 缩放系数钳制到 [MIN_SCALE, MAX_SCALE] */
export function clampScale(s: number): number {
  return clampNum(s, MIN_SCALE, MAX_SCALE);
}

/** 物件旋转后的外接矩形半宽/半高 */
export function halfBoxOf(it: PlacedItem): Box {
  const w: number = it.getW();
  const h: number = it.getH();
  const rad: number = it.rotation * Math.PI / 180;
  const bw: number = Math.abs(w * Math.cos(rad)) + Math.abs(h * Math.sin(rad));
  const bh: number = Math.abs(w * Math.sin(rad)) + Math.abs(h * Math.cos(rad));
  const box: Box = { w: bw / 2, h: bh / 2 };
  return box;
}

/** 把物件钳制回「地面区域」内（越界时贴边，不丢物件，也不允许压到墙上） */
export function clampToCanvas(it: PlacedItem): void {
  const b: Box = halfBoxOf(it);
  it.x = clampNum(it.x, b.w, CANVAS_W - b.w);
  it.y = clampNum(it.y, FLOOR_TOP + b.h, CANVAS_H - b.h);
}

/** 两个物件的重叠面积占较小者面积的比例（0~1） */
export function overlapRatio(a: PlacedItem, b: PlacedItem): number {
  const ba: Box = halfBoxOf(a);
  const bb: Box = halfBoxOf(b);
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

/** 返回存在明显重叠的物件 id 列表 */
export function detectConflicts(items: PlacedItem[], threshold: number): string[] {
  const ids: string[] = [];
  for (let i = 0; i < items.length; i++) {
    for (let j = i + 1; j < items.length; j++) {
      if (overlapRatio(items[i], items[j]) > threshold) {
        if (ids.indexOf(items[i].id) < 0) {
          ids.push(items[i].id);
        }
        if (ids.indexOf(items[j].id) < 0) {
          ids.push(items[j].id);
        }
      }
    }
  }
  return ids;
}

/** 是否还能新增方案（不超过 MAX_PLANS） */
export function canAddPlan(current: number): boolean {
  return current < MAX_PLANS;
}

/** 方案名称校验：去空格后非空 */
export function isValidPlanName(name: string): boolean {
  return name.trim().length > 0;
}

/** 方案名称是否与已有方案重复（忽略首尾空格） */
export function isDuplicateName(existing: string[], name: string): boolean {
  const target: string = name.trim();
  if (target.length === 0) {
    return false;
  }
  for (let i = 0; i < existing.length; i++) {
    if (existing[i].trim() === target) {
      return true;
    }
  }
  return false;
}
