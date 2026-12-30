extends "res://tests/beta_sprint/mv33_rt01/keys.gd"

func run() -> void:
	create_timer(950).timeout.connect(func(): printerr("KEY PROBE TIMEOUT"); quit(2))
	var profile := out.path_join("profile/APPDATA")
	if not out.begins_with("E:/godot/qa/mv45-space009-") or not OS.get_user_data_dir().replace("\\","/").begins_with(profile + "/"):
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
		await set_strength(2, "initial")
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
	var report := {"layouts":layouts,"transitions":transitions,"settings_inputs":settings_inputs,"production_hud":true,"checks":checks,"failures":failures,"levels":levels,"rows":rows,"frames":frames,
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
	check(text.length() <= 18 and not page.objective.contains(text) and not page.cue.get_slice("\n",0).contains(text) and not book[id].hint.contains(text), "brief and distinct")
	for k in data[id].when:
		var missing := ctx.duplicate()
		missing.erase(k)
		check(lookup(id,missing,2,true).is_empty(), "missing context")
	hits += 1
	print("MATCH ", id, " ", label)
	await super.capture(label)
	frames.back().context = ctx
	frames.back().candidate = text
	await compare_real_strengths(label, text)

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

# Read-only production HUD and geometry measurements. Never writes HUD text or layout.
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
		"alpha":cue.modulate.a,"hud_visible":hud.visible,"text_fits":cue.get_visible_line_count() >= cue.get_line_count(),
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
	var record := {"file":file,"sha256":FileAccess.get_sha256(path),"state":state(),"production_hud":true}
	frames.append(record)
	return record


var transitions: Array = []
var settings_inputs: Array = []
var active_trace: Dictionary = {}

func trace_frames(count: int) -> void:
	for frame in count:
		await RenderingServer.frame_post_draw
		if not active_trace.is_empty():
			var value := layout_metrics()
			active_trace.samples.append({"draw":Engine.get_frames_drawn(),"shell_state":shell.state,
				"settings_open":shell.settings_open,"strength":shell.game_feel.options.hint_strength,
				"camera_size":value.camera_size,"camera_position":value.camera_position,
				"cue":value.cue,"text":value.text,"alpha":value.alpha,"hud_visible":value.hud_visible,
				"actor":value.actor,"actor_aabb_risk":value.actor_aabb_risk,
				"support_risks":value.support_aabb_risks.size()})

func ui_key(code: int) -> void:
	settings_inputs.append({"level":tag,"key":OS.get_keycode_string(code),"settings_open":shell.settings_open,
		"shell_state":shell.state,"draw":Engine.get_frames_drawn()})
	send_key(code)
	await trace_frames(2)

func require_ui(ok: bool, label: String) -> void:
	check(ok,label)
	if not ok:
		FileAccess.open(out.path_join("ui_failure.json"),FileAccess.WRITE).store_string(JSON.stringify({
			"tag":tag,"label":label,"inputs":settings_inputs,"transitions":transitions,"trace":active_trace},"\t"))
		quit(2)
		assert(ok,label)

func set_strength(value: int, context: String) -> void:
	active_trace = {"level":tag,"context":context,"kind":"settings","target":value,
		"size":[root.size.x,root.size.y],"samples":[]}
	await trace_frames(1)
	require_ui(shell.state == shell.State.PLAYING, "settings start from playing")
	await ui_key(KEY_ESCAPE)
	require_ui(shell.state == shell.State.PAUSED, "native pause before settings")
	shell.view.buttons.settings.grab_focus()
	await trace_frames(1)
	await ui_key(KEY_ENTER)
	require_ui(shell.settings_open and shell.game_feel.ui.settings_open, "native settings panel opened")
	var slider: Slider = shell.game_feel.ui.sliders.hint_strength
	slider.grab_focus()
	await trace_frames(1)
	await ui_key(KEY_HOME)
	for step in value: await ui_key(KEY_RIGHT)
	require_ui(int(slider.value) == value and shell.game_feel.options.hint_strength == value, "real slider preview strength")
	shell.game_feel.ui.buttons.apply.grab_focus()
	await trace_frames(1)
	await ui_key(KEY_ENTER)
	require_ui(not shell.settings_open and shell.progress.settings.game_feel.hint_strength == value, "real settings apply saved")
	await ui_key(KEY_ESCAPE)
	await trace_frames(12)
	require_ui(shell.state == shell.State.PLAYING and shell.game_feel.options.hint_strength == value, "resumed with selected strength")
	transitions.append(active_trace)
	active_trace = {}

func h_cycle(label: String, strength: int, extra: String) -> Dictionary:
	var before := state()
	var shown := layout_metrics()
	active_trace = {"level":tag,"context":label,"kind":"H_hide","target":strength,
		"size":[root.size.x,root.size.y],"samples":[]}
	await trace_frames(1)
	await ui_key(KEY_H)
	await trace_frames(12)
	var hidden := layout_metrics()
	check(not level.host._hint_visible and hidden.alpha == 0.0, "H hides native cue")
	check(not hidden.text.contains(extra), "H removes extra text while hidden")
	hidden.frame = await snap_layout(label + "_strength%d_H_hidden" % strength)
	transitions.append(active_trace)
	active_trace = {"level":tag,"context":label,"kind":"H_show","target":strength,
		"size":[root.size.x,root.size.y],"samples":[]}
	await trace_frames(1)
	await ui_key(KEY_H)
	await trace_frames(12)
	var restored := layout_metrics()
	check(level.host._hint_visible and restored.alpha > 0.99 and restored.text == shown.text, "H restores selected real cue")
	restored.frame = await snap_layout(label + "_strength%d_H_restored" % strength)
	transitions.append(active_trace)
	active_trace = {}
	check(state() == before, "H cycle preserves authoritative gameplay state")
	return {"strength":strength,"shown":shown,"hidden":hidden,"restored":restored}

func compare_real_strengths(label: String, extra: String) -> void:
	var before := state()
	check(hud._strip.text.contains(extra) and hud._strip.modulate.a > 0.99, "production extra genuinely visible at trigger")
	for size in SIZES:
		# Start at strength 1 before resize so each size's safe-area cache begins equally.
		await set_strength(1, label + "_before_resize")
		root.size = size
		await trace_frames(12)
		var original := layout_metrics()
		var key := "%s_%dx%d" % [label,size.x,size.y]
		check(not original.text.contains(extra) and original.alpha > 0.99, "real strength 1 original only")
		original.frame = await snap_layout(key + "_strength1")
		var cycles: Array = []
		if rt and size == SIZES[0]: cycles.append(await h_cycle(key, 1, extra))
		var first_h := {}
		if rt and size == SIZES[0]:
			first_h = await first_enhanced_h(key, extra)
		else:
			await set_strength(2, key + "_enable_extra")
		var enhanced := layout_metrics()
		check(enhanced.text == original.text + "\n" + extra and enhanced.alpha > 0.99, "real strength 2 preserves original and appends exact candidate")
		enhanced.frame = await snap_layout(key + "_strength2")
		if rt and size == SIZES[0]: cycles.append(await h_cycle(key, 2, extra))
		await set_strength(1, key + "_remove_extra")
		var reverted := layout_metrics()
		check(reverted.text == original.text and reverted.alpha > 0.99, "real strength 1 restores original")
		layouts.append({"level":tag,"trigger":label,"size":[size.x,size.y],"extra":extra,
			"state":before,"original":original,"enhanced":enhanced,"reverted":reverted,"h_cycles":cycles,"first_h":first_h})
	check(state() == before, "settings and resize preserve authoritative gameplay state")
	root.size = Vector2i(1280,900)
	await set_strength(2, label + "_restore_route")
	await settle()


func first_enhanced_h(label: String, extra: String) -> Dictionary:
	var before := state()
	var original: String = hud._strip.text
	active_trace = {"level":tag,"context":label,"kind":"H_hide_before_settings","target":1,
		"size":[root.size.x,root.size.y],"samples":[]}
	await trace_frames(1)
	await ui_key(KEY_H)
	await trace_frames(12)
	check(not level.host._hint_visible and hud._strip.modulate.a == 0.0, "hide before first enhanced H")
	transitions.append(active_trace)
	active_trace = {}
	await set_strength(2, label + "_enable_while_H_hidden")
	var hidden := layout_metrics()
	check(hidden.alpha == 0.0 and not hidden.text.contains(extra), "enhanced setting respects H hidden")
	hidden.frame = await snap_layout(label + "_strength2_before_first_H")
	active_trace = {"level":tag,"context":label,"kind":"H_first_enhanced","target":2,
		"size":[root.size.x,root.size.y],"samples":[]}
	await trace_frames(1)
	await ui_key(KEY_H)
	await trace_frames(12)
	var shown := layout_metrics()
	check(shown.text == original + "\n" + extra and shown.alpha > 0.99, "first H reveals both real lines")
	check(is_equal_approx(shown.camera_size, hidden.camera_size), "first H keeps board scale")
	check(state() == before, "first H and settings preserve gameplay state")
	transitions.append(active_trace)
	active_trace = {}
	return {"hidden":hidden,"shown":shown}
