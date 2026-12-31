# MV74 空间章引线像素复核

Windows、Python 3.11+、Pillow、NumPy、SciPy、官方 Godot 4.7.2。仓库根目录执行。复用 MV64 的包围框与路线、MV48 Art05、MV30 独立桌面。每个后端单独临时档，预解锁选关；只检查呈现，不认证存档进度。

~~~powershell
$d = "tests/beta_sprint/mv74_quality03"
$o = "E:/godot/qa/mv74-quality03-$(Get-Date -Format yyyyMMdd-HHmmss)"
python -B "$d/run.py" $o
if ($LASTEXITCODE) { throw "capture failed" }
python -B "$d/review.py" $o
if ($LASTEXITCODE) { throw "inspect CSV and PNG" }
python -B "$d/strips.py" $o
~~~

每后端 20 个稳定落点 × 4 视角 × 3 尺寸。记录标签投影、角色保守框、HUD、支撑体和引线。对有引线的帧先存实际画面，临时停止关卡处理，再依次取重复帧、隐藏引线帧、同时隐藏角色帧。恢复原可见性和处理模式并核验状态。未改变镜头和遮光块。

audit_*/pixels.csv 在角色中心 240×220 区域比较 RGB 任一通道变化。noise 为重复帧最大变化。n、hit、d 依次是引线变化像素数、与角色变化像素交集、最近像素中心距离，后缀为严格大于的 8 位通道差值。区域内没有引线则距离留空。零阈值判定包括抗锯齿；存在背景噪声或交集需复核。遮挡测试只针对可见颜色变化，无法辨别同色替换。inspect 图青色为角色变化，金色为引线变化，红色为交集。guides.csv 保留 MV64 矩形候选，flags.csv 为标签冲突。

labels_*.png 每种文字和世界组合各取首个样本，左 D3D12，右 OpenGL，按原生尺寸复核字形。未评估运动中间帧、其他 GPU、人工可用性或导出包。
