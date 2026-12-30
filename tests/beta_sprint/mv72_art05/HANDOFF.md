# MV72 05 → 00 · 经典章 GL 切换台

基线 66ea92a06629d73e5fa1f3160a8de25e53ef6562。对照 mv70-qa08-stage12/gl/L01_start.png，双菱形共用浅色 Stone secondary，中心 State light 另带自发光，GL 亮面连成白片。仅对 BG_MEC_SURFACE_WORLD_SWITCH_001 的五个表面区别调整。保留原贴图和重构着色器，分别复制常态及切换态材质，解绑还原；依赖当前网格名与 presenter 参数。无持续处理或额外灯光，不改里世界台、门拱、角色、规则或模型。

00 可在共享经典关卡根 gl_arch.bind(self) 后接线一次。

```gdscript
var gl_switch = preload("res://game/levels/mutsumi/batch_01/levels_3d/gl_switch/gl_switch.gd").new()
add_child(gl_switch)
gl_switch.bind(self)
```

初稿 E:/godot/qa/mv72-art05-1798668212530，最终 E:/godot/qa/mv72-art05-1798668267113。review.png 从左到右按组比较，第一、二排为 L01 北东南西，其余为 L02 到 L05 北向。原图 960×720。to1 / to0 为两个方向的第九帧，stable1 / stable0 为稳定帧。各机位先拍原始再绑定，异帧背景可能有细微差别。review.py 统计 110×148 裁切内三个通道都至少 250 的像素，包含周围景物，不是设备遮罩。

复用 MV71 Art05 脚本和 mv30_space009 私有桌面。python -B tests/beta_sprint/mv72_art05/run.py E:/godot/qa/mv72-art05-NEW，替换末尾为未使用路径；review.py 同参数。覆盖正式关卡根，重复绑定、双向切换、格位与姿态保持、恢复材质与 mesh 引用。未测正式接线、整包、性能和其他分辨率。
Godot 4.7.2 GL 五关各命中 5 个表面，Forward+ 均为 0，双端 SWITCH_OK。L01 北向近白像素 1475 → 55，东向 2072 → 20。
