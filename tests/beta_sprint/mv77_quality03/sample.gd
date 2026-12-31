extends "res://tests/beta_sprint/mv67_quality03/settings.gd"

var stage := ""
var recording := false

func observe():
	if not recording: return
	var n = rows.size()
	var image = root.get_texture().get_image()
	var row = {"tag":tag,"stage":stage,"frame":n,"screen":shell.view.screen}
	if is_instance_valid(level) and level.is_inside_tree():
		var sky = level.get_node("world_atmosphere") if spatial else level._scenery
		var h = level.host if spatial else level.presenter
		var cam = h.camera
		var plane = sky._plane
		var bounds = Rect2()
		for corner in [Vector3(-0.5,-0.5,0),Vector3(-0.5,0.5,0),Vector3(0.5,0.5,0),Vector3(0.5,-0.5,0)]:
			var p = cam.unproject_position(plane.global_transform*corner)
			bounds = Rect2(p,Vector2.ZERO) if bounds==Rect2() else bounds.expand(p)
		var s = snap()
		row.merge(s)
		row.palette = sky._material.get_shader_parameter("inner_world")
		row.cover = plane.is_visible_in_tree() and bounds.encloses(cam.get_viewport().get_visible_rect())
		row.shift = not h._shift_identity.is_empty() if spatial else h.shift_active
		row.facing = plane.global_basis.z.normalized().dot(cam.global_basis.z.normalized())
	var full = n==0 or rows[-1].stage!=stage or rows[-1].get("world")!=row.get("world") or rows[-1].screen!=row.screen
	if full:
		var path = out.path_join(str(n)+".png")
		var err = image.save_png(path)
		assert(err==OK)
		row.sha = FileAccess.get_sha256(path)
	image.resize(240,180,Image.INTERPOLATE_BILINEAR)
	var err = image.save_png(out.path_join("f%d.png"%n))
	assert(err==OK)
	rows.append(row)

func perform(next,cmd,n):
	stage = next
	if cmd is int: await send(cmd)
	elif cmd is Dictionary:
		var result = level.host.runtime.request_action(cmd)
		assert(result.status==0)
	await wait_draw(n)

func reset_now():
	stage = "quick_reset"
	shell.pause_game()
	shell.reset_current()
	await wait_draw(40)
	assert(snap().idle and snap().world==0)

func leave():
	stage = "exit"
	var old = weakref(level)
	shell.show_main_menu()
	await wait_draw(12)
	assert(old.get_ref()==null and shell.adapter.level==null)
	recording=false

func enter(id):
	shell.start_level(id)
	level = shell.adapter.level
	stage="enter"
	recording=true
	await wait_draw(35)
	assert(snap().reduced==reduced and snap().world==0)

func run():
	assert(out.begins_with("E:/godot/qa/mv77-quality03-"))
	assert(OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/"))
	var catalog = Catalog.new()
	var save = "user://mv77_quality03/test.json"
	var store = Store.new(save,catalog.first_id())
	var fixture = store.defaults()
	fixture.unlocked = catalog.entries.map(func(e): return e.id)
	fixture.settings.game_feel = {"version":1,"reduced_motion":reduced,"hint_strength":1,"contrast":false,"input_hints":true}
	var saved = store.save(fixture)
	assert(saved)
	shell = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path = save
	root.add_child(shell)
	await wait_draw(8)
	root.size = Vector2i(960,720)
	await wait_draw(10)
	RenderingServer.frame_post_draw.connect(observe)
	for index in [7,9,2]:
		spatial = index>=5
		tag = ["S03","S05","L03"][[7,9,2].find(index)]
		var id = catalog.entries[index].id
		await enter(id)
		stage="settings_cancel"
		await change(true)
		stage="settings_apply"
		await change(false)
		stage="settings_restore"
		await change(false)
		await perform("camera",KEY_E,42)
		await perform("reverse",KEY_Q,42)
		await perform("turn_interrupt",KEY_E,2)
		await reset_now()
		if spatial:
			var w = Maps.witnesses(level.map_id)
			var route = w.get("solution",w.get("solution_east"))
			for i in 4: await perform("pre"+str(i),route[i],32)
			await perform("shift_interrupt",route[4],2)
			await reset_now()
			for i in 4: await perform("walk"+str(i),route[i],32)
			await perform("shift",route[4],48)
			assert(snap().world==1)
			if index==9:
				await perform("inner_camera",KEY_Q,40)
				await perform("camera_back",KEY_E,40)
				await perform("fall",route[6],70)
				await perform("goal",route[7],52)
		else:
			await perform("shift_interrupt",KEY_SPACE,2)
			await reset_now()
			await perform("shift",KEY_SPACE,55)
			await perform("back",KEY_SPACE,55)
			await reset_now()
			for i in 3: await perform("walk"+str(i),KEY_D,35)
			await perform("east",KEY_E,45)
			await perform("cross",KEY_W,40)
			await perform("south",KEY_E,45)
			for i in 2: await perform("end"+str(i),KEY_A,45)
		print(tag," result ",shell.view.screen)
		assert(shell.state==shell.State.LEVEL_COMPLETE)
		await perform("result",null,20)
		stage="replay"
		shell.reset_current()
		await wait_draw(35)
		assert(snap().world==0 and snap().idle)
		await perform("exit_motion",KEY_E,2)
		await leave()
		await enter(id)
		await leave()
		var report = {"rows":rows,"pid":OS.get_process_id(),"driver":RenderingServer.get_current_rendering_driver_name(),
			"method":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"user_dir":OS.get_user_data_dir()}
		FileAccess.open(out.path_join("shots.json"),FileAccess.WRITE).store_string(JSON.stringify(report))
	RenderingServer.frame_post_draw.disconnect(observe)
	print("AUDIT_DONE")
	shell.call_deferred("request_quit")
