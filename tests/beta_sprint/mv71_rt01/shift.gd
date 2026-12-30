extends SceneTree
## Wall-clock profiling at existing signal boundaries. No signal is disconnected or reordered.
const Factory = preload("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")
const Facade = preload("res://foundation/game_feel/runtime_facade.gd")
const Key = preload("res://foundation/contracts/state_key.gd")
const Types = preload("res://foundation/contracts/foundation_types.gd")
const Goal = preload("res://foundation/rules/goal_evaluator.gd")
const Safety = preload("res://foundation/validation/safety_queries.gd")
const Data = preload("res://foundation/contracts/contract_validation.gd")
const Derived = preload("res://foundation/rules/derived_state_resolver.gd")
const Geometry = preload("res://foundation/spatial/surface_geometry.gd")
const Spatial = preload("res://foundation/spatial/spatial_validation.gd")
const Light = preload("res://foundation/celestial/logical_lighting.gd")
const Guide = preload("res://game/levels/mutsumi/spatial_chapter/guidance/contextual_guide.gd")
const Rules = preload("res://foundation/rules/rule_records.gd")
const Kernel = preload("res://foundation/rules/puzzle_rule_kernel.gd")
const Fall = preload("res://foundation/game_feel/fall_permission.gd")
const SLOT := "user://mv71_rt01/temporary.json"
var out := OS.get_environment("MV71_OUT")
var repeats := OS.get_environment("MV71_N").to_int()
var shell
var checks := 0
var failures := []
var rows := []
var timings := {}
var marks := {}
var wired := []
var active := false
var identity := {}
var raw_identity := {}


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("FAIL: ",label)


