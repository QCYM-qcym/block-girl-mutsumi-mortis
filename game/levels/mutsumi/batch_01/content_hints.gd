extends "res://game/levels/mutsumi/p01_hints.gd"
var definition: Resource

func _init(data: Resource) -> void:
	definition = data

func update(mover, view, delta: float, rotation_committed: bool) -> void:
	if mover.moves > 0: moved = true
	if mover.world == 1: shifted = true
	if rotation_committed: rotated = true
	var desired := ""
	if mover.phase == "idle" and not view.busy:
		if _wants_shift(mover) and mover.graph.can_stand(mover.cell,1-mover.world):
			desired = "Space"
		elif _at_entrance(mover) and not mover.graph.link.active:
			desired = "Q / E    ·    鼠标左右拖动"
			rotation_hint_seen = true
		elif not moved and not _approaching_active_link(mover):
			desired = "W A S D"
	# Never fade an obsolete action over a new state. Fade in the current cue.
	if desired != text:
		text = desired
		alpha = 0.0
	alpha = move_toward(alpha, 1.0 if not text.is_empty() else 0.0, delta*4)

func _at_entrance(mover) -> bool:
	return definition.link_enabled and mover.cell == definition.link_a

func _approaching_active_link(mover) -> bool:
	return definition.level_id == "mutsumi_l03" and mover.graph.link.active \
		and not _at_entrance(mover) and mover.cell not in definition.platform_b_cells

func _wants_shift(mover) -> bool:
	if mover.cell == definition.goal and mover.world == 1: return true
	if _at_entrance(mover) and mover.world not in definition.link_worlds: return true
	if definition.gate_enabled and mover.cell == mover.graph.PLATE and mover.world == 1: return true
	if definition.level_id == "mutsumi_l01":
		return mover.cell == Vector2i(0,2) and mover.world == 0
	if definition.level_id == "mutsumi_l02":
		return (mover.cell == definition.spawn and mover.world == 1) or (mover.cell == Vector2i(0,3) and mover.world == 0) or (mover.cell == Vector2i(1,1) and mover.world == 1)
	return false

func objective(mover, view) -> String:
	if mover.phase == "complete": return "已到达出口。按 R 可以重新开始。"
	if mover.phase == "shift": return "正在切换世界，落定后再观察道路。"
	if mover.phase == "roll":
		return "正在穿过连接，落定后再行动。" if mover.crossing else "正在翻滚，落定后再行动。"
	if view.busy: return "正在调整视角，停稳后再观察连接。"
	if mover.cell == definition.goal and mover.world == 1:
		return "出口在表世界显现。这里可以切换世界。"
	if _at_entrance(mover):
		if mover.world not in definition.link_worlds:
			var world_name := "里世界" if 1 in definition.link_worlds else "表世界"
			return "连接在%s显现。这里可以切换世界。" % world_name
		if mover.graph.link.active: return "连接已成立，可以向相接的另一端翻滚。"
		return "转动视角，观察两端的连接标记能否相接。"
	if definition.gate_enabled and mover.cell.x >= 9:
		if mover.cell.x > mover.graph.PLATE.x: return "门已在身后，继续寻找出口。"
		if mover.graph.plate_pressed and mover.graph.door_open: return "踏板已压下，门已打开。"
		if mover.cell == mover.graph.PLATE and mover.world == 1: return "踏板在表世界响应。这里可以切换世界。"
		return "门仍关闭，留意圆形踏板与门的变化。"
	return _context_objective(mover)

func _context_objective(mover) -> String:
	if _approaching_active_link(mover):
		return "连接已成立，沿路靠近连接标记。"
	if definition.level_id == "mutsumi_l03" and mover.cell in definition.platform_b_cells:
		return "已到达另一端，继续寻找出口。"
	if _wants_shift(mover) and mover.graph.can_stand(mover.cell,1-mover.world):
		return "这里在两个世界都能落脚。切换后观察道路变化。"
	if definition.level_id == "mutsumi_l02" and mover.world == 1:
		return "留意共同的落脚点；没有另一世界地面时不能切换。"
	return definition.intent
