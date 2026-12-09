# Paper Shift: Impostor Desk — 最终工程规格书 (SPEC.md v2.1)

> 本文件基于《纸上值班：伪员审查》v2 对抗性审查定稿落盘，并针对红队二次工程审计中发现的 6 项数值/状态机/确定性空白进行了显式锁定，作为唯一真相源（Single Source of Truth）。

## 1. 技术栈与强制红线
- 引擎：Godot 4.x (GDScript)，所有脚本强制使用静态类型（显式标注变量、参数与返回类型）。
- 许可白名单：第三方插件/库仅限 MIT / Apache-2.0 / BSD / CC0，严禁引入 GPL/AGPL。
- 本地化：首发 `zh_CN` / `en` / `ja`，严禁在脚本内硬编码显示文本；`/src/core/` 仅存本地化键（Key），UI 层经 `tr("KEY")`（及自定义 CSV 加载器 / `TranslationServer`）读取 `/data/localization.csv`。
- 存档兼容：存档 JSON 必须包含 `"schema_version": 1`。

## 2. 目录结构（严格数据逻辑分离）
- `/data/units.json` — 员工定义（里程碑 1 白模期 12 名，覆盖 AUDIT / COMPLY / SEC，正式 MVP 扩至 30 名）
- `/data/synergies.json` — 5 大部门羁绊（含 4 法务“驯化内鬼”转化规则；里程碑 1 实装 AUDIT / COMPLY / SEC，保留 PANTRY / ARCHIVE 配置与挂钩）
- `/data/daily_rules.json` — 12 条每日动态政令
- `/data/encounters.json` — 离线 PvE 异常危机波次与目标业绩线（里程碑 1 激活第 1–4 天，保留第 5–8 天配置）
- `/data/forgery_pools.json` — 6 类破绽模板（含三语“荒诞语义错位”短语池；里程碑 1 覆盖第 1–4 天逐步解锁的 3+ 类破绽，校验器完整支持 6 类）
- `/data/localization.csv` — 中/英/日三语本地化表
- `/src/core/` — 全部继承 `RefCounted`（严禁引用 `SceneTree` / `Node`）
  - `DataLoader.gd` — 纯数据加载与只读查询表
  - `GameState.gd` — 预算、声望(3)、天数(1..max_days)、`reject_stamps_left`(默认 2)、5 槽位阵容、存档序列化
  - `ShopGenerator.gd` — 确定性 RNG 驱动，每次仅生成 3 份大字段档案；金色高薪卡内鬼概率 65%
  - `ForgeryValidator.gd` — 纯函数返回 `{is_valid: bool, reasons: Array[String]}`，禁止读取隐藏 `is_impostor` 字段
  - `BattleSimulator.gd` — 离散事件队列结算器，写死 `MAX_STEPS = 120`, `MAX_CHAIN_DEPTH = 3`，接收确定性 `rng_seed`
- `/src/ui/` — 1920×1080 单屏三区白模桌面、只读 `BattleEvent` 动画播放器
- `/tests/` — 无头命令行单元测试（Layer-1 门禁）

## 3. 核心状态机与经济封顶规则（v2.1 审计补齐）
```gdscript
enum Phase { DAY_BRIEFING, SHOP_AND_ARRANGE, BATTLE_SIMULATION, DAY_SUMMARY, GAME_OVER, VICTORY }
```
- **初始资源**：第 1 天起始预算 `$9`，声望 `3 / 3`，每日过关基础拨款 `+$6`（失败则声望 `-1` 且发放紧急补贴 `+$4` 并可重打当天或按策略继续；本版失败扣 1 声望并进入次日若声望 > 0，若声望 `<= 0` 则 `GAME_OVER`，确保 4 天流程紧凑无死循环）。
- **印章封顶**：每回合初始 `reject_stamps_left = 2`（4 档案员羁绊 `+1`），用完后无法继续驳回抓鬼套利。
- **举报奖惩**：
  - 举报真内鬼：消耗 1 枚印章，奖励 `+$2`（每回合最多触发 2 次）。
  - 误报真员工：消耗 1 枚印章，扣除 `1` 点声望（若声望归零立即进入 `GAME_OVER`）。
