/**
 * LocalUnit.test.ets —— SpaceCraft 本地单元测试
 * 覆盖：正常（编解码往返、重叠检测）、边界（缩放钳制、画布钳制、方案上限）、异常（损坏 JSON、空名称）
 * 运行方式：DevEco Studio 中右键 Run 'LocalUnit.test'，或命令行 hvigorw test
 */
import { describe, it, expect } from '@ohos/hypium';
import {
  PlacedItem,
  SpacePlan,
  MIN_SCALE,
  MAX_SCALE,
  MAX_PLANS,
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
  isValidPlanName
} from '../main/ets/common/SpaceRules';

export default function localUnitTest() {
  describe('SpaceCraft 业务规则', () => {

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

    it('边界_拖出画布后坐标被钳制在边界内', 0, () => {
      // 单人床 100x66，半宽半高为 50 / 33
      const left: PlacedItem = new PlacedItem('i3', 'bed', -100, -100, 1);
      clampToCanvas(left);
      expect(left.x).assertEqual(50);
      expect(left.y).assertEqual(33);

      const right: PlacedItem = new PlacedItem('i4', 'bed', 9999, 9999, 1);
      clampToCanvas(right);
      expect(right.x).assertEqual(CANVAS_W - 50);
      expect(right.y).assertEqual(CANVAS_H - 33);
    });

    it('边界_方案数量上限判定', 0, () => {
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
  });
}
