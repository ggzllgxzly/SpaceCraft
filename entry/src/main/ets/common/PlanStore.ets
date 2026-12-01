/**
 * PlanStore.ets —— 方案数据仓库（Preferences 持久化）
 * 职责：把 SpacePlan 列表序列化成 JSON 存进 Preferences，
 *      退出应用后再读回来，保证「关掉重开还能恢复」。
 */
import { preferences } from '@kit.ArkData';
import { SpacePlan, PlacedItem } from '../model/SpaceModel';

const PREF_NAME: string = 'space_craft_pref';
const KEY_PLANS: string = 'plans_json';

export class PlanStore {
  private static inst: PlanStore | null = null;
  private store: preferences.Preferences | null = null;
  private inited: boolean = false;

  static get(): PlanStore {
    if (PlanStore.inst === null) {
      PlanStore.inst = new PlanStore();
    }
    return PlanStore.inst;
  }

  /** 首次使用前必须先调用，传入页面/Ability 的 Context */
  init(context: Context): void {
    if (this.inited) {
      return;
    }
    this.store = preferences.getPreferencesSync(context, { name: PREF_NAME });
    this.inited = true;
  }

  /** 是否已经初始化（测试用） */
  isReady(): boolean {
    return this.store !== null;
  }

  loadAll(): SpacePlan[] {
    if (this.store === null) {
      return [];
    }
    const raw: string = this.store.getSync(KEY_PLANS, '[]') as string;
    return decodePlans(raw);
  }

  saveAll(plans: SpacePlan[]): void {
    if (this.store === null) {
      return;
    }
    this.store.putSync(KEY_PLANS, encodePlans(plans));
    this.store.flush();
  }

  /** 按 id 查找 */
  findById(id: string): SpacePlan | null {
    const all: SpacePlan[] = this.loadAll();
    for (let i = 0; i < all.length; i++) {
      if (all[i].id === id) {
        return all[i];
      }
    }
    return null;
  }

  /** 保存或更新一份方案 */
  upsert(plan: SpacePlan): void {
    const all: SpacePlan[] = this.loadAll();
    plan.updatedAt = Date.now();
    let found: boolean = false;
    for (let i = 0; i < all.length; i++) {
      if (all[i].id === plan.id) {
        all[i] = plan;
        found = true;
        break;
      }
    }
    if (!found) {
      all.push(plan);
    }
    this.saveAll(all);
  }

  /** 删除一份方案 */
  remove(id: string): void {
    const all: SpacePlan[] = this.loadAll();
    const keep: SpacePlan[] = [];
    for (let i = 0; i < all.length; i++) {
      if (all[i].id !== id) {
        keep.push(all[i]);
      }
    }
    this.saveAll(keep);
  }
}

/** 序列化：只保留需要持久化的字段 */
export function encodePlans(plans: SpacePlan[]): string {
  return JSON.stringify(plans);
}

/** 物件数组序列化（撤销/重做快照用） */
export function encodeItems(items: PlacedItem[]): string {
  return JSON.stringify(items);
}

/** 物件数组反序列化（撤销/重做快照用） */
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

/** 反序列化：手工逐字段还原成类实例，避免依赖 JSON 的隐式类型 */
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

function decodeOnePlan(o: Object): SpacePlan | null {
  const r: Record<string, Object> = o as Record<string, Object>;
  const id: string = r['id'] as string;
  if (id === undefined || id === null || id.length === 0) {
    return null;
  }
  const name: string = r['name'] as string;
  const bg: string = r['bg'] as string;
  const plan: SpacePlan = new SpacePlan(id, name, bg);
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
