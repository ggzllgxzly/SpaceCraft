/**
 * LocalUnit.test.ets —— SpaceCraft 本地单元测试
 * 覆盖：正常（编解码往返、重叠检测）、边界（缩放钳制、画布钳制、方案上限）、异常（损坏 JSON、空名称）
 * 运行方式：DevEco Studio 中右键 Run 'LocalUnit.test'，或命令行 hvigorw test
 */
import { describe, it, expect } from '@ohos/hypium';
import {
  PlacedItem,
  SpacePlan,
  ThemeLib,
  ThemeDef,
  BgLib,
  DEFAULT_STYLE,
  ItemLib,
  MIN_SCALE,
  MAX_SCALE,
  MAX_PLANS,
  FLOOR_TOP,
  CANVAS_W,
  CANVAS_H
} from '../main/ets/model/SpaceModel';
import { encodePlans, decodePlans, encodeItems, decodeItems } from '../main/ets/common/SpaceCodec';
import {
  clampScale,
  clampToCanvas,
  overlapRatio,
  detectConflicts,
  canAddPlan,
  isValidPlanName,
  isDuplicateName
} from '../main/ets/common/SpaceRules';

export default function localUnitTest() {
  describe('SpaceCraftRules', () => {

    // ========== 正常用例 ==========
    it('正常_方案编解码往返保持完整', 0, () => {
      const plan: SpacePlan = new SpacePlan('p1', '我的宿舍', 'dorm');
      plan.items.push(new PlacedItem('i1', 'bed', 100, 120, 1));
      const raw: string = encodePlans([plan]);
      const back: SpacePlan[] = decodePlans(raw);
      expect(back.length).assertEqual(1);
      expect(back[0].name).assertEqual('我的宿舍');
      expect(back[0].bg).assertEqual('dorm');
      expect(back[0].items.length).assertEqual(1);
      expect(back[0].items[0].type).assertEqual('bed');
    });

    it('正常_物件几何字段往返不丢失', 0, () => {
      const it1: PlacedItem = new PlacedItem('i2', 'desk', 88.5, 210.25, 3);
      it1.scale = 1.35;
      it1.rotation = 45;
      const back: PlacedItem[] = decodeItems(encodeItems([it1]));
      expect(back.length).assertEqual(1);
      expect(back[0].x).assertEqual(88.5);
      expect(back[0].y).assertEqual(210.25);
      expect(back[0].scale).assertEqual(1.35);
      expect(back[0].rotation).assertEqual(45);
    });

    it('正常_完全重叠时重叠比例为1', 0, () => {
      const a: PlacedItem = new PlacedItem('a', 'bed', 100, 100, 1);
      const b: PlacedItem = new PlacedItem('b', 'bed', 100, 100, 2);
      expect(overlapRatio(a, b)).assertEqual(1);
      const c: PlacedItem = new PlacedItem('c', 'bed', 300, 400, 3);
      expect(overlapRatio(a, c)).assertEqual(0);
      expect(detectConflicts([a, b], 0.12).length).assertEqual(2);
      expect(detectConflicts([a, c], 0.12).length).assertEqual(0);
    });

    // ========== 边界用例 ==========
    it('边界_缩放系数被钳制在0.5到2.0', 0, () => {
      expect(clampScale(0.2)).assertEqual(MIN_SCALE);
      expect(clampScale(3.5)).assertEqual(MAX_SCALE);
      expect(clampScale(MIN_SCALE)).assertEqual(MIN_SCALE);
      expect(clampScale(MAX_SCALE)).assertEqual(MAX_SCALE);
      expect(clampScale(1.0)).assertEqual(1.0);
    });

    it('边界_拖出画布后坐标被钳制在地面区域内', 0, () => {
      // 单人床 100x66，半宽半高为 50 / 33；上方有墙，纵坐标下界是「地面顶部 + 半高」
      const left: PlacedItem = new PlacedItem('i3', 'bed', -100, -100, 1);
      clampToCanvas(left);
      expect(left.x).assertEqual(50);
      expect(left.y).assertEqual(FLOOR_TOP + 33);

      const right: PlacedItem = new PlacedItem('i4', 'bed', 9999, 9999, 1);
      clampToCanvas(right);
      expect(right.x).assertEqual(CANVAS_W - 50);
      expect(right.y).assertEqual(CANVAS_H - 33);

      // 家具不允许压到墙上：任何纵坐标都不能小于地面顶部
      expect(left.y >= FLOOR_TOP).assertTrue();
    });

    it('边界_方案数量上限判定', 0, () => {
      expect(MAX_PLANS).assertEqual(10);
      expect(canAddPlan(0)).assertTrue();
      expect(canAddPlan(MAX_PLANS - 1)).assertTrue();
      expect(canAddPlan(MAX_PLANS)).assertFalse();
      expect(canAddPlan(MAX_PLANS + 1)).assertFalse();
    });

    // ========== 异常用例 ==========
    it('异常_损坏的JSON不会崩溃且返回空列表', 0, () => {
      expect(decodePlans('这不是合法的JSON').length).assertEqual(0);
      expect(decodePlans('{"a":1}').length).assertEqual(0);
      expect(decodePlans('').length).assertEqual(0);
      expect(decodeItems('{{{').length).assertEqual(0);
    });

    it('异常_空白方案名判定为无效', 0, () => {
      expect(isValidPlanName('')).assertFalse();
      expect(isValidPlanName('   ')).assertFalse();
      expect(isValidPlanName('宿舍方案')).assertTrue();
    });

    it('异常_重复方案名被识别出来', 0, () => {
      const existing: string[] = ['粉色芭蕾小屋', '科技感书房'];
      expect(isDuplicateName(existing, '科技感书房')).assertTrue();
      // 首尾空格不影响判重
      expect(isDuplicateName(existing, '  粉色芭蕾小屋  ')).assertTrue();
      expect(isDuplicateName(existing, '森系单人房')).assertFalse();
      expect(isDuplicateName([], '第一个方案')).assertFalse();
    });

    // ========== 装修风格与房型扩展用例 ==========
    it('正常_装修风格往返后仍然保留', 0, () => {
      const plan: SpacePlan = new SpacePlan('p2', '森系四人房', 'quad', 'forest');
      plan.items.push(new PlacedItem('i5', 'shelf', 120, 300, 1));
      const back: SpacePlan[] = decodePlans(encodePlans([plan]));
      expect(back.length).assertEqual(1);
      expect(back[0].bg).assertEqual('quad');
      expect(back[0].style).assertEqual('forest');
      expect(back[0].items.length).assertEqual(1);
    });

    it('异常_未知风格键回落为默认风格', 0, () => {
      // 模拟旧版本数据：没有 style 字段
      const rawNoStyle: string = '[{"id":"p3","name":"旧方案","bg":"dorm","items":[]}]';
      const back1: SpacePlan[] = decodePlans(rawNoStyle);
      expect(back1.length).assertEqual(1);
      expect(back1[0].style).assertEqual(DEFAULT_STYLE);

      // 模拟风格键已失效的数据
      const rawBadStyle: string = '[{"id":"p4","name":"坏风格","bg":"dorm","style":"unknown_style","items":[]}]';
      const back2: SpacePlan[] = decodePlans(rawBadStyle);
      expect(back2.length).assertEqual(1);
      expect(back2[0].style).assertEqual(DEFAULT_STYLE);
      expect(ThemeLib.has('unknown_style')).assertFalse();
    });

    it('边界_风格库与房型库数量满足要求且配色完整', 0, () => {
      expect(ThemeLib.ALL.length >= 3).assertTrue();
      expect(BgLib.ALL.length >= 5).assertTrue();
      // 每种风格都必须覆盖全部物件类型，避免出现取不到颜色而回落
      for (let i = 0; i < ThemeLib.ALL.length; i++) {
        const t: ThemeDef = ThemeLib.ALL[i];
        for (let j = 0; j < ItemLib.ALL.length; j++) {
          const c: string = ThemeLib.colorOf(t.key, ItemLib.ALL[j].type);
          expect(c.length > 0).assertTrue();
        }
      }
      // 未登记的类型应回落到物件默认色，而不是抛异常
      expect(ThemeLib.colorOf(DEFAULT_STYLE, 'unknown_item')).assertEqual(ItemLib.find('unknown_item').color);
    });

    it('边界_家具库已换成沙发茶几且不再有台灯', 0, () => {
      expect(ItemLib.ALL.length).assertEqual(7);
      const types: string[] = [];
      for (let i = 0; i < ItemLib.ALL.length; i++) {
        types.push(ItemLib.ALL[i].type);
        // 每类家具都要有正的尺寸，否则画到画布上会消失
        expect(ItemLib.ALL[i].w > 0).assertTrue();
        expect(ItemLib.ALL[i].h > 0).assertTrue();
      }
      expect(types.indexOf('sofa') >= 0).assertTrue();
      expect(types.indexOf('tea') >= 0).assertTrue();
      expect(types.indexOf('lamp') < 0).assertTrue();
      // 沙发比茶几大，符合真实空间里的比例关系
      expect(ItemLib.find('sofa').w > ItemLib.find('tea').w).assertTrue();
    });

    it('边界_户型库覆盖六种结构且键值不重复', 0, () => {
      expect(BgLib.ALL.length >= 6).assertTrue();
      const layouts: string[] = [];
      for (let i = 0; i < BgLib.ALL.length; i++) {
        const b = BgLib.ALL[i];
        expect(b.key.length > 0).assertTrue();
        expect(b.layout.length > 0).assertTrue();
        // 户型键不能重复，否则旧方案会被错误匹配
        for (let j = 0; j < i; j++) {
          expect(BgLib.ALL[j].key === b.key).assertFalse();
        }
        if (layouts.indexOf(b.layout) < 0) {
          layouts.push(b.layout);
        }
      }
      // 六种户型至少要有 5 种互不相同的结构，避免"只换颜色"
      expect(layouts.length >= 5).assertTrue();
      // 未知户型键要回落到第一个户型，保证旧数据能打开
      expect(BgLib.find('legacy_dorm').key).assertEqual(BgLib.ALL[0].key);
    });
  });
}