func run() -> void:
	if not out.begins_with("E:/godot/qa/mv71-rt01-") or not OS.get_user_data_dir().replace("\\","/").begins_with(out.path_join("profile/APPDATA/")) \
			or DisplayServer.get_name() != "headless" or OS.get_cmdline_user_args() != PackedStringArray(["--shell-save=" + SLOT]) \
			or FileAccess.file_exists(SLOT) or FileAccess.file_exists(SLOT+".bak") or repeats < 1:
		quit(2)
		return
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	shell = current_scene
	check(shell.store.path == SLOT, "private save path")
	shell.adapter.child_entered_tree.connect(watch_level)
	shell.state_changed.connect(on_shell_state)
	var indices := [0,2,4]
	if OS.get_environment("MV71_ORDER") == "reverse": indices.reverse()
	for index in indices:
		var map_id: StringName = Factory.ids()[index]
		var id := "spatial_" + str(map_id)
		if id not in shell.progress.unlocked:
			shell.progress.unlocked.append(id)
		wired.clear()
		shell.start_level(id)
		await process_frame
		var level = shell.adapter.level
		check(shell.current_id == id and level.map_id == map_id, "real catalog scene")
		var host = level.host
		var rt = host.runtime
		level.completed.connect(on_goal_return)
		rt.committed.connect(after_listeners)
		rt.transition_started.connect(on_start.bind(host))
		host.native_motion_completed.connect(on_finish)
		var listeners := []
		for slot in rt.committed.get_connections():
			var cb: Callable = slot.callable
			listeners.append(str(cb.get_object().get_script().resource_path.get_file()) + "." + str(cb.get_method()))
		print(map_id," listeners ",listeners)
		check(wired == ["host","host_audio","chapter","pre_accents"],"listener positions")
		check(listeners == ["spatial_lab.gd._on_committed","shift.gd.after_host","spatial_audio_bridge.gd._on_committed",
			"shift.gd.after_host_audio","spatial_level.gd._on_committed","shift.gd.after_chapter",
			"landing_echo.gd._on_committed","numbered_actor.gd._sync","world_atmosphere.gd._on_committed",
			"shift.gd.before_accents","mechanism_accents.gd._on_committed","shift.gd.after_listeners"],"real listener order")
		var book: Dictionary = Factory.witnesses(map_id)
		var route: Array = book.get("solution",book.get("solution_east",[]))
		var definition: Dictionary = rt.get_level()
		var raw = Facade.new()
		check(raw.load_level(definition).ok, "standalone Facade load")
		raw.transition_started.connect(raw_start.bind(raw))
		var first := {}
		for trial in repeats:
			if trial:
				if shell.state == shell.State.LEVEL_COMPLETE:
					shell.reset_current()
				else:
					level.reset_level()
				raw.reset()
				await process_frame
			check(rt.is_idle() and rt.get_state() == raw.get_state() and rt.get_commit_count() == 0,"identical spawn")
			timings = {}
			var ctx := {}
			for step in route:
				if step.kind == Types.PuzzleActionKind.SHIFT_WORLD:
					ctx = await measure_shift(level, step)
					break
				var proposal: Dictionary = rt.request_action(step)
				check(proposal.status == 0 and proposal.changed,"witness prefix")
				await settle(host)
			if ctx.is_empty():
				check(false, "missing shift measurement")
				quit(2)
				return
			check(rt.get_state() == ctx.after, "shift reached")
			check(host.host_issues.is_empty(), "native host issues")
			var before_key := Key.build(definition,ctx.before)
			var after_key := Key.build(definition,ctx.after)
			check(before_key.ok and after_key.ok and before_key.key != after_key.key,"canonical identities")
			var keys := {"before":before_key.key,"after":after_key.key}
			if trial == 0: first = keys
			check(keys == first, "stable replay")
			measure_bare(raw,route,ctx)
			measure_queries(level,definition,ctx,trial)
			var row := {"id":"S0" + str(index+1),"trial":trial,"map":map_id,"level_hash":definition.content_hash,
				"cubes":definition.cubes.size(),"faces":definition.faces.size(),"walkable":definition.faces.filter(func(f): return f.walkable).size(),
				"keys":keys,"listeners":listeners,"native":marks.duplicate(),"us":timings.duplicate(),
				"edge_hint":host.show_edge_key,"goal":shell.state == shell.State.LEVEL_COMPLETE}
			rows.append(row)
			print(row.id," ",trial," ",timings)
			if not failures.is_empty(): break
		raw.interrupt("UNLOAD")
		shell.show_main_menu()
		await process_frame
		if not failures.is_empty(): break
	var result := {"checks":checks,"failures":failures,"rows":rows,"pid":OS.get_process_id(),
		"engine":Engine.get_version_info().string,"display":DisplayServer.get_name(),"save":ProjectSettings.globalize_path(SLOT)}
	FileAccess.open(out.path_join("report.json"), FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	print("MV71 ",checks," checks failures=",failures)
	shell.call_deferred("request_quit")


func watch_level(level: Node) -> void:
	if level.has_method("get_hint_presentation"):
		level.child_entered_tree.connect(watch_child.bind(level))
		level.completed.connect(on_goal)


func watch_child(child: Node,level: Node) -> void:
	if child == level.host:
		# Host and spatial audio subscribe before Host.ready. The chapter subscribes next.
		child.child_entered_tree.connect(watch_host_child.bind(child))
		child.ready.connect(watch_audio.bind(child),CONNECT_ONE_SHOT)
	elif child.name == "path_finish":
		# This is the first visual child, added just after the chapter's committed listener.
		level.host.runtime.committed.connect(after_chapter)
		wired.append("chapter")
	elif child.name == "mechanism_accents":
		level.host.runtime.committed.connect(before_accents)
		wired.append("pre_accents")


func watch_host_child(child: Node,host: Node) -> void:
	if child == host.audio_bridge:
		host.runtime.committed.connect(after_host)
		wired.append("host")


func watch_audio(host: Node) -> void:
	host.runtime.committed.connect(after_host_audio)
	wired.append("host_audio")


func after_host(_state: Dictionary) -> void:
	if active: marks.host = Time.get_ticks_usec()


func after_host_audio(_state: Dictionary) -> void:
	if active: marks.host_audio = Time.get_ticks_usec()


func after_chapter(_state: Dictionary) -> void:
	if active: marks.chapter = Time.get_ticks_usec()


func before_accents(_state: Dictionary) -> void:
	if active: marks.pre_accents = Time.get_ticks_usec()


func after_listeners(_state: Dictionary) -> void:
	if active: marks.listeners = Time.get_ticks_usec()


func on_goal() -> void:
	if active: marks.goal_begin = Time.get_ticks_usec()


func on_shell_state(value: int) -> void:
	if active and value == shell.State.LEVEL_COMPLETE: marks.shell_win = Time.get_ticks_usec()


func on_goal_return() -> void:
	if active: marks.goal_return = Time.get_ticks_usec()


func on_start(_result: Dictionary,token: int,generation: int,global: bool,host: Node) -> void:
	if not active: return
	identity = host.runtime.get_pending_identity(token,generation,global)
	host._shift_tween.step_finished.connect(on_step,CONNECT_ONE_SHOT)
	marks.started = Time.get_ticks_usec()


func on_step(_step: int) -> void:
	marks.step = Time.get_ticks_usec()


func on_finish(token: Dictionary,info: Dictionary) -> void:
	if not active: return
	marks.finished = Time.get_ticks_usec()
	check(token == identity and info.completion == "Tween.finished" and info.kind == "SHIFT_WORLD","natural native completion")


func settle(host: Node) -> void:
	for i in 240:
		await process_frame
		if host.runtime.is_idle() and host.presenter.snapshot().phase == "IDLE" and host._shift_identity.is_empty(): return
	check(false,"idle timeout")


func measure_shift(level: Node,step: Dictionary) -> Dictionary:
	var host = level.host
	var rt = host.runtime
	var before: Dictionary = rt.get_state()
	var count: int = rt.get_commit_count()
	identity = {}
	marks = {}
	active = true
	var start := Time.get_ticks_usec()
	var result: Dictionary = rt.request_action(step)
	timings.request = Time.get_ticks_usec() - start
	check(result.status == 0 and result.changed and identity.is_global and not rt.is_idle(),"admitted global")
	check(rt.get_commit_count() == count and rt.get_state() == before, "no early commit")
	var intervals := []
	var previous := Time.get_ticks_usec()
	for i in 90:
		await process_frame
		var now := Time.get_ticks_usec()
		intervals.append(now - previous)
		previous = now
		if rt.is_idle(): break
	active = false
	var win: bool = level.map_id == &"face_lock_lab"
	check(marks.size() == (11 if win else 8) and marks.started < marks.step and marks.step < marks.host
		and marks.host <= marks.host_audio and marks.host_audio < marks.chapter and marks.chapter <= marks.pre_accents
		and marks.pre_accents < marks.listeners and marks.listeners <= marks.finished,
		"native callback order")
	if marks.size() != (11 if win else 8):
		print(marks)
		return {}
	if win:
		check(marks.finished <= marks.goal_begin and marks.goal_begin <= marks.shell_win and marks.shell_win <= marks.goal_return,
			"goal follows native completion")
		timings.shell_win = marks.shell_win - marks.goal_begin
		timings.result_ui = marks.goal_return - marks.shell_win
		timings.goal_total = marks.goal_return - marks.goal_begin
	check(intervals.size() > 3 and rt.is_idle() and rt.get_commit_count() == count + 1,"one natural commit")
	check(rt.get_state() == result.next_state and before.player.location.layer == 0 and result.next_state.player.location.layer == 1,"real layer change")
	timings.finish = marks.finished - marks.step
	timings.to_host = marks.host - marks.step
	timings.audio = marks.host_audio - marks.host
	timings.chapter = marks.chapter - marks.host_audio
	timings.visual_others = marks.pre_accents - marks.chapter
	timings.accents = marks.listeners - marks.pre_accents
	timings.unwind = marks.finished - marks.listeners
	timings.last_interval = intervals.pop_back()
	intervals.pop_front()
	intervals.sort()
	timings.other_frame_median = (intervals[(intervals.size()-1) >> 1] + intervals[intervals.size() >> 1]) / 2.0
	timings.other_frame_max = intervals.back()
	marks.token = identity.transaction_id
	marks.generation = identity.generation
	marks.delta = rt.get_commit_count() - count
	return {"before":before, "after":rt.get_state(), "action":step, "result":result}


func raw_start(_proposal: Dictionary,token: int,generation: int,global: bool,rt: RefCounted) -> void:
	raw_identity = rt.get_pending_identity(token,generation,global)


func measure_bare(rt: RefCounted,route: Array,ctx: Dictionary) -> void:
	for step in route:
		raw_identity = {}
		var is_shift: bool = step.kind == Types.PuzzleActionKind.SHIFT_WORLD
		if is_shift: check(rt.get_state() == ctx.before,"standalone prefix")
		var start := Time.get_ticks_usec()
		var proposal: Dictionary = rt.request_action(step)
		var elapsed := Time.get_ticks_usec() - start
		check(proposal.status == 0 and not raw_identity.is_empty(),"standalone accepted")
		start = Time.get_ticks_usec()
		var done: Dictionary = rt.finish_transition(raw_identity)
		var duration := Time.get_ticks_usec() - start
		check(not done.ignored and rt.get_state() == proposal.next_state,"standalone committed")
		if is_shift:
			timings.bare_request = elapsed
			timings.bare_finish = duration
			check(rt.get_state() == ctx.after and done.transition == ctx.result,"validated endpoints match")
			return


func timed(label: String,invoke: Callable) -> Variant:
	var start := Time.get_ticks_usec()
	var result: Variant = invoke.call()
	timings[label] = Time.get_ticks_usec() - start
	return result


func measure_queries(level: Node,definition: Dictionary,c: Dictionary,trial: int) -> void:
	var commits: int = level.host.runtime.get_commit_count()
	var accepted: Dictionary = Rules.begin_global(definition,c.result)
	check(accepted.ok, "official ticket")
	var actual = timed("kernel_complete",Kernel.complete_global.bind(definition,c.before,accepted.context))
	check(actual == c.result,"direct completion")
	check(timed("level_shape",Data.validate_level_shape.bind(definition)).is_empty(),"shape")
	check(timed("state_shape",Data.validate_state_shape.bind(definition,c.after)).is_empty(),"state")
	check(timed("state_key",Key.build.bind(definition,c.after)).ok,"state key")
	var resolved = timed("geometry",Geometry.snapshot.bind(definition,c.after))
	var faces: Array[Dictionary] = []
	faces.assign(definition.faces)
	check(resolved.ok and timed("spatial_validation",Spatial.validate_snapshot.bind(resolved,faces)).is_empty(),"valid geometry")
	check(timed("snapshot",Derived.snapshot.bind(definition,c.after)).ok,"derived")
	check(timed("safety_before",Safety.validate_state.bind(definition,c.before)).status == 0,"safe source")
	check(timed("safety_after",Safety.validate_state.bind(definition,c.after)).status == 0,"safe target")
	check(timed("safety_motion",Safety.validate_motion.bind(definition,c.before,c.after,c.action)).status == 0,"safe motion")
	var mapping = timed("mapping",Derived.shift_mapping.bind(definition,c.before))
	check(mapping.mapping != null and timed("source_light",Derived.light.bind(definition,c.before,mapping.mapping.source_face)).ok,"mapping and light")
	var goal = timed("goal",Goal.is_goal.bind(definition,c.after))
	check(goal.ok and goal.is_goal == (level.map_id == &"face_lock_lab"),"goal at arrival")
	var guide = timed("guide",Guide.describe.bind(level.map_id,definition,c.after))
	check(guide == Guide.describe(level.map_id,definition,c.after),"stable guide")
	check(timed("project_pose",level.host.project_pose.bind(c.after.player)).ok,"pose projection")
	if level.host.show_edge_key:
		var fall = timed("edge_hint",Fall.evaluate.bind(definition,c.after,{"kind":0,"face_axis":2}))
		check(fall.status == 0 and fall.next_state.player.location.layer == 1,"S05 edge hint eligible")
		var options := Fall.connections(definition,c.after,2)
		var matched := options.filter(func(x): return c.after.camera_quadrant in x.allowed_camera_quadrants)
		check(matched.size() == 1,"unique S05 edge")
		var sweep = timed("hint_safety",Safety.validate_perspective_motion.bind(definition,c.after,fall.next_state,matched[0].connection_id))
		check(sweep.status == 0,"hint motion safe")
	var prior: Dictionary = level.get_hint_presentation()
	var start := Time.get_ticks_usec()
	level._refresh_guidance(c.after)
	timings.refresh_guidance = Time.get_ticks_usec() - start
	check(prior == level.get_hint_presentation() and level.host.runtime.get_state() == c.after,"idempotent hints")
	start = Time.get_ticks_usec()
	for i in 50: level.get_hint_presentation()
	timings.read_hint = (Time.get_ticks_usec() - start) / 50.0
	start = Time.get_ticks_usec()
	for i in 50: level.hud.sync()
	timings.hud_stable = (Time.get_ticks_usec() - start) / 50.0
	if not goal.is_goal:
		# Measure the H handler body on playing levels only. No system or simulated input.
		check(not prior.hint_visible and "H" in prior.controls and not level.host.status.visible,"hint available")
		start = Time.get_ticks_usec()
		level.host.toggle_hint()
		timings.toggle_hint = Time.get_ticks_usec() - start
		check(level.get_hint_presentation().hint_visible, "hint opened")
		start = Time.get_ticks_usec()
		level.hud.sync()
		timings.hud_open = Time.get_ticks_usec() - start
		level.host.toggle_hint()
		level.hud.sync()
	measure_lights(definition,c.after,trial)
	check(prior == level.get_hint_presentation() and level.host.runtime.get_state() == c.after
		and level.host.runtime.get_commit_count() == commits,"unchanged hint, state and commit count")


func measure_lights(level: Dictionary,state: Dictionary,trial: int) -> void:
	# Compare the official per-face wrapper with one validated snapshot feeding the same official query.
	var faces: Array = level.faces.filter(func(f): return f.walkable)
	faces.sort_custom(func(a,b): return String(a.face_id) < String(b.face_id))
	var by_face: Dictionary
	var shared: Dictionary
	if trial % 2 == 0:
		by_face = individual_lights(level,state,faces)
		shared = shared_lights(level,state,faces)
	else:
		shared = shared_lights(level,state,faces)
		by_face = individual_lights(level,state,faces)
	check(not faces.is_empty() and by_face == shared and by_face.values().all(func(x): return x.ok),"identical full lighting results")


func individual_lights(level: Dictionary,state: Dictionary,faces: Array) -> Dictionary:
	var by_face := {}
	var start := Time.get_ticks_usec()
	for face in faces:
		by_face[face.face_id] = Derived.light(level,state,face.face_id)
	timings.all_lights = Time.get_ticks_usec() - start
	return by_face


func shared_lights(level: Dictionary,state: Dictionary,faces: Array) -> Dictionary:
	var start := Time.get_ticks_usec()
	var snapshot := Derived.snapshot(level,state)
	var slots: Array = level.celestial.slots.filter(func(s): return s.slot_id == state.celestial.slot_id)
	var anchors := {}
	for anchor in snapshot.value.anchors: anchors[anchor.face_id] = anchor
	var cubes: Array[Dictionary] = []
	cubes.assign(snapshot.value.cubes)
	var shared := {}
	var inner := Time.get_ticks_usec()
	for face in faces:
		shared[face.face_id] = Light.query(anchors[face.face_id],slots[0],cubes).duplicate(true)
	var end := Time.get_ticks_usec()
	timings.rays = end - inner
	timings.shared_snapshot_all_lights = end - start
	return shared
