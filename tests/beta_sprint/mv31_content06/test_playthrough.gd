extends SceneTree
## Independent real Scene + original GridInput/LevelAdapter, no Shell registration.
const SCENE = "res://experiments/mv31_l06/l06_interwoven_home.tscn"
const RESOURCE = "res://experiments/mv31_l06/l06_interwoven_home.tres"
const Adapter = preload("res://game/shell/level_adapter.gd")
var adapter
var game
var evidence := ""
var graphical := false
var candidate: Dictionary
var checks := 0
var failures: Array[String] = []
var completion_events := 0
var commit_count := 0
var probe_commits := 0
var routes: Array = []
var trace: Array = []
var shots: Array = []
var route_name := "setup"
var source_hashes: Dictionary = {}

func _initialize() -> void:
	root.gui_disable_input = true
	call_deferred("run")

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		printerr("FAIL: ",label)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--evidence-dir="): evidence = arg.trim_prefix("--evidence-dir=")
		elif arg == "--graphical": graphical = true
	if evidence.is_empty():
		quit(2)
		return
	check((DisplayServer.get_name() != "headless") == graphical, "explicit renderer mode")
	source_hashes = sources()
	candidate = JSON.parse_string(FileAccess.get_file_as_string("res://docs/beta-sprint/l06-preproduction/CANDIDATE.json"))
	for mode in ["normal", "reset_replay", "alternate_camera", "spawn_inner"]:
		route_name = mode
		adapter = Adapter.new()
		root.add_child(adapter)
		adapter.completed.connect(on_complete)
		adapter.enter({"id":"mutsumi_l06","scene":SCENE,"adapter":"p01"})
		game = adapter.level
		game.controls.set_process_input(false)
		check(not game.controls.is_processing_input(), "automatic window input disabled")
		await delay(0.15)
		check(game != null and game.content.level_id == "mutsumi_l06", "independent actual L06 Scene instantiated")
		game.mover.committed.connect(on_commit)
		check_reset()
		check(game.using_3d and not game.board.visible and game.presenter is Node3D, "reused actual gate Presenter attached")
		check(game.approved_hud.title_label.text == "L-06 / 交织的归途", "own title in approved HUD")
		await shot("spawn")
		if mode == "normal":
			await reset_probes()
			await orbit()
		if mode == "reset_replay":
			# Reach the far shore through ordinary actions, then R before first Goal.
			await execute(candidate.normal_route.slice(0,16))
			check(game.mover.cell == Vector2i(11,1) and game.mover.world == 1, "Reset replay starts at actual Inner far shore")
			await shot("before_midlevel_reset")
			await tap(KEY_R)
			check_reset()
			await shot("after_midlevel_reset")
		if mode == "alternate_camera": await tap(KEY_Q)
		var before_events := completion_events
		var before_commits := commit_count
		var before_probe_commits := probe_commits
		var route: Array = candidate.normal_route.duplicate(true)
		if mode == "spawn_inner": route = candidate.spawn_inner_prefix.duplicate(true) + route.slice(2)
		await execute(route, mode == "alternate_camera")
		await delay(0.12)
		check(game.graph.complete and game.mover.phase == "complete" and game.mover.cell == Vector2i(13,0) and game.mover.world == 0, mode + " actual settled Surface Goal")
		check(completion_events == before_events + 1 and adapter.reported, mode + " original LevelAdapter completion exactly once")
		check(game.completion.visible and game.mover.order.is_empty(), mode + " actual completion UI and held-input clear")
		check(game.mover.moves == (23 if mode == "spawn_inner" else 21), mode + " actual designed roll count")
		var actual_commits := commit_count-before_commits
		var extra_probe_commits := probe_commits-before_probe_commits
		check(actual_commits-extra_probe_commits == game.mover.moves+6, mode + " six design Shift commits plus separately recorded probe commits")
		check(game.hints.text.is_empty(), mode + " tutorial removed after Goal")
		await shot("goal")
		routes.append({"name":mode,"kind":"actual_InputEvent_GridInput_original_Scene","rolls":game.mover.moves,"actual_commits":actual_commits,"connection_probe_commits":extra_probe_commits,"design_route_commits":actual_commits-extra_probe_commits,"formal_completion_events":completion_events-before_events,"goal":game.graph.complete,"after":snapshot()})
		# Standalone R validates level lifecycle; no Shell/Save registration exists.
		await tap(KEY_R)
		check_reset()
		await shot("goal_reset")
		adapter.unload()
		await process_frame
		root.remove_child(adapter)
		adapter.free()
		game = null
		await delay(0.12)
	check(completion_events == 4, "four real routes produce four original adapter Goal events")
	check(sources() == source_hashes, "all actually consumed gameplay/art attachment sources unchanged during play")
	finish()

