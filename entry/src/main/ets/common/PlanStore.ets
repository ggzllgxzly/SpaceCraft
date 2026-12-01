/**
 * PlanStore.ets —— 方案数据仓库（Preferences 持久化）
 * 职责：把 SpacePlan 列表序列化成 JSON 存进 Preferences，
 *      退出应用后再读回来，保证「关掉重开还能恢复」。
 * 注：编解码逻辑抽在 SpaceCodec，便于本地单元测试直接验证。
 */
import { preferences } from '@kit.ArkData';
import { SpacePlan } from '../model/SpaceModel';
import { encodePlans, decodePlans } from './SpaceCodec';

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

  /** 是否已经初始化 */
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
