# 《纸上值班：伪员审查》 / Paper Shift: Impostor Desk

> 一款基于 **Godot 4.x (GDScript)** 开发的单机离线、强黑色幽默 **“商店查伪 × 5 槽位队列自走棋”** 策略 Roguelike。

扮演异常事务局值班主管，在 **8 个工作日**内利用有限预算招募真员工、凭 4 大可视字段揪出混入招聘窗口的伪造简历内鬼、通过拖拽排班与 5 大部门羁绊扛过每日奇葩办公室危机，最终击穿第 8 天终极 Boss **“总部联合审计委员会”**。

---

## 核心特色

- **2–3 秒一眼扫完的查伪体验**：每轮招聘窗口仅展示 **3 份大字号求职档案** × **4 大核心字段**，消除考公式小字疲劳。
- **6 大黑色幽默破绽体系**：公章颜色/形状/180° 倒置畸变、荒谬或过期日期（如 `1999-02-30`）、每日动态政令违禁、部门与工号前缀矛盾、跨语种荒诞机构名（如“异常饭堂局 / Bureau of Cafeteria / 異常食堂局”）、以及 65% 内鬼率的金色“高薪急聘”心理诱饵。
- **反套利经济与高上限“驯化内鬼”流派**：
  - 每回合限发 **2 枚驳回印章**（4 档案室羁绊 +1），抓获真内鬼奖 `+$2`，误报真员工扣 1 声望，彻底封死无限刷钱漏洞。
  - 买错内鬼不会直接团灭：内鬼按预设类型反水后暴露，战后可随时 `$0` 免费开除——或者刻意留给 **4 法务部**强行办理合规手续，将内鬼背刺反转化为 **2 倍正向业绩并无视 Boss 规则护盾**！
- **30 名员工 × 5 大部门羁绊 × 8 天离线 PvE 危机**：
  - **财务部 (`AUDIT`)**：行动产钱，结余预算按阶梯放大全体业绩倍率（带健康封顶防膨胀）。
  - **法务部 (`COMPLY`)**：开局邻格免责护盾；4 法务激活“驯化内鬼”与记者暗访合规免疫。
  - **安保部 (`SEC`)**：左侧同事行动后触发联动追击，高爆发连击核心。
  - **茶水间 (`PANTRY`)**：不直接输出，为右侧最近同事永久叠加“☕ 浓咖啡”战力；达阈值触发“咖啡因过载”再动。
  - **档案室 (`ARCHIVE`)**：留下“交接文档”让右侧同事继承战力并再动；2 档案员每回合自动标红 1 处可疑破绽，4 档案员额外 +1 驳回印章。
- **完整试玩体验**：1920×1080 单屏三区白模桌面、10 秒新手引导浮层、原生拖拽/点击换位、只读战斗演出播放器（0.4s 步进 / 2x 加速 / 跳过）、纯代码实时合成办公音效、`zh_CN / en / ja` 三语实时切换与 `schema_version: 1` 存档读档。

---

## 工程架构与双熔断护栏

本项目严格遵循 [SPEC.md](./SPEC.md) 的数据逻辑分离与纯逻辑可测原则：

- **强制静态类型**：全部 GDScript 脚本显式声明变量、参数与返回类型。
- **纯逻辑无头核心（`/src/core/`）**：全部继承 `RefCounted`，严禁引用 `SceneTree` / `Node`，毫秒级无头单测与蒙特卡洛模拟。
- **双层防死循环熔断**：`BattleSimulator.gd` 写死 `MAX_STEPS = 120` 与 `MAX_CHAIN_DEPTH = 3`，所有战斗接收确定性 `rng_seed` 并只操作快照，确保 100% 可复现、零无限递归。
- **合规零硬编码**：零 GPL/AGPL 依赖；脚本内无硬编码显示文本，全部通过 `data/localization.csv`（及导出包内置 `.translation` 回退）经 `TranslationServer` 渲染。

---

## 自动化验收与 1,000 局数值平衡报表

### 1. Layer-1 无头自动化单测（31/31 全通过）
运行 [tests/run_tests.gd](./tests/run_tests.gd) 验证：
- **三语完整性**：103 个核心数据/UI 键 × `zh_CN / en / ja` 零缺失。
- **2,100 次全 8 天发牌核验**：覆盖全部 5 部门与 6 类破绽，`ForgeryValidator` 与档案室线索定位器准确率 **100%**（0 误报、0 漏报）。
- **600 场极限战斗压测**（含 `ARCHIVE + SEC` 超级连锁）：观测最大步数 `26 / 120`，最大链深精准截断于 `3 / 3`，确定性复现一致。
- **经济封顶、免费开除、存档 Schema v1 与第 8 天 Boss 重试回归测试**全部通过。

### 2. 1,000 局蒙特卡洛 5 大流派平衡数据
通过 [tests/balance_sim.gd](./tests/balance_sim.gd) 对 5 大主流流派各跑 200 局完整 8 天模拟（详见 [docs/balance_report.md](./docs/balance_report.md)）：

