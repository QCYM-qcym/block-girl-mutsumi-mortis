extends "res://tests/beta_sprint/mv43_design13/check.gd"

const Extra = preload("res://game/shell/visual_02/extra_hint.gd")

func run() -> void:
	check(Extra.describe(null, false, 0, "Space") == "", "no level")
	create_timer(450).timeout.connect(func(): printerr("KEY PROBE TIMEOUT"); quit(2))
	var profile := out.path_join("profile/APPDATA")
	if not out.begins_with("E:/godot/qa/mv44-design13-") or not OS.get_user_data_dir().replace("\\","/").begins_with(profile + "/"):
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
		var options: Dictionary = shell.game_feel.options.duplicate()
		options.hint_strength = 2
		shell.game_feel._route_options(options)
		await settle()
		if rt: await tap(KEY_H)
		await capture("spawn")
		if rt:
			await reset()
			if not level.host._hint_visible: await tap(KEY_H)
			await spatial_cases()
			check(level.host.host_issues.is_empty(), "no Host issue")
		else:
			await classic_cases(i)
		print("RESULT ", tag, " checks=", checks, " failures=", failures.size(), " rows=", rows.size())
		check(hits >= 1, "at least one sampled match")
		hits = 0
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



func capture(label: String) -> void:
	var count := frames.size()
	await super.capture(label)
	var spatial: bool = level.has_method("get_hint_presentation")
	var world := int(level.get_presentation_world())
	var cue: String = level.get_hint_presentation().hint if spatial else level.hints.text
	var before := state()
	var actual := Extra.describe(level, spatial, world, cue)
	check(actual == Extra.describe(level, spatial, world, cue), "repeatable")
	check(Extra.describe(level, spatial, -1, cue).is_empty(), "no world")
	check(Extra.describe(level, spatial, world, "").is_empty(), "no cue")
	check(state() == before, "unchanged gameplay snapshot")
	var page := guidance()
	if page.cue.is_empty() or not page.feedback.is_empty(): return
	var expected: String = frames.back().candidate if frames.size() > count else ""
	check(actual == expected, "mv43 parity " + label)
	if not expected.is_empty():
		check(page.cue.ends_with("\n"+expected) and page.cue.count(expected)==1,"HUD renders one matching clue")
		check(hud._strip.get_visible_line_count() == hud._strip.get_line_count(),"hint fits")
		frames.back().helper = actual
		if spatial or data[str(level.content.level_id)].when.has("world"):
			check(Extra.describe(level, spatial, 1 - world, cue).is_empty(), "wrong world")
