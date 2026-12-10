# 第一性原理对抗性审查报告：多 AI 协作规范、资产管线与后续规划

> **审查日期**：2026-12-10
> **审查对象**：`AGENTS.md`（多 AI 协作协议）、`docs/ROADMAP.md`（M3–M4 推进规划）、`docs/TASK_BOARD.md`（任务看板）与 AssetVault 资产接入流程。
> **核心原则**：任何只靠“在 Prompt 里祈求 AI 小心一点”维持的约束，在多代理长上下文并发下必然失效；必须通过**文件拓扑隔离 + 自动化机械门禁**从根源消除失效路径。

---

## 一、8 大第一性原理失效推演与强制加固对照表

| 审查维度 | 朴素多 AI 方案的致命隐患 | 第一性原理失效推演 | 本仓库已落盘的机械级加固方案 |
| :--- | :--- | :--- | :--- |
| **1. 单体 UI 文件瓶颈（现实已存在）** | 直接在现有 800 行 `MainDesk.gd` 上开 4 个 AI 并行做 M3 美术/字体/浮窗/成就。 | 4 路代理必然同时改动 `MainDesk.gd` 与 `MainDesk.tscn`，导致灾难性合并冲突与反复返工。 | 将 **`M3-01`（`MainDesk.gd` 拆解为 5 个独立 View 脚本）** 设为 Wave 0 串行阻塞前置任务，完成后再放行 Wave 1 四路无冲突并行。 |
| **2. Godot `.tscn` / `.uid` 合并崩坏** | 允许多代理用文本模式修改同一 `.tscn` 或手动解决 `.uid` 冲突。 | LLM 极易写坏 `[ext_resource]` ID 与 `NodePath`，静默破坏场景树且 Git diff 难以肉眼审核。 | 强制 **Code-First UI**（`.tscn` 保持 <20 行根节点壳）；`AGENTS.md` 声明共享锁文件；合流后强制执行 `godot --headless --import --quit` 重建 UID 缓存。 |
| **3. `localization.csv` 必然行尾碰撞** | 每个功能代理都在 `data/localization.csv` 末尾追加词条。 | 只要有 ≥2 个并行分支新增本地化键，100% 产生 Git 冲突；人工解决极易丢失某语种列。 | 引入 **分片合并机制**：并行代理写入 `data/i18n_fragments/<task-id>.csv`，合流时由 [scripts/merge_i18n.py](../scripts/merge_i18n.py) 校验查重/缺语种并确定性合并，`ai_gate.ps1` 自动拦截未合并分片。 |
| **4. 架构漂移与双熔断被误删** | 某代理为省事在 `src/core/` 引用 `SceneTree`/`AssetRegistry`，或“顺手优化”删除 `MAX_STEPS=120`。 | 无头单测或边界连击瞬间失守，死循环回归风险重新打开。 | [scripts/ai_gate.ps1](../scripts/ai_gate.ps1) 第 1–3 项机械扫描：阻断 `src/core/` 出现 `Node/Control/SceneTree/AssetRegistry`，阻断 `ForgeryValidator.gd` 出现 `is_impostor`，锁定 `MAX_STEPS <= 120` 与 `MAX_CHAIN_DEPTH <= 3`。 |
| **5. 资产引入引发协议毒丸与包体膨胀** | AI 随意网搜素材或整包复制几百 MB 资产，遗漏 `CREDITS.md` 署名或混入 `GPL/SA-NC`。 | 导致 Git 仓库臃肿、美术风格撕裂、Steam 审核法律风险。 | 强制 **AssetVault Copy-on-Use** 流程 + 单作者凝聚（已接入 Kenney CC0 精选 27 文件仅 61.2 KB）+ 统一经 `AssetRegistry.gd` 加载 + `ai_gate.ps1` 第 4 项扫描 `GPL/AGPL/Warning-SA-NC` 与 `.env` 泄露。 |
| **6. 功能迭代导致静默数值崩盘** | 某代理新增成就/遗物或微调技能，单测全绿但某流派通关率跌回 5% 或飙升至 95%。 | 玩家体验断崖式崩塌却在上线前无人察觉。 | 为 [tests/balance_sim.gd](../tests/balance_sim.gd) 新增 `--assert-balance` 门禁参数并接入 `ai_gate.ps1 -Full`，强制 5 大流派 1,000 局通关率全部守在 **[35%, 70%]** 区间内。 |
| **7. 编辑器可跑但导出包崩溃（已实测踩坑）** | 开发环境直接 `FileAccess.open("res://data/localization.csv")` 正常，导出 `.pck`/Web 后报错。 | Godot 导出会把 CSV 编译为 `.translation` 而移出原 CSV；多 AI 新增资源读路径极易重蹈覆辙。 | `LocalizationLoader.gd` 已实现 `.translation` 自动回退，且 `ai_gate.ps1 -Full` 强制执行 `--export-pack` + `--main-pack` 独立无头启动验证。 |
| **8. 过早重资产投入与 Steam 耦合风险** | 未经外部试玩验证即投入外包资金或把 `GodotSteam` 写死在 `GameState.gd`。 | 一旦白模/MVP 留存不达标即产生沉没成本，且 itch.io Web 导出会因 Steam 原生扩展报错。 | `docs/ROADMAP.md` 保留 `M3-06` 外部试玩止损门禁（中位时长 > 10min 再解锁 M4 付费投入），并规定 M4-01 必须经 `PlatformBridge` 抽象解耦。 |

---

## 二、对抗性审查结论

经过本轮第一性原理红队审计与机械门禁实装，当前多 AI 协作体系已从**“文档软约束”升级为“可执行硬门禁”**：
- 任何 AI 代理只需按 `AGENTS.md` 认领 `docs/TASK_BOARD.md` 中的 `READY` 任务（当前首项为 **`M3-01`**），在独立分支/Worktree 的写权限白名单内开发，并通过 `.\scripts\ai_gate.ps1`（改核心/数据跑 `-Full`），即可安全交付给 Integrator 合流。
- 审查无剩余阻塞项，当前体系可直接投入多 AI 并发生产。
