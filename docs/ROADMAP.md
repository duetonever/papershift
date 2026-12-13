# 《纸上值班：伪员审查》后续开发任务推进规划 (ROADMAP.md v2)

> **进度备注（2026-12-12）**：`M3-01`–`M3-06` 与 `M4-01` 已在 `main` 落地。对局现会按战斗结果记账生涯、把第 8 天胜利续接到无尽加班，并在没有 Steam 时走本地平台回退。`M4-02` 仍待负责人确认，见 [M4-02_PREP.md](./M4-02_PREP.md)。下面的日程仍是原计划，不是新的完工声明。
>
> **当前基线（2026-12-10）**：
> - 里程碑 1（白模止损期）与里程碑 2（全量 MVP：30 员工 / 5 羁绊 / 6 破绽 / 8 天 Boss / 1,000 局蒙特卡洛 45%–62.5% 均衡通关率 / 10 秒新手引导 / Kenney CC0 首批 2D UI+图标+音效）已全部落地并通过 `ai_gate.ps1 -Full`（56/56 单测全绿）。
> - 本 v2 路线图已按 **Anthropic Orchestrator-Workers + OpenAI Harness Engineering + OWASP Maker-Checker** 重构，并正式纳入 **“KayKit 低多边形 3D 桌面棋盘 + 轻量触感动效”** 升级线（严格遵循 [ART_BIBLE.md](./ART_BIBLE.md) 视觉统一契约）。

---

## 阶段依赖图（多 AI 零冲突 DAG）

```mermaid
flowchart LR
    M301["Wave 0A: M3-01\n拆解 MainDesk.gd\n为 5 个独立 2D View"]
    M301B["Wave 0B: M3-01B\n接入 KayKit 3D 资产与\n只读 3D 桌案棋盘骨架"]

    M302["Wave 1: M3-02\n3D 棋子/盖章/连击\n轻量 Tween 动效"]
    M303["Wave 1: M3-03\nNoto CJK 字体接入与\n双分辨率零溢出质检"]
    M304["Wave 1: M3-04\n羁绊悬停图鉴、工位提示\n与政令速查卡"]
    M305["Wave 1: M3-05\n局外生涯统计、10 成就\n与无尽加班模式"]

    M306["Wave 2: M3-06\n多方合流 + 1,000 局复测\n+ Windows/itch.io 公开试玩"]
    M401["M4-01\nPlatformBridge 与\nGodotSteam 桥接"]
    M402["M4-02\n主视觉胶囊图与\nSteam 新品节 Demo"]

    M301 --> M301B
    M301 --> M303
    M301 --> M304
    M301 --> M305
    M301B --> M302
    M302 --> M306
    M303 --> M306
    M304 --> M306
    M305 --> M306
    M306 --> M401
    M306 --> M402
```

---

## 里程碑 3：2.5D 桌游质感、多 AI 并行打磨与公开试玩版（Day 46–70）

### Wave 0（串行解耦基建 — 先扫清共享文件冲突点）
- **`M3-01`：`MainDesk.gd` 视图模块化拆解**（前置解锁全部 2D UI 并行任务）
  - 将 800 行 `MainDesk.gd` 拆为 5 个独立子视图脚本（`TopBarView.gd`、`ShopWindowView.gd`、`CrisisPanelView.gd`、`RosterQueueView.gd`、`BattleOverlayView.gd`），`MainDesk.gd` 收敛为 `< 220` 行轻量状态调度器与只读事件广播器。
- **`M3-01B`：KayKit 3D 棋盘资产接入与 2.5D 混合舞台骨架**（依赖 `M3-01`，需 HITL 确认新 3D 资产包）
  - 从 AssetVault 引入单作者 **KayKit CC0 3D 精选 `.glb`**（`KayKit : Board Game Bits` + `KayKit Furniture Bits`，严格 Copy-on-Use `< 5 MB`，自动更新 `CREDITS.md`）。
  - 搭设 `src/scene3d/DeskStage3D.tscn` + `DeskStage3D.gd`、`SlotTray3D.gd`、`UnitPawn3D.gd`（俯角 38° / FOV 32°、5 槽位实体桌游托盘、5 部门同色棋子、暖白主光 + Blob Shadow 假阴影、零 SSAO/Bloom/SDFGI、`input_ray_pickable = false` 保持 2D 单一输入权），并在顶部栏接入 **`3D 棋盘: 开/关`** 一键回退开关。

