# M4-02 准备材料（未批准，未发布）

> 状态：`READY (HITL)`。这份文件只给负责人审。它不是商店页上线，不是新品节报名，也不是预算批准。
> 不要把这里的文案直接贴上 Steam 或 itch.io。胶囊图仍需人工绘制或外购，并符合 [ART_BIBLE.md](./ART_BIBLE.md) 与 AssetVault 许可；禁止用未审核的生成图充数（`ai_status: yes` 不允许入库）。

## 1. 建议的 Demo 范围

当前可玩构建已经包含 8 天战役、查伪、5 部门羁绊、第 8 天 Boss、通关后的无尽加班、三语、3D 桌案开关和本地成就。新品节 Demo 可以就是这条完整单机流程，不必再砍玩法。

上传前仍要由负责人决定：

- 对外名称是否同时使用《纸上值班：伪员审查》和 Paper Shift: Impostor Desk
- Demo 是否包含无尽加班，还是在第 8 天胜利处结束
- 价格、分级、发行地区、以及是否参加某一次 Next Fest
- 是否花费商店视觉预算（路线图上限为 $980；本准备材料没有产生任何花费）

导出仍用现有 `export_presets.cfg` 与 `scripts/export_builds.ps1`。脚本只在本地机器上打 Windows 与 Web 包，不会上传。

## 2. 商店短描述（草稿）

**zh_CN**  
在 8 个工作日里审 3 份大字档案，揪出伪造员工，再把 5 个工位排成能活过当天危机的队伍。

**en**  
Review three large dossiers, catch the forged hires, and arrange five desk slots so the office survives the day's crisis.

**ja**  
大きな履歴書を3通だけ見て偽者を見抜き、5つの席を並べてその日の危機を乗り切れ。

## 3. 商店长描述（草稿）

**zh_CN**  
你是异常事务局的值班主管。每天招聘窗口只有 3 份档案、4 个能看见的字段：公章、日期、部门和机构名。真内鬼会在章形、倒印、非法日期、当日禁令或荒唐机构名上露馅。抓对了有奖金，抓错了扣声望，印章每天只有两枚。

买错的人不会立刻让整局结束。他们会在结算时按类型反水，之后可以免费开除，也可以留给 4 名法务同事办成“合规驯化”。财务、安保、茶水间和档案室则分别负责滚预算、连击、喂咖啡和交接再动。第 8 天要面对总部联合审计；赢了以后才能选择无尽加班。

单机离线。界面语言为简体中文、英文和日文。没有内购，也没有联机。

**en**  
You are the night-shift supervisor at the Bureau of Anomalies. Each hiring window shows three dossiers and four readable fields: stamp, date, department, and organization. Real impostors slip on stamp shape, upside-down seals, impossible dates, that day's ban, or absurd agency names. A correct rejection pays a bounty. A false rejection costs reputation. You only get two stamps a day.

A bad hire does not end the run on the spot. They betray the desk during settlement, and afterward you can fire them for free or keep them beside four Compliance clerks and convert the betrayal into scored work. Audit, Security, Pantry, and Archive cover budget snowball, follow-up strikes, coffee, and handoff turns. Day 8 is the HQ joint audit. Endless overtime opens only after that win.

Offline and single-player. The interface is Simplified Chinese, English, and Japanese. No purchases and no network play.

**ja**  
あなたは異常事務局の当直主任です。採用窓口に並ぶのは大きな書類3通だけ。見えるのは公印、日付、部署、組織名の4項目です。偽者は印の形、逆さ印、あり得ない日付、その日の禁止令、荒唐無稽な組織名でばれます。正解の却下には賞金、誤報には評判ダウン。却下印は1日2個までです。

採用を間違えても、その場でゲームオーバーにはなりません。決算で裏切り、その後は無料で解雇するか、コンプライアンス4人の隣に置いて正規の点数に変えます。財務、警備、給湯室、資料室は、予算、追撃、コーヒー、引き継ぎを担当します。8日目は本部合同監査。それに勝ってから無限残業を選べます。

オフラインの一人用です。表示言語は簡体字中国語、英語、日本語。課金も通信対戦もありません。

## 4. 素材清单（尚未制作）

上传前向当前 Steamworks 文档核对像素尺寸。下面是准备时要齐的文件，不是已经画好的图：

| 用途 | 常见尺寸 | 状态 |
| :--- | :--- | :--- |
| Header capsule | 460×215 | 缺 |
| Small capsule | 231×87 | 缺 |
| Main capsule | 1232×706 | 缺 |
| Vertical capsule | 748×896 | 缺 |
| Library capsule | 600×900 | 缺 |
| Library header | 920×430 | 缺 |
| Library hero | 3840×1240 | 缺 |
| Page background | 1438×810 | 缺 |
| 10 秒内捕获“当场识破并盖章”的短视频 | 商店预告用 | 缺 |

画面应沿用现有暖色纸面桌案和低多边形棋子，不要换成写实照片。2D 档案卡不要贴到倾斜的 3D 透视面上。

## 5. 发布前核对（负责人勾选）

- [ ] 文案三语都读过，笑点没有误伤真实机构
- [ ] 胶囊图有明确许可，并登记进 `CREDITS.md` 与 `.assetvault-used.json`
- [ ] 在装有导出模板的机器上跑过 `scripts/export_builds.ps1`，先过单测再打包
- [ ] Windows 包和 Web 包都手点过：雇人、驳回、开战、跳过演出、存读档、三语、3D 开关
- [ ] 确认 Demo 是否公开无尽加班
- [ ] 确认不会在未批准时执行任何 Steamworks 或 itch.io 上传
