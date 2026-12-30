extends "res://tests/beta_sprint/mv42_quality03/hints.gd"

func run() -> void:
	out = OS.get_environment("MV45_QUALITY03")
	create_timer(200).timeout.connect(func(): printerr("KEY PROBE TIMEOUT"); quit(2))
	var profile := out.path_join("profile/APPDATA")
	if not out.begins_with("E:/godot/qa/mv45-quality03-") or not OS.get_user_data_dir().replace("\\","/").begins_with(profile + "/"):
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
	await audit(catalog, store)
	var report := {"checks":checks,"failures":failures,"levels":levels,"rows":rows,"frames":frames,
		"pid":OS.get_process_id(),"engine":Engine.get_version_info(),"display":DisplayServer.get_name(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"renderer":RenderingServer.get_current_rendering_method(),
		"gpu":RenderingServer.get_video_adapter_name(),"profile":OS.get_user_data_dir(),
		"save":ProjectSettings.globalize_path(SAVE),"save_sha256":FileAccess.get_sha256(SAVE),
		"save_fixture":"test-only unlocked catalog, zero initial completions","human_qa":"NOT_RUN","doubles":[]}
	FileAccess.open(out.path_join("report.json"), FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	shell.call_deferred("request_quit")

const CLASSIC := "切换时，脚下的位置不变。"
const SPATIAL := "沿原路往返，朝下的面也会复原。"

func observe(step: String, show: bool, second: bool, rejection := false) -> void:
	await ticks(5)
	var clue := SPATIAL if spatial else CLASSIC
	var text: String = hud._strip.text
	var feedback: String = hud.feedback_label.text
	var visible: bool = hud._strip.is_visible_in_tree() and hud._strip.modulate.a > 0.01 and not text.is_empty()
	var raw: String = level.get_hint_presentation().hint if spatial else level.hints.text
	var mode: int = shell.game_feel.options.hint_strength
	check(shell.state == shell.State.PLAYING and hud.visible,step+" HUD")
	check(visible == show,step+" visibility")
	check(text.begins_with(raw),step+" first cue")
	check(text.count("\n") == int(second) and text.count(clue) == int(second),step+" exactly expected second line")
	check(("\n"+clue) in text if second else not text.contains(clue),step+" current clue")
	check(hud.feedback_label.visible == rejection and (not feedback.is_empty()) == rejection,step+" rejection")
	check(hud.footer.visible == shell.game_feel.options.input_hints,step+" controls")
	if spatial:
		check(("H：" in hud.footer.text) == (mode > 0),step+" H availability")
	if second:
		check(mode == 2 and hud._strip.get_line_count() == hud._strip.get_visible_line_count(),step+" fits")
	rows.append({"level":tag,"step":step,"mode":mode,"visible":visible,"cue":text,"feedback":feedback,
		"footer":hud.footer.visible,"H":level.host._hint_visible if spatial else false})
	print("MV45 ",tag," ",step," ",text.replace("\n"," / ")," feedback=",feedback)

func controls(enabled: bool) -> void:
	send_key(KEY_ESCAPE)
	await ticks(4)
	shell.view.buttons.settings.pressed.emit()
	await ticks(4)
	shell.game_feel.extra_controls.input_hints.button_pressed = enabled
	ui.buttons.apply.pressed.emit()
	await ticks(5)
	check(shell.store.load_save().settings.game_feel.input_hints == enabled,"saved input hints")
	send_key(KEY_ESCAPE)
	await ticks(6)

func audit(catalog, store) -> void:
	ui = shell.game_feel.ui
	for index in [0,7]:
		spatial = index == 7
		tag = catalog.entries[index].id
		shell.start_level(tag)
		await bind_current()
		await settings(2,false)
		if spatial: send_key(KEY_H)
		for code in ([KEY_D,KEY_S] if spatial else [KEY_W,KEY_W,KEY_W]):
			send_key(code)
			await ticks(42)
		await observe("strong",true,true)
		await shot("strong")
		await settings(0,true)
		await observe("cancel minimum",true,true)
		await settings(1,false)
		await observe("context",true,false)
		await settings(2,false)
		await observe("restore",true,true)
		send_key(KEY_H)
		await observe("H",not spatial,not spatial)
		if spatial: send_key(KEY_H)
		await controls(false)
		await observe("footer off",spatial,spatial)
		await controls(true)
		await observe("footer on",true,true)
		await settings(0,false)
		send_key(KEY_H)
		await observe("minimum H",false,false)
		await shot("minimum")
		await settings(2,false)
		if spatial and not level.host._hint_visible: send_key(KEY_H)
		await observe("raised",true,true)
		if spatial:
			var count: int = level.host.runtime.get_commit_count()
			send_key(KEY_SPACE)
			await observe("refused shift",true,false,true)
			check(level.host.runtime.get_commit_count() == count,"refusal did not commit")
			await shot("refusal")
		else:
			send_key(KEY_S)
			await ticks(40)
			await observe("left gap",false,false)
			await shot("away")
		send_key(KEY_R)
		await ticks(28)
		await observe("reset",true,false)
		if spatial: check(level.host.runtime.get_state().player.location.cube_id == &"source","reset source")
		else: check(level.mover.moves == 0,"reset moves")
		shell.show_main_menu()
		await ticks(5)
		levels += 1
	check(store.load_save().completed.is_empty(),"no completion")