- **商店刷新与概率**：
  - 刷新费用 `$1`；每回合首刷免费且至少包含 1 名合规真员工（避免纯非酋死局）。
  - 内鬼基础概率：首刷普通卡 `30%`，后续刷新普通卡 `15%`，金色“高薪急聘”卡 `65%`（薪资 `-$1` 最低 `$1`，基础战力 `+30%` 向上取整）。
- **已暴露内鬼处理**：战斗中触发反水的内鬼会被标记 `revealed_impostor = true`，战后玩家可随时花 `$0` 将其开除，或保留在队伍中配合 4 法务羁绊“驯化内鬼”。

## 4. 统一战斗模型与双熔断队列规范 (`BattleSimulator.gd`)
- **统一数值口径**：所有员工以 `power`（业绩产出值）为核心维度，状态包含 `shield: int`（法务护盾层数）与 `revealed_impostor: bool`。
- **结算阶段顺序**：
  1. **开局阶段（OPENING）**：法务羁绊为相邻工位套免责护盾（2 法务 `+1` 层，4 法务 `+2` 层并激活“驯化协议”）；财务羁绊计算当前结余预算对应的业绩倍率（2 财务：每 `$5` 结余 `+10%`；4 财务：每 `$5` 结余 `+20%`）。
  2. **队列行动阶段（SHIFT_ACTIONS）**：1–5 号位从左至右依次触发：
     - **真员工**：产出当前 `power` 计入业绩，并触发自身技能（如财务产钱、法务加盾、安保待命追击）；左侧同事每次行动后，右侧相邻的激活安保羁绊单位可追加触发（受 `chain_depth <= MAX_CHAIN_DEPTH` 严格限制）。
     - **内鬼反水（分级可逆）**：按单位预设反水类型执行（`STEAL_BUDGET` 偷走 `$2`、`SABOTAGE_ADJACENT` 削减邻格业绩、`DEFECT_SCORE` 反向扣除己方业绩），触发后标记 `revealed_impostor = true`；若处于 **4 法务“驯化协议”** 邻格范围内，其反水伤害/负值被强制转化为己方 **2 倍正向业绩**！
  3. **危机干扰阶段（CRISIS_EFFECT）**：执行当日 `encounters.json` 危机效果（如扣减 1 号位业绩，护盾可抵消；记者暗访检查未暴露内鬼扣双倍声望等）。
  4. **业绩线比对（EVALUATION）**：应用财务结余倍率计算 `final_score`，与 `target_score` 比对产出胜负。
- **双层硬熔断守卫**：
  - `MAX_STEPS = 120`：`step_count >= 120` 立即终止队列并写入 `CIRCUIT_BREAKER` 警告事件。
  - `MAX_CHAIN_DEPTH = 3`：单次行动连锁深度 `chain_depth > 3` 立即停止追加触发。
- **返回结构**：
  `{victory: bool, final_score: int, target_score: int, events: Array[Dictionary], budget_delta: int, reputation_delta: int, revealed_slots: Array[int], steps_executed: int, circuit_broken: bool}`

## 5. 阶段性里程碑与自动化验收
- **里程碑 1（Day 1–14 白模止损期，当前阶段）**：12 员工 + 3 核心羁绊（AUDIT / COMPLY / SEC，含 4 法务驯化）+ 3+ 破绽 + 4 天危机，纯色白模 1920×1080 完整可玩。
  - **单测门禁**：1,000 次发牌 `ForgeryValidator` 100% 精准一致；500 场极限阵容模拟零报错、零超 120 步、零超 3 层连锁深度；经济印章封顶与存档读写 100% 通过。
- **里程碑 2（Day 15–45 全量 MVP）**：扩至 30 员工、5 羁绊、6 破绽、8 天危机与商用素材替换。
- **里程碑 3（Day 46–90 资产与发行）**：主视觉胶囊图、Noto Sans CJK 字体、GodotSteam 成就与云存档、Steam 商店页与 Demo。
