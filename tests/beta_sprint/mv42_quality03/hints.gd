extends "res://tests/beta_sprint/mv34_inter001/motion.gd"

func run() -> void:
	out = OS.get_environment("MV42_QUALITY03")
	create_timer(200).timeout.connect(func(): printerr("KEY PROBE TIMEOUT"); quit(2))
	var profile := out.path_join("profile/APPDATA")
	if not out.begins_with("E:/godot/qa/mv42-quality03-") or not OS.get_user_data_dir().replace("\\","/").begins_with(profile + "/"):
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

func ticks(count: int) -> void:
	for i in count: await process_frame

var spatial := false
var hud
var ui
var latched := false

func inspect_hint(label: String, strength: int, classic_cue := "W A S D") -> void:
	await ticks(20)
	var text: String = hud._strip.text
	var shown: bool = hud._strip.is_visible_in_tree() and hud._strip.modulate.a > 0.01
	var expected: bool = strength > 0 and (latched if spatial else not classic_cue.is_empty())
	var page: Dictionary = level.get_hint_presentation() if spatial else hud._options
	check(shell.state == shell.State.PLAYING and hud.visible and hud.footer.visible, label + " foreground")
	check(not hud.objective_label.text.is_empty(), label + " objective retained")
	check(page.hint_strength == strength and shell.game_feel.options.hint_strength == strength, label + " strength routed")
	check(shown == expected, label + " strip visibility")
	if spatial:
		check(level.host._hint_visible == latched and page.hint_visible == expected, label + " H state")
		check(text == page.hint and hud.objective_label.text == page.objective, label + " current text")
		check(("H：" in hud.footer.text) == (strength > 0), label + " H advertised only when available")
	else:
		check(level.hints.text == classic_cue and (text.begins_with(classic_cue) if classic_cue != "" else text == ""), label + " classic cue")
	rows.append({"tag":tag, "step":label, "mode":strength, "H":latched, "shown":shown,
		"text":text, "alpha":hud._strip.modulate.a, "objective":hud.objective_label.text,
		"footer":hud.footer.text,"world":hud.world_label.text})

func settings(target: int, cancel: bool) -> void:
	var old: int = shell.game_feel.options.hint_strength
	var before := FileAccess.get_sha256(SAVE)
	send_key(KEY_ESCAPE)
	await ticks(4)
	check(shell.state == shell.State.PAUSED and not hud.visible, "pause hides HUD")
	shell.view.buttons.settings.pressed.emit()
	await ticks(5)
	var slider = ui.sliders.hint_strength
	check(shell.settings_open and ui.settings_open and int(slider.value) == old, "open saved strength")
	slider.grab_focus()
	for i in abs(target-old):
		send_key(KEY_RIGHT if target > old else KEY_LEFT)
		await ticks(5)
	check(int(slider.value) == target and ui._slider_rows.hint_strength.amount.text == ["最少","情境","加强"][target], "slider and readout")
	check(shell.game_feel.options.hint_strength == target and not hud.visible, "paused preview")
	check(FileAccess.get_sha256(SAVE) == before, "preview keeps save")
	if cancel: send_key(KEY_ESCAPE)
	else: ui.buttons.apply.pressed.emit()
	await ticks(6)
	var final: int = old if cancel else target
	check(not shell.settings_open and not ui.settings_open and shell.state == shell.State.PAUSED, "returns to pause")
	check(shell.game_feel.options.hint_strength == final and int(shell.store.load_save().settings.game_feel.hint_strength) == final, "route and disk agree")
	if cancel: check(FileAccess.get_sha256(SAVE) == before,"cancel bytes")
	send_key(KEY_ESCAPE)
	await ticks(5)

func bind_current() -> void:
	level = shell.adapter.level
	hud = level.hud if spatial else level.approved_hud
	latched = false
	await ticks(10)

func audit(catalog, store) -> void:
	ui = shell.game_feel.ui
	for index in [0,7]:
		spatial = index == 7
		shell.start_level(catalog.entries[index].id)
		await bind_current()
		var saved: int = shell.game_feel.options.hint_strength
		for strength in [0,1,2]:
			tag = shell.current_id + "_" + str(strength)
			await inspect_hint("before",saved)
			await settings(strength,false)
			await inspect_hint("apply",strength)
			if spatial and latched:
				send_key(KEY_H)
				latched = false
				await inspect_hint("H off",strength)
			send_key(KEY_H)
			latched = spatial and strength > 0
			await inspect_hint("H",strength)
			await shot("spawn")
			if spatial:
				for code in [KEY_S,KEY_D,KEY_W]:
					send_key(code)
					await ticks(42)
				await inspect_hint("activated and moved",strength)
				check("已激活" in hud._strip.text and level.host.runtime.get_state().player.location.cube_id == &"east","activation recalled away from pad")
			else:
				for i in 3:
					send_key(KEY_W)
					await ticks(40)
				await inspect_hint("gap",strength,"Space")
			await settings((strength+1)%3,true)
			await inspect_hint("cancel",strength,"Space")
			if spatial: check("已激活" in hud._strip.text,"cancel preserves activated hint")
			await shot("cancel")
			send_key(KEY_R)
			await ticks(20)
			await inspect_hint("reset",strength)
			if spatial:
				check("已激活" not in hud._strip.text and level.host.runtime.get_state().player.location.cube_id == &"source","reset clears activation")
			saved = strength
		shell.show_main_menu()
		await ticks(6)
		shell.continue_game()
		await bind_current()
		await inspect_hint("reentry",saved)
		shell.show_main_menu()
		await ticks(6)
		levels += 1
	check(store.load_save().completed.is_empty(),"no campaign wins")
