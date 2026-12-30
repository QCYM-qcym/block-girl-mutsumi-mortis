extends "res://tests/beta_sprint/mv48_art05/audit.gd"
## Use real elapsed time between post-draw callbacks. Never count image readback.
var shell
var rows := []

func bounds(level, spatial: bool) -> Array:
	var hud = level.hud if spatial else level.approved_hud
	var result := []
	assert(hud.visible)
	for key in ["title_label","world_label","objective_label","_strip","footer","feedback_label"]:
		var item: Label = hud.get(key)
		if not item.is_visible_in_tree() or item.modulate.a <= 0.01 or item.text.is_empty(): continue
		var r := item.get_global_rect()
		result.append({"name":key,"text":item.text,"box":[r.position.x,r.position.y,r.end.x,r.end.y],
			"lines":item.get_line_count(),"visible_lines":item.get_visible_line_count(),
			"font_px":item.get_theme_font_size("font_size")})
	if spatial:
		var layout = level.get_node("marker_layout")
		var cam: Camera3D = level.host.camera
		for marker in level.host.geometry_root.get_node("ActionMarkers").get_children():
			for item in marker.get_children():
				if not item is Label3D or not item.is_visible_in_tree() or item.text.is_empty(): continue
				if item.billboard != BaseMaterial3D.BILLBOARD_ENABLED: continue
				var factor: Vector2 = layout._pixel_scale(item,cam)
				var r: Rect2 = layout._label_rect(item,cam,item.offset,factor)
				result.append({"name":"marker/"+layout._sort_key(item),"text":item.text,
					"box":[r.position.x,r.position.y,r.end.x,r.end.y],"font_px":item.font_size*factor.y})
	return result

func shot(tag):
	var level = shell.adapter.level
	var spatial: bool = level.has_method("get_hint_presentation")
	for i in 40: await RenderingServer.frame_post_draw
	var intervals := PackedInt64Array()
	var last := Time.get_ticks_usec()
	for i in 90:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		intervals.append(now-last)
		last = now
	var image := root.get_texture().get_image()
	assert(image.get_size() == Vector2i(1280,900))
	var path := out.path_join(tag+".png")
	var err := image.save_png(path)
	assert(err == OK)
	var state: String = JSON.stringify(level.host.runtime.get_state()) if spatial else str([level.mover.cell,level.view.current,level.mover.orientation.key()])
	var hud := bounds(level,spatial)
	rows.append({"tag":tag,"level":shell.current_id,"world":level.get_presentation_world(),"state":state,
		"sha256":FileAccess.get_sha256(path),"labels":hud,"us":Array(intervals)})
	print("MV61 ",tag," ",hud.size()," labels")
	var report := {"rows":rows,"pid":OS.get_process_id(),"driver":RenderingServer.get_current_rendering_driver_name(),
		"method":RenderingServer.get_current_rendering_method(),"gpu":RenderingServer.get_video_adapter_name(),
		"display":DisplayServer.get_name(),"user_dir":OS.get_user_data_dir()}
	FileAccess.open(out.path_join("shots.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))

func run():
	assert(out.begins_with("E:/godot/qa/mv61-quality03-"))
	assert(OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/"))
	var catalog = Catalog.new()
	var save := "user://mv61_quality03/profile.json"
	var store = Store.new(save,catalog.first_id())
	var fixture = store.defaults()
	fixture.unlocked = catalog.entries.map(func(e): return e.id)
	assert(not FileAccess.file_exists(save) and catalog.entries.size() == 10)
	var saved = store.save(fixture)
	assert(saved)
	shell = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path = save
	root.add_child(shell)
	await process_frame
	root.size = Vector2i(1280,900)
	for index in [9,5,3,0,1,2,4,6,7,8]:
		var tag := ("S" if index >= 5 else "L") + "%02d" % (index%5+1)
		shell.start_level(catalog.entries[index].id)
		await process_frame
		assert(shell.current_id == catalog.entries[index].id)
		await shot(tag)
		var level = shell.adapter.level
		if index in [5,9]:
			var host = level.host
			var paths = Maps.witnesses(level.map_id)
			var steps = paths.solution if index == 5 else paths.solution_east
			for i in range(steps.size()-1):
				var result = host.runtime.request_action(steps[i])
				assert(result.status == 0)
				var deadline := Time.get_ticks_msec()+10000
				while not host.runtime.is_idle() or host.presenter.snapshot().phase != "IDLE" or not host._camera_motion.is_empty():
					assert(Time.get_ticks_msec()<deadline)
					await process_frame
				assert(host.runtime.get_state() == result.next_state)
				if i+1 in [2,5,7]: await shot(tag+"_step"+str(i+1))
		elif index == 3:
			for code in [KEY_W,KEY_A,KEY_SPACE]:
				for down in [true,false]:
					var event := InputEventKey.new()
					event.pressed = down
					event.physical_keycode = code
					event.keycode = code
					Input.parse_input_event(event)
					await process_frame
				await create_timer(0.8).timeout
			assert(level.get_presentation_world() == 1)
			await shot(tag+"_inner")
		shell.show_main_menu()
		for i in 5: await process_frame
	print("AUDIT_DONE")
	shell.call_deferred("request_quit")
