# 多 AI 协作任务看板 (TASK_BOARD.md v2)

> **调度铁律**：
> 1. 仅可认领状态为 `READY` 的任务；开工后在独立 Git worktree（`ai/<task-id>-<slug>`）开发。
> 2. `Owned Paths` 列由 **`scripts/check_task_scope.py`（已集成进 `ai_gate.ps1 -TaskId`）机械解析并强制校验**，严禁修改白名单外任何文件。
> 3. 每个任务必须经过 **Ring 1（`ai_gate.ps1`）→ Ring 2（独立只读 Checker）→ Ring 3（Integrator / HITL）**；`MAX_REVIEW_ROUNDS = 3`。

| Task ID | 任务名称 | Wave | 状态 | 建议角色 | Blocked By | Owned Paths | i18n Prefix | Gate | HITL |
| :--- | :--- | :---: | :---: | :--- | :---: | :--- | :---: | :---: | :---: |
| `M2-AV` | 接入 AssetVault Kenney CC0 首批 2D UI/图标/音频 | Done | `DONE` | Tech Art | — | `assets/third_party/**, src/ui/AssetRegistry.gd, src/ui/SfxSynth.gd, src/ui/MainDesk.gd, CREDITS.md, .assetvault-used.json` | — | Standard | No |
| `M3-01` | `MainDesk.gd` 拆分为 5 个独立 2D View 子脚本 | W0A | `DONE` | Refactor Maker | — | `src/ui/MainDesk.gd, src/ui/views/*.gd, tests/run_tests.gd` | — | Standard | No |
| `M3-01B` | 接入 KayKit CC0 3D 资产与只读 3D 桌案棋盘骨架 | W0B | `DONE` | 3D Stage Maker | `M3-01` | `assets/third_party/kaykit-**, src/scene3d/**, src/ui/AssetRegistry.gd, src/ui/MainDesk.gd, src/ui/MainDesk.tscn, data/i18n_fragments/m3-01b.csv, CREDITS.md, .assetvault-used.json, tests/run_tests.gd` | `STAGE3D_` | Full | **Yes** |
| `M3-02` | 3D 棋子落盘/换位/盖章砸桌/连击/驯化轻量 Tween 动效 | W1 | `DONE` | 3D/FX Maker | `M3-01B` | `src/scene3d/BoardFx3D.gd, src/scene3d/StampProp3D.gd, src/scene3d/UnitPawn3D.gd, src/ui/views/ShopWindowView.gd, src/ui/views/BattleOverlayView.gd, src/ui/StampBadge.gd, src/ui/fx/*.gd, data/i18n_fragments/m3-02.csv` | `FX_` | Standard | No |
| `M3-03` | Noto Sans CJK 字体接入与双分辨率三语零溢出质检 | W1 | `DONE` | Typography Maker | `M3-01` | `assets/third_party/noto-**, src/ui/ThemeFactory.gd, tests/test_ui_layout.gd, CREDITS.md, .assetvault-used.json` | — | Standard | **Yes** |
| `M3-04` | 羁绊详情悬停浮窗、工位增益提示与政令速查卡 | W1 | `DONE` | UX Maker | `M3-01` | `src/ui/views/TopBarView.gd, src/ui/views/RosterQueueView.gd, src/ui/components/SynergyTooltip.gd, data/i18n_fragments/m3-04.csv` | `TIP_` | Standard | No |
| `M3-05` | 局外生涯统计、10 项成就与无尽加班模式 | W1 | `DONE` | Gameplay Maker | `M3-01` | `src/core/MetaProfile.gd, data/achievements.json, src/ui/views/MetaOverlayView.gd, tests/test_meta.gd, data/i18n_fragments/m3-05.csv` | `META_` | Full | No |
| `M3-06` | Wave 1 串行合流、三语合并、1,000 局复测与公开试玩导出 | W2 | `DONE` | Integrator | `M3-02, M3-03, M3-04, M3-05` | `data/localization.csv, data/i18n_fragments/**, src/ui/MainDesk.gd, export_presets.cfg, project.godot, docs/TASK_BOARD.md` | — | Full | **Yes** |
| `M4-01` | `PlatformBridge` 抽象与 GodotSteam 成就/云存档桥接 | M4 | `DONE` | Platform Maker | `M3-06` | `src/platform/**, tests/test_platform.gd` | `PLAT_` | Standard | **Yes** |
| `M4-02` | Steam 主视觉胶囊图集成与新品节 Demo 交付 | M4 | `READY (HITL)` | Release Lead | `M3-06` | `assets/store/**, README.md, SPEC.md` | — | Full | **Yes** |

> **2026-12-12**：`M4-02` 仍是 `READY (HITL)`。商店文案和素材清单只写在 [M4-02_PREP.md](./M4-02_PREP.md)，没有当作批准，也没有上传。生涯记账、无尽加班入口和本地平台同步是对局修复，不在本表里新标为 `DONE`。

## 独占锁登记表（同一时刻最多 1 个任务持锁）

| 受保护共享文件 | 当前持锁任务 | 管控规则 |
| :--- | :---: | :--- |
| `project.godot` | `NONE` | 仅 Integrator 或 HITL 获批任务可修改 |
| `src/ui/MainDesk.tscn` | `NONE` | 仅在 `M3-01B` 挂载 3D 舞台壳与 `CanvasLayer` 时短时持锁，其余时间锁定 |
| `data/localization.csv` | `NONE` | Wave 1 并行任务一律写 `data/i18n_fragments/<task-id>.csv`，`M3-06` 统一运行 `scripts/merge_i18n.py` |
| `src/core/BattleSimulator.gd` | `NONE` | 任何改动必须跑 `.\scripts\ai_gate.ps1 -Full` 并通过 Ring-2 对抗审查 |
| `docs/ART_BIBLE.md` | `NONE` | 美术基调变更需 HITL 人类确认，禁止 Worker 擅自改色板或混搭写实贴图 |
