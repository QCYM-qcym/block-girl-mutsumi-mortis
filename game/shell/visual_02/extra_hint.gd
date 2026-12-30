extends RefCounted
## The HUD owns strength, visibility and feedback. Pass the raw cue before formatting.
static func describe(level: Node, spatial: bool, world: int, cue: String) -> String:
	if not is_instance_valid(level) or cue.is_empty() or world not in [0, 1]:
		return ""
	if spatial:
		return _spatial(level, world)

	var content = level.get("content")
	if not is_instance_valid(content):
		return ""
	match content.level_id:
		"mutsumi_l01":
			return "切换时，脚下的位置不变。" if world == 0 and cue == "Space" else ""
		"mutsumi_l02":
			return "两边都有地面，邻格却未必相通。" if world == 1 and cue == "Space" else ""
	if not content.link_enabled or level.mover.cell != content.link_a:
		return ""
	match content.level_id:
		"mutsumi_l03":
			if world == 0 and not level.graph.link.active:
				return "两端看似重合，还要看连接标记。"
		"mutsumi_l04":
			if world == 1 and not level.graph.link.active:
				return "连接成立时，两个半环会合成一圈。"
		"mutsumi_l05":
			if world == 0 and cue == "Space":
				return "视角相同，换个世界也会影响连接。"
	return ""


static func _spatial(level: Node, world: int) -> String:
	var host = level.get("host")
	if not is_instance_valid(host) or not is_instance_valid(host.runtime) or not host.runtime.is_loaded():
		return ""
	var state: Dictionary = host.runtime.get_state()
	if state.is_empty() or state.player.location.layer != world:
		return ""
	var cube: StringName = state.player.location.cube_id
	var lock: StringName = state.mechanism_states.get(&"contact_lock", &"")
	match level.map_id:
		&"world_shift_gate_lab":
			if world == 0 and cube == &"gate":
				return "转换标记只管脚下这一格。"
		&"orientation_loop_lab":
			if cube == &"corner":
				return "翻滚的顺序会影响哪一面朝下。"
		&"face_lock_lab":
			if world == 0 and cube == &"corner" and lock == &"idle":
				return "沿原路往返，朝下的面也会复原。"
		&"perspective_fork_lab":
			if cube == &"target_b":
				return "从同一岔口出发，视角会影响落点。"
		&"rubik_spatial_puzzle_01":
			if world == 0 and cube == &"source" and lock == &"latched":
				return "激活时的面号可以和现在的不同。"
	return ""
