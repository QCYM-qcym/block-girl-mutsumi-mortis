extends SceneTree

const Goal = preload("res://foundation/rules/goal_evaluator.gd")
var shell
var out := OS.get_environment("MV39_OUT")
var checks := 0
var failures := []
var frames := {}
var rows := []
var baseline := {}
var progress := ""
var save := ""

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("FAIL: ", label)

func wait_frames(n := 6) -> void:
	for i in n: await process_frame

func click(control: Control) -> void:
	check(control.is_visible_in_tree() and not control.disabled, "enabled " + control.name)
	var point := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	Input.parse_input_event(motion)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
	await wait_frames()

func tap(code: int) -> void:
	for down in [true,false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = down
		Input.parse_input_event(key)
		await process_frame
	await wait_frames(2)

func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var path := out.path_join(label + ".png")
	check(root.get_texture().get_image().save_png(path) == OK, label + " viewport")
	frames[label] = FileAccess.get_sha256(path)

func hashes() -> Dictionary:
	var result := {}
	for path in [save,save + ".bak"]:
		if FileAccess.file_exists(path): result[path] = FileAccess.get_sha256(path)
	return result

func unchanged(label: String) -> void:
	check(hashes() == baseline and JSON.stringify(shell.progress) == progress and not shell.dirty, label + " campaign unchanged")

func step(lab, key: int, count: int, cube: String, cue: String) -> void:
	await tap(key)
	var rt = lab.runtime
	check(not rt.is_idle(), cube + " pending")
	for i in 240:
		if rt.is_idle() and lab.presenter.snapshot().phase == "IDLE": break
		await process_frame
	await wait_frames(10)
	var state: Dictionary = rt.get_state()
	var goal: Dictionary = Goal.is_goal(rt.get_level(),state)
	var guide = lab.status.get_parent().get_node("LabGuide")
	check(rt.is_idle() and lab.presenter.snapshot().phase == "IDLE" and rt.get_commit_count() == count, cube + " settled exactly once")
	check(str(state.player.location.cube_id) == cube and goal.ok and goal.is_goal == (count == 2), cube + " actual Goal")
	check(guide.is_visible_in_tree() and cue in guide.text, cube + " guide")
	check(shell.view.screen == "playing" and lab.host_issues.is_empty(), cube + " healthy experiment")
	rows.append({"map":lab.map_letter, "cube":state.player.location.cube_id, "goal":goal.is_goal, "commits":rt.get_commit_count(), "guide":guide.text, "state":state})
	await shot(lab.map_letter + "_" + cube)

func visit(letter: String) -> void:
	check(shell.view.screen == "main" and shell.game_feel.lab_entry.visible, "main shortcut")
	await click(shell.game_feel.lab_entry)
	var lab = shell.adapter.level
	if not shell.game_feel.lab_active or not is_instance_valid(lab):
		check(false,"lab unavailable")
		return
	var row = lab.status.get_parent().find_children("*","HBoxContainer",false,false)[0]
	if letter == "b": await click(row.get_child(1))
	var rt = lab.runtime
	check(lab.map_letter == letter and rt.is_loaded() and lab.host_issues.is_empty(), letter + " actual map")
	var start: Dictionary = rt.get_state()
	check(start.player.location.cube_id == &"source" and not Goal.is_goal(rt.get_level(), start).is_goal, "non-goal spawn")
	check("F" in lab.status.get_parent().get_node("LabGuide").text, "edge cue")
	await shot(letter + "_edge")
	await step(lab, KEY_F, 1, "target", "翻滚")
	await step(lab, KEY_D, 2, "exit", "已抵达")
	unchanged(letter + " goal")
	await tap(KEY_ESCAPE)
	check(shell.view.screen == "pause" and rt.is_paused() and not row.is_visible_in_tree(), "paused")
	await click(shell.view.buttons.settings)
	var ui = shell.game_feel.ui
	check(shell.settings_open and ui.settings_open and rt.is_paused(), "settings modal")
	var before: bool = ui.buttons.reduced_motion.button_pressed
	await click(ui.buttons.reduced_motion)
	check(ui.buttons.reduced_motion.button_pressed != before, "draft changed")
	await shot(letter + "_settings")
	await click(ui.buttons.cancel)
	check(not shell.settings_open and not ui.settings_open and shell.view.screen == "pause" and rt.is_paused(), "cancel keeps pause")
	unchanged(letter + " cancel")
	await click(shell.view.buttons.main)
	check(shell.view.screen == "main" and not shell.game_feel.lab_active and shell.adapter.level == null and not shell.view.buttons.continue.disabled, "menu restored")
	unchanged(letter + " menu")
	await shot(letter + "_menu")

func run() -> void:
	if not out.begins_with("E:/godot/qa/mv39-quality03-") or not OS.get_user_data_dir().replace("\\","/").begins_with(out + "/profile/APPDATA/"):
		quit(2)
		return
	shell = load("res://game/shell/game_feel_shell.tscn").instantiate()
	save = ProjectSettings.globalize_path(shell.save_path)
	if not save.replace("\\","/").begins_with(out + "/profile/APPDATA/") or not hashes().is_empty():
		quit(2)
		return
	root.add_child(shell)
	await wait_frames(20)
	await click(shell.view.buttons.new)
	check(shell.current_id == "mutsumi_l01" and shell.progress.has_progress, "real campaign save")
	await tap(KEY_ESCAPE)
	await click(shell.view.buttons.main)
	baseline = hashes()
	progress = JSON.stringify(shell.progress)
	check(baseline.has(save) and baseline.has(save + ".bak"), "primary and backup present")
	for letter in ["a","b"]:
		await visit(letter)
		if not failures.is_empty(): break
	var report := {"checks":checks,"failures":failures,"baseline":baseline,"progress":shell.progress,"frames":frames,"rows":rows,
		"pid":OS.get_process_id(),"display":DisplayServer.get_name(),"method":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name()}
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	shell.call_deferred("request_quit")