| 流派（各 200 局） | 调优前通关率 | 调优后通关率 | 第 8 天 Boss 均分（目标 58） | 胜局平均声望 |
| :--- | :---: | :---: | :---: | :---: |
| **财务滚雪球 (`AUDIT`)** | 67.5% *(数值膨胀)* | **46.5%** | 68.9 | 2.28 |
| **4 法务驯化内鬼 (`COMPLY_TAME`)** | 2.5% | **45.0%** | 62.1 | 2.23 |
| **安保连击 (`SEC`)** | 57.5% | **62.5%** | 74.7 | 2.19 |
| **茶水间单核 (`PANTRY`)** | 0.5% | **52.5%** | 60.4 | 2.30 |
| **档案室交接 (`ARCHIVE`)** | 29.5% | **56.0%** | 59.7 | 2.48 |
| **全流派总计（1,000 局）** | **31.5%** | **52.5%** | **65.2** | **2.30** |

---

## 目录结构

```text
paper-shift-impostor-desk/
├── project.godot                # Godot 4.x 工程配置 (1920x1080 GL Compatibility)
├── export_presets.cfg           # Windows Desktop & Web (itch.io) 导出预设
├── SPEC.md                      # 最终工程规格书 (v2.1)
├── data/
│   ├── units.json               # 30 名员工数据定义 (5 部门 × 6 人)
│   ├── synergies.json           # 5 大部门羁绊配置
│   ├── daily_rules.json         # 12 条每日动态政令 (带防冲突分组)
│   ├── encounters.json          # 8 天离线 PvE 异常危机与终极 Boss
│   ├── forgery_pools.json       # 6 类破绽模板与三语荒诞机构池
│   └── localization.csv         # zh_CN / en / ja 三语本地化表
├── src/
│   ├── core/                    # 纯逻辑 RefCounted 核心 (无 Node/SceneTree 依赖)
│   │   ├── DataLoader.gd
│   │   ├── ForgeryValidator.gd
│   │   ├── ShopGenerator.gd
│   │   ├── BattleSimulator.gd   # 双熔断离散事件队列结算器
│   │   └── GameState.gd         # 状态机、印章封顶、存档序列化
│   └── ui/                      # 1920x1080 单屏三区白模表现层
│       ├── MainDesk.tscn
│       ├── MainDesk.gd          # 主界面、10 秒引导浮层、只读 BattleEvent 播放器
│       ├── RosterSlotCard.gd    # 拖拽/点击换位工位卡
│       ├── StampBadge.gd        # 矢量绘制公章与 180° 倒置破绽
│       ├── SfxSynth.gd          # 纯代码 PCM 实时合成音效
│       └── LocalizationLoader.gd
├── tests/
│   ├── run_tests.gd             # Layer-1 无头自动化单元测试套件
│   └── balance_sim.gd           # 1,000 局无头蒙特卡洛平衡模拟器
├── scripts/
│   └── export_builds.ps1        # 一键单测门禁 + Windows / Web (itch.io) 导出脚本
└── docs/
    └── balance_report.md        # 1,000 局调优前后数值平衡完整报表
```

---

## 快速开始

### 环境要求
- **Godot Engine 4.x**（本项目使用 `Godot 4.7.1-stable` 开发与验证）

### 启动游戏
直接用 Godot 4 打开本项目，或命令行运行：
```powershell
godot --path .
```

### 运行无头单测与平衡模拟
```powershell
# 运行 31 项 Layer-1 无头单元测试（2,100 次发牌 + 600 场极限模拟）
godot --headless --path . --script res://tests/run_tests.gd

# 运行 1,000 局 5 大流派蒙特卡洛平衡模拟
godot --headless --path . --script res://tests/balance_sim.gd
```

### 导出 Windows / itch.io Web 试玩包
在 Godot 编辑器中通过 **`编辑器 → 管理导出模板`** 安装对应版本模板后，运行：
```powershell
.\scripts\export_builds.ps1 -GodotConsole "<你的 godot_console.exe 路径>" -ProjectDir "."
```
脚本将自动先跑通全部 Layer-1 单测，通过后输出：
- `builds/pack/PaperShiftImpostorDesk.pck`（独立数据包）
- `builds/PaperShift_Windows_Playtest.zip`（Windows 可执行试玩包）
- `builds/PaperShift_itchio_Web.zip`（可直接上传 itch.io 的单线程 HTML5 包）

---

## 开发进度

- [x] **里程碑 1（白模止损期）**：纯逻辑无头核心、单屏三区白模、Layer-1 自动门禁单测
- [x] **里程碑 2（全量 MVP 闭环）**：30 员工、5 羁绊、6 破绽、8 天 PvE Boss、拖拽换位、合成音效、三语全覆盖、1,000 局蒙特卡洛平衡调优、10 秒新手引导与双平台导出预设
- [ ] **里程碑 3（资产与发行）**：接入商用 2D 纸质档案美术资产与 Noto Sans CJK 字体、主视觉胶囊图、Steamworks 成就与云存档、上线免费 Demo
