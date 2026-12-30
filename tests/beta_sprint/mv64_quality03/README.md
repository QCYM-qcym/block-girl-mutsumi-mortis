# MV64 空间章标记与遮挡复测

Windows、Git、Python 3.11+、Pillow。仓库根目录运行。run.py 固定官方 Godot 4.7.2，沿用 mv63_quality03 副本和导入排除项、mv30_space009 独立桌面、mv48_art05 入口。每轮新目录。

~~~powershell
$out = "E:/godot/qa/mv64-quality03-$(Get-Date -Format yyyyMMdd-HHmmss)"
python -B tests/beta_sprint/mv64_quality03/run.py $out
if ($LASTEXITCODE) { throw "capture failed" }
python -B tests/beta_sprint/mv64_quality03/analyze.py $out
if ($LASTEXITCODE) { throw "check matrix and label bounds" }
~~~

临时解锁档，真实 Shell 和 D3D12 Forward+，900×700，固定 60 步。使用 Maps.witnesses 的 solution、solution_a 或 solution_east，到最后通关动作之前。出生和非镜头动作稳定后通过引擎内 E 走完四象限并核对状态还原。step 为已执行动作数，q 为 Runtime camera_quadrant。未覆盖另一条分支、旋转中间帧、其它分辨率及发行包。

检查 review/S01.jpg 至 S05.jpg、inspect.png 和 forward_plus/capture 的 PNG。bounds.csv 使用 marker_layout 实际字体、描边和 offset，按轴向间距检查 billboard 文字与网格、角色保守框、可见 HUD、其它文字和窗口。overlap.csv 为文字相交，guides.csv 为引线与角色框、面板或非起点文字相交候选。inspect.png 同时列出 roof 与角色框相交的画面。脚本退出 0 只表示采集及文字检查完成，引线与网格实际遮挡须看原图。

## 00 交接

基线 10b7c11c4969c82e5d2228ad8b86e771743536ef，证据 E:/godot/qa/mv64-quality03-01。20 个状态 × 四视角，176 个文字框无相交。32 条引线有 8 条靠近角色框，核对 S04 出生与 S05 第五步四视角，端点均在角色轮廓外。

**可复现的局部遮挡**。S03 与 S05 从 source 按正式解前两步 face_axis 3、0 经 south 到 corner，感应台已激活，转到南向 q2。S03_step2_q2.png 和 S05_step2_q2.png 中悬空 roof 下角遮住角色顶面数字的一部分。对照同一步 q1/q3；转换点、已激活文字与 HUD 朝下 4 仍可见。12 张 roof 与角色保守框相交图中仅这两张确认遮挡。建议 00 评估南向镜头俯角或补充顶面读数，保留逻辑遮光块及其位置。未改生产。
