# 多 AI 协作治理与多方审查架构（MULTI_AI_GOVERNANCE.md）

> **方法论溯源（权威参考基线）**：本治理规范综合并落地了以下 4 套业界权威工程体系的核心原则，并针对 **Godot 4.x + 3D/2D 混合独立游戏** 进行了专项裁切：
> 1. **Anthropic — *Building Effective Agents* & *How We Built Our Multi-Agent Research System***：Orchestrator-Workers + Evaluator-Optimizer 混合拓扑、上下文压缩原则（传递结构化产物而非原始日志）、有界并发（3–5 路）、显式评分标准与硬步数熔断。
> 2. **OpenAI — *Harness Engineering***：“代码廉价，上下文与注意力稀缺”；将每次审查/线上缺陷立刻固化为永久自动化测试或静态门禁（`scripts/ai_gate.ps1`），以机器可验证的 Harness 替代口头 Prompt 约束。
> 3. **Google Cloud / ADK — *Multi-Agent Design Patterns***：Coordinator + Independent Reviewer + Multi-Layer Guardrails 四层分离架构与人类高水位审批（HITL）。
> 4. **OWASP Top 10 for Agentic Applications (2026, ASI01–ASI10)**：最小代理权原则（Least Agency）、Maker-Checker 严格职责隔离、级联失控（ASI08）与失控代理（ASI10）熔断机制。

---

## 一、整体运作拓扑：四角色职责隔离（Orchestrator–Maker–Checker–Integrator）

严禁单一 AI 代理同时承担“写代码 + 审自己 + 合并主干”。整个工程围绕 4 个解耦角色运转：

```mermaid
flowchart TD
    H["Human Lead\n高水位审批 / 商业止损门禁"]
    C["Coordinator (Orchestrator)\n拆分 DAG / 分配白名单 / 升级裁决"]
    W1["Maker Agent A\n独立 Worktree 分支"]
    W2["Maker Agent B\n独立 Worktree 分支"]
    W3["Maker Agent C\n独立 Worktree 分支"]
    G["Ring-1 Deterministic Harness\nscripts/ai_gate.ps1 (含写边界扫描)"]
    R["Ring-2 Independent Checker\n独立只读上下文 + 6 维对抗 Rubric"]
    I["Integrator Agent\n串行合流 / 重建 UID / -Full 回归"]

    H --> C
    C -->|"Task Packet + Owned Paths"| W1
    C -->|"Task Packet + Owned Paths"| W2
    C -->|"Task Packet + Owned Paths"| W3
    W1 --> G
    W2 --> G
    W3 --> G
    G -->|"PASS"| R
    G -->|"FAIL (<=3轮退回)"| W1
    R -->|"APPROVE"| I
    R -->|"REQUEST_CHANGES (<=3轮)"| W1
    I -->|"高水位变更需签字"| H
```

| 角色 | 权限级别（Least Agency） | 核心职责 | 明确禁止事项 |
| :--- | :--- | :--- | :--- |
| **Coordinator** | 仅写 `docs/TASK_BOARD.md`、`docs/ROADMAP.md` | 维护任务 DAG、控制单波次并发上限（`<= 4`）、签发独占锁、处理超限升级 | 不得直接编写大段业务代码或跳过审查直接合流 |
| **Maker (Worker)** | 仅写所属分支内 `Owned Paths` 白名单文件 | 在独立 Git worktree 中实现单个 Task Packet、补充对应单测、跑通本地 `ai_gate.ps1` | 不得越界修改他人文件、不得自审、不得向 `main` 推送 |
| **Checker (Critic)** | **严格只读**（Zero Write Tools） | 在全新隔离上下文中按 6 维 Rubric 对抗性审查 Diff，输出 `APPROVE` 或带行号的 `REQUEST_CHANGES` | 不得直接替 Maker 改代码、不得基于“感觉不错”模糊放行 |
| **Integrator** | 仅在 Ring 1 + Ring 2 双绿后可操作 `main` | 按顺序合并分支、运行 `merge_i18n.py` 与 `godot --import --quit`、执行 `ai_gate.ps1 -Full` | 不得强制推送、不得绕过 HITL 高水位审批 |

