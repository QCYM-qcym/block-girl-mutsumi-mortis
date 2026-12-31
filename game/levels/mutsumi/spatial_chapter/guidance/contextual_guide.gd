extends RefCounted
## Read committed snapshots on entry, commit and reset. The HUD owns hint visibility.
const GateRules = preload("res://foundation/rules/spatial_puzzle_rules.gd")
const Goal = preload("res://foundation/rules/goal_evaluator.gd")


static func describe(map_id: StringName, level: Dictionary, state: Dictionary, goal_read: Dictionary = {}) -> Dictionary:
	if level.is_empty() or state.is_empty() or level.get("level_id") != map_id:
		return {}
	var result: Dictionary = Goal.is_goal(level, state) if goal_read.is_empty() else goal_read
	if not result.ok:
		return {}
	if result.is_goal:
		return _text("本章已完成。" if map_id == &"rubik_spatial_puzzle_01" else "已到达终点。", "")

	var location: Dictionary = state.player.location
	var cube: StringName = location.cube_id
	match map_id:
		&"world_shift_gate_lab":
			if location.layer == 1:
				return _text("沿里世界的路走到绿色终点。", "你已切换世界。观察脚下平台与终点相邻的边。")
			if cube == &"gate":
				return _text("在脚下的转换点按 Space 进入里世界。", "上方悬空的方块用来遮光，无需登上去。")
			return _text("沿路找到地面上的转换点。", "看脚下的转换标记。悬空的方块用来遮光。")
		&"orientation_loop_lab":
			if cube == &"corner":
				return _text("从环路边缘前往环外的绿色终点。", "转动视角，观察哪条边与终点相接，再向那条边翻滚。")
			return _text("沿环路找通往绿色终点的边缘。", "两条路可以通往同一格。比较抵达时朝下的面。")
		&"face_lock_lab", &"rubik_spatial_puzzle_01":
			if location.layer == 0:
				return _contact(cube, level, state)
			if map_id == &"rubik_spatial_puzzle_01":
				return _fork(cube)
		&"perspective_fork_lab":
			return _fork(cube)
	return {}


static func _contact(cube: StringName, level: Dictionary, state: Dictionary) -> Dictionary:
	var has_fork: bool = level.level_id == &"rubik_spatial_puzzle_01"
	for lock in level.get("face_locks", []):
		if lock.mechanism_id != &"contact_lock" or state.mechanism_states.get(lock.mechanism_id) != lock.latched_state:
			continue
		var activation := "面 %d 已激活感应台。" % (int(lock.required_local_face) + 1)
		if cube == &"source":
			if GateRules.gate_rejection(level, state) != 0:
				return _text("感应台已激活，转换点暂不可用。", activation + "留意脚下的转换标记。")
			var destination := "里世界的岔路" if has_fork else "里世界的终点"
			return _text("按 Space 前往%s。" % destination, activation + "脚下的转换点已解锁。")
		return _text("感应台已激活，回到转换点。", activation + "离开后无需保持同一面朝下。")
	if has_fork:
		if cube == &"corner":
			return _text("转换点仍锁定，重新接触感应台。", "朝下的面与标记不符。换条路到达这里，比较面号。")
		return _text("激活感应台，解锁通往里世界的转换点。", "让标记的那一面朝下接触感应台。留意转换点的变化。")
	if cube == &"corner":
		return _text("调整朝下的面，重新接触感应台。", "比对脚下的面号和台上的要求。换条路线翻滚回来试试。")
	return _text("让指定编号的面朝下接触感应台。", "翻滚会改变朝下的面。转动视角只改变观察方向。")


static func _fork(cube: StringName) -> Dictionary:
	match cube:
		&"source", &"inner_source":
			return _text("从岔路边缘选择通往终点的落点。", "转动视角比较远处的两块黄色平台，按 F 向标记边缘前进。")
		&"target_a":
			return _text("沿平台走到绿色终点。", "观察脚下与终点相邻的边，向那一侧翻滚。")
		&"target_b":
			return _text("沿这条支路寻找返回岔路的边缘。", "观察与脚下相连的平台，寻找能折返的地方。")
		&"return":
			return _text("从平台边缘返回岔路。", "转动视角对照来处，再向相接的边缘翻滚。")
	return {}


static func _text(objective: String, hint: String) -> Dictionary:
	return {"objective": objective, "hint": hint}
