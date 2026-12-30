extends RefCounted
## Chapter one only. Read after hints.update(), while the Shell is playing.
const TOOLS := "R 重置   M 静音   Esc 暂停"
const DIRECTIONS := ["W/↑", "D/→", "S/↓", "A/←"]


static func describe(level: Node, input_hints: bool = true) -> String:
	if not input_hints or not is_instance_valid(level) or level.graph.complete:
		return ""
	var mover = level.mover
	var view = level.view
	if mover.phase != "idle" or view.busy:
		return TOOLS

	var parts := PackedStringArray(["WASD/方向键 翻滚"])
	var cue: String = level.hints.text
	parts.append("Q/E 观察连接" if cue.begins_with("Q / E") else "Q/E 视角")
	var link = level.graph.link
	if link.active and mover.cell == link.a.node:
		# Use the committed view's input mapping, never calculate link eligibility here.
		for index in DIRECTIONS.size():
			if view.world_direction(index) == link.entry_direction:
				parts.append(DIRECTIONS[index] + " 通过连接")
				break
	elif cue == "Space":
		parts.append("Space 切换世界")
	parts.append(TOOLS)
	return "   ".join(parts)
