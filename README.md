# 我的房间布置师 SpaceCraft

HarmonyOS 期末大作业作品，选题方向为「交互式空间布置与方案编辑」（主题二）。

一款单机运行的二维空间布置工具：选择房间户型与装修风格后，把家具拖到地面上摆放，实时给出越界与重叠反馈，方案可命名保存并在应用重启后完整恢复。

## 功能

| 模块 | 能力 |
| --- | --- |
| 方案管理 | 命名新建、户型与风格双选、列表展示件数与更新时间、左滑删除并二次确认、名称去重、最多 10 份的上限校验 |
| 画布编辑 | 7 类家具、点选、单指拖动、两档缩放、每次 15 度旋转、置顶、删除 |
| 户型与风格 | 6 种户型底图，单人套间 / 双人房 / 四人合住 / 六人通铺 / 凹室开间 / 会客空间；4 套装修风格，粉色芭蕾 / 未来科技 / 森系清新 / 复古木屋 |
| 冲突检测 | 拖出画布自动贴边钳制、不允许压墙、明显重叠红框高亮与计数提示 |
| 历史回退 | 操作快照栈，最多 30 步撤销与重做 |
| 数据持久化 | Preferences 存储方案 JSON，进程结束后重新打开仍可恢复 |

## 技术要点

- ArkTS 严格模式 + ArkUI 声明式布局，Stage 模型单 HAP
- 房间底图使用 Canvas 命令式绘制，家具使用 Image 子组件叠加渲染，拖动时只刷新家具层并按 16 毫秒节流
- 业务规则（几何钳制、重叠判定、数量上限、名称校验）抽为纯函数，便于单元测试
- 编解码独立成模块，反序列化逐字段还原并容错
- 单元测试使用 hypium，覆盖正常、边界、异常三类场景

## 开发环境

| 项目 | 版本 |
| --- | --- |
| DevEco Studio | 5.0.13.230 |
| HarmonyOS SDK | 5.0.5 (API 17) |
| 开发语言 | ArkTS / ArkUI |
| 模型 | Stage |

## 目录结构

```
entry/src/main/ets/
├── model/SpaceModel.ets      数据模型：户型库、风格库、家具库、方案与物件类、常量
├── common/SpaceCodec.ets     序列化与反序列化（纯函数）
├── common/SpaceRules.ets     几何钳制、重叠判定、数量与名称校验（纯函数）
├── common/PlanStore.ets      Preferences 持久化仓库
├── pages/Index.ets           方案列表页
└── pages/Editor.ets          空间编辑页（Canvas 绘制、FurniNode 家具层、手势交互）
entry/src/test/LocalUnit.test.ets   本地单元测试（14 条）
docs/                               需求说明书与报告配图
```

## 运行方法

1. 使用 DevEco Studio 5.0.13 及以上版本打开本工程。
2. 打开 `File > Project Structure > Signing Configs`，勾选自动生成签名（需登录已实名认证的华为账号）。
3. 连接 HarmonyOS 5.0.0 及以上的真机，或在支持虚拟化的开发机上启动模拟器。
4. 点击 Run 运行 `entry` 模块。

若仅需预览界面，可使用 IDE 内置 Previewer 打开 `pages/Index`；编辑页需在预览器页面下拉框中手动选择 `pages/Editor`。

## 单元测试

在 DevEco Studio 中打开 `entry/src/test/LocalUnit.test.ets`，点击 Run 运行本地单元测试；或使用命令行：

```
hvigorw test --mode module -p module=entry@default -p product=default
```

当前 14 条用例全部通过，测试结果文件位于：

```
entry/.test/default/intermediates/test/coverage_data/test_result.txt
```

覆盖率报告位于：

```
entry/.test/default/outputs/test/reports/index.html
```

## 文档

- 需求说明书与配图：`docs/`

## 作者

- GitHub 账号：ggzllgxzly
- 仓库地址：https://github.com/ggzllgxzly/SpaceCraft