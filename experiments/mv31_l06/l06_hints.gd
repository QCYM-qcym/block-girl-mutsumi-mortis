extends "res://game/levels/mutsumi/p01_hints.gd"
## L06-only guidance. Read current state; never decide or alter gameplay legality.
var definition: Resource

func _init(data: Resource) -> void:
	definition = data

func update(mover, view, delta: float, rotation_committed: bool) -> void:
	moved = mover.moves > 0
	shifted = shifted or mover.world == 1
	rotated = rotated or rotation_committed
	var desired := _desired(mover,view)
	if desired != text:
		alpha = move_toward(alpha,0,delta*4)
		if alpha == 0: text = desired
	else:
		alpha = move_toward(alpha,1 if not text.is_empty() else 0,delta*4)

func _desired(mover, view) -> String:
	if mover.phase == "complete": return ""
	if mover.moves == 0: return "W A S D"
	if mover.cell == definition.link_a:
		if mover.world == 1: return "Space"
		return "Q / E" if view.current != 1 else ""
	var need_inner: bool = mover.world == 0 and mover.cell in [Vector2i(0,5),Vector2i(2,3),Vector2i(9,1)]
	var need_surface: bool = mover.world == 1 and mover.cell in [Vector2i(2,5),Vector2i(1,0),Vector2i(2,0),Vector2i(11,1),Vector2i(11,0),definition.goal]
	return "Space" if need_inner or need_surface else ""

func objective(mover, view) -> String:
	if mover.phase == "complete": return "已到达出口。按 R 再次游玩。"
	if mover.cell == definition.link_a:
		if mover.world == 1: return "这对连接标记属于表世界。共同桥面可以切换。"
		if view.current != 1: return "转动视角，让两个连接标记相接。"
		return "连接已成立。向相接的另一端翻滚。"
	if mover.cell == definition.link_b: return "已到另一岸。沿岸转角前进，寻找共同落脚点。"
	if mover.cell == Vector2i(0,5) and mover.world == 0: return "这里在两个世界都有落脚点。前方的路在里世界。"
	if mover.cell == Vector2i(2,5) and mover.world == 1: return "北侧的道路在表世界。先站稳，再切换。"
	if mover.cell == Vector2i(2,3) and mover.world == 0: return "这段岸边还没有相接。借里世界的回廊继续。"
	if mover.cell in [Vector2i(1,0),Vector2i(2,0)] and mover.world == 1: return "这对连接标记属于表世界。共同桥面可以切换。"
	if mover.cell == Vector2i(9,1) and mover.world == 0: return "通往踏板的绕路在里世界。"
	if mover.cell == Vector2i(11,1) and mover.world == 1: return "表世界的踏板就在转角后。这里可以安全切换。"
	if mover.cell == Vector2i(11,0):
		return "里世界的踏板不能开门。在这里返回表世界。" if mover.world == 1 else "踏板已压下。向门后的道路翻滚。"
	if mover.cell == definition.goal and mover.world == 1: return "出口属于表世界。此处可以切换。"
	return definition.intent
