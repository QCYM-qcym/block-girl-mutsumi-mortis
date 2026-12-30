# MV75 · 05 → 00 双章天空与水面试样

仅 tests，未接入生产。基线 b0ed877b03f0a1ba531dd0eee77574791272eff0。两章共用 world_atmosphere.gdshader。原版塔影、薄雾与水面反光已有完整构图，天顶与月侧之间过渡较平，水面反光偏宽。候选仅在新建 QA 工程复用原噪声，增加偏侧薄云和两侧断续水纹。保留中央留白，无新增节点、灯光、粒子、计时器或纹理。建议优先看 S01 上空、L03 里世界和 L02 出口倒影。变化克制，远看水面差异较小。增加天空与水面各两次区域噪声计算，低端 GPU 成本未测，是否采纳由 00 决定。

原版 E:/godot/qa/mv75-art05-1798670924352
候选 E:/godot/qa/mv75-art05-1798670968578
候选根目录 forward_plus.png、gl_compatibility.png 左原右新，water.png 为原始分辨率局部；still.csv 记录逐组静态采样。候选源码位于该 QA 目录 project/game/levels/mutsumi/spatial_chapter/visuals/world_atmosphere.gdshader。勿直接复制整个 QA 工程。

Godot 4.7.2、RTX 5060 Ti、960×720、临时存档与私有桌面。经典五关出生点双世界、空间五关初始层，两个后端合计 30 对。减弱动态下 phase 不变，间隔八帧的三个天空水面采样区逐像素一致，原版与候选 y=404..495 整条像素一致。未测空间章切里、正常动态、其它机位与尺寸、打包、性能或完整通关。

复用 MV73 Art05 和 mv30_space009 隔离器。运行 python -B tests/beta_sprint/mv75_art05/run.py E:/godot/qa/mv75-art05-NEW，使用未占用后缀。默认原版，候选进程设 MV75_CANDIDATE=1。review.py 原目录 候选目录生成板与 CSV，需要 Pillow。