func execute(route: Array, alternate: bool=false) -> void:
	for row in route:
		match row.action:
			"move":
				for step in int(row.count): await move(Vector2i(row.direction[0],row.direction[1]))
			"shift":
				var before := snapshot()
				await tap(KEY_SPACE)
				check(game.mover.world == 1-int(before.world) and snapshot().cell == before.cell and game.mover.orientation.key() == before.orientation, "native Shift commits without physical pose/cell change")
			"align_east":
				check(not game.graph.link.active, "connection inactive before EAST alignment")
				for turn in 4:
					if game.view.current == 1: break
					await tap(KEY_E)
				check(game.graph.link.active and game.mover.world == 0, "Surface EAST actual connection active")
				check("连接已成立" in game.approved_hud.objective_label.text, "own HUD matches current Surface connection")
				await delay(0.3)
				await shot("link_active")
				if route_name == "normal": await connection_probes()
		if route_name == "normal" and row.action == "shift":
			await shot("shore_shift")
		if row.landmark == "Link B: (9,0)":
			check("另一岸" in game.hints.objective(game.mover,game.view), "crossed-stage prompt replaces rotation advice")
			if alternate:
				await tap(KEY_E)
				check(game.view.current == 2 and not game.graph.link.active and game.graph.can_stand(game.mover.cell,0), "disconnect preserves real destination support")
				await shot("link_disconnected_after_crossing")
		if row.landmark == "E: (9,1)" and route_name == "normal":
			var before := snapshot()
			await move(Vector2i.RIGHT, false)
			check(snapshot().cell == before.cell and game.mover.phase == "idle", "Surface far shore cannot bypass Inner detour")
		if row.landmark == "Plate: (11,0)":
			check(game.graph.plate_pressed and game.graph.door_open and game.presenter.debug_snapshot().gate_state == "open", "Surface Plate opens original logical and visual gate")
			await shot("plate_open")

func connection_probes() -> void:
	var saved_commits := commit_count
	await tap(KEY_SPACE)
	check(game.mover.world == 1 and not game.graph.link.active and "表世界" in game.hints.objective(game.mover,game.view), "Inner invalidates Surface-only connection and names correct world")
	await move(Vector2i.RIGHT,false)
	check(game.mover.cell == Vector2i(3,0), "wrong-world cross rejected")
	await tap(KEY_SPACE)
	await tap(KEY_E)
	check(not game.graph.link.active and game.view.current == 2, "camera departure invalidates link")
	await move(Vector2i.RIGHT,false)
	check(game.mover.cell == Vector2i(3,0), "wrong-view cross rejected")
	await tap(KEY_Q)
	check(game.graph.link.active, "return to Surface EAST reactivates link")
	# Keep the raw native count; separately classify the two probe commits.
	check(commit_count-saved_commits == 2, "connection probes used two real Shift commits")
	probe_commits += commit_count-saved_commits

func move(direction: Vector2i, should_move: bool=true) -> void:
	var before := snapshot()
	var crossing: bool = game.mover.cell == Vector2i(3,0) and direction == Vector2i.RIGHT and game.graph.link.active
	var gate: bool = game.mover.cell == Vector2i(11,0) and direction == Vector2i.RIGHT and game.mover.world == 0
	await key(direction_key(direction),true)
	await delay(0.05)
	await key(direction_key(direction),false)
	if should_move:
		check(game.mover.phase == "roll", "short native key starts full cube roll")
		if crossing:
			check(game.mover.crossing and game.mover.cell == Vector2i(3,0), "connection crossing is pending roll, no teleport")
			await key(KEY_Q,true)
			await key(KEY_Q,false)
			check(not game.view.busy, "camera input rejected during crossing")
			await shot("crossing_pending")
		if gate: check(game.graph.door_open and game.mover.cell == Vector2i(11,0), "gate remains open during accepted roll")
	await delay(0.37)
	if should_move:
		var expected := Vector2i(before.cell[0],before.cell[1])+direction
		if crossing: expected = Vector2i(9,0)
		check(game.mover.cell == expected and game.mover.moves == int(before.moves)+1 and game.mover.orientation.valid(), "native committed roll reached hand-authored next cell with valid orientation")
		if gate: check(not game.graph.door_open and game.mover.cell == Vector2i(12,0), "gate closes after accepted committed landing")
	else:
		check(snapshot().cell == before.cell and game.mover.moves == before.moves and game.mover.phase == "idle", "rejected movement creates no roll or commit")
	if crossing: await shot("link_arrival")

func reset_probes() -> void:
	for code in [KEY_W,KEY_SPACE,KEY_E]:
		await key(code,true)
		await key(code,false)
		await delay(0.08)
		check(game.mover.phase != "idle" or game.view.busy, "real pending action before Reset")
		await tap(KEY_R)
		check_reset()
	await key(KEY_W,true)
	await delay(0.1)
	await tap(KEY_R)
	await key(KEY_W,false)
	check_reset()
	# Hold until two original rolls land; release before a third can start.
	await key(KEY_W,true)
	await delay(0.48)
	await key(KEY_W,false)
	await delay(0.24)
	check(game.mover.cell == Vector2i(0,5) and game.mover.moves == 2, "normal sustained press produces consecutive native rolls")
	await tap(KEY_R)
	check_reset()
	await move(Vector2i.UP)
	var before := snapshot()
	await tap(KEY_SPACE)
	check(snapshot().cell == before.cell and game.mover.world == 0 and game.mover.orientation.key() == before.orientation and game.feedback.visible, "Surface-only floor visibly refuses unsafe Shift")
	await tap(KEY_R)
	check_reset()

