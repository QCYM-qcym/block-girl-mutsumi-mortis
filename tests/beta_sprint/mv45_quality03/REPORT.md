# MV45 Quality 03 · 加强提示接入后复测

实际执行基线 f38fc81d7a37ecd06be7ae462f0f038a951c1c7a。旧启动器 base 字段仍写历史起点，
以下四份 process.json 的 execution_head 均为本次基线。Godot 4.7.2，独立 Windows 桌面，
D3D12 Forward+，1280×900，临时解锁选关档，Dummy 音频。证据根目录 E:/godot/qa/。

| 测试 | 关卡 | 断言执行次数 | 状态记录 | 截图 | 证据子目录 |
|---|---|---:|---:|---:|---|
| mv42_quality03 | L01、S03 | 349 | 39 | 12 | mv42-quality03-mv45-01 |
| mv42_design13 | 十关 | 832 | 194 | 14 | mv42-design13-mv45-quality03-01 |
| mv44_design13 | 十关各至少一个加强触发点 | 1739 | 166 | 11 | mv44-design13-mv45-quality03-01 |
| mv45_quality03 | L01、S03 | 279 | 22 | 6 | mv45-quality03-01 |

四次运行均 exit 0，failures、运行诊断和源文件漂移为空。各组有重叠，不能作为独立案例相加。
导入单列，mv42_quality03 出现 ImageLoaderSVG 尺寸警告，mv42_design13 出现 ThorVG
导入 production/ui/beta_shell_01/icons_source.svg 错误。旧启动器允许该例外。
mv44 和本次新专项导入无诊断。不签发全量资源导入结论。

## 复现与判断

1. 暂停设置应用加强。L01 按 W 三次至缺口，Space 提示下出现「切换时，脚下的位置不变。」。
   S03 按 H，D、S 错面接触，出现「沿原路往返，朝下的面也会复原。」。
2. 预览最少后 Esc 取消，返回暂停，再恢复。两行和原存档保持。应用情境只剩第一行，
   恢复加强只出现一份第二行。H 在 L01 不影响提示，S03 收起时清除第二行。
3. 关闭操作提示时，L01 页脚和提示条隐藏。S03 页脚隐藏，已展开的 H 内容保留。
   重新开启后应用最少，按 H，提示不可见且无第二行。S03 已开 H 的开关仍为真，
   恢复加强可见。MV42 另测原先关闭时，最少档按 H 不会开启。现行
   spatial_level.gd 的 _can_toggle_hint 与 get_hint_presentation 控制操作和显示，
   没有要求清空原先开关。隐藏时第一行仍可存在于 Label，不能据此判为可见残留。
4. L01 按 S 离开缺口，旧提示清空。S03 按 Space 被拒，提交数不变，拒绝文案
   「请到标记的转换点确认」出现，第二行消失。R 后两关回到出生提示，无旧第二行或反馈。

两套 MV42 当前断言均未失败。旧 README 所述加强等同情境、最少可暗开 H 已过时。
mv42_quality03/hints.gd 的 inspect_hint 对空间关比较完整文本与 page.hint，
只适用于现有采样点。其 S03 路线为 S、D、W 正确激活后离开，未停在错面触发点。
不应将该等式推广到加强触发处。新专项分别检查首行、追加文本唯一性、可见性和拒绝反馈。
未改旧套件、生产代码或规则。未验证发布包、人工体验、跨进程恢复或全部状态排列。

## 复跑

Windows Python 3.11+，从仓库根目录运行。每次使用新的目录名。

    python -B tests/beta_sprint/mv42_quality03/run.py E:/godot/qa/mv42-quality03-mv45-NEW
    python -B tests/beta_sprint/mv42_design13/run.py E:/godot/qa/mv42-design13-mv45-quality03-NEW
    python -B tests/beta_sprint/mv44_design13/run.py E:/godot/qa/mv44-design13-mv45-quality03-NEW
    python -B tests/beta_sprint/mv45_quality03/run.py E:/godot/qa/mv45-quality03-NEW
