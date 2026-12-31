# MV64 Runtime 01 · 第一章拒绝反馈交接 00

基线 `10b7c11c4969c82e5d2228ad8b86e771743536ef`。复查 [MV63 10B](../mv63_edge10b/README.md) 的第一章部分。仅测试，未改玩法、接线、存档格式、项目或美术。

**五关出生点按住 A 各 60 帧，均未产生新的移动反馈。** 第一章走 GridMovement。当前没有可直接订阅的方向移动拒绝原因。只靠 `neighbor == cell`、角色静止、`mover.message`、`link.reason` 或相邻格缺地板，均可能把其他情况误报为边缘。建议先在原判定分支保留本次原因，再接 HUD。原因未明确时不要触发 10B 探步。

## 正式数据在哪里

| 边界 | 实际可读数据与限制 |
| --- | --- |
| [GridInput](../../../game/player/grid_input.gd#L16) → [GridMovement.try_held](../../../prototype/perspective/grid_movement.gd#L37) | 先过滤 echo，按键入栈。仅当 `phase == "idle"`、`!view.busy` 且有按住的方向才取栈顶。用 `view.world_direction(held[order.back()])` 得到这一次的 `desired`。失败时 `direction` 与 `destination` 未更新，可能仍指上次成功翻滚。 |
| [Connectivity.neighbor](../../../prototype/perspective/connectivity.gd#L23) | 忙碌、无效起点或方向会直接返回原格。先尝试同平台邻格，再按已激活连接的端点和方向找对岸。普通无路和未激活连接都可能返回原格。 |
| [P01State.neighbor](../../../game/levels/mutsumi/p01_state.gd#L43) | 对上一步返回的候选格做当前世界 `can_stand` 和双向门检查。两处失败也返回原格。`nodes` 是两世界并集。门只拦 `PLATE ↔ BEYOND_GATE` 这一对格，不能按整格或 `door_open == false` 泛判。门状态由 [ContentState.settle](../../../game/levels/mutsumi/batch_01/content_state.gd#L28) 随提交更新。 |
| [PerspectiveLink.evaluate](../../../prototype/perspective/perspective_link.gd#L18) | `active` 和 `reason` 描述整对连接。只有启用的连接，且尝试从 A 沿 `entry_direction` 或从 B 沿 `-exit_direction` 时才相关。视角检查先于世界检查，`wrong view` 未必是唯一条件。`disabled` 不表示整张图禁止移动。 |
| [P01 反馈](../../../game/levels/mutsumi/p01_another_world.gd#L40) → [PlayHUD](../../../game/shell/visual_02/play_hud.gd#L61) | 方向失败只设置内部 message，并拼接全图连接诊断和固定 EAST 文案。只有空闲 Space 切换失败会发 `controls.shift_rejected`，写入 `feedback.text` 并启动 2.5 秒倒计时。HUD 读可见的 `level.feedback`。目标、提示条和连接标记独立存在。 |

## 同格对照

以下编号从 1 开始，对应 `report.json` 的 `activity[编号 - 1]`。地图从初始北向开始，除注明长按外每键停稳后继续。`attempts[].case` 是验证路线名，生产端未返回这些枚举。

| 核对项 | 输入与实测 |
| --- | --- |
| 地形 | L01 按 W 三次到 (0,2)，#9 再按 W。候选 (0,1) 存在，仅里世界能落脚。L04 #107 出生点 A 同样是表世界无支撑。L02 #41 出生点 A 两世界均无地面，连接为 disabled。 |
| 同格门锁与侧边 | L01 #31 / #33、L05 #167 / #169。在里世界 (11,0) 东向，W 朝有地板的 (12,0) 被关门挡住，D 朝无地板的 (11,1)。两次 `message` 完全相同，均含 `aligned authored pair`，朝门和侧边必须分开。 |
| 门反向 | 上一行接 Space，表世界踏板开门，W 成功通过。离开踏板门关闭，#39 / #175 按 S 退回也被挡。此时 `link.reason` 为 `wrong world`。 |
| 同格连接与侧边 | L03 按 D 三次到 (3,2) 北向。#77 D 朝连接 A，#79 W 朝侧边。两次邻格都缺地面，`message` 都含 `wrong view`。转东后 W 的相邻格仍无地面，实际 `neighbor` 为 (9,2)，可正常通过。 |
| 反向连接及世界 | L03 在 B 北向 #93 A 连接未对齐，转东后 #97 S 可返回。A 东向切里世界 #101 W 为 `wrong world`，转北后 #105 D 同时缺两个条件却只报 `wrong view`。L04 东向 #129 W 被表世界条件挡住，切里世界后 #133 W 通过。 |
| 忙碌及输入保留 | L02 滚动中 #45 短按 A、#47 Space 均无额外提交或切换拒绝。L03 转动中 #83 短按 W 松开后不走，#89 按住 W 到转动结束则按东向过桥一次。L04 #111 按住 A 跨 Shift，在里世界落定后合法滚动一次。 |
| 残留反馈与暂停 | L02 #49 空闲 Space 发出一次切换拒绝，#51 A 后反馈栏仍显示上次的“无法切换”。#55 长按 W 连走两格到岸边，暂停清除按住状态，#59 暂停中 A 不进入移动。#65 按住 A 时 #66 R 也清除输入。 |

门前复现按键为 L01 `W W W Space W W D D D E W W W`，L05 `W W Space W D Space W W D D Space E W W W`。到达后分别按 W、D，再按 Space、W、S。

## 给 00 的最小接线建议

1. 在已有邻格判定内保留候选与失败分支，沿用旧 `neighbor` 返回值供查询调用者使用。保持当前优先级、支撑和门检查。空闲、方向及起点有效、已排除适用连接和门阻断，才允许把缺路或缺支撑作为地形边缘。无效、未知或配置异常保持中性。不要在 UI 或 Presenter 重跑寻路或匹配诊断字符串。
2. 仅由实际执行的 `try_held` 在同一次查询后消费结果和本次 `desired`。切勿从可被预览调用的 `neighbor` 发事件，也别只在 key-down 时预判。[tick 末尾会重试](../../../prototype/perspective/grid_movement.gd#L58)，[相机先提交再走移动](../../../game/levels/mutsumi/p01_another_world.gd#L82)。同一持续意图、同一位置和上下文只提示一次，不能每帧续时或发声。方向释放、换向、有效移动及世界或视角落定重新核对，暂停、失焦、重置和离场清除表现。保持按住滚动和原有提交次数。
3. 优先复用原反馈栏。地形可提示“前方没有落脚点”，门与连接沿用现有情境指引，避免让门后玩家寻找错误视角。不要把上条 Space 拒绝归到移动名下。减少动态时也能读到静态提示。
4. [正式合同](../../../docs/beta-sprint/game-feel/GAME_FEEL_CONTRACT.md#L11) 与 [10B 校验](../../../game/feel/animation/edge_recoil/edge_event.gd#L6) 要求显式 EDGE、原生拒绝结果、身份和姿态。P01 缺少这些字段。请勿拼装假 Foundation 事件。若另行批准第一章表现适配，在 [共用 Presenter 的唯一姿态写入点](../../../game/levels/mutsumi/batch_01/l01_3d/presenter.gd#L209) 合成纯视觉偏移，成功动作抢占，取消后恢复。禁止回写移动、朝向、机关或发出提交。

## 实测边界

```powershell
python -B -X utf8 tests/beta_sprint/mv64_rt01/run.py E:/godot/qa/mv64-rt01-recheck
```

从仓库根目录运行，输出目录必须全新。复用 mv30_space009 隔离桌面、mv30_quality03 工具。正式 Godot 4.7.2、D3D12 Forward+、960×720、固定 60 FPS、新鲜导入、临时存档仅解锁前五关。输入只送本进程视口。没有写入角色、门、相机或其他玩法状态。音频为 Dummy，只观察 `cue_played`。

最终 [证据摘要](evidence.json) 对应 `E:/godot/qa/mv64-rt01-verify/`，237/237 checks，exit 0，导入与运行日志均无警告或错误，stderr 未单独捕获。176 条按下/松开记录，22 张图，含正常翻滚、切换及拒绝对照。19 次被挡共采样 540 帧，逐帧 actor Transform 变化 0，提交 0，新拒绝文字 0，P01 音效事件 0。整轮观察到 50 次正常提交与一次独立 Shift 拒绝。L02 正常滚动对照测得姿态变化及 roll、land 事件。

检查通过只说明验证有效。反馈缺失作为基线观测记录，便于接线后比较。先导目录 `mv64-rt01-check1` 出现源符号表 icons_source.svg 冷导入诊断，且等值 Basis 转为四元数后自比较可产生微小非零角度。最终运行使用新副本并首先逐帧比较实际矩阵。未测人工体验、声音听感、其他分辨率、全地图穷举和第二章。
