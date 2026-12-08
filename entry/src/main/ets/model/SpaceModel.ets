/**
 * SpaceModel.ets —— 方寸间：数据模型 + 静态素材库
 * 说明：所有坐标使用「逻辑坐标」（画布宽 360、高 520），与屏幕像素解耦，
 *      这样缩放/旋转换算简单，也不受不同设备分辨率影响。
 *
 * v1.1 扩展：
 *   1. 房型从 2 种扩展为 6 种（单人间 / 双人间 / 四人间 / 六人间 / 八人间 / 社团展位）
 *   2. 新增「装修风格」主题库（4 种），风格决定墙面、地面、地毯、家具配色
 *   3. 方案增加 style 字段，旧数据缺少该字段时自动回落到默认风格
 */

/** 空间底图（户型）定义 */
export interface BgDef {
  key: string;
  name: string;
  desc: string;
  color: string;      // 地面主色
  wallColor: string;  // 墙面 / 轮廓色
  layout: string;     // 户型结构：plain / twin / quad / hexa / alcove / dining
  zones: number;      // 分区数量（铺位 / 座位），0 表示非住宿空间
}

/** 物件定义 */
export interface ItemDef {
  type: string;
  name: string;
  w: number;
  h: number;
  color: string;      // 默认色，实际绘制时按风格覆盖
  icon: string;
}

/** 装修风格定义：一套配色主题 */
export interface ThemeDef {
  key: string;
  name: string;
  desc: string;
  wall: string;        // 墙面
  floor: string;       // 地面
  rug: string;         // 地毯 / 中心装饰
  accent: string;      // 强调色（选中框、按钮、角标）
  ink: string;         // 主文字色
  itemText: string;    // 物件上的文字色
  itemColors: Record<string, string>; // 各类型物件的配色
}

/** 逻辑画布尺寸（单位 vp） */
export const CANVAS_W: number = 360;
export const CANVAS_H: number = 520;

/** 方案数量上限（用于边界测试） */
export const MAX_PLANS: number = 10;

/** 缩放上下限 */
export const MIN_SCALE: number = 0.5;
export const MAX_SCALE: number = 2.0;

/** 画布上方墙体高度（逻辑坐标），墙体区域不允许摆放家具 */
export const WALL_H: number = 150;

/** 地面可摆放区域的上沿（墙体 + 踢脚线） */
export const FLOOR_TOP: number = WALL_H + 6;

/** 覆盖比例阈值，超过即判定为明显重叠 */
export const CONFLICT_RATIO: number = 0.12;

/** 默认装修风格 */
export const DEFAULT_STYLE: string = 'ballet';

/** 户型库：6 种不同的空间结构，靠地面分区与内部隔断区分，而非只换颜色 */
export class BgLib {
  static readonly ALL: BgDef[] = [
    {
      key: 'studio',
      name: '单人套间',
      desc: '一室一厅 · 约 5㎡',
      color: '#EFEFEA',
      wallColor: '#D9D8CF',
      layout: 'plain',
      zones: 1
    },
    {
      key: 'twin',
      name: '双人房',
      desc: '双床对侧 · 约 9㎡',
      color: '#F3EEE6',
      wallColor: '#DCD2C2',
      layout: 'twin',
      zones: 2
    },
    {
      key: 'quad',
      name: '四人合住',
      desc: '四铺位 · 约 14㎡',
      color: '#EDF2F0',
      wallColor: '#CFDCD6',
      layout: 'quad',
      zones: 4
    },
    {
      key: 'hexa',
      name: '六人通铺',
      desc: '六铺位 · 约 18㎡',
      color: '#F5F0EA',
      wallColor: '#E2D5C5',
      layout: 'hexa',
      zones: 6
    },
    {
      key: 'alcove',
      name: '凹室开间',
      desc: '带内凹储物间 · 约 16㎡',
      color: '#EEEFF5',
      wallColor: '#D4D7E3',
      layout: 'alcove',
      zones: 2
    },
    {
      key: 'dining',
      name: '会客空间',
      desc: '圆形会客区 · 约 12㎡',
      color: '#F2EEE9',
      wallColor: '#DBD2C7',
      layout: 'dining',
      zones: 0
    }
  ];

  /** 取户型；未知或旧版键值一律回落到第一个户型，保证旧数据不崩 */
  static find(key: string): BgDef {
    for (let i = 0; i < BgLib.ALL.length; i++) {
      if (BgLib.ALL[i].key === key) {
        return BgLib.ALL[i];
      }
    }
    return BgLib.ALL[0];
  }
}

