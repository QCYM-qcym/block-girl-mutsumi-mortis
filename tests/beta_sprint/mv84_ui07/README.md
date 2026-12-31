# MV84 · 07 暂停避让

基线 `0fb1af6c3a20c7cb7da27a1c5f24ae6f241ea073`。唯一新增的生产文件是 `game/shell/visual_02/pause_framing.gd`。本分支保留原 Shell，只有隔离测试副本完成接线。

## 00 接线

在 `game/shell/game_feel_shell.gd` 的 `var result_framing` 后声明实例。

```gdscript
var pause_framing := preload("res://game/shell/visual_02/pause_framing.gd").new()
```

在 `_ready()` 的 `result_framing.bind(self)` 后加一行 `add_child(pause_framing)`。模块自动订阅父节点状态和窗口尺寸，需在进入任何关卡前添加。新增恢复入口。

```gdscript
func resume_game() -> void:
	if state == State.PAUSED and not settings_open: pause_framing.restore()
	super.resume_game()
```

在下列三个位置各插入一行 `pause_framing.restore()`。测试运行生成的 `wire.diff` 包含完整上下文和实际缩进，可在基线用 `git apply --check` 核对。

| 方法 | 插入位置 | 原因 |
| --- | --- | --- |
| `start_level` | `var window:=get_window()` 前 | 直接换关先还原旧相机 |
| `reset_current` | 状态检查通过后，`prepare_reset` 前 | 避免旧投影影响重建 |
| `_leave_level` | 方法第一行 | 返回选关、菜单、实验和退出共用卸载边界 |

恢复前释放很重要。经典关的端点标签会在 `adapter.suspend(false)` 中立即重新排版，空间关会在下一帧继续运行 `chapter_framing`。单靠后置状态信号无法覆盖前者。设置覆盖时停用避让，关闭后按当前窗口重新测量。

## 取景与边界

- 只在暂停面板可见、正式关卡已停用且结算取景空闲时工作。空间关另查 Host 已暂停、章节取景不能运行。错视实验不参与。
- 复用 `result_framing._mesh_rect` 投影可见模型，按角色投影外接矩形与玻璃面板绘制矩形相交判定，不按章节或分辨率硬编码。阴影和下方透明输入区不计入。投影矩形是保守近似，未对透明像素和圆角逐点判定。
- 只在触发时计算当前可见道路及机关边界。沿相机轴最小平移，空间不足才缩小。右侧可用区域内留 12 px，距面板绘制右沿至少 22 px。瞬时切换，无新动画。仅写位置和必要的正交尺寸，同步既有背景平面，不写旋转、标签、Runtime、存档或美术资源。
- 缓存稳定画面。窗口改变先释放，随后使用当前 Presenter 的新投影。恢复只撤销仍与模块写入值相同的分量。L-03 的结算取景继续独占结束页。

## 双副本复跑

从未接线的本分支根目录使用两个新路径。第一条保留原有 Shell，第二条仅对新复制的项目接线。00 已按上文接线后，可直接运行第二条并复用原基线报告。若同步改变了画面或交互时序，需重新核对比较依据。

```powershell
python -B -X utf8 tests/beta_sprint/mv84_ui07/run.py E:/godot/qa/mv84-ui07-repro-before --baseline
python -B -X utf8 tests/beta_sprint/mv84_ui07/run.py E:/godot/qa/mv84-ui07-repro-after
python -B -X utf8 tests/beta_sprint/mv84_ui07/compare.py E:/godot/qa/mv84-ui07-repro-before E:/godot/qa/mv84-ui07-repro-after
```

Windows 私有桌面，官方 Godot 4.7.2，Forward+，D3D12，Dummy 音频，60 固定帧。复用 MV82 的关卡路线与投影测量、MV33 键盘事件、MV30 隔离与哈希工具。只读复用 `E:/godot/worktrees/mv31-integration` 的导入缓存，逐项校验源文件与导入元数据。仅通过 Godot 注入键鼠事件，关卡入口和退出调用 Shell，使用新建的私有槽。两次都从无通关记录开始，通过十个真实目标后才回访测试。

- 十关各取一个教学停点，L-01 与 S-01 另测里世界。暂停后依次切换 960×720、900×700、1280×720、1920×1080、960×720，得到 60 帧。另测 16 个交互暂停帧。
- 14 条场景记录覆盖两章设置取消和重置、改尺寸当帧恢复、设置里改尺寸、世界切换中断、转视角中断、空间翻滚与坠落、暂停切关、选关与菜单、错视实验、减少动态与高对比度、快速反复暂停、暂停退出。
- 比较 127 对截图和逐帧记录。检查角色与面板重叠、取景比例、相机朝向、背景相位、按钮与浮动标签、HUD、逻辑状态、存档哈希、L-03 结算交接。未触发避让的帧必须保留原始记录，PNG 字节差异单列供复核。
- 首看两组同名截图 `L01_pause_surface_960.png` 和 `S04_spatial_orbit_paused.png`。小窗代价见 `L01_pause_inner_900.png`，回流见 `L03_resumed_surface.png`、`L03_complete.png` 与 `S04_resize_restored.png`。

本次 76 个暂停样本中 28 个触发，10 个仅平移，18 个同时缩小，48 个保持原取景。触发后角色与面板重叠均为零，最小间距约 24.6 px。L-01 在 900×700 最小约为原比例的 64.2%。样本包含同一停点重复检查，不能估算玩家遇到遮挡的频率。未覆盖所有姿态、其他渲染器、正式导出或人工验收。
