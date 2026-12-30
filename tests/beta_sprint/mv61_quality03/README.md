# MV61 双后端关卡抽样

在 Windows 仓库根目录运行。需要 Python 3.11+、Pillow 10+、NumPy、Git 和 run.py 指定的官方 Godot 4.7.2。每次使用新目录，两个步骤均拒绝覆盖已有输出。

~~~powershell
$out = "E:/godot/qa/mv61-quality03-$(Get-Date -Format yyyyMMdd-HHmmss)"
python -B tests/beta_sprint/mv61_quality03/run.py $out
if ($LASTEXITCODE) { throw "capture failed" }
python -B tests/beta_sprint/mv61_quality03/analyze.py $out
if ($LASTEXITCODE) { throw "analysis failed" }
~~~

复用 mv30_space009 的独立桌面、mv60_quality03 的隔离流程和 mv48_art05 的审查脚本。复制已纳入 Git 的运行资源，以磁盘内容为准，沿用导出工具排除未使用的 icons_source.svg 符号表。核查 manifest.json、inputs.json 和各 capture 下的日志、shots.json、原图。临时全解锁档仅用于切换关卡。此检查不覆盖解锁流程或发行包。

每个后端采集 10 个出生点和 S05 第 2、5、7 步、S01 第 2 步、L04 换界后。空间章使用正式动作序列，经典章通过引擎内 W、A、Space。按 tag 对照 analysis/samples.csv 和 review.jpg，图中上下相邻行为 D3D12 Forward+ 和 OpenGL Compatibility。分析会核对图像摘要和关卡、世界、状态。经典章状态取格位、视角及朝向，空间章取 Runtime 状态。

## 读数与限制

- full 为 1280×900 全图，center 为 [64,1216) × [135,765)，避开上下 HUD，仍含空间标记。any255 为任一通道触顶，white255 为纯白，all250 为三个通道均至少 250。p99_luma 使用编码后 RGB 加权。仅反映输出图像，无法判定 HDR 源值、材质意图或美术优劣。
- flags.json 记录 HUD 标签和空间章 billboard 估算矩形越界、相交以及 HUD 可见行数不足。未检查经典章立体文字、面上数字、逐字裁切、对比度或遮挡。零提示仍需看原图。
- 关闭垂直同步，Dummy 音频。每点预热 40 帧，再测 90 个 frame_post_draw 间隔，之后才回读截图。只反映静态场景回调间隔，受并行负载影响，不代表 GPU 耗时、动画、加载或玩家实际帧率。

## 首轮记录

bd342142f4b0f2b2e5fc14a2412d8225f6e19158，RTX 5060 Ti，证据 E:/godot/qa/mv61-quality03-base02。两端 15 对状态一致，174 个矩形无警示。每端 1350 个间隔，D3D12 中位数 / P95 为 1.353 / 3.379 ms，GL 为 1.178 / 2.833 ms。

|出生点中心区域|D3D12 纯白 %|GL 纯白 %|D3D12 三通道 ≥250 %|GL 三通道 ≥250 %|
|---|---:|---:|---:|---:|
|S05|2.110|0.001|2.323|0.002|
|S01|0.135|0.008|0.261|0.013|
|L04|0.000|6.676|0.000|6.900|
|L02|0.000|17.076|0.000|17.698|

对照图中 GL 经典章角色顶部与白色道路细节较淡，D3D12 空间章 S05 浅色平台更亮。建议分章复查这两处，再定曝光策略。S05 第 5 步 D3D12 任一通道触顶 2.405%，纯白仅 0.003%，应区分彩色高光与白色区域。