/** 装修风格库 */
export class ThemeLib {
  static readonly ALL: ThemeDef[] = [
    {
      key: 'ballet',
      name: '粉色芭蕾风',
      desc: '奶油粉 × 丝带白',
      wall: '#FCEBEF',
      floor: '#F6DDE4',
      rug: '#EBB8C7',
      accent: '#E07A98',
      ink: '#4A3B42',
      itemText: '#7A4B5C',
      itemColors: {
        'bed': '#F7C6D2',
        'desk': '#FBE7ED',
        'chair': '#E9A8BC',
        'wardrobe': '#E39AB2',
        'shelf': '#F2D6DE',
        'sofa': '#F7C6D2',
        'tea': '#FBE7ED'
      }
    },
    {
      key: 'tech',
      name: '未来科技风',
      desc: '雾蓝钢灰 × 柔光青',
      wall: '#2F3B5C',
      floor: '#414C6E',
      rug: '#5A6A94',
      accent: '#8FC6E8',
      ink: '#E8EEFF',
      itemText: '#F2F6FF',
      itemColors: {
        'bed': '#5A78AB',
        'desk': '#4E6690',
        'chair': '#6C86B8',
        'wardrobe': '#54699A',
        'shelf': '#657FAE',
        'sofa': '#6E8FC4',
        'tea': '#8FC6E8'
      }
    },
    {
      key: 'forest',
      name: '森系清新风',
      desc: '苔绿 × 原木米',
      wall: '#EAF3E4',
      floor: '#CBDCC3',
      rug: '#B9D0B0',
      accent: '#4E9A76',
      ink: '#33402F',
      itemText: '#3F5540',
      itemColors: {
        'bed': '#A8C4A2',
        'desk': '#C9B79A',
        'chair': '#8FAE8B',
        'wardrobe': '#7E9C86',
        'shelf': '#A9C3A4',
        'sofa': '#93B48E',
        'tea': '#C9B79A'
      }
    },
    {
      key: 'vintage',
      name: '复古木屋风',
      desc: '胡桃木 × 暖橙砖',
      wall: '#F5E7D2',
      floor: '#A8845C',
      rug: '#C79B69',
      accent: '#B5713F',
      ink: '#4A3728',
      itemText: '#5C4230',
      itemColors: {
        'bed': '#B98A6A',
        'desk': '#A8764F',
        'chair': '#8C6239',
        'wardrobe': '#7A5236',
        'shelf': '#9C7550',
        'sofa': '#9C7550',
        'tea': '#C49A6C'
      }
    }
  ];

  /** 按风格键取主题，未知键回落到默认风格（异常兜底） */
  static find(key: string): ThemeDef {
    for (let i = 0; i < ThemeLib.ALL.length; i++) {
      if (ThemeLib.ALL[i].key === key) {
        return ThemeLib.ALL[i];
      }
    }
    return ThemeLib.ALL[0];
  }

  /** 判断风格键是否合法 */
  static has(key: string): boolean {
    for (let i = 0; i < ThemeLib.ALL.length; i++) {
      if (ThemeLib.ALL[i].key === key) {
        return true;
      }
    }
    return false;
  }

  /** 取某类物件在该风格下的颜色 */
  static colorOf(themeKey: string, itemType: string): string {
    const t: ThemeDef = ThemeLib.find(themeKey);
    const c: string | undefined = t.itemColors[itemType];
    if (c === undefined) {
      return ItemLib.find(itemType).color;
    }
    return c;
  }
}

/** 物件库 */
export class ItemLib {
  static readonly ALL: ItemDef[] = [
    { type: 'bed', name: '单人床', w: 100, h: 66, color: '#7BA7D7', icon: 'B' },
    { type: 'desk', name: '书桌', w: 84, h: 50, color: '#C9A66B', icon: 'D' },
    { type: 'chair', name: '椅子', w: 38, h: 38, color: '#9AA5B1', icon: 'C' },
    { type: 'wardrobe', name: '衣柜', w: 62, h: 42, color: '#8E7CC3', icon: 'W' },
    { type: 'shelf', name: '书架', w: 74, h: 32, color: '#6FAE8E', icon: 'S' },
    { type: 'sofa', name: '沙发', w: 100, h: 46, color: '#D98BA6', icon: 'F' },
    { type: 'tea', name: '茶几', w: 62, h: 36, color: '#C9A66B', icon: 'T' }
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
@Observed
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
  bg: string = 'studio';           // 户型键
  style: string = DEFAULT_STYLE;   // 装修风格键
  items: PlacedItem[] = [];
  updatedAt: number = 0;

  constructor(id: string, name: string, bg: string, style: string = DEFAULT_STYLE) {
    this.id = id;
    this.name = name;
    this.bg = bg;
    this.style = style;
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
