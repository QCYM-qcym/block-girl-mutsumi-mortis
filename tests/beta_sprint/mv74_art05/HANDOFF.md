# MV74 · GL 门拱重构修正

基线 c4c987a187aa824f3184b7b7bcb4b195d192a503。只改已接线 gl_arch.gd，无需新增接线。普通门和出口部分石材的过渡态原先使用未收敛的浅色底色。按现有部件调整各自过渡材质实例的 base_color，保留原重构逻辑。普通门拱券绕序向内，沿用 GateLight 的 cull_front 和 shadows_disabled 处理以免自阴影条纹。仅 GL 普通门的拱券重构时不接收阴影。未改 fade、门叶、锁徽、踏板纹样、规则、原生光照或母版。解绑还原。依赖当前 reconstruction 的 cull_disabled 声明和网格绕序。

- 原版 E:/godot/qa/mv74-art05-1798669890419
- 首试 E:/godot/qa/mv74-art05-1798669921000，暗条纹，未采用
- 最终 E:/godot/qa/mv74-art05-1798669945064，board.png 同帧左右对照，audit.csv 全部 680 对裁切
- 路线 E:/godot/qa/mv74-art05-1798670039567

Godot 4.7.2 官方版，960×720，独立桌面临时档。五关北向出生点、双向、OpenGL Compatibility 与 D3D12 Forward+，每组 34 帧含全部 25 个重构帧。帧时序 CSV 前后一致，角色格位和姿态持续不变，fade 引用不变。Forward+ 全部 340 对门区裁切与两后端所有稳定帧裁切 RGB 一致。L01 表转里第 12 帧近白像素 3421 → 583，L05 同帧 3522 → 604。统计为 140×195 固定局部裁切 RGB 均至少 250，含周边，不是材质掩码。过渡中锁徽随原生重构材质暂隐，沿用基线；未改遮挡期间的亮度。未测其它分辨率、性能或整包。

复用 MV73 Art05 捕获与 MV69 Art05 路线、mv30_space009 隔离器。原版与候选分别运行 python -B tests/beta_sprint/mv74_art05/run.py E:/godot/qa/mv74-art05-NEW，NEW 每次换新，review.py 参数为原目录与新目录。单独路线运行前设 MV74_ROUTE=yes。
路线复核 L01/L05 双后端均 ARCH_OK。每关四向踩板时两向使用 fade、两向保持实体，里世界闭锁、切表开门、通过后复锁均正确。止于 (12,0)，未测终点。
