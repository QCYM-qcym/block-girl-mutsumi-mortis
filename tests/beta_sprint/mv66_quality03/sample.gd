extends "res://tests/beta_sprint/mv48_art05/audit.gd"

var shell
var rows := []
var screen: Vector2i

func frames(count):
	for i in count: await RenderingServer.frame_post_draw

func tap(code):
	for down in [true,false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = down
		Input.parse_input_event(key)
		await process_frame
	await frames(56)

func box(r: Rect2):
	return [r.position.x,r.position.y,r.end.x,r.end.y]

func capture(level, stage):
	var host = level.host
	var cam = host.camera
	var layout = level.get_node("marker_layout")
	var state = host.runtime.get_state()
	assert(cam.is_current() and host.runtime.is_idle() and host.presenter.snapshot().phase=="IDLE")
	assert(host._camera_motion.is_empty() and cam.get_viewport().get_visible_rect().size==Vector2(screen))
	var tag = "S%02d_step%d_q%d"%[Maps.ids().find(level.map_id)+1,stage,state.camera_quadrant]
	var hud = level.hud
	assert(hud.visible and shell.view.pause_button.is_visible_in_tree())
	# Cross-check the committed HUD against settled face badges, even when
	# the upper badge is partly hidden behind the light blocker.
	var page = level.get_hint_presentation()
	if level.map_id in [&"orientation_loop_lab", &"face_lock_lab", &"rubik_spatial_puzzle_01"]:
		var pose = host.project_pose(state.player)
		assert(pose.ok)
		var upper := 0
		var lower := 0
		for badge in host.actor.get_node("LocalFaceMarks").get_children():
			var dot: float = (-badge.global_basis.z.normalized()).dot(pose.support_normal)
			if dot > 0.999: upper = int(badge.get_meta("local_face")) + 1
			if dot < -0.999: lower = int(badge.get_meta("local_face")) + 1
		assert(upper > 0 and lower > 0 and page.upper_face == upper and page.contact_face == lower)
		assert(hud.world_label.text.contains("朝上  %d" % upper) and hud.world_label.text.ends_with("朝下  %d" % lower))
	else:
		assert(page.upper_face == 0 and not hud.world_label.text.contains("朝上"))
	var panels = {"header":box(hud._header),"pause":box(shell.view.pause_button.get_global_rect())}
	for key in ["_strip","footer","feedback_label"]:
		var control = hud.get(key)
		if control.is_visible_in_tree() and control.modulate.a>0.01 and not control.text.is_empty():
			panels[key]=box(control.get_global_rect())
	var objects = {"actor":box(layout._actor_bounds(host.actor,cam))}
	for block in host.geometry_root.get_children():
		if block is MeshInstance3D and block.is_visible_in_tree():
			objects["cube/"+str(block.get_meta("cube_id"))]=box(layout._mesh_bounds(block,cam))
	var labels = {}
	for marker in host.geometry_root.get_node("ActionMarkers").get_children():
		for item in marker.get_children():
			if not item is Label3D or not item.is_visible_in_tree() or item.text.is_empty(): continue
			if item.billboard != BaseMaterial3D.BILLBOARD_ENABLED: continue
			var key = layout._sort_key(item)
			assert(not labels.has(key))
			labels[key]=box(layout._label_rect(item,cam,item.offset,layout._pixel_scale(item,cam)))
	var lines = []
	if is_instance_valid(layout._leaders):
		for line in layout._leaders.segments:
			lines.append([line[0].x,line[0].y,line[1].x,line[1].y])
	var image = root.get_texture().get_image()
	assert(image.get_size()==screen)
	var path = out.path_join(tag+".png")
	assert(not FileAccess.file_exists(path))
	var err = image.save_png(path)
	assert(err==OK)
	rows.append({"tag":tag,"labels":labels,"lines":lines,"objects":objects,"state":state,
		"panels":panels,"sha256":FileAccess.get_sha256(path),"camera":str(cam.global_transform)})
	print(tag," ",objects.keys()," ",labels.keys())
	var report = {"rows":rows,"pid":OS.get_process_id(),"driver":RenderingServer.get_current_rendering_driver_name(),
		"method":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"user_dir":OS.get_user_data_dir()}
	FileAccess.open(out.path_join("shots.json"),FileAccess.WRITE).store_string(JSON.stringify(report))

func sweep(level,stage):
	var before = level.host.runtime.get_state()
	for i in 4:
		capture(level,stage)
		await tap(KEY_E)
	assert(before==level.host.runtime.get_state())

func benchmark(catalog):
	root.size = Vector2i(1920,1080)
	await frames(10)
	shell.start_level(catalog.entries[9].id)
	await frames(285)
	var level = shell.adapter.level
	var layout = level.get_node("marker_layout")
	var state = level.host.runtime.get_state()
	var intervals := []
	var last := Time.get_ticks_usec()
	for i in 900:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		intervals.append(now-last)
		last = now
	var batches := []
	for batch in 60:
		await RenderingServer.frame_post_draw
		last = Time.get_ticks_usec()
		for j in 50: layout.layout_markers()
		batches.append((Time.get_ticks_usec()-last)/50.0)
	assert(level.host.runtime.get_state()==state)
	var report = {"state":state,"intervals":intervals,"layout_us":batches,"pid":OS.get_process_id(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"display":DisplayServer.get_name(),
		"method":RenderingServer.get_current_rendering_method(),"user_dir":OS.get_user_data_dir()}
	FileAccess.open(out.path_join("shots.json"),FileAccess.WRITE).store_string(JSON.stringify(report))

func run():
	assert(out.begins_with("E:/godot/qa/mv66-quality03-"))
	assert(OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/"))
	var catalog = Catalog.new()
	var save = "user://mv66_quality03/test.json"
	var store = Store.new(save,catalog.first_id())
	var fixture = store.defaults()
	fixture.unlocked = catalog.entries.map(func(e): return e.id)
	assert(not FileAccess.file_exists(save))
	var saved = store.save(fixture)
	assert(saved)
	shell = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path = save
	root.add_child(shell)
	await frames(5)
	if OS.get_environment("MV66_MODE")=="bench":
		await benchmark(catalog)
		print("AUDIT_DONE")
		shell.call_deferred("request_quit")
		return
	screen = Vector2i(900,700)
	root.size = screen
	await frames(8)
	for index in range(5,10):
		shell.start_level(catalog.entries[index].id)
		await frames(45)
		var level = shell.adapter.level
		assert(level.map_id==Maps.ids()[index-5])
		var routes = Maps.witnesses(level.map_id)
		var steps = routes.get("solution",routes.get("solution_a",routes.get("solution_east")))
		await sweep(level,0)
		for i in range(steps.size()-1):
			var result = level.host.runtime.request_action(steps[i])
			assert(result.status==0)
			await frames(70)
			assert(level.host.runtime.get_state()==result.next_state)
			if steps[i].kind!=9: await sweep(level,i+1)
		if index==9:
			shell.pause_game()
			await frames(10)
			assert(not level.get_node("marker_layout")._leaders.visible)
			shell.resume_game()
			await frames(15)
			capture(level,90)
			screen = Vector2i(1280,900)
			root.size = screen
			await frames(20)
			capture(level,91)
			level.reset_level()
			await frames(50)
			capture(level,92)
		shell.show_main_menu()
		await frames(6)
	print("AUDIT_DONE")
	shell.call_deferred("request_quit")