---

## 二、任务分配与上下文压缩协议（Task Packet Contract）

### 2.1 波次调度与有界并发
- **Wave 串行解耦**：凡涉及高冲突共享文件（如 `MainDesk.gd` 拆解、3D 棋盘舞台骨架搭设）的任务必须排在 **Wave 0 串行完成**，完成后才释放 Wave 1 并行任务。
- **单波次并发上限**：`MAX_PARALLEL_WORKERS = 4`（参照 Anthropic 有界并发原则，防止集成爆炸与上下文过载）。

### 2.2 任务包必填 7 要素
`docs/TASK_BOARD.md` 中每个任务均须明确：
1. `Task ID` & `Branch`（`ai/<task-id>-<slug>`）
2. `Blocked By`（DAG 前置依赖，未全 `DONE` 严禁启动）
3. `Owned Paths`（**机械强制写权限白名单**，供 `ai_gate.ps1 -TaskId` 校验）
4. `Read-Only Contracts`（必须遵守但禁止改动的接口契约，如 `SPEC.md`、`ART_BIBLE.md`）
5. `i18n Prefix`（若新增文本，写入 `data/i18n_fragments/<task-id>.csv` 并使用专属前缀）
6. `Acceptance Gate`（标准门禁或 `-Full` 全量门禁）
7. `HITL Required`（是否触发人类高水位审批）

### 2.3 上下文压缩原则（防止 Context Pollution / ASI06）
- Worker 代理在各自隔离会话内消化日志、报错与检索细节，**严禁将长日志倾倒进共享文档或看板**。
- 交接给 Checker / Integrator 的 Handoff 摘要严格限制在 **25 行以内**，只包含：分支名、变更文件清单、门禁退出码与关键指标、风险/遗留项。

---

## 三、三环多方审查机制（3-Ring Maker-Checker Pipeline）

任何代码进入 `main` 必须依次通过 3 道独立防线，缺一不可：

### Ring 1：确定性机械门禁（OpenAI Harness — 零主观误差）
在消耗 Checker LLM 审查算力前，Maker 必须先通过 `.\scripts\ai_gate.ps1 -TaskId <ID>`（涉及 `src/core/`、`data/` 或 `src/scene3d/` 必须追加 `-Full`）：
1. **写边界扫描（新增硬约束）**：比对 `git diff` 变更文件与 `docs/TASK_BOARD.md` 中该 `TaskId` 的 `Owned Paths`，**越界修改 1 行即刻阻断**！
2. **纯逻辑与展示层边界扫描**：`src/core/*.gd` 零 `Node/Control/Node3D/SceneTree/AssetRegistry` 引用；`src/scene3d/*.gd` 零游戏数值修改（只读消费 `GameState`/`BattleEvent`）。
3. **规则诚实性与双熔断**：`ForgeryValidator.gd` 零 `is_impostor` 偷看；`BattleSimulator.gd` 锁定 `MAX_STEPS <= 120` 与 `MAX_CHAIN_DEPTH <= 3`。
4. **3D WebGL2 性能红线扫描**：`src/scene3d/` 严禁启用 `ssao_enabled`、`ssil_enabled`、`glow_enabled`、`sdfgi_enabled` 等 WebGL2 帧率杀手。
5. **合规与密钥防泄露**：`CREDITS.md`/`.assetvault-used.json` 零 `GPL/AGPL/Warning-SA-NC`，Git 零 `.env` 追踪。
6. **三语 CSV 完整性**：`merge_i18n.py --check` 验证 0 重复键、0 缺语种、0 错列引号。
7. **自动化测试 + 平衡 + 导出验证**：Layer-1 单测全绿 + 主场景无头启动 +（`-Full`）1,000 局 5 流派 `[35%, 70%]` 平衡带断言 + 独立 `.pck` 无头启动。

