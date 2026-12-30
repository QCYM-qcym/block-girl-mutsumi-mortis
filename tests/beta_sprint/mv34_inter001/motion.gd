extends SceneTree
## Derived from mv33_rt01/keys.gd. Real settings controls and in-engine key events.
const Catalog = preload("res://game/shell/level_catalog.gd")
const Store = preload("res://game/shell/save_store.gd")
const SAVE := "user://mv34_inter001/keys.json"
var out := OS.get_environment("MV34_INTER001")
var shell
var level
var rt
var tag := ""
var checks := 0
var failures: Array[String] = []
var rows: Array = []
var frames: Array = []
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
	if not out.begins_with("E:/godot/qa/mv34-inter001-") or not OS.get_user_data_dir().replace("\\","/").begins_with(profile + "/"):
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

func send_key(code: int) -> void:
	for pressed in [true,false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = pressed
		Input.parse_input_event(key)
		Input.flush_buffered_events()

func shot(label: String) -> void:
	var file := tag + "_" + label + ".png"
	var path := out.path_join(file)
	check(root.get_texture().get_image().save_png(path) == OK, file)
	frames.append({"file":file, "sha256":FileAccess.get_sha256(path)})

func audit(catalog, store) -> void:
	for reduced in [false,true]:
		tag = "on" if reduced else "off"
		shell.open_settings()
		var ui = shell.game_feel.ui
		ui.buttons.reduced_motion.button_pressed = reduced
		shell.save_settings()
		for i in 8: await RenderingServer.frame_post_draw
		check(not shell.settings_open and store.load_save().settings.game_feel.reduced_motion == reduced, "setting persisted")
		shell.open_settings()
		ui.buttons.reduced_motion.button_pressed = not reduced
		check(shell.game_feel.options.reduced_motion != reduced, "preview routed")
		shell.cancel_settings()
		for i in 8: await RenderingServer.frame_post_draw
		var backdrop = shell.view.backdrop
		var initial: Dictionary = backdrop.debug_state()
		for i in 18: await RenderingServer.frame_post_draw
		var moved: bool = initial.pose != backdrop.debug_state().pose
		check(initial.rendering and moved != reduced and initial.reduced_motion == reduced, "menu pose and cancel")
		rows.append({"mode":tag,"menu_moved":moved})
		shot("menu")
		for i in catalog.entries.size():
			tag = ("on_" if reduced else "off_") + ("L0" if i < 5 else "S0") + str(i % 5 + 1)
			shell.start_level(catalog.entries[i].id)
			level = shell.adapter.level
			rt = level.host.runtime if i >= 5 else null
			for j in 8: await RenderingServer.frame_post_draw
			var sky = level.get_node("world_atmosphere") if rt else level._scenery
			var phase: float = sky._phase
			for j in 10: await RenderingServer.frame_post_draw
			check((sky._phase == phase) == reduced, "ambient clock")
			rows.append({"tag":tag,"phase_delta":sky._phase-phase})
			if reduced: levels += 1
			if i < 5:
				await sample(KEY_SPACE, "shift")
				await sample(KEY_E, "turn")
			elif i == 5 or i == 9:
				for key in ([KEY_D] if i == 5 else [KEY_S,KEY_D,KEY_W,KEY_A]):
					await sample(key,OS.get_keycode_string(key))
				await sample(KEY_SPACE,"shift")
				check(rt.get_state().player.location.layer == 1,"shift committed")
				await sample(KEY_SPACE,"reverse")
				check(rt.get_state().player.location.layer == 0, "reversed shift")
				level.reset_level()
				for j in 3: await RenderingServer.frame_post_draw
				check(rt.is_idle() and rt.get_state().player.location.layer == 0, "reset after reverse")
			elif i == 8:
				await sample(KEY_E,"turn")
				await sample(KEY_F,"fall")
				check(str(rt.get_state().player.location.cube_id) == "target_b","fall destination")
			shell.show_main_menu()
			level = null
			rt = null
			for j in 4: await process_frame

func sample(key: int, action: String) -> void:
	var cam: Camera3D = level.host.camera if rt else level.presenter.camera
	var actor: Node3D = level.host.actor if rt else level.presenter.actor
	var sky = level.get_node("world_atmosphere") if rt else level._scenery
	var first := cam.basis
	var samples := []
	var previous := cam.size
	var peak := 0.0
	var active := 0
	var ring := 0
	var blend := 0
	var max_intensity := 0.0
	var min_scale := 1.0
	var last_camera := 0
	var prev_transform := cam.transform
	send_key(key)
	for tick in range(1, 76):
		await RenderingServer.frame_post_draw
		var angle := rad_to_deg(first.get_rotation_quaternion().angle_to(cam.basis.get_rotation_quaternion()))
		var halo: bool = rt != null and level.get_node("landing_echo").snapshot().active
		var busy: bool = not rt.is_idle() if rt else (level.view.busy or level.presenter.shift_active)
		var palette: float = sky._material.get_shader_parameter("inner_world")
		if rt and action in ["shift","reverse"]:
			check(level.hud.world_layer == rt.get_state().player.location.layer, "committed HUD world " + tag + action + str(tick))
			check(sky._plane.scale.y >= cam.size and sky._plane.scale.x >= cam.size * root.size.x / root.size.y, "backdrop covers frame " + tag + action + str(tick))
			if tag.begins_with("on") and not busy and not samples.is_empty() and not samples.back()[4]:
				check(is_equal_approx(previous,cam.size), "no post-commit zoom in reduced motion")
		if not rt and level.presenter.shift_active:
			var row: Dictionary = level.presenter.materials[0]
			var material: ShaderMaterial = row.mesh.get_surface_override_material(row.surface)
			max_intensity = maxf(max_intensity,float(material.get_shader_parameter("intensity")))
		if busy: active += 1
		if halo: ring += 1
		if palette > 0.001 and palette < 0.999: blend += 1
		min_scale = minf(min_scale,actor.scale.x)
		if not is_equal_approx(previous,cam.size) or not prev_transform.is_equal_approx(cam.transform): last_camera = tick
		peak = maxf(peak,absf(cam.size/previous-1.0))
		previous = cam.size
		prev_transform = cam.transform
		samples.append([tick,cam.size,angle,halo,busy,palette,actor.scale.x,cam.position])
		if action in ["shift","reverse"] and rt and tick in ([7,8,9] if tag.begins_with("on") else [19,20,21]):
			shot(action + str(tick))
		if tag.get_slice("_",1) in ["L01","S01","S04","S05"] and action in ["shift","fall","turn"] and (tick in [6,15,43] or (halo and ring == 1)):
			shot(action + str(tick))
		if tick >= 44 and not busy and not halo: break
	check(active > 0 and not samples.back()[4],"active then settled " + action)
	if action == "turn": check(samples.back()[2] > 89.0, "native turn")
	if action == "shift" and not rt: check(level.mover.world == 1, "classic shift")
	if action == "shift" and not rt:
		check(max_intensity == 0.0 if tag.begins_with("on") else max_intensity > 0.9, "chapter one motion preference " + tag)
	if action == "fall": check((ring == 0) == tag.begins_with("on"), "landing echo")
	rows.append({"tag":tag,"action":action,"busy_frames":active,"halo_frames":ring,"palette_blend_frames":blend,"peak_intensity":max_intensity,"min_scale":min_scale,"last_camera_frame":last_camera,"peak_size_fraction":peak,"samples":samples})
