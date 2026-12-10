# 多 AI 协作任务看板 (TASK_BOARD.md)

> **调度规则**：任何 AI 代理开工前必须认领状态为 `READY` 的任务，将其改为 `IN_PROGRESS` 并填写分支名；严禁修改 `Owned Paths` 之外的文件。仅当 `Blocked By` 全部为 `DONE` 时任务才可变为 `READY`。

| Task ID | 任务名称 | 状态 | 建议角色 | Blocked By | Owned Paths（写权限白名单） | 必过验收门禁 |
| :--- | :--- | :---: | :--- | :---: | :--- | :--- |
| `M2-AV` | 接入 AssetVault Kenney CC0 首批 UI/图标/音频与 `CREDITS.md` | `DONE` | Tech Art Agent | — | `assets/third_party/**`, `src/ui/AssetRegistry.gd`, `src/ui/SfxSynth.gd`, `src/ui/MainDesk.gd`, `CREDITS.md` | `.\scripts\ai_gate.ps1` (56/56 PASS) |
| `M3-01` | `MainDesk.gd` 拆分为 5 个独立 View 子脚本 | `READY` | Refactor Agent | — | `src/ui/MainDesk.gd`, `src/ui/views/*.gd` | `.\scripts\ai_gate.ps1` |
| `M3-02` | 纸质档案质感、盖章砸印与反水微震动效 | `BLOCKED` | Art/FX Agent | `M3-01` | `src/ui/views/ShopWindowView.gd`, `src/ui/views/BattleOverlayView.gd`, `src/ui/StampBadge.gd`, `src/ui/fx/*.gd`, `data/i18n_fragments/m3-02.csv` | `.\scripts\ai_gate.ps1` |
| `M3-03` | Noto Sans CJK 字体接入与 `1920x1080` / `1280x800` 三语零溢出质检 | `BLOCKED` | I18n/UI Agent | `M3-01` | `assets/third_party/noto-*`, `src/ui/ThemeFactory.gd`, `tests/test_ui_layout.gd`, `CREDITS.md` | `.\scripts\ai_gate.ps1` + `test_ui_layout.gd` |
| `M3-04` | 羁绊详情悬停浮窗、工位增益提示与政令速查卡 | `BLOCKED` | UX Agent | `M3-01` | `src/ui/views/TopBarView.gd`, `src/ui/views/RosterQueueView.gd`, `src/ui/components/SynergyTooltip.gd`, `data/i18n_fragments/m3-04.csv` | `.\scripts\ai_gate.ps1` |
| `M3-05` | 局外生涯统计、10 项成就与无尽加班模式 | `BLOCKED` | Gameplay Agent | `M3-01` | `src/core/MetaProfile.gd`, `data/achievements.json`, `src/ui/views/MetaOverlayView.gd`, `tests/test_meta.gd`, `data/i18n_fragments/m3-05.csv` | `.\scripts\ai_gate.ps1 -Full` |
| `M3-06` | Wave 1 合流、三语合并、1,000 局复测与 itch.io/Win 导出 | `BLOCKED` | Integrator | `M3-02..05` | `data/localization.csv`, `src/ui/MainDesk.gd`, `export_presets.cfg` | `.\scripts\ai_gate.ps1 -Full` + `export_builds.ps1` |
| `M4-01` | `PlatformBridge` 抽象与 GodotSteam 成就/云存档接入 | `BLOCKED` | Platform Agent | `M3-06` | `src/platform/*.gd`, `tests/test_platform.gd` | `.\scripts\ai_gate.ps1` |
| `M4-02` | Steam 商店页胶囊图集成与新品节 Demo 交付 | `BLOCKED` | Release Lead | `M3-06` | `assets/store/**`, `README.md`, `SPEC.md` | 外部试玩中位时长 > 10min 门禁 |

## 独占锁登记表（防止并行修改冲突）

| 受保护共享文件 | 当前持锁任务 | 说明 |
| :--- | :---: | :--- |
| `project.godot` | `NONE` | 仅 Integrator 或获批架构任务可修改 |
| `src/ui/MainDesk.tscn` | `NONE` | 保持极简根节点壳，业务逻辑一律放 `.gd` |
| `data/localization.csv` | `NONE` | 并行任务一律写入 `data/i18n_fragments/<task-id>.csv`，合流时由 `scripts/merge_i18n.py` 统一合并 |
| `src/core/BattleSimulator.gd` | `NONE` | 任何改动必须通过 `.\scripts\ai_gate.ps1 -Full`（含 1,000 局平衡门禁） |
