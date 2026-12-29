# 加强提示展示函数

基线 `bab342ce3d889e14a71ab83125d8a579c2847dfc`。生产文件仅新增 `game/shell/visual_02/extra_hint.gd`。不依赖测试目录，不注册全局类，不改正式提示、玩法或存档。

## 00 接入

在 PlayHUD 预加载脚本为 ExtraHint。在 sync() 取得原始 cue 与 feedback 后、比较 signature 前计算补充句。

```gdscript
var extra := ""
if page.hint_strength == 2 and _strip.modulate.a > 0.0 and feedback.is_empty():
	extra = ExtraHint.describe(level, spatial, layer_id, cue)
```

把 extra 放入 signature，确保位置变化、收起 H、切换档位或出现拒绝反馈时清掉旧句。第一章先照常格式化原提示，再显示非空补充句。传入的 cue 须为 level.hints.text 或 page.hint，避免把格式化后的按键说明传入。保持原提示与拒绝反馈的显示优先级。第二章读取已提交状态的副本，建议只在上下文变化时求值，避免逐帧重复复制。涉及的上下文包括地图、位置、世界、连接、锁存、原始提示和显示条件。

## 复验

从仓库根目录运行，证据目录需未占用。

```powershell
python -B -X utf8 tests/beta_sprint/mv44_design13/run.py E:/godot/qa/mv44-design13-recheck01
```

使用 Godot 4.7.2 私有桌面和临时解锁存档，继承 mv43_design13 的逐关采样与 mv33_rt01 的引擎按键事件。由上批独立 JSON 条件匹配产生期望值，与本批函数返回值逐字比较。检查空提示、无效世界、重复调用、状态快照与可见提示下的未命中场景。非加强、隐藏及拒绝反馈由调用方过滤，当前未测试正式 HUD 接线。

report.json 中 frames[].candidate 是旧数据期望值，frames[].helper 是新函数实值，context 是命中条件。截图显示原 HUD。测试仅覆盖既有采样路径，未做全状态穷举、排版验收或完整通关。

实测证据 E:/godot/qa/mv44-design13-01/。十关 166 条操作记录，1717 项检查无失败。11 次命中覆盖十句，均与上批期望逐字一致。运行诊断与源码漂移均为空。
