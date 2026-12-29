extends "res://tests/beta_sprint/mv34_inter001/motion.gd"
## Reuse the merged fixture, input, movement samples, captures and checks.

func run() -> void:
	out = OS.get_environment("MV35_INTER001")
	create_timer(200).timeout.connect(func(): printerr("KEY PROBE TIMEOUT"); quit(2))
	var profile := out.path_join("profile/APPDATA")
	if not out.begins_with("E:/godot/qa/mv35-inter001-") or not OS.get_user_data_dir().replace("\\","/").begins_with(profile + "/"):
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

func audit(catalog, store) -> void:
	shell.open_settings()
	shell.game_feel.ui.buttons.reduced_motion.button_pressed = true
	shell.save_settings()
	await process_frame
	check(store.load_save().settings.game_feel.reduced_motion, "saved reduced motion")
	for index in [5,9]:
		levels += 1
		for width in [1280,960]:
			tag = "on_S0%d_%d" % [index-4,width]
			shell.start_level(catalog.entries[index].id)
			level = shell.adapter.level
			rt = level.host.runtime
			root.size = Vector2i(width,720)
			for j in 10: await RenderingServer.frame_post_draw
			check(root.size == Vector2i(width,720) and level.host._reduced_motion, "actual size and mode")
			for key in ([KEY_D] if index == 5 else [KEY_S,KEY_D,KEY_W,KEY_A]):
				await sample(key,OS.get_keycode_string(key))
			await crossing(0)
			await crossing(1)
			shell.show_main_menu()
			rt = null
			level = null
			for j in 5: await process_frame

func crossing(source: int) -> void:
	var action := "forward" if source == 0 else "reverse"
	var cam: Camera3D = level.host.camera
	var sky = level.get_node("world_atmosphere")
	var phase: float = sky._phase
	var initial_count: int = rt.get_commit_count()
	var reference := {}
	var commit := -1
	for tick in 27:
		if tick == 1: send_key(KEY_SPACE)
		await RenderingServer.frame_post_draw
		var world: int = rt.get_state().player.location.layer
		if world != source and commit < 0: commit = tick
		var hud = level.hud
		var page: Dictionary = level.get_hint_presentation()
		var labels := []
		for label in level.host.geometry_root.find_children("*","Label3D",true,false):
			if label.is_visible_in_tree(): labels.append([label.text,str(label.offset),label.pixel_size])
		var pose := [cam.transform,cam.size,labels,hud.world_label.text,hud.objective_label.text]
		if not reference.has(world): reference[world] = pose
		check(reference[world] == pose,"stable camera, markers and HUD within world at " + str(tick))
		check(hud.world_layer == world and hud.world_label.text.begins_with(level.get_world_label()) and hud.objective_label.text == page.objective,"live HUD")
		check(sky._phase == phase and sky._world == world,"frozen sky and committed palette")
		check(sky._plane.scale.y >= cam.size and sky._plane.scale.x >= cam.size * root.size.x / root.size.y,"sky dimensions")
		var area := cam.get_viewport().get_visible_rect()
		var visible := 0
		var finished := []
		for block in level.host.geometry_root.get_children() + [level.host.actor]:
			if not block.is_visible_in_tree() or (block != level.host.actor and not block is MeshInstance3D): continue
			visible += 1
			if block.has_meta("road_finish_09"): finished.append(str(block.get_meta("cube_id")))
			var box := AABB(Vector3.ONE * -0.5,Vector3.ONE) if block == level.host.actor else (block as MeshInstance3D).get_aabb()
			for corner in 8:
				check(area.has_point(cam.unproject_position(block.global_transform * box.get_endpoint(corner))),"actor and board in frame")
		check(visible > 1 and not labels.is_empty(),"visible supports and marker text")
		rows.append({"case":tag+"_"+action,"tick":tick,"world":world,"hud":hud.world_label.text,"objective":hud.objective_label.text,"size":cam.size,"position":cam.position,"labels":labels,"finished":finished,"visible":visible,"draw":Engine.get_frames_drawn()})
		shot(action+"_%02d" % tick)
	check(commit > 1 and commit < 12 and rt.is_idle() and rt.get_commit_count() == initial_count+1 and rt.get_state().player.location.layer == 1-source,"single native commit and destination")
