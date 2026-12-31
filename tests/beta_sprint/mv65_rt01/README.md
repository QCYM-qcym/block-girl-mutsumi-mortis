# MV65 · 01 第一章移动受阻通知

交接 00。基线 `ebd95c0dd83a457da30b822f48e5f7c0c2306cf0`，分支 `feat/mv65-rt01`。生产修改限于 [GridMovement](../../../prototype/perspective/grid_movement.gd)，接线和显示由 00 负责。

## 接线

- 在 [P01 的 _ready](../../../game/levels/mutsumi/p01_another_world.gd#L36) 完成 `controls.bind` 和 `feedback` 初始化后，订阅一次 `mover.move_blocked(direction: Vector2i)`。[第一章内容关卡](../../../game/levels/mutsumi/batch_01/content_level.gd#L12) 在调用 `super._ready()` 前替换了 mover，避免订阅初始实例。
- 只显示 **此处无法通过**。给 `feedback.text` 赋值并启动已有 `feedback_left` 倒计时即可。[refresh 与 reset_level](../../../game/levels/mutsumi/p01_another_world.gd#L97) 管理可见性及重置，[PlayHUD](../../../game/shell/visual_02/play_hud.gd#L61) 镜像反馈。Space 仍使用 `controls.shift_rejected`。L02 的 Space 拒绝后立刻按 A 可验证两条反馈是否正确切换。
- 参数是本次尝试的世界方向。`mover.direction` 可能保留上次成功翻滚的方向。信号不区分门、连接或地形，勿从 `message`、`link.reason` 猜测原因或触发 EDGE 探步。监听者不要写回移动状态。
- 触发点仅在 `try_held` 通过空闲和镜头检查、实际查询返回原格之后。每个按住的屏幕方向按格坐标、世界、已提交视角去重。A 与左方向键共用一次长按，全部松开后重新允许。成功起滚、清空按键和重置会清除记录。上一个方向仍被按住时，短按另一个受阻方向不会重发前者。
- 忙碌期间不发。若落地或镜头转完时按键仍按住，原有输入逻辑会重新尝试，此时真实受阻才发。松开的短按不会排队。邻格查询、规则、动画、提交和存档逻辑均未修改。

## 隔离复验

在工作树根目录执行以下命令。每次换用尚不存在的证据目录。

```powershell
python -B -X utf8 tests/beta_sprint/mv65_rt01/run.py E:/godot/qa/mv65-rt01-repeat01
```

使用官方 Godot 4.7.2、私有 Windows 桌面、独立工程副本、临时用户目录及存档。按键通过场景树注入，不发送系统输入。图形运行使用 D3D12 Forward+、960×720、固定 60 FPS。Dummy 音频仅核对事件。Human QA 未运行。

[证据摘要](evidence.json) 记录提交前的源文件、引擎、报告 SHA-256 和检查数。完整结果在 `E:/godot/qa/mv65-rt01-final`。红灯证据在 `E:/godot/qa/mv65-rt01-red2`，同一专项脚本在旧实现运行 32 项、失败 19 项。新实现有 11 次真实回调，每次增加 3 项断言。

| 检查 | 结果 |
| --- | ---: |
| 受阻信号、按键重叠、正常翻滚、切换、旋转、回弹、重置、完成 | 65/65 |
| P01 原状态、第一批、第二批、原生翻滚 | 31/31、43/43、45/45、146/146 |
| 候选图形 | 340/340 |
| 候选合计 | 670/670 |
| 独立基线图形 | 237/237 |

[compare.gd](compare.gd) 继承 [MV64 的五关输入用例](../mv64_rt01/probe.gd)，使用新的隔离入口与证据路径。两次图形运行的输入工程仅替换 GridMovement。两组与 MV64 存档报告的 176 条输入、19 组受阻记录、成功对照、50 次提交和 1 次 Shift 拒绝完全一致。最终两组的 122 条音效事件和 22 张截图哈希也一致。未接入 HUD 消费者，接线后需单独复验文案，届时不应要求与旧版反馈栏截图相同。

19 组受阻长按每组通知一次，角色变换变化帧数和提交增量都为零。另有 L02 持续前滚至岸边及重置前按 A 各一次，共 21 次，全部在可操作、镜头静止且真实查询返回原格时触发。翻滚中松开的短按、暂停、切换中和镜头转动中均无通知。
