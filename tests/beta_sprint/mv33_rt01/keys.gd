extends SceneTree
## Keyboard-only probes. No direct action requests, completion callbacks or state injection.
const Catalog = preload("res://game/shell/level_catalog.gd")
const Store = preload("res://game/shell/save_store.gd")
const StateKey = preload("res://foundation/contracts/state_key.gd")
const View = preload("res://foundation/game_feel/view_contract.gd")
const Geometry = preload("res://foundation/spatial/surface_geometry.gd")
const SAVE := "user://mv33_rt01/keys.json"
const DIRS := ["北", "东", "南", "西"]
const WASD := [KEY_W, KEY_A, KEY_S, KEY_D]
const ARROWS := [KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT]
# Golden TOP-face observations from the baseline public cardinal test, W A S D order.
const AXES := [[1,2,3,0], [1,2,3,0], [3,0,1,2], [2,3,0,1]]
const TEXT := {1400:"另一世界在这里没有落脚点。", 2000:"", 2010:"请到标记的转换点确认",
	2011:"机关尚未激活", 2101:"当前视角没有合法连接"}
var out := OS.get_environment("MV33_RT01")
var shell
var level
var hud
var rt
var tag := ""
var checks := 0
var failures: Array[String] = []
var rows: Array = []
var frames: Array = []
var events: Array = []
var starts: Array = []
var initial: Dictionary
var levels := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append("%s #%d %s" % [tag, rows.size(), label])
		printerr("FAIL: ", failures.back())

