extends "res://tests/beta_sprint/mv33_rt01/keys.gd"

func run() -> void:
	create_timer(450).timeout.connect(func(): printerr("KEY PROBE TIMEOUT"); quit(2))
	var profile := out.path_join("profile/APPDATA")
	if not out.begins_with("E:/godot/qa/mv43-design13-") or not OS.get_user_data_dir().replace("\\","/").begins_with(profile + "/"):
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


var hits := 0
var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/beta_sprint/mv43_design13/extra_zh.json").trim_prefix("\ufeff"))
var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/levels/mutsumi/spatial_chapter/guidance/guide_zh.json"))

func lookup(id: String, context: Dictionary, strength: int, visible: bool) -> String:
	if strength != 2 or not visible or not data.has(id): return ""
	var rule: Dictionary = data[id]
	for k in rule.when:
		if context.get(k) != rule.when[k]: return ""
	return rule.text

func capture(label: String) -> void:
	var id := str(level.map_id if rt else level.content.level_id)
	check(shell.current_id == ("spatial_" if rt else "") + id, "catalog mapping")
	check(book.has(id) and data.size() == 10 and data.has(id), "guide coverage")
	if rt and label != "spawn" and not level.host._hint_visible: await tap(KEY_H)
	var snap := state()
	var ctx := {"world":snap.world}
	if rt:
		ctx.merge({"cube":snap.at,"lock":snap.lock})
	else:
		ctx.merge({"cue":level.hints.text,"entrance":level.content.link_enabled and level.mover.cell == level.content.link_a,"active":snap.link})
	var page := guidance()
	if not page.feedback.is_empty(): return
	var text := lookup(id,ctx,shell.game_feel.options.hint_strength,not page.cue.is_empty())
	check(lookup(id,ctx,0,true) == "" and lookup(id,ctx,1,true) == "" and lookup(id,ctx,2,false) == "", "visibility")
	if label == "spawn": check(text.is_empty(), "no spawn spoiler")
	if text.is_empty(): return
	check(text.length() <= 18 and not page.objective.contains(text) and not page.cue.trim_suffix("\n"+text).contains(text) and not book[id].hint.contains(text), "brief and distinct")
	for k in data[id].when:
		var missing := ctx.duplicate()
		missing.erase(k)
		check(lookup(id,missing,2,true).is_empty(), "missing context")
	hits += 1
	print("MATCH ", id, " ", label)
	await super.capture(label)
	frames.back().context = ctx
	frames.back().candidate = text

func classic(code: int) -> void:
	await super.classic(code)
	if tag == "L02" and level.mover.world == 1 and level.hints.text == "Space":
		await capture("shore_" + str(rows.size()))
	if tag == "L04" and level.mover.cell == level.content.link_a and not level.graph.link.active:
		await capture("pair_" + str(rows.size()))

func attempt(code: int, expected_code := -1, target := "") -> Dictionary:
	var row := await super.attempt(code, expected_code, target)
	if tag == "S02" and target == "corner":
		await capture("arrive_" + str(rows.size()))
	return row
