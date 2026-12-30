# MV65 静态场景渲染对照

Windows、Git、Python 3.12+、NumPy、Pillow。在仓库根目录执行，每次用新目录。需要两个提交的完整 Git 对象和 mv61_quality03/run.py 指定的官方 Godot 4.7.2。

~~~powershell
$out = "E:/godot/qa/mv65-quality03-$(Get-Date -Format yyyyMMdd-HHmmss)"
python -B tests/beta_sprint/mv65_quality03/bench.py $out
if ($LASTEXITCODE) { throw "capture failed" }
python -B tests/beta_sprint/mv65_quality03/analyze.py $out
if ($LASTEXITCODE) { throw "analysis failed" }
~~~

- A 为 b90cff71155519c512a0c83b149800dec9a4df35，B 为 ebd95c0dd83a457da30b822f48e5f7c0c2306cf0。分别 git archive 运行目录，排除导出流程跳过的 icons_source.svg 符号表及其导入配置。复用 mv61_quality03 校验和 mv30_space009 独立桌面。每版导入一次，ABBA 两轮，八个独立进程分别用临时全解锁档。
- 1920×1080 D3D12 Forward+，关垂直同步，Dummy 音频，实时运行。真实主菜单表世界、S05 和 L04 出生点，保留背景动效。每场景先 45 帧，启用视口计时后再预热 240 帧，采样 600 帧，之后才截图。核对逻辑状态、视口分辨率、图像摘要、引擎和日志。
- analysis/summary.csv 为分进程和每版每场景合并 2400 帧的 P50/P95/P99。interval 为 frame_post_draw 回调间隔，over60 为超过 1000/60 ms 的次数。gpu_root、gpu_child、cpu_root、cpu_child 为 Godot 视口计时，均以毫秒计。主菜单角色和 L04 关卡使用独立子视口，S05 在主视口。视口计时可能滞后，不能逐帧相加推导整机成本。calls、primitives 为全帧渲染统计。原始 samples.json 各行依次为间隔微秒、主/子 GPU 毫秒、主/子 CPU 毫秒、绘制调用和图元。
- 隔离桌面仍共用系统和 GPU。结果只描述该设备静态场景，不外推至加载、动画、低端设备或发行包。首轮 AB 的画面对照见 analysis/review.jpg。

## 00 交接记录

E:/godot/qa/mv65-quality03-ab02，RTX 5060 Ti。8 次进程退出 0，14,400 帧中无间隔超过 16.67 ms。旧 → 新，时间单位 ms。

|场景|间隔 P50|间隔 P95|主视口 GPU P50|子视口 GPU P50|调用 P50|
|---|---|---|---|---|---|
|菜单|0.642 → 0.656|0.963 → 1.100|0.060 → 0.049|0.483 → 0.502|255 → 254|
|S05|1.025 → 1.366|1.415 → 1.613|0.187 → 0.219|无|121 → 123|
|L04|2.650 → 2.316|5.481 → 3.655|0.035 → 0.035|0.371 → 0.403|220 → 239|

1. 优先 S05。四次进程间隔中位数旧版 0.919–1.114，新版 1.150–1.432。合并间隔中位数增加约 33%，视口 GPU 增加 0.032 ms。建议对静止时的 marker_layout、HUD 与镜头更新分项采 CPU profile，评估按状态变化刷新。另用分辨率对照定位全屏氛围着色成本。现有数据不足以归因于单一着色器。
2. L04 子视口 GPU 增加 0.032 ms，绘制调用增加 19。建议先抓帧核对 stone_detail 逐实例材质、出口 veil 与批次拆分。旧版单进程间隔中位数范围 2.080–4.488，新版 2.067–3.075，不能据此断言稳定提速。
3. 菜单角色子视口 GPU 增加 0.019 ms，主视口减少 0.011 ms。暂不建议削减角色细节，先在低端卡复测。
