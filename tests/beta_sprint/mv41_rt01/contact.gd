extends SceneTree
## Read the committed contact and the authored target independently of marker text.
const Catalog = preload("res://game/shell/level_catalog.gd")
const StateKey = preload("res://foundation/contracts/state_key.gd")
const Geometry = preload("res://foundation/spatial/surface_geometry.gd")
const MAPS := {"spatial_face_lock_lab":"S03", "spatial_rubik_spatial_puzzle_01":"S05"}
var out := OS.get_environment("MV41_RT01")
var tag := ""
var shell
var level
var rt
var lock: Dictionary
var pad: StringName
var initial: Dictionary
var checks := 0
var failures: Array[String] = []
var samples := []
var actions := []
var images := {}
var saves := {}
var starts := []
var events := []


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append("%s step %d %s" % [tag, actions.size(), label])
		printerr("FAIL: ", failures.back())


func run() -> void:
	var profile := out.get_base_dir().path_join("profile/APPDATA/")
	if not out.begins_with("E:/godot/qa/mv41-rt01-") or not OS.get_user_data_dir().replace("\\","/").begins_with(profile) or DisplayServer.get_name() != "Windows":
		quit(2)
		return
	create_timer(150).timeout.connect(func(): printerr("FAIL: graphical timeout"); quit(2))
	var dims := out.get_file().split("x")
	var size := Vector2i(int(dims[0]), int(dims[1]))
	for entry in Catalog.new().entries:
		if not MAPS.has(entry.id): continue
		tag = MAPS[entry.id]
		shell = load("res://game/shell/game_feel_shell.tscn").instantiate()
		shell.save_path = "user://mv41_rt01/" + out.get_file() + "_" + tag + ".json"
		if FileAccess.file_exists(shell.save_path) or FileAccess.file_exists(shell.save_path + ".bak"):
			quit(2)
			return
		shell.catalog_entries.assign([entry])
		root.add_child(shell)
		await process_frame
		root.size = size
		await process_frame
		shell.new_game()
		level = shell.adapter.level
		rt = level.host.runtime
		rt.transition_started.connect(func(_r, token, generation, global): starts.append([token, generation, global]))
		rt.game_feel_event.connect(func(e):
			if e.phase not in ["INTERRUPTED", "COMMITTED"]: events.append(e))
		await settle()
		check(shell.current_id == entry.id and root.size == size, "real catalog entry and size")
		await exercise()
		check(level.host.host_issues.is_empty(), "no host issues")
		print(tag, " checks=", checks, " failures=", failures.size())
		shell.show_main_menu()
		saves[ProjectSettings.globalize_path(shell.save_path)] = FileAccess.get_sha256(shell.save_path)
		shell.queue_free()
		await process_frame
	check(saves.size() == 2, "both levels")
	var report := {"checks":checks, "failures":failures, "samples":samples, "actions":actions,
		"images":images, "saves":saves, "pid":OS.get_process_id(), "display":DisplayServer.get_name(),
		"driver":RenderingServer.get_current_rendering_driver_name(), "engine":Engine.get_version_info(),
		"renderer":RenderingServer.get_current_rendering_method(), "gpu":RenderingServer.get_video_adapter_name(),
		"doubles":[], "human_qa":"NOT_RUN"}
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	quit(0 if failures.is_empty() else 1)


func settle() -> void:
	var until := Time.get_ticks_msec() + 10000
	await process_frame
	while not rt.is_idle() or level.host.presenter.snapshot().phase != "IDLE" or not level.host._camera_motion.is_empty() or not level.host._shift_identity.is_empty():
		if Time.get_ticks_msec() > until:
			check(false, "presentation timeout")
			return
		await process_frame
	await process_frame


