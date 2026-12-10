# 《纸上值班：伪员审查》后续开发任务推进规划 (ROADMAP.md)

> **当前基线（2026-12-10）**：
> - 里程碑 1（白模止损期）与里程碑 2（全量 MVP：30 员工 / 5 羁绊 / 6 破绽 / 8 天 Boss / 1,000 局蒙特卡洛 45%–62.5% 均衡通关率 / 10 秒新手引导 / Kenney CC0 资产首批接入）已完成并验收通过（56/56 无头单测通过）。
> - 本规划面向**多 AI 并行协作**，按依赖有向无环图（DAG）拆分任务包，确保并行阶段零 `.tscn` / `MainDesk.gd` / `localization.csv` 冲突。

---

## 阶段总览（依赖 DAG）

```mermaid
flowchart LR
    M301["M3-01 UI 模块拆解\n(解耦 MainDesk.gd)"]
    M302["M3-02 纸质桌案视觉与\n印章动效升级"]
    M303["M3-03 CJK 字体接入与\n三语溢出自动质检"]
    M304["M3-04 羁绊悬停图鉴与\n局内提示优化"]
    M305["M3-05 局外成就/统计与\n无尽加班模式"]
    M306["M3-06 首轮外部试玩包\n(Windows + itch.io Web)"]
    M401["M4-01 Steamworks/GodotSteam\n云存档与成就桥接"]
    M402["M4-02 商店页素材包与\nDemo 止损门禁复核"]

    M301 --> M302
    M301 --> M303
    M301 --> M304
    M301 --> M305
    M302 --> M306
    M303 --> M306
    M304 --> M306
    M305 --> M306
    M306 --> M401
    M306 --> M402
```

---

## 里程碑 3：表现力升级、可玩性打磨与公开试玩版（Day 46–70）

### Wave 0（串行解锁任务 — 消除多 AI 协作瓶颈）
- **`M3-01`：`MainDesk.gd` 视图模块化拆解（阻塞后续所有并行 UI 任务）**
  - **目标**：将单体 800 行 `MainDesk.gd` 拆分为 5 个独立子视图脚本（`src/ui/views/TopBarView.gd`、`ShopWindowView.gd`、`CrisisPanelView.gd`、`RosterQueueView.gd`、`BattleOverlayView.gd`），`MainDesk.gd` 仅保留轻量事件总线与状态同步（`< 220 行`）。
  - **验收**：56 项单测全绿 + 行为与布局 100% 回归等价。

### Wave 1（4 路 AI 可完全并行推进，文件所有权互不重叠）
- **`M3-02`：纸质档案视觉、盖章砸桌动效与反水视觉演出（Art/FX Agent）**
  - **目标**：基于已接入的 `kenney-ui-pack` 与自定义 9-slice 纸张质感，为求职档案增加入场滑入、盖红章砸印（`STAMPED: FAKE!` / `HIRED` 印迹残留 0.35s）、内鬼暴露屏幕微震与红光闪烁、4 法务驯化金色锁链提示。
  - **独占路径**：`src/ui/views/ShopWindowView.gd`、`src/ui/views/BattleOverlayView.gd`、`src/ui/StampBadge.gd`、`src/ui/fx/`。
- **`M3-03`：Noto Sans CJK 字体接入与三语排版零溢出巡检（Localization/Typography Agent）**
  - **目标**：通过 AssetVault 引入合规 OFL 字体（`Noto Sans SC` / `Noto Sans JP` 子集或系统回退链），配置统一 `Theme` 资源；新增无头 UI 边界巡检脚本验证 `zh_CN / en / ja` 在 `1920×1080` 与 `1280×800`（Steam Deck 16:10）下无文本裁切/重叠。
  - **独占路径**：`assets/third_party/noto-*`、`src/ui/ThemeFactory.gd`、`tests/test_ui_layout.gd`。
- **`M3-04`：羁绊详情浮窗、内鬼图鉴提示与排班预览（UX Agent）**
  - **目标**：鼠标悬停顶部羁绊条显示各阶段精确阈值与效果（如 4 法务驯化、3 茶水间过载、4 档案员 +1 印章）；悬停工位显示当前累计咖啡与护盾预告；新增“今日政令合规快速对照卡”切换按钮。
  - **独占路径**：`src/ui/views/TopBarView.gd`、`src/ui/views/RosterQueueView.gd`、`src/ui/components/SynergyTooltip.gd`。
- **`M3-05`：局外生涯统计、10 项核心成就与“第 9 天起无尽加班模式”（Gameplay/Meta Agent）**
  - **目标**：新增纯逻辑 `MetaProfile.gd`（`RefCounted`，`"schema_version": 1`，记录历史通关率、抓鬼总数、各流派首通徽章、10 项 Steam 预备成就条件，如《黑心主管：用 4 法务驯化内鬼通关》《咖啡因上瘾：单员工叠加 ≥ 15 浓咖啡》）；通关第 8 天后可选进入“无尽加班（Endless Overtime）”冲榜。
  - **独占路径**：`src/core/MetaProfile.gd`、`data/achievements.json`、`src/ui/views/MetaOverlayView.gd`、`tests/test_meta.gd`。

### Wave 2（集成与对外分发门禁）
- **`M3-06`：集成回归、全流派 1,000 局复测与 itch.io / Windows 公开试玩包发布（Integrator Agent）**
  - **目标**：合并 Wave 1 全部 PR，合并 `data/i18n_fragments/*.csv`，运行 `scripts/ai_gate.ps1 -Full`，安装 Godot 4.7.1 导出模板后产出 `PaperShift_Windows_Playtest.zip` 与 `PaperShift_itchio_Web.zip`。
  - **商业止损门禁（对齐原立项方案）**：组织 5–10 名陌生玩家试玩 itch.io 版，统计中位时长（目标 > 10 分钟，冲向 18 分钟）与主动重开率，收集前 3 回合痛点后再进入 Steam 付费投入。

---

## 里程碑 4：Steamworks 发行冲刺（Day 71–90，仅在 M3-06 试玩门禁达标后解锁）

- **`M4-01`：Steamworks 桥接层（可选插件解耦设计）**
  - 在 `src/platform/PlatformBridge.gd` 抽象成就解锁与云存档接口：itch.io/本地默认走 `LocalPlatformAdapter`，Steam 构建通过条件编译/动态检测接入 `GodotSteam`（MIT 许可），确保核心代码零平台耦合。
- **`M4-02`：商店页胶囊图外包集成、10 秒短视频录屏与 Steam 新品节 Demo 上线**
  - 严格遵守原预算上限（`≤ $980`，重仓主视觉胶囊图与 Steam Direct 押金），上线 Coming Soon 与公开 Demo，跟踪前 2 周自然愿望单（门槛 `≥ 150–300`）。
