extends "res://tests/beta_sprint/mv66_quality03/sample.gd"

func sweep(level,stage):
	if level.map_id!=&"perspective_fork_lab" or stage!=0: return
	var host = level.host
	var layout = level.get_node("marker_layout")
	var start = host.runtime.get_state()
	for turn in 4:
		var key := InputEventKey.new()
		key.keycode = KEY_E
		key.physical_keycode = KEY_E
		key.pressed = true
		Input.parse_input_event(key)
		await process_frame
		var release = key.duplicate()
		release.pressed = false
		Input.parse_input_event(release)
		var moving := 0
		for i in 32:
			await RenderingServer.frame_post_draw
			if not host._camera_motion.is_empty(): moving += 1
			var lines := []
			for line in layout._leaders.segments:
				lines.append([line[0].x,line[0].y,line[1].x,line[1].y])
			var image = root.get_texture().get_image()
			var hash_ctx = HashingContext.new()
			hash_ctx.start(HashingContext.HASH_SHA256)
			hash_ctx.update(image.get_data())
			rows.append({"camera":str(host.camera.global_transform),"lines":lines,"sha":hash_ctx.finish().hex_encode()})
		assert(moving>2)
		await frames(24)
	assert(start==host.runtime.get_state())
	var report = {"rows":rows,"pid":OS.get_process_id(),"driver":RenderingServer.get_current_rendering_driver_name(),
		"method":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"user_dir":OS.get_user_data_dir()}
	FileAccess.open(out.path_join("shots.json"),FileAccess.WRITE).store_string(JSON.stringify(report))

func run():
	assert(out.begins_with("E:/godot/qa/mv66-quality03-"))
	assert(OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/"))
	var catalog = Catalog.new()
	var save = "user://mv66_quality03/motion.json"
	var store = Store.new(save,catalog.first_id())
	var fixture = store.defaults()
	fixture.unlocked = catalog.entries.map(func(e): return e.id)
	var saved = store.save(fixture)
	assert(saved)
	shell = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path = save
	root.add_child(shell)
	await frames(5)
	root.size = Vector2i(900,700)
	await frames(8)
	shell.start_level(catalog.entries[8].id)
	await frames(45)
	await sweep(shell.adapter.level,0)
	assert(rows.size()==128)
	print("AUDIT_DONE")
	shell.call_deferred("request_quit")
