# MV63 经典章出生点镜头检查

Windows、Python 3.11+、Pillow、Git。使用 run.py 固定的官方 Godot 4.7.2。仓库根目录执行，每次使用新目录。

~~~powershell
$out = "E:/godot/qa/mv63-quality03-$(Get-Date -Format yyyyMMdd-HHmmss)"
python -B tests/beta_sprint/mv63_quality03/run.py $out
if ($LASTEXITCODE) { throw "capture failed" }
python -B tests/beta_sprint/mv63_quality03/analyze.py $out
if ($LASTEXITCODE) { throw "review evidence" }
~~~

沿用 mv61_quality03 的副本与导入排除项、mv30_space009 的独立桌面、mv48_art05 的场景入口。临时全解锁档，真实 Shell、Presenter、D3D12 Forward+，固定步长 60，Dummy 音频。每关出生后用引擎内 E 转三次，再 Space 换界，再 E 三次。检查两个窗口、五关、两世界各四个不同相机变换。w0 表、w1 里，v0–3 为实际 view.current。

分析检查截图摘要、尺寸、预期对象以及边界。角色、出口、门采用可见网格包围盒八角投影，连接文字按实际字体、描边、偏移和相机比例估算，引线矩形含 8px 余量。与窗口、标题区、暂停按钮和当帧可见的底部控件比较。bounds.csv 的 panel_px 是最近面板的有符号轴向间距，负值需看原图确认。L02/L04 里世界无出口，L01/L05 有门，L03–05 有连接文字。引线按当帧实际绘制计数。

基线 3692fa0d2254b20325430996685c74543228d964，E:/godot/qa/mv63-quality03-01。80 帧共 362 项，边界警示 0。900×700 下 L05 表 v2 出口距屏边 16.17px，L03 表 v2 出口距标题约 12px，L02 表 v3 出口距提示条 18.30px。查看 analysis/900.jpg、960.jpg 和 forward_plus/capture 原图。只覆盖默认提示、出生点和稳定视角，不判定场景物体间遮挡、文字可读性、转动中间帧或移动后构图。
