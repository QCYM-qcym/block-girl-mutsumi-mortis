# MV77 天空与水面连续帧回归

仓库根目录执行，依赖 Windows、Python 3.11+、Pillow、NumPy 和固定 SHA 的官方 Godot 4.7.2。复用 MV67 的设置操作与快照、MV48 Art05 和 MV30 独立桌面。两次独立全解锁临时档，用正式 Shell 和游戏内事件。960×720，D3D12 Forward+，固定 60 步，Dummy 音频。

~~~powershell
$d = "tests/beta_sprint/mv77_quality03"
$o = "E:/godot/qa/mv77-quality03-$(Get-Date -Format yyyyMMdd-HHmmss)"
python -B "$d/run.py" $o
if ($LASTEXITCODE) { throw "capture failed" }
python -B "$d/review.py" $o
~~~

逐帧记录背景平面、相机、动作、姿态、配色及 phase。f序号.png 为 240×180 逐帧缩略图；纯数字文件为阶段、界面或世界改变时的原始截图，哈希见各模式 capture/shots.json。CSV 记录屏幕右侧天空和水面两块 16×20 区域的相邻帧平均绝对 RGB 变化。相同界面和配色下，非设置阶段超过 5 个色阶列为候选；整帧各通道极差均小于 12 也列为候选。阈值只用于筛查，需配合原图和相邻帧查看。结果页检查 20 帧相机、角色与相位固定。L03 正式结算阶段为 complete，空间章检查 IDLE。

覆盖 S03、S05 和 L03 的设置取消、应用、恢复，镜头正反转、转向与换界中快速重置、真实通关、重玩、转向中退出和重新进关。S05 含里世界转镜、坠落与落地。空间章跟随世界提交切色；L03 普通档允许随 shift 插值，减少动态档仍随世界切色。两档动作速度可不同。未检验全部像素、其他分辨率、其他后端、导出包或性能。
