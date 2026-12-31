# MV63 · 05 目标出口候选

基线 3692fa0d2254b20325430996685c74543228d964。由 00 在共享 l01_presented.gd 的 stone_detail.bind(self) 后接入一次。

```gdscript
var gate_light = preload("res://game/levels/mutsumi/batch_01/levels_3d/gate_light/gate_light.gd").new()
add_child(gate_light)
gate_light.bind(self)
```

只装饰 BG_MEC_SURFACE_EXIT_001 / BG_MEC_INNER_EXIT_001。沿用重构着色器与原遮挡材质。两套拱券面朝内，单独剔除正面，关闭拱券接收阴影以避免条纹。门柱及柱脚保留光影。继承原始网格、贴图与显隐逻辑。薄帘为静态竖直无碰撞 Quad，位于资产层级外，不参加 presenter 相机及遮挡包围盒计算。只在可用或完成时显示。世界切换中、锁定或遮挡时隐藏，里世界锁定时只见冷色石雕。L02、L04 里世界没有原生出口，保留空缺。释放模块后下次同步恢复原材质。重建 presenter 需重建模块。

实拍 E:/godot/qa/mv63-art05-1798660216638。review.png 上排 GL 下排 Forward+，依次为 L04 原版、候选、L01 里世界锁定。复测命令 python -B tests/beta_sprint/mv63_art05/run.py E:/godot/qa/mv63-art05-NEW，NEW 改成未用后缀。基于 mv62 脚本和 mv30_space009 隔离桌面，临时存档与独立冷导入。Godot 4.7.2，RTX 5060 Ti，1280×900，默认镜头，五关分别命中 42/21/42/21/42 个出口材质。测试涵盖重复绑定、双向切换、锁定隐藏、提交前支撑隐藏、网格引用和解绑材质引用恢复。

约束：依赖当前出口组件名、绕序与 reconstruction 着色器代码格式。正式接线、通关、其它机位遮挡与性能未测。GL 原有角色、普通机关门及顶石亮部未单独调校。
