# MV41 Runtime 01 · S03 / S05 锁存后如何核对目标面

接续 [MV40 Art005 第二项](../mv40_art005/REVIEW.md)。基线 `dbc8b0a8ed385bc61a62ea54eca44480fde0ab4d`，仅专项测试和交接材料。生产、规则、角色和遮光体均未改动。

**建议 00 保留左上角“朝下 N”，在锁存后的 H 提示补上“感应台目标为 4 朝下，已激活。”** 目标数字取自正式机关定义。目标、此刻朝下面号、机关是否已激活要独立读取。回到同一个感应台时，三者可以同时是 **4、6、已激活**。继续显示已激活，避免让玩家误以为要再对一次面。

## 三条读取路径

| 用途 | 基线上的来源 | 确认结果 |
| --- | --- | --- |
| 目标 | `level.host.runtime.get_level().face_locks`，按 `mechanism_id == &"contact_lock"` 找记录。用同 ID 关联 `mechanisms[].face_id` | 两关都是 `corner/TOP`，`activation_mode=LATCH_ON_SUCCESS`，`required_local_face=3` 为零基，显示加一得 4 |
| 锁存 | `level.host.runtime.get_state().mechanism_states[lock.mechanism_id] == lock.latched_state`。提交回调直接用本次通过校验的 `state` | 初始 `idle`，成功后 `latched`。离台、重新上台和 S05 换世界均保留，R 后恢复初态 |
| 当前接触 | `level.get_hint_presentation().contact_face` | 已是一基面号，0 表示无有效值。HUD 的 `world_label` 已显示，勿再次加一。页面没有单独的目标或锁存字段，字段清单见 [evidence.json](evidence.json) |

- [RuntimeFacade](../../../foundation/game_feel/runtime_facade.gd#L47) 返回快照。[latch_arrival](../../../foundation/rules/spatial_puzzle_rules.gd#L31) 在进台时处理锁存，已激活时跳过。若需确认人在台上，用 `Geometry.face_id(state.player.location.cube_id, state.player.location.face)` 与机关的 `face_id` 对照，并限制表世界。`location.face` 是平台方向，这三次上台它始终为 TOP 枚举值 4。无法用它读取玩家朝下面号。
- [SpatialLevel](../../../game/levels/mutsumi/spatial_chapter/spatial_level.gd#L171) 在进入、校验后的提交和重置时，用已提交的玩家朝向与 [project_pose](../../../experiments/game_feel_01/host/core_lab.gd#L120) 的支撑法线求当前接触面。[PlayHUD.sync](../../../game/shell/visual_02/play_hud.gd#L44) 已将朝下面号、目标文案及 H 文案纳入刷新判断。玩家位置、朝向或画面上的数字均不能代替锁存值。
- [场景浮字](../../../experiments/spatial_puzzle_batch_01/host/spatial_lab.gd#L152) 从“面 4 朝下”切到“已激活”。[mechanism_accents](../../../game/levels/mutsumi/spatial_chapter/visuals/mechanism_accents.gd#L174) 的 `snapshot().records` 在表世界仍有 `FACE_LOCK` 的 `target_local_face=3`、`target_number=4`、`display_state=MATCHED`。东向侧牌可见 4，南向侧牌背向镜头，悬空块下角压住角色顶面号码。这个表现记录可用于 QA 对照。它的提交监听注册晚于 [关卡刷新](../../../game/levels/mutsumi/spatial_chapter/spatial_level.gd#L52)，里世界还会撤掉该记录。HUD 接线应直接使用上表来源。

## 00 最小接线与复验

仅在 [ContextGuide.describe](../../../game/levels/mutsumi/spatial_chapter/guidance/contextual_guide.gd#L28) 的两关表世界分支，把现有 `level` 传给内部 `_contact`。唯一匹配且确已锁存时，把动态目标写入已有 `hint`，保留返回环路的提示。到 `source` 仍以 Space 转换为主目标。缺失、歧义或编号越界就保留现有文案。无需新状态、额外提交、读取 Mesh 或解析文字。保留 H 开关与辅助选项，暂停、结算、重置和 S05 里世界不残留锁存提示。

两关分别从默认东向初态开始，每键停稳再按下一键。需要看 H 时先打开提示。表中每行独立从初态复现。E 将东向转到南向。

| 按键 | 位置 | 目标 | 当前朝下 / 朝上 | 机关 | 核对点 |
| --- | --- | --- | --- | --- | --- |
| D | east | 4 | 4 / 3 | idle | 面号相同仍未进台 |
| D S E | corner | 4 | 1 / 2 | idle | 南向错面，浮字仍提示目标 |
| S D E | corner | 4 | 4 / 3 | latched | 南向匹配，浮字改为已激活 |
| S D W A | source | 4 | 1 / 2 | latched | 已解锁的转换点提示 Space |
| S D W A S D E | corner | 4 | 6 / 5 | latched | 重点，H 应可核对目标 4，左上角仍显示朝下 6 |

当前基线的 H 仅说明离台仍激活，未写目标号。接线后在两尺寸复跑，查看 `samples[].H` 和 `*_revisit_q2.png`，确认 H 开关前后左上角均显示 6。测试校验现有状态与显示来源，未将缺少目标号固化为通过条件。S03 转换后应由结算接管，S05 在里世界保留当前朝下面号并切换到岔路提示。

## 验证

在仓库根目录执行，输出路径须全新。复用 [隔离桌面启动器](../mv30_space009/run_isolated.py)，锁定 Windows Godot 4.7.2、D3D12 Forward+。独立工程副本、临时用户目录和每关单独存档。用正式目录中的单关条目启动 Shell，仅在进程内投递按键，观察真实 Runtime、Presenter 和 HUD。停稳后对照角色面牌朝向，仅作交叉检查。

```powershell
python -B tests/beta_sprint/mv41_rt01/run.py E:/godot/qa/mv41-rt01-recheck
```

最终证据在 `E:/godot/qa/mv41-rt01-b1/<尺寸>/`。960×720 与 1280×900 各 666/666 checks，exit 0，导入与图形日志均无错误或警告，stderr 未独立捕获。每尺寸 32 组状态、63 步输入、23 张截图。两次的完整样本和输入记录一致。未使用 double。仅自动图形测试与截图核对，Human QA 未执行。

`report.json` 的 `samples[].step` 是当时已执行的输入步数，`actions[step-1]` 是该次输入。`down` 依次为输入前、刚分发、停稳后，`commit_counts` 是前后计数。检查含错面与匹配四向、2011/2010 拒绝零提交、翻滚中不预显、自然提交、重新上台、H 开关、暂停、重置、S03 结算、S05 往返和观察前后 StateKey 不变。完整截图及存档仅存 QA 目录。