func orbit() -> void:
	var pose = game.mover.orientation.key()
	for key_code in [KEY_E,KEY_Q]:
		for step in 4:
			var before: int = game.view.current
			await tap(key_code)
			check(game.view.current == posmod(before+(1 if key_code==KEY_E else -1),4) and is_equal_approx(game.view.displayed_angle(),game.view.current*PI/2), "four strict adjacent 90 degree views")
			check(game.mover.orientation.key() == pose, "camera preserves physical cube orientation")
			trace.append({"event":"view_commit","route":route_name,"state":snapshot()})

func check_reset() -> void:
	check(game.mover.cell == Vector2i(0,7) and game.mover.destination == Vector2i(0,7) and game.mover.world == 0 and game.view.current == 0 and game.mover.phase == "idle" and game.mover.moves == 0 and game.mover.held.is_empty() and game.mover.order.is_empty() and not game.view.busy and not game.graph.complete and not game.graph.door_open, "original R Reset restores Spawn/world/view/pending/input/Goal/gate")
	check(game.mover.orientation.key() == "(1, 0, 0)|(0, 1, 0)|(0, 0, 1)", "Reset restores original physical cube orientation")
	check(game.hints.text == "W A S D" and game.hints.objective(game.mover,game.view) == game.content.intent, "Reset restores L06 own hint lifecycle")
	check(not game.presenter.shift_active and game.presenter.debug_snapshot().world == 0, "Reset synchronizes inherited visual world")

func snapshot() -> Dictionary:
	return {"cell":[game.mover.cell.x,game.mover.cell.y],"world":game.mover.world,"view":game.view.current,"orientation":game.mover.orientation.key(),"phase":game.mover.phase,"moves":game.mover.moves,"link":game.graph.link.active,"plate":game.graph.plate_pressed,"gate":game.graph.door_open,"complete":game.graph.complete}

func on_commit() -> void:
	commit_count += 1
	trace.append({"event":"original_mover.committed","route":route_name,"state":snapshot()})

func on_complete() -> void:
	completion_events += 1
	check(game.graph.complete and game.mover.world == 0 and game.mover.cell == Vector2i(13,0) and game.mover.phase == "complete", "original adapter callback observes actual settled Goal")
	trace.append({"event":"original_adapter.completed","route":route_name,"state":snapshot()})

func direction_key(direction: Vector2i) -> int:
	return [KEY_W,KEY_D,KEY_S,KEY_A][posmod([Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT].find(direction)-game.view.current,4)]

func key(code: int, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	game.controls._input(event)
	trace.append({"event":"InputEventKey","route":route_name,"code":code,"pressed":pressed})
	await process_frame

func tap(code: int) -> void:
	await key(code,true)
	await delay(0.05)
	await key(code,false)
	await delay(0.45)

func delay(seconds: float) -> void:
	await create_timer(seconds).timeout

func shot(label: String) -> void:
	if not graphical: return
	await RenderingServer.frame_post_draw
	var filename := "%03d_%s_%s.png" % [shots.size(),route_name,label]
	check(root.get_texture().get_image().save_png(evidence.path_join(filename)) == OK, "capture " + filename)
	shots.append({"file":filename,"state":snapshot()})

func sources() -> Dictionary:
	var result: Dictionary = {}
	for path in [SCENE,RESOURCE,"res://experiments/mv31_l06/l06_level.gd","res://experiments/mv31_l06/l06_hints.gd","res://game/levels/mutsumi/batch_01/content_level.gd","res://game/levels/mutsumi/batch_01/content_state.gd","res://game/levels/mutsumi/batch_01/l01_3d/l01_presented.gd","res://game/levels/mutsumi/batch_01/l01_3d/presenter.gd","res://game/player/grid_input.gd","res://game/shell/level_adapter.gd","res://prototype/perspective/grid_movement.gd","res://prototype/perspective/perspective_controller.gd","res://game/shell/visual_02/play_hud.gd"]:
		result[path] = FileAccess.get_sha256(path)
	return result

func finish() -> void:
	var report := {"pid":OS.get_process_id(),"engine":Engine.get_version_info(),"display":DisplayServer.get_name(),"renderer":RenderingServer.get_current_rendering_method(),"graphical":graphical,"checks":checks,"failures":failures,"routes":routes,"completion_events":completion_events,"trace":trace,"screenshots":shots,"source_hashes":source_hashes,"production_catalog_modified":false,"save_io":"NONE; no Shell or SaveStore instantiated","scope":"independent experimental L06 Scene; original native InputEvent/GridInput/timed commits/LevelAdapter; no direct gameplay state writes"}
	FileAccess.open(evidence.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t")+"\n")
	print("L06 REAL: ",checks," checks; routes=",routes.size(),"; completions=",completion_events,"; graphical=",graphical,"; failures=",failures)
	quit(0 if failures.is_empty() else 1)
