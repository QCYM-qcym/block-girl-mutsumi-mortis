extends "res://tests/beta_sprint/mv48_art05/audit.gd"
var shell
var level
var spatial: bool
var reduced := OS.get_environment("MV67")=="reduced"
var rows := []
var tag: String

func wait_draw(n):
	for i in n: await RenderingServer.frame_post_draw

func send(code):
	for down in [true,false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = down
		Input.parse_input_event(key)
		await process_frame

func snap():
	var h = level.host if spatial else level.presenter
	var cam = h.camera
	var state = h.runtime.get_state() if spatial else {}
	var sky = level.get_node("world_atmosphere") if spatial else level._scenery
	var echo = level.get_node("landing_echo") if spatial else null
	var strength := {"character":0.0,"other":0.0}
	if not spatial and h.shift_active:
		for row in h.materials:
			var mat = row.mesh.get_surface_override_material(row.surface)
			if mat is ShaderMaterial:
				var power = mat.get_shader_parameter("intensity")
				var k = "character" if row.slot=="character" else "other"
				if power!=null: strength[k]=maxf(strength[k],power)
	return {"strength":strength,"phase":h.presenter.snapshot().phase if spatial else level.mover.phase,"q":state.camera_quadrant if spatial else level.view.current,
		"world":state.player.location.layer if spatial else level.mover.world,
		"location":str(state.player.location.cube_id) if spatial else str(level.mover.cell),
		"orientation":str(state.player.orientation) if spatial else level.mover.orientation.key(),
		"camera":str(cam.global_transform,cam.size),"pose":str(h.actor.global_transform),
		"scale":h.actor.scale.x,"sky":sky._phase,"reduced":h._reduced_motion,
		"echo":spatial and is_instance_valid(echo._ring) and echo._ring.visible,
		"idle":(h.runtime.is_idle() and h.presenter.snapshot().phase=="IDLE" and h._camera_motion.is_empty() and h._shift_identity.is_empty()) if spatial else (not level.view.busy and level.mover.phase=="idle" and not h.shift_active)}

func picture(name):
	var path = out.path_join(tag+"_"+name+".png")
	var image = root.get_texture().get_image()
	assert(image.get_size()==Vector2i(960,720))
	var err = image.save_png(path)
	assert(err==OK)
	return FileAccess.get_sha256(path)

func probe(name,action=null,pause=false):
	var before = snap()
	var samples := []
	var pics := {}
	var paused := []
	if action is int:
		await send(action)
	elif action is Dictionary:
		var result = level.host.runtime.request_action(action)
		assert(result.status==0)
	for frame in 62:
		await RenderingServer.frame_post_draw
		var s = snap()
		samples.append(s)
		if frame in [2,12,40,60] or (s.echo and not pics.has("echo")):
			var suffix = str(frame) if frame in [2,12,40,60] else "echo"
			pics[suffix]=picture(name+"_"+suffix)
		if pause and frame==(40 if name=="fall" else 2):
			shell.pause_game()
			assert(shell.state==shell.State.PAUSED)
			await wait_draw(4)
			for j in 25:
				await RenderingServer.frame_post_draw
				paused.append(snap())
			pics.pause=picture(name+"_pause")
			shell.resume_game()
			assert(shell.state==shell.State.PLAYING)
	var after = snap()
	print(tag," ",name," ",after.idle," ",after.world," ",after.q," ",after.reduced)
	rows.append({"tag":tag,"name":name,"before":before,"samples":samples,"paused":paused,"pics":pics})
	var report = {"rows":rows,"pid":OS.get_process_id(),"driver":RenderingServer.get_current_rendering_driver_name(),
		"method":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"user_dir":OS.get_user_data_dir()}
	FileAccess.open(out.path_join("shots.json"),FileAccess.WRITE).store_string(JSON.stringify(report))

func run():
	assert(out.begins_with("E:/godot/qa/mv67-quality03-"))
	assert(OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/"))
	var catalog = Catalog.new()
	var save = "user://mv67_quality03/test.json"
	var store = Store.new(save,catalog.first_id())
	var fixture = store.defaults()
	fixture.unlocked = catalog.entries.map(func(e): return e.id)
	fixture.settings.game_feel = {"version":1,"reduced_motion":reduced,"hint_strength":1,"contrast":false,"input_hints":true}
	assert(not FileAccess.file_exists(save))
	var saved = store.save(fixture)
	assert(saved)
	shell = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path = save
	root.add_child(shell)
	await wait_draw(5)
	root.size = Vector2i(960,720)
	await wait_draw(10)
	assert(shell.game_feel.options.reduced_motion==reduced)
	for index in 10:
		spatial = index>=5
		tag = ("S" if spatial else "L")+"%02d"%(index%5+1)
		shell.start_level(catalog.entries[index].id)
		await wait_draw(90)
		level = shell.adapter.level
		await probe("idle")
		await probe("turn",KEY_E,true)
		await send(KEY_Q)
		await wait_draw(50)
		if spatial:
			var routes = Maps.witnesses(level.map_id)
			var actions = routes.get("solution",routes.get("solution_a",routes.get("solution_east")))
			for j in range(actions.size()-1):
				var action = actions[j]
				var kind = "shift" if action.kind==1 else "fall" if action.kind==0 and action.face_axis==2 and index>=8 and j>=actions.size()-2 else "step"+str(j)
				await probe(kind,action,kind in ["shift","fall"])
		else:
			await probe("shift",KEY_SPACE,true)
		shell.show_main_menu()
		await wait_draw(8)
	print("AUDIT_DONE")
	shell.call_deferred("request_quit")
