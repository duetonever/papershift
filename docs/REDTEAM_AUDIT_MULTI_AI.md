# 第一性原理对抗性审查报告（v2）：多 AI 协作治理与 3D 棋盘混合架构

> **审查日期**：2026-12-10
> **权威方法论基准**：Anthropic (*Building Effective Agents* / *Multi-Agent Research System*)、OpenAI (*Harness Engineering*)、Google Cloud (*Multi-Agent Design Patterns*)、OWASP (*Top 10 for Agentic Applications 2026*, ASI01–ASI10)、Godot 4 `GL Compatibility` / WebGL2 渲染规范。

---

## 一、12 大第一性原理失效推演与机械级根治总表

### A. 多 AI 协作治理与边界控制（第 1–8 项）

| # | 审查维度 | 常见多 AI 协作的致命隐患 | 第一性原理失效推演 | 本仓库已实装的机械级加固 |
| :---: | :--- | :--- | :--- | :--- |
| 1 | **职责混同与自审盲区** | 写代码的 Maker 顺便自查并直接合并 `main`。 | 产生幻觉的模型必然对自己的逻辑漏洞盲视（Maker-Checker 失效），且容易口头宣称“已测试”（OWASP ASI09）。 | 建立 **Coordinator / Maker / 只读 Checker / Integrator+HITL** 四角色隔离与 **三环审查**（详见 [MULTI_AI_GOVERNANCE.md](./MULTI_AI_GOVERNANCE.md)）。 |
| 2 | **写权限越界漂移** | 仅在看板口头写 `Owned Paths`，缺乏校验。 | 长上下文下 AI 会“顺手帮隔壁模块重构”，引发跨分支合并冲突与回归（OWASP ASI01/ASI02）。 | 新增 [scripts/check_task_scope.py](../scripts/check_task_scope.py) 并集成至 `ai_gate.ps1 -TaskId`，自动解析 `TASK_BOARD.md` 机械阻断越界改动。 |
| 3 | **单体 UI 文件瓶颈** | 直接在 800 行 `MainDesk.gd` 上开多路并行任务。 | 4 路代理必在同一文件互相覆盖。 | 将 `M3-01`（拆分为 5 个独立 2D View）与 `M3-01B`（3D 舞台壳）前置至 Wave 0 串行完成，Wave 1 才放行 4 路并行。 |
| 4 | **Godot `.tscn/.uid` 合并炸毁** | 多代理文本合并 `.tscn` 场景树或手改 `.uid`。 | LLM 极易破坏 `[ext_resource]` ID 与 `NodePath`，导致场景静默崩溃。 | 强制 Code-First UI（`.tscn` < 20 行壳）+ 独占锁表 + 合流后必跑 `godot --headless --import --quit`。 |
| 5 | **三语 CSV 必然冲突与错列** | 多代理直改 `data/localization.csv` 或漏写英文引号。 | 并发 100% 行尾冲突；未加引号的英文逗号导致日文列错位（**本仓库首次运行 `merge_i18n.py` 已真实抓出并修复 6 处此类隐蔽 Bug**）。 | 并行任务一律写 `data/i18n_fragments/<task-id>.csv`，合流时由 [scripts/merge_i18n.py](../scripts/merge_i18n.py) 查重/查列数/合并。 |
| 6 | **审核死循环与级联崩坏** | Maker 与 Checker 无限来回改微调，烧光配额（OWASP ASI08/ASI10）。 | 缺乏明确 Rubric 与轮次封顶时，双 AI 会就主观偏好反复推翻代码。 | 锁定 **6 维显式 Rubric** + **`MAX_REVIEW_ROUNDS = 3`** 硬熔断，超 3 轮自动冻结分支升级给 Coordinator/人类。 |
| 7 | **架构漂移与数值静默崩盘** | `src/core/` 被塞入 `Node/Node3D`，或调数值把某流派改废。 | 无头单测失效或某流派通关率掉回 5%。 | `ai_gate.ps1 -Full` 机械扫描纯逻辑隔离、`ForgeryValidator` 诚实性、双熔断 `120/3`，并运行 1,000 局 `--assert-balance` 锁死 5 流派 `[35%, 70%]`。 |
| 8 | **协议毒丸、密钥泄露与打包漂移** | AI 网搜混入 `GPL/SA-NC` 素材、提交 `.env`，或新增导出包不可读路径。 | Steam 法律风险、凭据泄露或 itch.io Web 导出启动崩溃。 | 仅允许 AssetVault 白名单资产 + `ai_gate.ps1` 扫描 `GPL/AGPL/Warning-SA-NC`/`.env` + 25 MB 第三方体量上限 + 独立 `.pck` 无头启动实测。 |

### B. 新增 3D 桌面棋盘与动效专项风险（第 9–12 项）

| # | 审查维度 | 3D 化改造的致命隐患 | 第一性原理失效推演 | 本仓库已锁定的架构对策 |
| :---: | :--- | :--- | :--- | :--- |
| 9 | **3D 透视摧毁查伪可读性** | 把求职档案卡片做成斜置 3D 纸片渲染文字。 | Steam Deck（1280×800）与 WebGL2 下文字发糊、边缘锯齿，彻底破坏“2–3 秒扫 4 字段”核心心流。 | [ART_BIBLE.md](./ART_BIBLE.md) 锁死 **2.5D 混合架构**：底层 3D 桌面棋盘 + 上层 `CanvasLayer` 像素锐利 2D 档案卡，严禁倾斜 3D 承载小字。 |
| 10 | **2D/3D 美术风格撕裂与资产臃肿** | 混用写实 3D 办公桌 + 卡通 2D UI，或整包导入 200 MB `.fbx`。 | 画面割裂像拼凑素材库，且 itch.io Web 首屏加载超时。 | 锁死 **Kenney 2D + KayKit 3D** 同源扁平低多边形双子星（均 CC0）+ 共享 5 部门 Hex 色板与统一粗糙度（`0.78`）+ 精选 `.glb` `< 5 MB`。 |
| 11 | **WebGL2 (`GL Compatibility`) 帧率崩塌** | 开启 SSAO / Glow / 实时多灯阴影或嵌套多个 `SubViewport`。 | itch.io 浏览器版帧率从 60 FPS 暴跌至 < 10 FPS。 | 单一平层 `Node3D` + 单暖白平行光 + 假阴影 Blob Shadow + 总面数 `< 15k tris` + `ai_gate.ps1` 第 4 项硬拦截 SSAO/SSIL/Glow/SDFGI + 顶部一键 `3D 棋盘: 开/关` 回退。 |
| 12 | **3D 射线检测与 2D 拖拽抢输入** | 3D `Area3D` 与 2D `RosterSlotCard` 同时监听点击/拖拽。 | 双重换位、鼠标穿透或卡死拖拽状态。 | **单一输入权威**：所有 3D 节点 `input_ray_pickable = false`，`src/scene3d/` 100% 被动只读监听 `MainDesk` 信号并播 `Tween` 动画。 |

---

## 二、对抗性审查终局结论

v2 治理体系已把**组织拓扑（四角色 + 三环审查）、边界控制（写白名单 + 只读 3D + 最小代理权）、质量底线（1,000 局平衡带 + PCK 实测）与视觉统一（2.5D Kenney/KayKit 美术宪章）**全部收束为可执行的机器契约。下一步即可由第一位 Maker 代理按 `AGENTS.md` 认领 `M3-01`（拆解 `MainDesk.gd`）并随后进入 `M3-01B`（3D 棋盘骨架落地）。