func press(code: int, rejection := 0) -> void:
	var before: Dictionary = rt.get_state()
	var count: int = rt.get_commit_count()
	var down: int = level.get_hint_presentation().contact_face
	events.clear()
	starts.clear()
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = pressed
		Input.parse_input_event(key)
		Input.flush_buffered_events()
	var phase: String = level.host.presenter.snapshot().phase
	var pending_down: int = level.get_hint_presentation().contact_face
	if code in [KEY_W,KEY_A,KEY_S,KEY_D]:
		check(phase == "ROLL" and not rt.is_idle() and before == rt.get_state() and pending_down == down, "no predictive contact during roll")
	await settle()
	var after: Dictionary = rt.get_state()
	var delta: int = rt.get_commit_count() - count
	var result: Dictionary = events[0].result if events.size() == 1 else {}
	actions.append({"map":tag, "key":OS.get_keycode_string(code), "starts":starts.duplicate(true), "commit_counts":[count,rt.get_commit_count()],
		"phase":phase, "down":[down,pending_down,level.get_hint_presentation().contact_face],
		"lock":[before.mechanism_states[lock.mechanism_id], after.mechanism_states[lock.mechanism_id]],
		"action":result.get("action"), "status":result.get("status"), "rejection":result.get("rejection_code")})
	if code == KEY_R:
		check(initial == after and rt.get_commit_count() == 0, "reset restores original state")
	elif code in [KEY_H, KEY_ESCAPE]:
		check(before == after and delta == 0, "UI preserves state")
	elif rejection:
		check(result.get("status") == 1 and result.get("rejection_code") == rejection, "formal refusal")
		check(before == after and delta == 0 and starts.is_empty(), "no commit on refusal")
	else:
		check(result.get("status") == 0 and starts.size() == 1 and delta == 1, "one real transition")
		check(result.get("next_state") == after, "natural commit matches proposal")
		if code == KEY_E:
			check(after.camera_quadrant == (before.camera_quadrant + 1) % 4 and before.player == after.player and before.mechanism_states == after.mechanism_states, "camera only")


func sample(label: String, expected_lock: StringName, expected_down: int, capture := false) -> void:
	await RenderingServer.frame_post_draw
	var state: Dictionary = rt.get_state()
	var location: Dictionary = state.player.location
	var here := Geometry.face_id(location.cube_id, location.face)
	var key := StateKey.build(rt.get_level(), state)
	var count: int = rt.get_commit_count()
	var page: Dictionary = level.get_hint_presentation()
	var hud = level.hud
	var target := int(lock.required_local_face) + 1
	var current: int = page.contact_face
	var actual: StringName = state.mechanism_states[lock.mechanism_id]
	var latched: bool = actual == lock.latched_state
	check(key.ok and actual == expected_lock, label + " committed mechanism")
	check(current in range(1,7) and current == expected_down, label + " current down")
	check(page.camera_quadrant == state.camera_quadrant and hud.visible, label + " live HUD")
	check(hud.world_label.text.ends_with("朝下  %d" % current), label + " heading shows current")
	check(hud.objective_label.text == page.objective and hud._strip.text == page.hint, label + " native guidance")
	check(page.hint_visible and hud._strip.is_visible_in_tree() and hud._strip.modulate.a > 0, label + " H visible")
	# Independent visual cross-check only after IDLE. Never use a badge to decide a lock.
	var pose: Dictionary = level.host.project_pose(state.player)
	var up := 0
	var down := 0
	for badge in level.host.actor.get_node("LocalFaceMarks").get_children():
		var dot: float = (-badge.global_basis.z.normalized()).dot(pose.support_normal)
		if dot > 0.999: up = int(badge.get_meta("local_face")) + 1
		if dot < -0.999: down = int(badge.get_meta("local_face")) + 1
	check(pose.ok and up > 0 and down == current, label + " settled numbered actor")
	var accents: Dictionary = level.get_node("mechanism_accents").snapshot()
	check(accents.bound and accents.last_failure.is_empty() and accents.scope == rt.get_presentation_scope(), label + " accents in scope")
	var marks: Array = accents.records.filter(func(m): return m.kind == "FACE_LOCK")
	var labels := []
	for marker in level.host.geometry_root.get_node("ActionMarkers").get_children():
		if marker.get_meta("kind") != "FACE_LOCK": continue
		check(marker.get_meta("face_id") == pad, "label host")
		for child in marker.get_children():
			if child is Label3D and child.is_visible_in_tree(): labels.append(child.text)
	if location.layer == 0:
		check(page.hint.contains("面 %d 已激活感应台" % target) == latched, label + " guidance recalls the activating face only while latched")
		check(marks.size() == 1 and marks[0].mechanism_id == lock.mechanism_id and marks[0].face_id == pad, label + " marker identity")
		check(marks.size() == 1 and marks[0].target_local_face == lock.required_local_face and marks[0].target_number == target, label + " retained target")
		check(marks.size() == 1 and marks[0].display_state == ("MATCHED" if latched else "READY"), label + " retained status")
		check(labels.size() == 1 and ("已激活" if latched else "面 %d 朝下" % target) in labels[0], label + " world caption")
	else:
		check(marks.is_empty() and labels.is_empty() and not page.hint.contains("感应台"), "no Surface marker or guidance in Inner")
	samples.append({"map":tag, "sample":label, "step":actions.size(), "location":location, "on_pad":here == pad,
		"lock":lock, "pad":pad, "mechanism":actual, "latched":latched, "target":target, "badge_up":up, "badge_down":down,
		"page":page, "heading":hud.world_label.text, "objective":hud.objective_label.text, "H":hud._strip.text,
		"world_caption":labels, "accents":marks, "statekey":key.key, "commits":count})
	if capture:
		var file := "%s_%s_q%d.png" % [tag,label,state.camera_quadrant]
		var path := out.path_join(file)
		var image := root.get_texture().get_image()
		check(image.get_size() == root.size and image.save_png(path) == OK, "viewport " + file)
		images[file] = FileAccess.get_sha256(path)
	check(rt.get_commit_count() == count and rt.get_state() == state and StateKey.build(rt.get_level(),rt.get_state()).key == key.key, label + " observations do not modify state")