### Ring 2：独立对抗性 Checker Agent 审查（Anthropic Evaluator-Optimizer）
Checker 在**独立只读上下文**中执行以下 6 维显式 Rubric（逐项给 `PASS/FAIL`，任意一项 `FAIL` 即退回）：
1. **契约一致性**：是否严格符合 `SPEC.md` 状态机/存档 Schema 与 Task Packet 范围？
2. **越界与隐藏副作用**：是否存在未声明的信号耦合、全局状态污染或破坏现有快捷键/拖拽流？
3. **Godot 4 工程质量**：是否 100% 显式静态类型？是否存在每帧分配/未释放 Tween 或 `.tscn` 脏改动？
4. **美术与交互统一性**（UI/3D 任务必查）：是否严格遵守 `docs/ART_BIBLE.md` 色板、Kenney+KayKit 低多边形扁平风格、3D 不遮挡/不歪斜 2D 档案大字？
5. **边界条件与异常恢复**：空阵、预算为 0、声望归 0、断电读档、2x/跳过演出、无头模式（headless）是否全部安全？
6. **Harness 沉淀（OpenAI 原则）**：本次修复的 Bug 或新功能是否已配套新增自动化回归断言？

### Ring 3：Integrator 集成验证与人类高水位审批（HITL High-Water Marks）
- Integrator 串行合流后执行 `godot --headless --import --quit` + `.\scripts\ai_gate.ps1 -Full`。
- 以下 **5 类高水位变更（HITL）** 必须由人类负责人显式确认后方可合流或发布：
  1. 修改核心规则文档 `SPEC.md`、`AGENTS.md` 或 `docs/ART_BIBLE.md` 视觉基调；
  2. 修改 `project.godot` 渲染后端/窗口策略或 `export_presets.cfg`；
  3. 引入新第三方资产包（尤其是含 `CC-BY` / `OFL` 署名要求或非 CC0 资产）；
  4. 合并完整 Wave 里程碑进入发布分支或打包对外分发；
  5. 执行商业止损决策（如 `M3-06` 陌生人试玩中位时长达标与否）。

---

## 四、全维度边界控制与失控熔断（OWASP ASI01–ASI10 对照）

| 风险编号（OWASP Agentic） | 本项目具体威胁 | 机械边界控制与恢复策略 |
| :--- | :--- | :--- |
| **ASI01 目标劫持 / 上下文漂移** | 代理被无关注释或旧文档带偏，擅自重构未授权模块 | 强制 3 步冷启动读序 + `Owned Paths` diff 白名单拦截 |
| **ASI02/03 工具滥用与越权** | 只读审查代理误改代码，或 Worker 直接 `git push origin main` | 角色权限分离（Checker 无写工具；Worker 仅限 `ai/*` 分支） |
| **ASI04 供应链污染** | AI 随意网搜带 GPL/CC-BY-NC 的素材或未审计插件 | 强制 AssetVault 单一入口 + `ai_gate.ps1` 协议黑名单扫描 |
| **ASI06 上下文污染** | 多代理互相传递冗余日志导致推理退化 | 强制 `< 25 行` 结构化 Handoff 协议，原始日志留在本地 |
| **ASI08 级联失败 / ASI10 失控循环** | Maker 与 Checker 反复拉锯死循环或连环破坏其他分支 | **`MAX_REVIEW_ROUNDS = 3`** 硬熔断：同一任务连续 3 轮未通过即刻冻结分支并升级给 Coordinator / 人类裁决；串行合流防级联坏账 |
| **ASI09 信任欺骗** | AI 口头宣称“已测试通过”但实际跳过测试或隐藏改动 | 禁止相信自然语言声明；仅认 `ai_gate.ps1` 退出码 `0` 与实际 `git diff --stat` |
