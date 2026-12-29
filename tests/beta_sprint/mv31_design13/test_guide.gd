extends SceneTree
const Maps = preload("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")
const Facade = preload("res://foundation/game_feel/runtime_facade.gd")
const Guide = preload("res://game/levels/mutsumi/spatial_chapter/guidance/contextual_guide.gd")
var failures: Array = []
var rows: Array = []
var checks := 0
var token: Array = []


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)


func inspect_state(session: RefCounted, id: StringName, route: String) -> Dictionary:
	var level: Dictionary = session.get_level()
	var state: Dictionary = session.get_state()
	var before := state.duplicate(true)
	var copy := level.duplicate(true)
	var text: Dictionary = Guide.describe(id, level, state)
	check(state == before and level == copy, "immutable inputs")
	check(text.size() == 2 and text.has("hint") and not text.get("objective", "").is_empty(), str(id, route, state.player.location))
	if text.is_empty():
		return text
	var cube: StringName = state.player.location.cube_id
	rows.append([id, route, state.player.location, state.get("mechanism_states"), text])
	check(text.objective.length() <= 32 and text.hint.length() <= 42, "length")
	if cube == &"goal":
		check(text.hint.is_empty() and ("完成" in text.objective or "已到达" in text.objective), "goal")
	else:
		check(not text.hint.is_empty(), "H available")
	match cube:
		&"target_a":
			check("终点" in text.objective and "感应" not in text.hint and "落点" not in text.hint, "landing A")
		&"target_b", &"return":
			check("返回" in text.objective and "感应" not in text.hint, "recovery branch")
		&"inner_source":
			check("落点" in text.objective, "fork ready")
		&"inner_gate":
			check("终点" in text.objective, "shifted")
		&"corner":
			if route == "wrong_face":
				check("重新" in text.objective, "wrong contact")
			elif state.get("mechanism_states", {}).has(&"contact_lock"):
				check("已激活" in text.objective, "latched")
		&"source":
			if state.get("mechanism_states", {}).get(&"contact_lock") == &"latched":
				check("Space" in text.objective, "ready gate")
	return text


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	check(Engine.get_version_info().hex == 0x040702, "4.7.2")
	check(Guide.describe(&"unknown", {}, {}).is_empty(), "missing snapshot")
	for id in Maps.ids():
		var baked: Dictionary = Maps.bake(id)
		check(baked.ok, str(id))
		if not baked.ok:
			continue
		var session := Facade.new()
		session.transition_started.connect(func(_r,t,g,b): token = [t,g,b])
		check(session.load_level(baked.level).ok, "load")
		var initial := inspect_state(session, id, "spawn")
		var paths: Dictionary = Maps.witnesses(id)
		for route in paths:
			if not (route.begins_with("solution") or route == "wrong_face"):
				continue
			for action in paths[route]:
				var result: Dictionary = session.request_action(action)
				check(result.status == 0, str(id, route, action))
				if result.changed:
					var identity: Dictionary = session.get_pending_identity(token[0], token[1], token[2])
					check(not session.finish_transition(identity).ignored, "commit")
				inspect_state(session, id, route)
			if route.begins_with("solution"):
				check(session.get_state().player.location.cube_id == &"goal", "route complete")
			session.reset()
			check(inspect_state(session, id, "reset") == initial, "reset text")
	print(JSON.stringify({"checks":checks, "failures":failures, "rows":rows}))
	quit(0 if failures.is_empty() else 1)
