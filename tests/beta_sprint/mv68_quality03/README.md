# MV68 S03 终点换界构图

Windows、Git、Python 3.11+、Pillow。仓库根目录运行。复用 MV67 对照、MV30 独立桌面和 MV48 入口。官方 Godot 4.7.2 Forward+ D3D12，固定 60 步，临时全解锁档，正式 Shell 和 Runtime。

~~~powershell
$t = "tests/beta_sprint/mv68_quality03"
$o = "E:/godot/qa/mv68-quality03-$(Get-Date -Format yyyyMMdd-HHmmss)"
python -B "$t/run.py" "$o-ref" --base
if ($LASTEXITCODE) { throw "reference failed" }
python -B "$t/run.py" "$o-new"
if ($LASTEXITCODE) { throw "candidate failed" }
python -B "$t/run.py" "$o-angles" --angles
if ($LASTEXITCODE) { throw "angles failed" }
python -B "$t/analyze.py" "$o-ref" "$o-new" "$o-angles"
~~~

--base 仅在独立副本中取 7081f1f153909c36965335efedac4ad0f5c8eaa4 的 chapter_framing.gd。分析要求两次输入摘要只有这一个文件不同。

S03 按正式 solution 回到 source 后换界即结算。960×720 普通模式第 19 帧 Shell 禁用关卡，旧范围 72 点留在释放队列，计时直到第 64 帧仍为 0。减少动态第 7 帧无残留，但 camera.size 从 8.4109 突变至 5.1266，角色投影移动 75.38 px。候选在 Host 已报告目标且窗口尺寸不变时保持最后换界画面机位，两档角色中心位移均为 0，旧范围为空。没有继续运行已暂停的镜头或改动结算时间。

本轮证据 E:/godot/qa/mv68-quality03-ref02、mv68-quality03-final02、mv68-quality03-angles01。五关双模式共 1096 对记录，非终点换界逐帧核对，含 S01、S05 各 70 帧。核查暂停、结算、快速复位与常规复位。出生点缩放 900×700、1920×1080、960×720，角色和可见网格距屏幕左右、HUD 标题下缘与页脚上缘的最小采样余量约 12 px。900×700 四象限双模式另测 8 次结算。检查 comparison.jpg、angles.png 与 summary.json。未覆盖提交同帧改变窗口大小、非标准相机或其它后端。若最后一帧窗口尺寸不一致，保留原生适配。
