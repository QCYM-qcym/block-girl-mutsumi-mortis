extends "res://game/levels/mutsumi/batch_01/content_hints.gd"
## L04/L05 shore contexts share the existing Content hint lifecycle.

func _wants_shift(mover) -> bool:
	if super._wants_shift(mover): return true
	if definition.level_id == "mutsumi_l04":
		return (mover.cell == Vector2i(0,4) and mover.world == 0) or (mover.cell == Vector2i(10,2) and mover.world == 1)
	return (mover.cell == definition.spawn and mover.world == 1) or (mover.cell == Vector2i(0,3) and mover.world == 0) or (mover.cell == Vector2i(1,2) and mover.world == 1)

func _context_objective(mover) -> String:
	if definition.level_id == "mutsumi_l04" and mover.cell.x >= 9:
		return "留意共同的岸边，观察两个世界的出口道路。"
	return super._context_objective(mover)
