# MV68 · 05 → 00 | L01 / L05 门锁和踏板

基线 7081f1f153909c36965335efedac4ad0f5c8eaa4。原图参考 mv60-quality03-stage08 的 L01_start 与 mv67-quality03-01 的 L05_idle_60。仅 00 在共享关卡根的 presenter 完成绑定后接入。

```gdscript
if content.gate_enabled:
    var detail = preload("res://game/levels/mutsumi/batch_01/levels_3d/plate_detail/plate_detail.gd").new()
    add_child(detail)
    detail.bind(self)
```

仅替换运行时 row.original 引用。每关 14 个表面包括两界门叶、踏板和上层石边。原始 GLB、机关状态、承载面、碰撞、遮挡 fade、重构 shader 均沿用。读取正式机关 state_id，开门时锁徽消失，门叶与踏板边缘提亮。里世界锁徽上移，避免角色停在踏板时挡住锁。默认北向仍有门柱挡住部分踏板。通过后门挡住角色时按原规则淡化，锁徽随之隐藏。模块依赖当前网格命名与局部坐标，移除后下一次 presenter 同步恢复；重建 presenter 时重建节点。

证据 E:/godot/qa/mv68-art05-1798664745691，review.png 从左到右依次为东向原版、候选、里世界闭锁、表世界开门、通过后复锁。原帧含北向。命令 python -B tests/beta_sprint/mv68_art05/run.py E:/godot/qa/mv68-art05-NEW，NEW 换未用后缀，再用 review.py 同一参数制板。复用 MV63 Art05、mv30_space009 隔离桌面和 content_batch_02 既有路线。Godot 4.7.2，RTX 5060 Ti，960×720。通过正式 mover、view 驱动，不写判定，不发 OS 输入。验证范围止于 (12,0)，未跑终点、整包、性能或 Shell 存档。

冷导入单列。上一候选 E:/godot/qa/mv68-art05-1798664681490/import.log 出现 UI icons_source.svg 的 ThorVG 错误，最终重跑仍有 ImageLoaderSVG 尺寸警告，未改 UI 资产。