func views(label: String, status: StringName, down: int, up: int) -> void:
	var before: Dictionary = rt.get_state()
	for q in [1,2,3,0]:
		await sample(label, status, down, true)
		check(samples.back().on_pad and samples.back().badge_up == up and samples.back().page.camera_quadrant == q, label + " four views")
		await press(KEY_E)
	check(rt.get_state() == before, "camera round trip")


func exercise() -> void:
	var data: Dictionary = rt.get_level()
	initial = rt.get_state()
	check(data.face_locks.size() == 1, "one authored face lock")
	lock = data.face_locks[0]
	var hosts: Array = data.mechanisms.filter(func(m): return m.mechanism_id == lock.mechanism_id)
	check(hosts.size() == 1 and lock.mechanism_id == &"contact_lock" and lock.required_local_face == 3 and lock.latched_state == &"latched", "real lock record")
	pad = hosts[0].face_id
	check(pad == &"corner/TOP", "contact pad")
	if not level.get_hint_presentation().hint_visible: await press(KEY_H)
	await sample("spawn", &"idle", 6)
	await press(KEY_SPACE, 2011)
	await press(KEY_D)
	await sample("away", &"idle", 4)
	check(not samples.back().on_pad and samples.back().target == samples.back().badge_down, "target down off pad stays idle")
	await press(KEY_S)
	await views("wrong", &"idle", 1, 2)
	await press(KEY_R)
	if not level.get_hint_presentation().hint_visible: await press(KEY_H)
	await press(KEY_S)
	await press(KEY_D)
	await views("matched", &"latched", 4, 3)
	await press(KEY_SPACE, 2010)
	await press(KEY_W)
	await sample("depart", &"latched", 6)
	await press(KEY_A)
	await sample("unlocked", &"latched", 1, true)
	check(samples.back().objective.contains("Space"), "unlocked source retains next action")
	await press(KEY_S)
	await press(KEY_D)
	await sample("revisit", &"latched", 6, true)
	check(samples.back().on_pad and samples.back().badge_down != samples.back().target, "same pad latched with a different down face")
	await press(KEY_E)
	await press(KEY_H)
	check(not level.get_hint_presentation().hint_visible and level.hud._strip.modulate.a == 0 and level.hud.world_label.text.ends_with("朝下  6"), "hide hint independently of down face")
	await press(KEY_H)
	await sample("revisit", &"latched", 6, true)
	check(samples.back().on_pad and samples.back().page.camera_quadrant == 2, "south-facing revisit after H toggle")
	await press(KEY_ESCAPE)
	check(shell.state == shell.State.PAUSED and not level.hud.visible, "pause hides HUD")
	await press(KEY_ESCAPE)
	await press(KEY_R)
	if not level.get_hint_presentation().hint_visible: await press(KEY_H)
	await sample("reset", &"idle", 6)
	for key in [KEY_S, KEY_D, KEY_W, KEY_A, KEY_SPACE]: await press(key)
	if tag == "S03":
		check(shell.state == shell.State.LEVEL_COMPLETE and not level.hud.visible, "terminal suppresses HUD")
	else:
		await sample("inner", &"latched", 1, true)
		await press(KEY_SPACE)
		await sample("returned", &"latched", 1)
		check(samples.back().objective.contains("Space"), "Surface guidance returns after Shift")