func run() -> void:
	create_timer(450).timeout.connect(func(): printerr("KEY PROBE TIMEOUT"); quit(2))
	var profile := out.path_join("profile/APPDATA")
	if not out.begins_with("E:/godot/qa/mv33-rt01-") or not OS.get_user_data_dir().replace("\\","/").begins_with(profile + "/"):
		printerr("Expected private user data directory")
		quit(2)
		return
	var catalog := Catalog.new()
	var store := Store.new(SAVE, catalog.first_id())
	var fixture := store.defaults()
	fixture.unlocked = catalog.entries.map(func(entry): return entry.id)
	if FileAccess.file_exists(SAVE) or FileAccess.file_exists(SAVE + ".bak") or catalog.entries.size() != 10 or not store.save(fixture):
		printerr("Expected clean test-only save for direct level selection")
		quit(2)
		return
	shell = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path = SAVE
	root.add_child(shell)
	await process_frame
	check(shell.progress.unlocked == fixture.unlocked and shell.progress.completed.is_empty(), "selection fixture loaded")
	check(root.size == Vector2i(1280,900), "formal window")
	for i in catalog.entries.size():
		tag = ("L0" if i < 5 else "S0") + str(i % 5 + 1)
		var entry: Dictionary = catalog.entries[i]
		print("PROBE ", tag, " ", entry.id)
		shell.start_level(entry.id)
		level = shell.adapter.level
		rt = level.host.runtime if i >= 5 else null
		hud = level.hud if rt else level.approved_hud
		if rt:
			rt.game_feel_event.connect(func(e):
				if e.phase not in ["INTERRUPTED", "COMMITTED"]: events.append(e))
			rt.transition_started.connect(func(_r, token, generation, global):
				starts.append([token, generation, global]))
		await settle()
		levels += 1
		initial = state()
		check(shell.current_id == entry.id and shell.state == shell.State.PLAYING, "catalog entry")
		check(hud.visible and hud.footer.is_visible_in_tree(), "live footer")
		check(initial.q == (1 if rt and tag != "S02" else 0), "initial camera")
		await capture("spawn")
		await utility_keys()
		if rt:
			await spatial_matrix()
			await spatial_cases()
			check(level.host.host_issues.is_empty(), "no Host issue")
		else:
			await classic_cases(i)
		print("RESULT ", tag, " checks=", checks, " failures=", failures.size(), " rows=", rows.size())
		shell.show_main_menu()
		level = null
		hud = null
		rt = null
		await process_frame
	var report := {"checks":checks,"failures":failures,"levels":levels,"rows":rows,"frames":frames,
		"pid":OS.get_process_id(),"engine":Engine.get_version_info(),"display":DisplayServer.get_name(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"renderer":RenderingServer.get_current_rendering_method(),
		"gpu":RenderingServer.get_video_adapter_name(),"profile":OS.get_user_data_dir(),
		"save":ProjectSettings.globalize_path(SAVE),"save_sha256":FileAccess.get_sha256(SAVE),
		"save_fixture":"test-only unlocked catalog, zero initial completions","human_qa":"NOT_RUN","doubles":[]}
	FileAccess.open(out.path_join("report.json"), FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	shell.call_deferred("request_quit")

func marker_context(face: String) -> Dictionary:
	var context := {"edge":null, "quadrants":[], "gate":false}
	var accents: Dictionary = level.get_node("mechanism_accents").snapshot()
	check(accents.bound and accents.last_failure.is_empty(), "real marker layer bound")
	for mark in accents.records:
		if str(mark.face_id) != face: continue
		if mark.kind == "MOVE_EDGE":
			context.edge = mark.source_edge
			context.quadrants = mark.authored_camera_quadrants
			check(mark.camera_quadrant == rt.get_state().camera_quadrant, "current camera on edge marker")
		if mark.kind == "SHIFT_GATE": context.gate = true
	return context

func state() -> Dictionary:
	if rt:
		var data: Dictionary = rt.get_state()
		var player: Dictionary = data.player
		var key: Dictionary = StateKey.build(rt.get_level(), data)
		check(key.ok, "formal StateKey")
		return {"q":data.camera_quadrant, "world":player.location.layer, "at":str(player.location.cube_id),
			"face":str(Geometry.face_id(player.location.cube_id, player.location.face)),
			"orientation":player.orientation, "lock":str(data.mechanism_states.get(&"contact_lock","")),
			"statekey":key.key}
	return {"q":level.view.current, "world":level.mover.world, "at":str(level.mover.cell),
		"orientation":level.mover.orientation.key(), "link":level.graph.link.active}

func guidance() -> Dictionary:
	var marks := {}
	if rt:
		for marker in level.host.geometry_root.get_node("ActionMarkers").get_children():
			for label in marker.get_children():
				if label is Label3D and label.is_visible_in_tree():
					var id := str(marker.get_meta("face_id")) + "/" + str(marker.get_meta("kind"))
					marks[id] = label.text
	return {"footer":hud.footer.text, "objective":hud.objective_label.text, "heading":hud.world_label.text,
		"feedback":hud.feedback_label.text if hud.feedback_label.is_visible_in_tree() else "",
		"cue":hud._strip.text if hud._strip.is_visible_in_tree() and hud._strip.modulate.a > 0 else "",
		"markers":marks}

func capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	var file := tag + "_" + label + ".png"
	var path := out.path_join(file)
	var image := root.get_texture().get_image()
	check(image != null and image.get_size() == root.size and image.save_png(path) == OK, "viewport " + file)
	frames.append({"file":file, "sha256":FileAccess.get_sha256(path), "row":rows.size()-1 if label != "spawn" else -1,
		"state":state(), "hud":guidance(), "draw":Engine.get_frames_drawn()})

func settled() -> bool:
	if rt: return rt.is_idle() and level.host.presenter.snapshot().phase == "IDLE"
	return not level.view.busy and level.mover.phase == "idle" and (level.hints.text == "" or level.hints.alpha >= 0.99)

func settle() -> void:
	var until := Time.get_ticks_msec() + 12000
	await process_frame
	while not settled():
		if Time.get_ticks_msec() > until:
			check(false, "motion/hint completion timed out")
			return
		await process_frame
	await process_frame # allow HUD to consume the committed snapshot

func send_key(code: int) -> void:
	for pressed in [true,false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = pressed
		Input.parse_input_event(key)
		Input.flush_buffered_events()

func tap(code: int) -> void:
	send_key(code)
	await settle()

func utility_keys() -> void:
	await tap(KEY_ESCAPE)
	check(shell.state == shell.State.PAUSED and not hud.visible, "Esc pauses")
	await tap(KEY_F)
	check(state() == initial, "paused F has no effect")
	await tap(KEY_ESCAPE)
	check(shell.state == shell.State.PLAYING and hud.visible, "Esc resumes")
	var muted: bool = shell.progress.settings.muted
	await tap(KEY_M)
	check(shell.progress.settings.muted != muted, "Shell mute")
	await tap(KEY_M)
	check(shell.progress.settings.muted == muted, "Shell mute restored")
	var before := guidance()
	await tap(KEY_H)
	check((guidance().cue != before.cue) == (rt != null), "H toggles only spatial hints")
	if rt:
		check(not guidance().cue.is_empty(), "H reveals real cue")
	else:
		await tap(KEY_F)
		check(not before.footer.contains("F") and not before.footer.contains("H"), "classic has no F/H prompts")
	check(state() == initial, "utilities do not move the player")

func reset() -> void:
	await tap(KEY_R)
	check(state() == initial and guidance().feedback == "", "R restores spawn and clears refusal")

func turn(code: int) -> void:
	var before := state()
	var q := posmod(int(before.q) + (1 if code == KEY_E else -1), 4)
	if rt:
		var row := await attempt(code, 0)
		check(row.action == {"kind":9,"camera_quadrant":q}, "camera action")
		check(level.host.camera.basis.is_equal_approx(View.basis(q)), "actual camera matches committed view")
	else:
		await classic(code)
	var after := state()
	check(after.q == q and guidance().heading.contains(DIRS[q]+"向"), "Q/E matches HUD")
	check(after.at == before.at and after.world == before.world and after.orientation == before.orientation, "view alone leaves pose unchanged")

func angle(q: int) -> void:
	var delta := posmod(q - int(state().q), 4)
	for i in [0,1,2,1][delta]:
		await turn(KEY_Q if delta == 3 else KEY_E)

func attempt(code: int, expected_code := -1, target := "") -> Dictionary:
	var before := state()
	var page := guidance()
	var marker := marker_context(before.face)
	var count: int = rt.get_commit_count()
	events.clear()
	starts.clear()
	send_key(code)
	var phase: String = level.host.presenter.snapshot().phase
	await settle()
	var after := state()
	var label := OS.get_keycode_string(code)
	check(events.size() == 1, label + " one native attempt")
	if events.is_empty(): return {"action":{}, "code":-1, "semantic":"", "axis":-1}
	var event: Dictionary = events[0]
	var result: Dictionary = event.result
	var action: Dictionary = result.action
	var delta: int = rt.get_commit_count() - count
	var axis: int = action.get("face_axis", -1)
	var row := {"level":tag,"key":label,"before":before,"prompt":page,"after":after,"hud":guidance(),
		"action":action,"axis":axis,"status":result.status,"code":result.rejection_code,
		"reason":event.reason_category,"semantic":event.semantic,"connection":event.get("connection_id",""),
		"starts":starts.duplicate(true),"commits":delta,"marker":marker,"presenter_on_input":phase}
	rows.append(row)
	check(event.camera_quadrant == before.q and event.world_id == before.world, "correct event origin")
	check(result.status in [0,1], label + " no native ERROR")
	if expected_code >= 0:
		check(row.code == expected_code and row.status == (0 if expected_code == 0 else 1), label + " expected code " + str(expected_code))
	if target != "": check(after.at == target, label + " target " + target)
	if code == KEY_F: check(action == {"kind":0,"face_axis":2}, "F is fixed MOVE axis 2")
	elif code == KEY_SPACE: check(action == {"kind":1}, "Space submits Shift")
	elif code in WASD or code in ARROWS:
		var slot := WASD.find(code) if code in WASD else ARROWS.find(code)
		check(action == {"kind":0,"face_axis":AXES[before.q][slot]}, label + " TOP cardinal mapping")
	if row.status == 0:
		check(delta == 1 and starts.size() == 1 and result.next_state == rt.get_state(), "single natural commit")
		if action.kind == 0:
			check(event.semantic in ["MOVE_APPLIED_NORMAL","PERSPECTIVE_FALL_APPLIED"], "native motion")
			if row.semantic == "PERSPECTIVE_FALL_APPLIED":
				check(marker.edge == axis and before.q in marker.quadrants and phase == "FALL", "Fall matches source marker and camera")
		if action.kind == 1: check(marker.gate and after.world != before.world, "Shift at marked gate")
		if shell.state == shell.State.PLAYING: check(row.hud.feedback == "", "acceptance clears rejection")
	else:
		check(delta == 0 and starts.is_empty() and before == after and result.next_state == null, "refusal preserves StateKey without a commit")
		check(TEXT.has(row.code) and row.hud.feedback == TEXT.get(row.code), "exact visible feedback " + str(row.code))
		if row.code == 2000:
			check(event.semantic == "MOVE_REJECTED_EDGE" and row.reason == "EDGE" and phase == "EDGE", "real edge recoil")
		else:
			check(event.semantic == "ACTION_FEEDBACK" and phase != "EDGE", "non-edge refusal")
		check(row.hud.feedback == level.get_hint_presentation().feedback, "Host and rendered HUD agree")
	return row

func spatial_matrix() -> void:
	if tag in ["S02","S04"]:
		var data: Dictionary = rt.get_level()
		check(data.get("shift_gates",[]).is_empty() and not data.cubes.any(func(c): return c.layer == 1), "no Inner supports or Shift gates")
	for q in 4:
		await angle(q)
		var origin := state()
		for code in WASD + ARROWS + [KEY_F, KEY_SPACE]:
			var observed := await attempt(code)
			if observed.code == 0:
				await reset()
				await angle(q)
			check(state() == origin, "independent spawn sample " + DIRS[q])
		await capture("space_" + str(q))
	await reset()

func spatial_cases() -> void:
	match tag:
		"S01":
			await attempt(KEY_SPACE, 2010)
			await attempt(KEY_D, 0, "gate")
			check(guidance().objective.contains("Space"), "gate prompt")
			await capture("gate")
			await attempt(KEY_SPACE, 0, "inner_gate")
			check(state().world == 1 and not guidance().objective.contains("Space"), "forward cue changes after Shift")
			await capture("inner")
			await attempt(KEY_SPACE, 0, "gate")
			var back := await attempt(KEY_F, 0, "source")
			check(back.semantic == "MOVE_APPLIED_NORMAL", "F at gate only rolls back")
		"S02":
			await attempt(KEY_D, 0, "east")
			await attempt(KEY_S, 0, "corner")
			check(guidance().markers.get("corner/TOP/MOVE_EDGE") == "前进边缘", "axis 0 marker")
			await attempt(KEY_SPACE, 1400)
			await capture("corner")
			var back := await attempt(KEY_F, 0, "south")
			check(back.semantic == "MOVE_APPLIED_NORMAL", "F leaves the marked exit")
			await capture("after_f")
			await attempt(KEY_D, 0, "corner")
			await turn(KEY_E)
			await attempt(KEY_D, 2101)
			await capture("wrong_view")
			await turn(KEY_Q)
			var exit := await attempt(KEY_D, 0, "goal")
			check(back.before == exit.before and exit.marker.edge == 0, "same StateKey, opposite actions at loop exit")
			check(exit.connection == "loop_exit" and shell.state == shell.State.LEVEL_COMPLETE, "north D exit")
		"S03", "S05":
			await attempt(KEY_SPACE, 2011)
			await capture("locked")
			await attempt(KEY_D, 0, "east")
			await attempt(KEY_S, 0, "corner")
			check(state().lock == "idle" and guidance().objective.contains("重新接触"), "wrong contact")
			await capture("wrong_contact")
			await reset()
			await attempt(KEY_S, 0, "south")
			await attempt(KEY_D, 0, "corner")
			check(state().lock == "latched" and guidance().markers.get("corner/TOP/FACE_LOCK") == "已激活", "latched contact")
			await capture("latched")
			await attempt(KEY_SPACE, 2010)
			await attempt(KEY_W, 0, "east")
			await attempt(KEY_A, 0, "source")
			check(guidance().objective.contains("Space"), "source now cues Space")
			await capture("unlocked")
			await attempt(KEY_SPACE, 0, "goal" if tag == "S03" else "inner_source")
			if tag == "S03":
				check(shell.state == shell.State.LEVEL_COMPLETE, "S03 terminal, no further input")
			else:
				await attempt(KEY_SPACE, 0, "source")
				await attempt(KEY_SPACE, 0, "inner_source")
				await fork()
		"S04":
			await fork()

func fork() -> void:
	var source := str(state().at)
	for q in [0,3,2]:
		await angle(q)
		check(guidance().markers.get(source + "/TOP/MOVE_EDGE") == "F 边缘", "actual F marker at source")
		check(guidance().footer.contains("F：") == (q == 2), "fork action matches camera " + str(q))
		var hint: String = level.get_hint_presentation().hint
		check(hint.contains("按 F") if q == 2 else ("Q/E" in hint and "按 F" not in hint), "fork cue matches camera " + str(q))
		var step := await attempt(KEY_F, 0 if q == 2 else 2101)
		if q != 2:
			check(step.reason == "CAMERA_NOT_ALLOWED", "wrong camera is not Edge")
			await capture("blocked_f_" + str(q))
		else:
			check(state().at == "target_b" and step.semantic == "PERSPECTIVE_FALL_APPLIED", "south branch")
	await attempt(KEY_A, 0, "return")
	await angle(0)
	check(guidance().markers.get("return/TOP/MOVE_EDGE") == "前进边缘", "return is axis 0")
	await capture("return")
	var back := await attempt(KEY_F, 0, "target_b")
	check(back.semantic == "MOVE_APPLIED_NORMAL", "F at return sends player back down branch")
	await capture("back_again")
	await attempt(KEY_D, 0, "return")
	var returning := await attempt(KEY_D, 0, source)
	check(back.before == returning.before and returning.connection == "return_path", "same StateKey, opposite actions at return")
	await turn(KEY_E)
	await capture("fork")
	check(guidance().footer.contains("F：") and level.get_hint_presentation().hint.contains("按 F"), "east restores action after return")
	var east := await attempt(KEY_F, 0, "target_a")
	check(east.semantic == "PERSPECTIVE_FALL_APPLIED", "east branch")
	await capture("landed")

func classic(code: int) -> void:
	var before := state()
	var page := guidance()
	await tap(code)
	var after := state()
	rows.append({"level":tag, "key":OS.get_keycode_string(code), "before":before, "prompt":page, "after":after, "hud":guidance()})
	if code in WASD or code in ARROWS:
		check(after.at != before.at and level.mover.moves > 0, "classic directional input moved")
	if code == KEY_SPACE:
		check(after.world != before.world and before.at == after.at, "classic Space cue works here")

func classic_cases(i: int) -> void:
	check(guidance().cue.contains("W A S D"), "classic movement cue")
	var first := Vector2i.RIGHT if i == 2 else Vector2i.UP
	for q in 4:
		await angle(q)
		var key: int = [KEY_W,KEY_A,KEY_S,KEY_D][q] if i != 2 else [KEY_D,KEY_W,KEY_A,KEY_S][q]
		if q % 2 == 1: key = ARROWS[WASD.find(key)]
		await classic(key)
		check(level.mover.cell == level.content.spawn + first, "same first tile via " + DIRS[q])
		await reset()
	await turn(KEY_Q)
	await turn(KEY_E)
	if i in [1,3,4]:
		await classic(KEY_W)
		var before := state()
		var page := guidance()
		await tap(KEY_SPACE)
		rows.append({"level":tag,"key":"Space","before":before,"prompt":page,"after":state(),"hud":guidance()})
		check(state() == before and guidance().feedback.contains("没有落脚点"), "classic Shift refused on single-world tile")
		await capture("denied")
		await reset()
	var prefix: Array = [[KEY_W,KEY_W,KEY_W], [KEY_W,KEY_W], [KEY_D,KEY_D,KEY_D],
		[KEY_W,KEY_A], [KEY_W,KEY_W]][i]
	for code in prefix: await classic(code)
	await capture("cue")
	if i != 2:
		check(guidance().cue.contains("Space"), "first authored Shift cue")
		await classic(KEY_SPACE)
	# Stop at the first crossing or second shore. Never advance the campaign.
	match tag:
		"L01", "L04":
			for code in [KEY_W,KEY_W,KEY_D,KEY_D,KEY_D]: await classic(code)
		"L02":
			for code in [KEY_W,KEY_W,KEY_D]: await classic(code)
			check(not level.content.link_enabled and guidance().cue.contains("Space"), "second shore, no perspective requirement")
			await classic(KEY_SPACE)
			return
		"L05":
			for code in [KEY_W,KEY_D,KEY_SPACE,KEY_W,KEY_W,KEY_D,KEY_D]: await classic(code)
			check(guidance().cue.contains("Space"), "wrong world at entrance before rotating")
			await capture("entrance_world")
			await classic(KEY_SPACE)
	check(level.mover.cell == level.content.link_a and not state().link and guidance().cue.begins_with("Q / E"), "real entrance prompts view change")
	await turn(KEY_E)
	check(state().link and guidance().objective.contains("连接已成立"), "east establishes connection")
	await capture("east")
	if i == 2:
		await classic(KEY_SPACE)
		check(not state().link and guidance().cue.contains("Space"), "L03 active in Surface only")
		await classic(KEY_SPACE)
		check(state().link, "L03 link restored")
	await classic(KEY_W)
	check(level.mover.cell == level.content.link_b, "east W actually crosses")
