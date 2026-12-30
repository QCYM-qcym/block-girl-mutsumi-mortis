extends SceneTree
## MV63 follow-up. Case labels describe known routes, never classify gameplay.
const Catalog = preload("res://game/shell/level_catalog.gd")
const Store = preload("res://game/shell/save_store.gd")
const SLOT := "user://mv64_rt01/test.json"
var out := OS.get_environment("MV64_RT01")
var shell
var level
var mover
var graph
var view
var tag := ""
var checks := 0
var failures := []
var images := {}
var attempts := []
var activity := []
var controls := {}
var cues := []
var commits := 0
var shifts_denied := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append("%s #%d %s" % [tag, activity.size(), label])
		printerr("FAIL: ", failures.back())


func run() -> void:
	if not out.begins_with("E:/godot/qa/mv64-rt01-") or not OS.get_user_data_dir().replace("\\","/").begins_with(out + "/profile/APPDATA/"):
		quit(2)
		return
	if DisplayServer.get_name() != "Windows" or OS.get_cmdline_user_args() != PackedStringArray(["--shell-save=" + SLOT]) or FileAccess.file_exists(SLOT) or FileAccess.file_exists(SLOT + ".bak"):
		quit(2)
		return
	create_timer(160).timeout.connect(func(): printerr("FAIL: timeout"); quit(2))
	var catalog := Catalog.new()
	var classic := catalog.entries.filter(func(entry): return entry.adapter == "p01")
	var store := Store.new(SLOT, catalog.first_id())
	var progress := store.defaults()
	progress.unlocked = classic.map(func(entry): return entry.id)
	if classic.size() != 5 or not store.save(progress):
		quit(2)
		return
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	shell = current_scene
	check(shell.store.path == SLOT and shell.progress.unlocked == progress.unlocked, "private five-level selection")
	for entry in classic:
		tag = entry.id.right(3).to_upper()
		shell.start_level(entry.id)
		level = shell.adapter.level
		mover = level.mover
		graph = level.graph
		view = level.view
		mover.committed.connect(func(): commits += 1)
		level.controls.shift_rejected.connect(func(): shifts_denied += 1)
		level.polish.audio.cue_played.connect(func(cue): cues.append(cue))
		root.size = Vector2i(960,720)
		await settle()
		check(shell.current_id == entry.id and shell.state == shell.State.PLAYING, "native Shell")
		check(level.using_3d and level.approved_hud.visible and root.size == Vector2i(960,720), "native 3D and HUD")
		check(mover.get_script().resource_path == "res://prototype/perspective/grid_movement.gd" and graph.get_script().resource_path.ends_with("/content_state.gd"), "native P01 chain")
		var save_hash := FileAccess.get_sha256(SLOT)
		await blocked("spawn", KEY_A, 60)
		match tag:
			"L01", "L05": await gate_cases()
			"L02": await shore_cases()
			"L03": await link_cases()
			"L04": await shift_cases()
		check(FileAccess.get_sha256(SLOT) == save_hash, "no progression writes during probes")
		print(tag, " checks=", checks, " failures=", failures.size())
		shell.show_main_menu()
		await process_frame
	check(commits > 0 and shifts_denied > 0 and "roll" in cues and "land" in cues, "live signal controls")
	var result := {"checks":checks, "failures":failures, "images":images, "attempts":attempts,
		"activity":activity, "controls":controls, "levels":classic.size(), "commits":commits, "shift_rejections":shifts_denied,
		"pid":OS.get_process_id(), "display":DisplayServer.get_name(), "engine":Engine.get_version_info(),
		"driver":RenderingServer.get_current_rendering_driver_name(), "renderer":RenderingServer.get_current_rendering_method(),
		"save":ProjectSettings.globalize_path(SLOT), "save_sha256":FileAccess.get_sha256(SLOT), "doubles":[]}
	FileAccess.open(out.path_join("report.json"), FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	shell.call_deferred("request_quit")


func key(code: int, down: bool) -> void:
	var input := InputEventKey.new()
	input.keycode = code
	input.physical_keycode = code
	input.pressed = down
	root.push_input(input, true)
	activity.append({"map":tag, "key":OS.get_keycode_string(code), "pressed":down, "frame":Engine.get_process_frames(),
		"phase":mover.phase, "busy":view.busy, "view":view.current, "world":mover.world, "cell":mover.cell,
		"held":mover.order.duplicate(), "message":mover.message, "commits":commits, "shift_rejections":shifts_denied})


func settle() -> void:
	for i in 160:
		await process_frame
		if mover.phase == "idle" and not view.busy and not level.presenter.shift_active:
			await process_frame
			return
	check(false, "settle timeout")


func tap(code: int) -> void:
	key(code, true)
	key(code, false)


func advance(code: int) -> void:
	var count := commits
	var start: Vector2i = mover.cell
	var origin: int = mover.world
	var camera: int = view.current
	tap(code)
	await settle()
	if code == KEY_R:
		check(mover.cell == level.content.spawn and mover.world == 0 and view.current == 0 and mover.moves == 0 and mover.order.is_empty(), "R clears intent")
	elif code in [KEY_E,KEY_Q]:
		check(view.current != camera and commits == count and mover.cell == start, "rotation only")
	elif code == KEY_SPACE:
		check(mover.cell == start and mover.world != origin and commits == count + 1, "Shift commit")
	else:
		check(mover.cell != start and commits == count + 1 and mover.world == origin, "single roll " + OS.get_keycode_string(code))


func route(keys: Array) -> void:
	for code in keys: await advance(code)


func state() -> Dictionary:
	return {"cell":mover.cell, "orientation":mover.orientation.key(), "phase":mover.phase, "moves":mover.moves,
		"world":mover.world, "camera":view.current, "busy":view.busy, "link":graph.link.active, "reason":graph.link.reason,
		"plate":graph.plate_pressed, "door":graph.door_open, "complete":graph.complete, "revision":graph.revision}


func feedback() -> String:
	var label: Label = level.approved_hud.feedback_label
	return label.text if label.is_visible_in_tree() else ""


func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var name := tag + "_" + label + ".png"
	var path := out.path_join(name)
	var image := root.get_texture().get_image()
	check(image.get_size() == root.size and image.save_png(path) == OK, name)
	images[name] = FileAccess.get_sha256(path)


func blocked(label: String, code: int, frames := 16) -> Dictionary:
	var before := state()
	var previous := feedback()
	var transform: Transform3D = level.presenter.actor.transform
	var count := commits
	var denials := shifts_denied
	var audio := cues.size()
	check(mover.order.is_empty() and mover.phase == "idle" and not view.busy, label + " starts available")
	key(code, true)
	check(mover.held.has(code) and mover.phase == "idle", label + " held and stationary")
	var direction: Vector2i = view.world_direction(mover.held[code])
	var near: Vector2i = mover.cell + direction
	var observed: Vector2i = graph.neighbor(mover.cell, direction, view)
	var row := {"map":tag, "case":label, "input_event":activity.size(), "key":OS.get_keycode_string(code),
		"state":before, "desired":direction, "last_roll_direction":mover.direction, "neighbor":observed, "adjacent":near,
		"present":graph.nodes.has(near), "support":graph.can_stand(near,mover.world), "other_support":graph.can_stand(near,1-mover.world),
		"link_a":graph.link.a.node, "link_b":graph.link.b.node, "entry":graph.link.entry_direction, "exit":graph.link.exit_direction,
		"enabled":graph.link.enabled, "gate":level.content.gate_enabled, "message":mover.message, "prior_feedback":previous,
		"frames":frames, "feedback_seen":[], "changed_frames":0, "peak_degrees":0.0, "peak_distance":0.0}
	check(observed == mover.cell and state() == before, label + " same-cell query")
	for i in frames:
		await process_frame
		var now: Transform3D = level.presenter.actor.transform
		if now != transform: row.changed_frames += 1
		if now.basis != transform.basis:
			var radians := transform.basis.get_rotation_quaternion().angle_to(now.basis.get_rotation_quaternion())
			row.peak_degrees = maxf(row.peak_degrees, rad_to_deg(radians))
		row.peak_distance = maxf(row.peak_distance, transform.origin.distance_to(now.origin))
		var text := feedback()
		if not text.is_empty() and text not in row.feedback_seen: row.feedback_seen.append(text)
		if i == 9: await shot(label)
	key(code, false)
	await settle()
	row.commits = commits - count
	row.shift_rejections = shifts_denied - denials
	row.cues = cues.slice(audio)
	row.hud = feedback()
	row.objective = level.approved_hud.objective_label.text
	row.footer = level.approved_hud.footer.text
	row.restored = level.presenter.actor.transform.is_equal_approx(transform)
	check(state() == before and row.commits == 0 and row.shift_rejections == 0, label + " no gameplay change")
	check(row.restored and mover.order.is_empty(), label + " release at rest")
	attempts.append(row)
	return row


func gate_cases() -> void:
	if tag == "L01":
		await route([KEY_W, KEY_W, KEY_W])
		var gap := await blocked("gap", KEY_W)
		check(gap.present and not gap.support and gap.other_support, "Surface gap inside union of maps")
		await route([KEY_SPACE, KEY_W, KEY_W, KEY_D, KEY_D, KEY_D])
	else:
		await route([KEY_W, KEY_W, KEY_SPACE, KEY_W, KEY_D, KEY_SPACE, KEY_W, KEY_W, KEY_D, KEY_D, KEY_SPACE])
	check(mover.cell == graph.link.a.node and mover.world == 1, "Inner entrance")
	await route([KEY_E, KEY_W, KEY_W, KEY_W])
	check(mover.cell == graph.PLATE and not graph.door_open and graph.link.active, "closed Inner gate with active link")
	var gate := await blocked("gate", KEY_W, 24)
	var side := await blocked("side", KEY_D)
	check(gate.state == side.state and gate.desired != side.desired, "paired inputs at the Inner plate")
	check(gate.adjacent == graph.BEYOND_GATE and gate.support and not side.support, "same position, different support")
	await advance(KEY_SPACE)
	check(graph.door_open and graph.plate_pressed, "Surface plate opens gate")
	await advance(KEY_W)
	check(mover.cell == graph.BEYOND_GATE and not graph.door_open, "successful forward gate passage")
	var back := await blocked("reverse_gate", KEY_S)
	check(back.adjacent == graph.PLATE and back.support, "closed return direction also has support")


func shore_cases() -> void:
	var start := state()
	var start_pose: Transform3D = level.presenter.actor.transform
	var offset := cues.size()
	tap(KEY_W)
	for i in 8: await process_frame
	var moving_pose: Transform3D = level.presenter.actor.transform
	check(mover.moving and start_pose.basis != moving_pose.basis and start_pose.origin != moving_pose.origin, "live actor motion control")
	await shot("roll")
	var initial_message: String = mover.message
	var count := commits
	var denials := shifts_denied
	tap(KEY_A)
	tap(KEY_SPACE)
	check(mover.phase == "roll" and mover.message == initial_message and mover.order.is_empty(), "tap released mid-roll")
	await settle()
	check(mover.moves == 1 and mover.cell == Vector2i(0,4) and commits == count + 1 and shifts_denied == denials, "no queued tap or busy Shift refusal")
	controls.roll = {"before":start_pose, "mid":moving_pose, "after":level.presenter.actor.transform, "cues":cues.slice(offset)}
	check("roll" in controls.roll.cues and "land" in controls.roll.cues, "real roll and landing cues")
	var before := state()
	tap(KEY_SPACE)
	await settle()
	check(state() == before and shifts_denied == denials + 1 and not feedback().is_empty(), "idle Shift is separately signalled")
	await shot("shift")
	await blocked("after_shift_denied", KEY_A)
	await advance(KEY_R)
	check(mover.cell == start.cell and feedback().is_empty(), "reset clears old feedback")
	# Holding W starts a second roll on the tick that commits the first.
	count = commits
	key(KEY_W, true)
	await settle()
	check(mover.moves == 2 and mover.cell == Vector2i(0,3) and commits == count + 2 and mover.held.has(KEY_W), "held reaches end of shore")
	check(not graph.can_stand(Vector2i(0,2),0) and graph.can_stand(Vector2i(0,2),1), "shore stops at missing Surface support")
	await shot("held")
	tap(KEY_ESCAPE)
	await process_frame
	check(shell.state == shell.State.PAUSED and mover.held.is_empty() and mover.order.is_empty(), "Shell suspends and clears held")
	key(KEY_W, false)
	tap(KEY_A)
	await process_frame
	check(mover.order.is_empty() and commits == count + 2 and not level.approved_hud.visible, "paused input ignored")
	tap(KEY_ESCAPE)
	await settle()
	check(shell.state == shell.State.PLAYING and mover.order.is_empty() and commits == count + 2, "resume without stale input")
	await advance(KEY_R)
	key(KEY_A,true)
	tap(KEY_R)
	await settle()
	check(mover.order.is_empty() and mover.moves == 0 and mover.cell == start.cell, "R during blocked hold clears input")
	key(KEY_A,false)


func link_cases() -> void:
	await route([KEY_D,KEY_D,KEY_D])
	check(mover.cell == graph.link.a.node and not graph.link.active, "at A before rotation")
	var forward := await blocked("a_wrong_view", KEY_D)
	var side := await blocked("a_side", KEY_W)
	check(forward.state == side.state, "paired inputs at the North entrance")
	check(forward.desired == graph.link.entry_direction and side.desired != graph.link.entry_direction, "same anchor, perpendicular intents")
	check(not forward.support and not side.support, "both adjacent cells absent")
	# W at A points off the road in NORTH, then through the connection in EAST.
	# A released tap must not walk after rotation. A live hold must be remapped.
	var count := commits
	tap(KEY_E)
	tap(KEY_W)
	check(view.busy and mover.order.is_empty() and mover.phase == "idle", "rotation tap released")
	await settle()
	check(graph.link.active and commits == count and mover.cell == graph.link.a.node, "tap dropped")
	var direction: Vector2i = view.world_direction(0)
	var next: Vector2i = graph.neighbor(mover.cell, direction, view)
	controls.bridge = {"state":state(), "desired":direction, "neighbor":next, "adjacent_supported":graph.can_stand(mover.cell + direction, mover.world)}
	check(not controls.bridge.adjacent_supported and next == graph.link.b.node, "valid crossing over a gap")
	await advance(KEY_Q)
	tap(KEY_E)
	key(KEY_W,true)
	check(view.busy and view.current == 0 and mover.phase == "idle" and mover.held.has(KEY_W), "held input deferred")
	for i in 50:
		if mover.moving: break
		await process_frame
	check(view.current == 1 and not view.busy and graph.link.active and mover.crossing and mover.destination == graph.link.b.node, "held W crosses on committed view")
	key(KEY_W,false)
	await settle()
	check(commits == count + 1 and mover.cell == graph.link.b.node, "cross to B once")
	await advance(KEY_Q)
	var reverse := await blocked("b_wrong_view", KEY_A)
	check(reverse.desired == -graph.link.exit_direction, "reverse authored edge")
	await route([KEY_E,KEY_S])
	check(mover.cell == graph.link.a.node, "reverse crossing in EAST")
	await advance(KEY_SPACE)
	var world := await blocked("a_wrong_world", KEY_W)
	check(world.desired == graph.link.entry_direction and world.state.world == 1 and not graph.link.active, "blocked from Inner")
	await advance(KEY_Q)
	await blocked("both_wrong", KEY_D)


func shift_cases() -> void:
	# A on L04 is blocked on Surface and legal in Inner. Hold across the Shift.
	var count := commits
	tap(KEY_SPACE)
	key(KEY_A,true)
	check(mover.phase == "shift" and mover.world == 0 and mover.held.has(KEY_A), "held during Shift")
	for i in 50:
		if mover.moving: break
		await process_frame
	check(mover.world == 1 and mover.moving and mover.destination == Vector2i(0,5) and commits == count + 1, "Shift commits before held A")
	key(KEY_A,false)
	await settle()
	check(commits == count + 2 and mover.cell == Vector2i(0,5), "Inner A rolls exactly once")
	await route([KEY_W,KEY_W,KEY_W,KEY_D,KEY_D,KEY_D,KEY_E])
	check(graph.link.active and mover.cell == graph.link.a.node, "L04 active Inner entrance")
	await advance(KEY_SPACE)
	await blocked("surface_anchor", KEY_W)
	await advance(KEY_SPACE)
	await advance(KEY_W)
	check(mover.cell == graph.link.b.node, "Inner link restored")
