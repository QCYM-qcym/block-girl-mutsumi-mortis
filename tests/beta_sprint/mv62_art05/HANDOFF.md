# MV62 石径候选交接

基线 4079e7833f0239fb4df04bc45f80dcad473f3afc。仅 00 接线。在 L01–L05 实际关卡根节点的 presenter 和 materials 已就绪后调用一次。

```gdscript
var detail = preload("res://game/levels/mutsumi/batch_01/levels_3d/stone_detail/stone_detail.gd").new()
add_child(detail)
detail.bind(self)
```

同一实例重复绑定无副作用。释放时还原 presenter 引用，下一次 sync 应用。关卡重建 presenter 时请先移除旧节点，再创建新实例。仅匹配两界 FLOOR / BRIDGE 的非金属贴图表面，沿用烘焙纹理、提交时序和重构着色器。材质变体依赖当前着色器源码中的 vertex 入口与 ALBEDO 赋值，若格式变动会告警并跳过，接入时检查。GL 顶面补偿针对当前光照，全局调光后需复核。

## 复测

从仓库根目录执行 python -B tests/beta_sprint/mv62_art05/run.py E:/godot/qa/mv62-art05-NEW，末尾改为未使用的目录名。复用 mv30_space009 隔离桌面，临时用户目录，复制工程冷导入。

实拍 E:/godot/qa/mv62-art05-1798659340200，根目录 forward_plus.png 与 gl_compatibility.png 按 L01–L05 逐行排列，左到右为原表、候选表、候选里。各子目录保留 1280×900 原帧及解绑后截图。Godot 4.7.2，RTX 5060 Ti，D3D12 Forward+ / GL Compatibility，导入与运行日志无 ERROR。每后端分别覆盖 23、12、14、18、23 个材质条目。两次绑定、网格引用、非目标 shader 引用、双向 shift 提交前新支撑隐藏、提交后完成及解绑还原材质引用检查通过。解绑不要求动态场景截图逐像素相同。

仅默认相机独立关卡实测。GL 角色与拱门仍有既有高光截白，未改。正式入口、完整解谜、打包、性能和其它机位均未测。
