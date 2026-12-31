# MV83 · S04 / S05 西向转北向取景

基线 `50db7cc12a42565b5a75202d693afcf83e21101f`。分支 `feat/mv83-fall10a`。00 可直接接收 chapter_framing.gd，无新增接线。只在两张地图原生西→北相机动作期间，用当前安全框分别计算两端所需的正交尺寸，以两者较小值为下限。保留更宽的实时取景需求。没有新增持久状态、时钟或 Tween。反向北→西、直接 180° 和世界切换保持原行为。

在独立 Windows 桌面和临时 profile，使用官方 Godot 4.7.2、OpenGL Compatibility、1280×720、固定 60 帧模拟。直接提交见证路线动作到真实 Runtime，在绘制后采样，测试实例关闭音频桥。未操作系统输入、用户存档或生产项目设置。

- 基线目录 E:/godot/qa/mv83-fall10a-red01。6252 项中仅 8 个西→北中段急放大断言失败。
- 候选目录 E:/godot/qa/mv83-fall10a-green01。6252 项全部通过。24 次旋转共 408 帧，S04 和 S05 各跑普通及减少动态。检查可见平台投影边界、标记文字在屏内及字号、文字与角色和其他文字的矩形重叠、原生提交次数，并在旋转中途 Reset 后检查相机恢复。8 次西→北最小尺寸 6.828 → 15.025，角色单帧峰值 118.65 → 25.43 逻辑像素。对比记录中的旋转基、起止尺寸、终点变换一致，其余 16 次转动采样行完全相同。
- 两目录含 launch.json、report.json、run.log、import.log、PNG 和运行副本。实看 04N_7.png 前后、候选 05R_8.png。候选运行日志无错误或警告。导入日志单独记录旧 beta_shell_01/icons_source.svg 的 ThorVG 导入失败，未在游戏脚本或场景找到对该源 SVG 的直接引用，未修改资源。未覆盖其他分辨率、渲染器、真实按键与人工试玩。

复跑时用空闲的新证据目录。基线在独立副本中使用相同探针，保留其原 chapter_framing.gd，预期失败并生成报告。候选与基线分别运行以下脚本，最后比较两份报告。

```powershell
python tests/beta_sprint/mv83_fall10a/run.py E:/godot/qa/mv83-fall10a-green02 gl_compatibility
python tests/beta_sprint/mv83_fall10a/compare.py E:/godot/qa/mv83-fall10a-red01 E:/godot/qa/mv83-fall10a-green02
```
