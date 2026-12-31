# 章节计数与滚动条间距

基线 3692fa0d2254b20325430996685c74543228d964。仅改 chapter_progress.gd。保留 74/36 高度和输入穿透。内部文字与刻度右端留 7 px，五段刻度对应五关，菱形标记已获进度末端。章标题配空心书签，全章通过后填色并显示勾。无需接线。

Godot 4.7.2 官方 Windows Forward+，隔离桌面和临时存档，沿用 mv62_qa08 与 mv37_ui07 路线。两种尺寸分别真实通过 L01，修改后各 206 项检查通过。前后逐项比较 select、earned、complete 的按钮矩形、焦点模式、禁用与焦点状态、章节框和滚动条矩形，均相同。earned.png 在 y=231–247 扫描 RGB 三通道均不低于 128 的亮笔画。

|尺寸|滚动条起点|末字最右亮像素|空隙|
|---|---:|---:|---:|
|960×720|298|296 → 289|1 → 8 px|
|1280×720|352|350 → 343|1 → 8 px|

原图和 JSON 位于 E:/godot/qa/mv63-inter001-base 和 E:/godot/qa/mv63-inter001-a 下的 960、1280 目录。另复用 mv62_inter001 结算视图夹具，900×700 和 1280×720 表里世界、减少动态及普通模式均通过，见后者 compact 目录。10/10 为视图夹具，未重跑全十关。Human QA NOT_RUN。

Python 3.11+，对照需要 Pillow。run.py 使用新目录，compact.py 只在刚创建的隔离副本中运行一次。对照的首个目录为本机保留的修改前采样。

    python -B tests/beta_sprint/mv63_inter001/run.py E:/godot/qa/mv63-inter001-repeat
    python -B tests/beta_sprint/mv63_inter001/compact.py E:/godot/qa/mv63-inter001-repeat
    python -B tests/beta_sprint/mv63_inter001/compare.py E:/godot/qa/mv63-inter001-base E:/godot/qa/mv63-inter001-repeat
