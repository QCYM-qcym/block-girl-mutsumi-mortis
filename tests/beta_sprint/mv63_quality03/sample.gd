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

func measure(node, cam, scale):
	var bounds := Rect2()
	var first := true
	for mesh in node.find_children("*","MeshInstance3D",true,false):
		if not mesh.is_visible_in_tree() or not mesh.mesh: continue
		for i in 8:
			var point = mesh.global_transform * mesh.get_aabb().get_endpoint(i)
			assert(not cam.is_position_behind(point))
			var px = cam.unproject_position(point)*scale
			bounds = Rect2(px,Vector2.ZERO) if first else bounds.expand(px)
			first = false
	assert(not first)
	return box(bounds)

func capture(level, world):
	var p = level.presenter
	var cam = p.camera
	var viewport = level.visual_viewport
	assert(viewport.get_camera_3d()==cam and level.visual_container.is_visible_in_tree())
	assert(level.view.busy==false and level.mover.phase=="idle" and level.mover.world==world)
	var area := root.get_visible_rect().size
	assert(level.visual_container.get_global_rect()==Rect2(Vector2.ZERO,area))
	var scale = area/Vector2(viewport.size)
	var tag = "%dx%d_%s_w%d_v%d"%[screen.x,screen.y,shell.current_id,world,level.view.current]
	var hud = level.approved_hud
	assert(hud.visible and shell.view.pause_button.is_visible_in_tree())
	var panels = {"header":box(hud._header),"pause":box(shell.view.pause_button.get_global_rect())}
	for key in ["_strip","footer","feedback_label"]:
		var control = hud.get(key)
		if control.is_visible_in_tree() and control.modulate.a>0.01 and not control.text.is_empty():
			panels[key]=box(control.get_global_rect())
	var objects = {"actor":measure(p.actor_visuals[world],cam,scale)}
	for key in ["exit","gate"]:
		if p.mechanisms[world].has(key):
			objects[key]=measure(p.mechanisms[world][key],cam,scale)
	for label in p.find_children("ConnectionEndpoint*","Label3D",true,false):
		if not label.is_visible_in_tree(): continue
		var factor = label.pixel_size*viewport.size.y/cam.size
		var center = cam.unproject_position(label.global_position)+label.offset*Vector2(1,-1)*factor
		var extent = (label.font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.font_size)+Vector2.ONE*2*label.outline_size)*factor
		objects[label.name]=box(Rect2((center-extent/2)*scale,extent*scale))
	if p.has_method("set_annotations_enabled") and p.get_node_or_null("EndpointPair"):
		for mark in p.get_node("EndpointPair")._marks:
			objects["line%d"%mark.side]=box(Rect2(mark.start*scale,Vector2.ZERO).expand(mark.tip*scale).grow(5))
	var image = root.get_texture().get_image()
	assert(image.get_size()==screen)
	var path = out.path_join(tag+".png")
	var err = image.save_png(path)
	assert(err==OK)
	rows.append({"tag":tag,"size":[screen.x,screen.y],"area":[area.x,area.y],"objects":objects,
		"panels":panels,"sha256":FileAccess.get_sha256(path),"camera":str(cam.global_transform)})
	print(tag," ",objects.keys())
	var report = {"rows":rows,"pid":OS.get_process_id(),"driver":RenderingServer.get_current_rendering_driver_name(),
		"method":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"user_dir":OS.get_user_data_dir()}
	FileAccess.open(out.path_join("shots.json"),FileAccess.WRITE).store_string(JSON.stringify(report))

func run():
	assert(out.begins_with("E:/godot/qa/mv63-quality03-"))
	assert(OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/"))
	var catalog = Catalog.new()
	var save = "user://mv63_quality03/test.json"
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
	for size in [Vector2i(900,700),Vector2i(960,720)]:
		screen = size
		root.size = size
		await frames(8)
		for index in 5:
			shell.start_level(catalog.entries[index].id)
			await frames(34)
			var level = shell.adapter.level
			for world in 2:
				if world: await tap(KEY_SPACE)
				var views := {}
				for i in 4:
					if i: await tap(KEY_E)
					capture(level,world)
					views[level.view.current]=true
				assert(views.size()==4)
			shell.show_main_menu()
			await frames(6)
	print("AUDIT_DONE")
	shell.call_deferred("request_quit")
