# MV38 Owner009：L03 结算栏避让模块

基线：`4d0eaf6f09fbd6b23e994a2201b80b3352d28842`。
分支：`feat/mv38-space009`。仅新增 `result_framing.gd` 和本测试目录。

## 行为与边界

mv37 的真实 L03 南向通关角色落在左侧结算栏后。本模块仅在 Shell 的
`LEVEL_COMPLETE` 且 `current_id == mutsumi_l03` 时生效，读取结算栏实际宽度，
将角色与终点门的可见网格投影联合范围以最小平移移到右侧安全区（20px 间距）。

相机正交投影、basis、size 不变；角色姿态、位置、地图几何和玩法状态不变。
已处于安全区时不移动。退出结算、解绑或释放模块时恢复捕获的原取景；若原生
重玩/布局已写入更新的相机，则不以旧快照覆盖它。窗口改变后读取原生新构图，
重新计算偏移，不累计偏移。不适用的投影/尺寸合同保留默认。

结算会暂停关卡，原有程序背景也停止更新。因此平移后仅复用
`world_atmosphere._sync_plane(presenter)` 同步背景与相机的附着，防止露出背景平面边界。
这不推进背景动画 phase，也不改冻结素材、色板或材质定义。

## 给 00 的接线

把模块放在仍运行的 **Shell 节点下**，不要放在会被结算暂停的关卡子树下：

```gdscript
var framing = preload("res://game/levels/mutsumi/batch_01/levels_3d/result_framing.gd").new()
add_child(framing) # 当前节点为 Shell
framing.bind(self)
```

模块 process_priority=90，在 Shell/HUD 布局后处理；`bind(shell)` 幂等。
`bind(null)` 可明确退出。无需替换 Presenter/Host、角色资产或 InputMap。
本提交没有实际修改 Shell 接线，由 00 集成。

## 验证

```powershell
python -X utf8 tests/beta_sprint/mv38_space009/run_isolated.py --engine E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe --output E:/godot/qa/mv38-space009-new-run
```

Runner 使用全新项目副本、私有非交互桌面及临时 APPDATA/LOCALAPPDATA/TEMP/TMP，
实际 Shell 存档为 `user://mv38_space009/fresh.json`。通过原有 L01/L02 路线自然解锁
L03，再通过既有 alternate_views 路线从南向完成。没有伪造 Goal 或存档进度。
测试使用引擎内部输入事件，没有 OS 输入或用户窗口操作。

检查 960×720、1280×720、1920×1080，再返回 960×720：角色与终点门避开侧栏、
相机朝向与原生一致、缩放/取景无累计漂移、角色/玩法未变、背景覆盖完整且 phase
保持暂停；另测游戏中不生效、重复 bind、解绑恢复以及真正点击 replay 后退出。

证据均保留在 `E:/godot/qa/`：
- `mv38-space009-red01`：原生基线，960/1280 下侧栏遮挡，共三项预期失败（含返回960）。
- `mv38-space009-green01`：避让通过；探针旧按钮名 reset 导致重玩检查无效，已废弃。
- `mv38-space009-green02`：重玩通过；图像检查发现冻结背景平面接缝，已废弃。
- `mv38-space009-green03`：最终代码，包含背景铺满与暂停检查。

## 限制

这是最小 L03 结算取景修复，不处理 L05 深色面朝向、Glow 或其他关卡。右移镜头
可能裁去远端已完成道路，但保留角色和终点完整投影。仅验证真实南向通关及三尺寸，
未声称穷举所有姿态。读取当前 Shell `_panel`、level `_scenery` 和全窗口 SubViewport
合同；这些接口变化需复验。Human QA 和生产接线验收尚未进行。

最终：Godot 4.7.2 Forward+ / D3D12，65项检查全通过，4次尺寸采样（3张不同尺寸PNG）。相较基线 camera.size 最大浮点差约 9.54e-7；源码与证据副本SHA256匹配，导入/图形日志无错误警告。详见 green03/verification.json。