### Wave 1（最多 4 路 AI 并行，写权限白名单 100% 互斥）
- **`M3-02`：3D 桌面与 2D 卡片协同轻量动效（3D/FX Agent）**（依赖 `M3-01B`）
  - 实装 [ART_BIBLE.md](./ART_BIBLE.md) 第 4.3 节 6 组轻量 `Tween` 动效：录用落盘弹跳、拖拽换位弧线滑翔、桌角 3D 橡胶印章砸桌 + 2D `STAMPED` 红印与镜头微震、行动前倾与安保/茶水间/档案室连击光环、内鬼反水红光抖动 vs 4 法务金色驯化光环、第 8 天 Boss 双层金色规则盾碎裂特效。
- **`M3-03`：Noto Sans CJK 字体接入与三语零溢出自动化巡检（Typography/I18n Agent）**（依赖 `M3-01`）
  - 通过 AssetVault 引入 OFL 授权 `Noto Sans SC` / `Noto Sans JP` 字体，建立 `src/ui/ThemeFactory.gd` 统一主题；编写无头布局巡检脚本 `tests/test_ui_layout.gd` 验证 `zh_CN / en / ja` 在 `1920×1080` 与 `1280×800`（Steam Deck）下零截断、零重叠。
- **`M3-04`：羁绊详情悬停浮窗、工位增益提示与政令速查卡（UX Agent）**（依赖 `M3-01`）
  - 悬停 5 部门羁绊条显示精确 2/3/4 档规则说明；悬停工位卡展示当前护盾、咖啡累计与联动预告；新增政令合规速查切换卡，降低第 4–8 天多政令记忆负担。
- **`M3-05`：局外生涯统计、10 项成就与第 9 天起“无尽加班模式”（Gameplay/Meta Agent）**（依赖 `M3-01`）
  - 新增纯逻辑 `src/core/MetaProfile.gd`（`RefCounted`，`"schema_version": 1`）与 `data/achievements.json`，追踪历史胜率、抓鬼总数、各流派通关徽章与 10 项 Steam 预备成就；通关第 8 天 Boss 后提供“进入无尽加班”冲分入口。

### Wave 2（串行合流、三环终审与外部试玩止损门禁）
- **`M3-06`：Wave 1 全量合流、三语合并、性能/平衡复核与公开试玩包发布（Integrator + HITL）**
  - 按序合流 `M3-02..05`，执行 `python scripts/merge_i18n.py`、`godot --headless --import --quit` 与 `.\scripts\ai_gate.ps1 -Full`。
  - 实测 WebGL2 帧率（目标 60 FPS，3D 面数 `< 15,000 tris`）与 `3D 棋盘: 开/关` 切换稳定性，导出 `PaperShift_Windows_Playtest.zip` 与 `PaperShift_itchio_Web.zip`。
  - **商业止损门禁（HITL 裁决）**：找 5–10 名陌生玩家试玩，达标（中位时长 > 10 分钟且有人主动重开）后方解锁 M4 现金预算。

---

## 里程碑 4：Steamworks 发行冲刺（Day 71–90，M3-06 达标后解锁）

- **`M4-01`：`PlatformBridge` 抽象与 GodotSteam 成就/云存档接入**（核心逻辑与 Steam 原生插件完全解耦，保证 itch.io Web 导出零影响）。
- **`M4-02`：主视觉胶囊图外包集成、10 秒“买到内鬼当场反水/3D 盖章”短视频录屏与 Steam 新品节 Demo 上线**（严守 `≤ $980` 预算上限与 2 周自然愿望单 `≥ 150–300` 门禁）。
