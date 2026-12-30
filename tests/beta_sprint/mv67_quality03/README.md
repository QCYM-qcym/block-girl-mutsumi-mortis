# MV67 正式十关减少动态对照

Windows，Python 3.11+、Pillow、Git，官方 Godot 4.7.2。复用 MV64 副本、MV30 隔离桌面、MV48 场景入口、MV42 设置操作和正式地图 witness。仓库根目录执行，每轮新目录。

~~~powershell
$t = "tests/beta_sprint/mv67_quality03"
$o = "E:/godot/qa/mv67-quality03-$(Get-Date -Format yyyyMMdd-HHmmss)"
python -B "$t/run.py" $o
if ($LASTEXITCODE) { throw "main failed" }
python -B "$t/run.py" "$o-settings" --settings
if ($LASTEXITCODE) { throw "settings failed" }
python -B "$t/analyze.py" $o "$o-settings"
if ($LASTEXITCODE) { throw "review logs and snapshots" }
~~~

每种模式使用独立临时全解锁档与真实主场景。960×720，Forward+ D3D12，固定 60 步，Dummy 音频。主测试覆盖十关静止、E 转向及 Q 回转、L01–05 出生点 Space、空间章正式路径到终点前。设置测试补 S03 最终换界到结算，以及 L04/S05 暂停打开设置，反向预览后取消、应用、再应用恢复原值，检查临时存档与背景是否同步。

每次动作记录 62 个非暂停采样帧。转向、换界在采样 2 后暂停，S04/S05 坠落在采样 40 的 LANDING 阶段暂停，等 4 帧后连续 25 帧同暂停前快照比对，恢复后核对最终状态。busy_samples 为观测忙帧数，不等同于动作设计时长。姿态和相机按 Godot 字符串精度比对，未覆盖所有视角、任意中断组合、低帧率、声音或发布包。

## 实测交接

a58acc916d265c47c7c1d8c7f4e0825114345929。E:/godot/qa/mv67-quality03-detail01 和 E:/godot/qa/mv67-quality03-settings02。90 个动作或观察窗口，45 对终态，40 次动作中暂停。两种模式角色位置、朝向、世界、镜头象限与基向量均一致。暂停期间 1000 次观测与暂停前对应值一致，恢复后均空闲。L04/S05 设置两种初值的预览、取消、应用及恢复均通过。未发现可确认的减少动态设置失效。

- 全十关减少动态时背景 phase 不增，静止第 2/60 采样图一致。经典转向 23、空间转向 13 个忙帧，两档均保留。经典换界 24 个忙帧，两档一致，非角色材质 intensity 峰值约 0.998 → 0；角色材质同名参数仍非零，但 reconstruction.gdshader 的位移和发光均乘以 (1-character)。
- S01/S03/S05 换界 19 → 7 个忙帧，最小横向缩放 0.9204 → 1。S04/S05 正式东向坠落加落地两档各 56 个忙帧，普通模式波纹 13 帧，减少动态无波纹、横向缩放恒为 1。保留行动轨迹和完成时序符合 settings 绑定说明及 landing_motion.gd。
- 唯一构图差异为 S03 按 solution 前四步回转换点并执行换界，直接结算。普通/减少模式 camera.size 分别为 8.4109 / 5.1266，中心也不同。chapter_framing.gd 的减少模式跳过旧世界范围释放，结算暂停后两档构图各自稳定，最后 20 帧未漂移。分析单列这个差异，仍核对镜头方向与角色终态。建议 00 评估切入结算时构图变化是否舒适。原图在 settings02 下两档 capture/S03_shift_60.png。
