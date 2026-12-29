extends "res://tests/beta_sprint/mv33_rt01/keys.gd"

func run() -> void:
	create_timer(450).timeout.connect(func(): printerr("KEY PROBE TIMEOUT"); quit(2))
	var profile := out.path_join("profile/APPDATA")
	if not out.begins_with("E:/godot/qa/mv44-space009-") or not OS.get_user_data_dir().replace("\\","/").begins_with(profile + "/"):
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
	var report := {"layouts":layouts,"simulation_only":true,"checks":checks,"failures":failures,"levels":levels,"rows":rows,"frames":frames,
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
	check(text.length() <= 18 and not page.objective.contains(text) and not page.cue.contains(text) and not book[id].hint.contains(text), "brief and distinct")
	for k in data[id].when:
		var missing := ctx.duplicate()
		missing.erase(k)
		check(lookup(id,missing,2,true).is_empty(), "missing context")
	hits += 1
	print("MATCH ", id, " ", label)
	await super.capture(label)
	frames.back().context = ctx
	frames.back().candidate = text
	await simulate_layout(label, text)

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

# Instance-only mock: native Label + native layout, no production source modifications.
var layouts: Array = []
const SIZES := [Vector2i(900,700), Vector2i(960,720), Vector2i(1280,720)]

func rect_data(rect: Rect2) -> Array:
	return [rect.position.x, rect.position.y, rect.size.x, rect.size.y]

func mesh_rect(mesh: MeshInstance3D, camera: Camera3D) -> Rect2:
	var rect := Rect2()
	for corner in 8:
		var pixel := camera.unproject_position(mesh.global_transform * mesh.get_aabb().get_endpoint(corner))
		rect = Rect2(pixel, Vector2.ZERO) if corner == 0 else rect.expand(pixel)
	return rect

func layout_metrics() -> Dictionary:
	var cue: Label = hud._strip
	var cue_rect := cue.get_global_rect()
	var viewport := Rect2(Vector2.ZERO, Vector2(root.size))
	var footer: Rect2 = hud.footer.get_global_rect()
	var scene = level.host if rt else level.presenter
	var camera: Camera3D = scene.camera
	var supports: Array[MeshInstance3D] = []
	if rt:
		for block in scene.geometry_root.get_children():
			if block is MeshInstance3D and block.has_meta("cube_id"):
				supports.append(block)
	else:
		for asset in scene.assets:
			if asset.walkable:
				for mesh in asset.node.find_children("*", "MeshInstance3D", true, false):
					supports.append(mesh)
	var risks: Array = []
	var minimum_gap := INF
	var support_count := 0
	for mesh in supports:
		if not mesh.is_visible_in_tree() or mesh.mesh == null: continue
		support_count += 1
		var rect := mesh_rect(mesh,camera)
		minimum_gap = minf(minimum_gap, cue_rect.position.y - rect.end.y)
		if rect.intersects(cue_rect):
			risks.append({"node":str(level.get_path_to(mesh)),"rect":rect_data(rect)})
	var actor := Rect2()
	var first := true
	for mesh in scene.actor.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree() or mesh.mesh == null: continue
		var rect := mesh_rect(mesh,camera)
		actor = rect if first else actor.merge(rect)
		first = false
	check(not first and support_count > 0, "measured actual actor and supports")
	return {"text":cue.text,"cue":rect_data(cue_rect),"footer":rect_data(footer),
		"line_count":cue.get_line_count(),"visible_line_count":cue.get_visible_line_count(),
		"minimum_height":cue.get_combined_minimum_size().y,"font_size":cue.get_theme_font_size("font_size"),
		"alpha":cue.modulate.a,"text_fits":cue.get_visible_line_count() >= cue.get_line_count(),
		"viewport_fits":viewport.encloses(cue_rect) and viewport.encloses(footer),
		"footer_overlap":cue_rect.intersects(footer),"footer_gap":footer.position.y-cue_rect.end.y,
		"header_overlap":cue_rect.intersects(hud._header),"supports":support_count,
		"support_aabb_risks":risks,"minimum_support_vertical_gap":minimum_gap,
		"actor":rect_data(actor),"actor_aabb_risk":actor.intersects(cue_rect),
		"camera_size":camera.size,"camera_position":str(camera.position),
		"camera_viewport":str(camera.get_viewport().get_visible_rect().size)}

func snap_layout(name: String) -> Dictionary:
	await RenderingServer.frame_post_draw
	var file := tag + "_" + name + ".png"
	var path := out.path_join(file)
	var image := root.get_texture().get_image()
	check(image != null and image.get_size() == root.size and image.save_png(path) == OK, "layout viewport " + file)
	var record := {"file":file,"sha256":FileAccess.get_sha256(path),"state":state(),"simulation_only":true}
	frames.append(record)
	return record

func simulate_layout(label: String, extra: String) -> void:
	var original: String = hud._strip.text
	var before := state()
	check(not original.is_empty() and hud._strip.modulate.a > 0.99, "original cue genuinely visible")
	for size in SIZES:
		root.size = size
		hud._strip.text = original
		hud._layout()
		for frame in 12: await process_frame
		var baseline := layout_metrics()
		var key := "%s_%dx%d" % [label,size.x,size.y]
		baseline.frame = await snap_layout(key + "_original")
		hud._strip.text = original + "\n" + extra
		hud._layout()
		for frame in 12: await process_frame
		check(hud._strip.text == original + "\n" + extra and hud._strip.modulate.a > 0.99, "mock survives native sync and remains visible")
		var mock := layout_metrics()
		mock.frame = await snap_layout(key + "_APPEND_SIMULATION")
		layouts.append({"level":tag,"trigger":label,"size":[size.x,size.y],"extra":extra,
			"state":before,"original":baseline,"append_simulation":mock})
		hud._strip.text = original
		hud._layout()
	check(state() == before, "layout simulation preserves authoritative gameplay state")
	root.size = Vector2i(1280,900)
	hud._layout()
	for frame in 12: await process_frame
