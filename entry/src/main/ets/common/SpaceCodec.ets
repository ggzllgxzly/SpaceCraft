/**
 * SpaceCodec.ets —— 纯序列化编解码（不依赖任何系统 Kit，可在本地单测中直接调用）
 */
import { SpacePlan, PlacedItem, ThemeLib, DEFAULT_STYLE } from '../model/SpaceModel';

export function encodePlans(plans: SpacePlan[]): string {
  return JSON.stringify(plans);
}

export function encodeItems(items: PlacedItem[]): string {
  return JSON.stringify(items);
}

export function decodePlans(raw: string): SpacePlan[] {
  const result: SpacePlan[] = [];
  if (raw.length === 0) {
    return result;
  }
  let parsed: Object;
  try {
    parsed = JSON.parse(raw) as Object;
  } catch (e) {
    return result;
  }
  if (!(parsed instanceof Array)) {
    return result;
  }
  const arr: Object[] = parsed as Object[];
  for (let i = 0; i < arr.length; i++) {
    const p: SpacePlan | null = decodeOnePlan(arr[i]);
    if (p !== null) {
      result.push(p);
    }
  }
  return result;
}

export function decodeItems(raw: string): PlacedItem[] {
  const result: PlacedItem[] = [];
  if (raw.length === 0) {
    return result;
  }
  let parsed: Object;
  try {
    parsed = JSON.parse(raw) as Object;
  } catch (e) {
    return result;
  }
  if (!(parsed instanceof Array)) {
    return result;
  }
  const arr: Object[] = parsed as Object[];
  for (let i = 0; i < arr.length; i++) {
    const it: PlacedItem | null = decodeOneItem(arr[i]);
    if (it !== null) {
      result.push(it);
    }
  }
  return result;
}

function decodeOnePlan(o: Object): SpacePlan | null {
  const r: Record<string, Object> = o as Record<string, Object>;
  const id: string = r['id'] as string;
  if (id === undefined || id === null || id.length === 0) {
    return null;
  }
  const name: string = r['name'] as string;
  const bg: string = r['bg'] as string;
  const plan: SpacePlan = new SpacePlan(id, name, bg, DEFAULT_STYLE);
  // 装修风格：旧版本数据没有该字段，或键值已失效时回落到默认风格
  const style: string = r['style'] as string;
  if (style !== undefined && style !== null && ThemeLib.has(style)) {
    plan.style = style;
  }
  const ts: number = r['updatedAt'] as number;
  if (ts !== undefined && ts !== null) {
    plan.updatedAt = ts;
  }
  const itemsObj: Object = r['items'] as Object;
  if (itemsObj !== undefined && itemsObj !== null && itemsObj instanceof Array) {
    const items: Object[] = itemsObj as Object[];
    for (let i = 0; i < items.length; i++) {
      const it: PlacedItem | null = decodeOneItem(items[i]);
      if (it !== null) {
        plan.items.push(it);
      }
    }
  }
  return plan;
}

function decodeOneItem(o: Object): PlacedItem | null {
  const r: Record<string, Object> = o as Record<string, Object>;
  const id: string = r['id'] as string;
  const type: string = r['type'] as string;
  if (id === undefined || type === undefined) {
    return null;
  }
  const x: number = r['x'] as number;
  const y: number = r['y'] as number;
  const z: number = r['z'] as number;
  const item: PlacedItem = new PlacedItem(id, type, x, y, z);
  const scale: number = r['scale'] as number;
  const rotation: number = r['rotation'] as number;
  if (scale !== undefined && scale !== null) {
    item.scale = scale;
  }
  if (rotation !== undefined && rotation !== null) {
    item.rotation = rotation;
  }
  return item;
}
