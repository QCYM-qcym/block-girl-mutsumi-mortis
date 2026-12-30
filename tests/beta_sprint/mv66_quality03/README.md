# MV66 空间章标签布局复测

Windows、Git、Python 3.12+、NumPy、Pillow，在仓库根目录运行。沿用 MV65 的归档和引擎校验、MV30 隔离桌面及 MV64 正式场景检查。每次使用新目录。

~~~powershell
$out = "E:/godot/qa/mv66-quality03-$(Get-Date -Format yyyyMMdd-HHmmss)"
$tool = "tests/beta_sprint/mv66_quality03"
python -B "$tool/run_ab.py" $out base
if ($LASTEXITCODE) { throw "reference failed" }
python -B "$tool/run_ab.py" $out compare
if ($LASTEXITCODE) { throw "candidate failed" }
python -B "$tool/analyze.py" $out
if ($LASTEXITCODE) { throw "review summary and images" }
~~~

以 0db43bf0089734865a52a9d3d8cf25e537ee2409 的独立导入副本为 A。B 只替换副本中的 marker_layout.gd 为工作树版本，manifest.json 记录两份源码摘要。官方 Godot 4.7.2，D3D12 Forward+，禁用垂直同步，Dummy 音频，每进程独立临时档。

- 静态 S05 1920×1080。ABBA 两轮，每进程预热 285 帧，先测 900 个 frame_post_draw 间隔，再分 60 批各调用 50 次真实 layout_markers()。summary.json 两项单位均为微秒，数组为 P50、P95。批量计时用于分离布局 CPU 开销，不代表 GPU 耗时。共享系统负载会影响帧间隔。
- 图像对照固定 60 步，S01–S05 的 20 个状态 × 四象限，900×700。S05 再测暂停恢复、1280×900 重排及复位。核对全部 RGBA 像素、逻辑状态、读数、相机、文字矩形和引线；不放宽容差。画面对照是稳定检查点，不覆盖所有动画帧或其它后端。

运行 python -B "$tool/motion.py" $out 追加 S04 四次 E 转向，每次连续 32 帧。固定 60 步，比较每帧原始像素 SHA256、引线坐标与相机变换，包含镜头运动和稳定期。结果在 motionA、motionB 目录。

## 00 交接

E:/godot/qa/mv66-quality03-03。83 对静态图及其收据完全一致，128 对转向帧也一致。S05 的四次进程 P50 再取中位数，布局调用从 102.17 降至 14.385 微秒（约 -85.9%），A 范围 80.34–115.36，B 范围 9.86–15.30。帧间隔同口径 1.421 → 1.352 ms，各次范围交叠，不据此承诺稳定帧率提升。

只缓存精确匹配且布局前后输入一致的结果。摄像机、视口、几何、角色、标签、字体或引线启用条件改变时重新计算。暂停和解绑清空缓存。动态布局需额外比对快照，本轮收益仅针对静态 CPU 开销。未修改既有遮光关系、谜题或 HUD。
