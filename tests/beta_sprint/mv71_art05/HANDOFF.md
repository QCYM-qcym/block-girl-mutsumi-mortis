# MV71 · GL 白石门拱候选

基线 9481b073054c69a2ea6638a6dea07cee261965a7。00 在共享经典关卡根中 GateLight、PlateDetail 完成绑定后接入一次，关卡重建时重新绑定。

```gdscript
var gl_arch = preload("res://game/levels/mutsumi/batch_01/levels_3d/gl_arch/gl_arch.gd").new()
add_child(gl_arch)
gl_arch.bind(self)
```

源图 mv70-qa08-1798666549257/gl 的 L01_start 与 L01_pressed4。主要截白集中在 Surface 普通 Gate 原生浅色材质及 PlateDetail 实例的 stone 通道。出口的拱券有专用补偿，未再次压低，柱体则只调整 GateLight 的稳定态 base_color 副本。按部件压低亮部后分块与柱脚重新可辨。未改门扇、锁徽、角色、灯光、碰撞、模型、遮挡或输入。GL 的原生材质和出口稳定态使用实例副本；下部 Gate 柱身保留 PlateDetail 动态实例，仅改其 stone 色，避免复制后失去受压反馈。解绑还原。世界重构和遮挡期间仍使用原生过渡材质，可能短暂出现原有高亮。依赖当前资产名和材质类型。

测试复用 MV69 Art05 和 mv30_space009 独立桌面。命令 python -B tests/beta_sprint/mv71_art05/run.py E:/godot/qa/mv71-art05-NEW，替换后缀，再将同目录传给 review.py。首轮 E:/godot/qa/mv71-art05-1798667463188，最终 E:/godot/qa/mv71-art05-1798667505683。两关 960×720 北东南西，同一状态先拍基线再绑定候选拍摄，解绑后走下一方向。每关正式 mover 和 view 驱动到 (12,0)，检查表世界受压开启及通过后复锁。未持续绑定跨世界，未测终点、打包和性能。

L01 北向闭锁 280×240 裁切内 RGB 三通道均至少 250 的像素从 3902 降至 146，东向从 8665 降至 940。指标包含周围环境，并非按材质分割或整屏过曝率。GL 角色和装置高亮仍在。
Godot 4.7.2 GL 每关命中 31 个表面，Forward+ 命中 0。两后端 ARCH_OK。Forward+ 16 对异帧同机位裁切的 RGB 平均绝对差最大 0.00426（0–255），不宣称逐像素一致。
