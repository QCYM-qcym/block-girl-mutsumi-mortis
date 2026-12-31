extends "res://tests/beta_sprint/mv48_art05/audit.gd"
var shell
var level
var tag: String
var rows := []
var reduced := OS.get_environment("MV68")=="reduced"

func frames(count):
	for i in count: await RenderingServer.frame_post_draw

func sample(label, photo=false):
	var host = level.host
	var cam = host.camera
	var fit = level.get_node("chapter_framing")
	var runtime = host.runtime
	var state = runtime.get_state()
	var window = root.get_visible_rect().size
	var margin = 9999.0
	var hud = level.hud
	var boxes = [level.get_node("marker_layout")._actor_bounds(host.actor,cam)]
	for block in host.geometry_root.get_children():
		if block is MeshInstance3D and block.is_visible_in_tree():
			boxes.append(level.get_node("marker_layout")._mesh_bounds(block,cam))
	for r in boxes:
		margin = minf(margin,minf(r.position.x,window.x-r.end.x))
		if hud.visible:
			margin = minf(margin,minf(r.position.y-hud._header.end.y,hud.footer.get_global_rect().position.y-r.end.y))
	var key = tag+"_"+str(label)
	var sha := ""
	if photo:
		var image = root.get_texture().get_image()
		var path = out.path_join(key+".png")
		var err = image.save_png(path)
		assert(err==OK)
		sha = FileAccess.get_sha256(path)
	var pos = cam.unproject_position(host.actor.global_position)
	rows.append({"key":key,"mode":shell.state,"complete":level._completed,"paused":host.paused,
		"disabled":not fit.can_process(),"age":fit._release_age,"old":fit._release.size(),
		"world":state.player.location.layer,"q":state.camera_quadrant,"cell":str(state.player.location.cube_id),
		"size":cam.size,"cam":str(cam.global_transform),"xy":[pos.x,pos.y],"margin":margin,"sha":sha,
		"hud":hud.visible,"shift":not host._shift_identity.is_empty(),"commits":runtime.get_commit_count()})

func route(short=false):
	var paths = Maps.witnesses(level.map_id)
	var actions = paths.get("solution",paths.get("solution_a",paths.get("solution_east")))
	for i in actions.size():
		var result = level.host.runtime.request_action(actions[i])
		assert(result.status==0)
		if i==actions.size()-1:
			for j in 65:
				await RenderingServer.frame_post_draw
				sample("end"+str(j),level.map_id==&"face_lock_lab" and j in [4,8,18,20,25,32,42,64])
				if short and level._completed:
					await frames(3)
					return
		else:
			if i==0:
				await frames(3)
				shell.pause_game()
				await frames(3)
				sample("pause")
				await frames(10)
				sample("pause2")
				shell.resume_game()
			if actions[i].kind==1:
				for k in 70:
					await RenderingServer.frame_post_draw
					sample("shift"+str(k))
			else: await frames(70)
			assert(level.host.runtime.get_state()==result.next_state)
			sample("step"+str(i))
	assert(shell.state==shell.State.LEVEL_COMPLETE)

func run():
	assert(out.begins_with("E:/godot/qa/mv68-quality03-"))
	assert(OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/"))
	var catalog = Catalog.new()
	var save = "user://mv68_quality03/test.json"
	var store = Store.new(save,catalog.first_id())
	var fixture = store.defaults()
	fixture.unlocked = catalog.entries.map(func(e): return e.id)
	fixture.settings.game_feel = {"version":1,"reduced_motion":reduced,"hint_strength":1,"contrast":false,"input_hints":true}
	var saved = store.save(fixture)
	assert(saved)
	shell = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path = save
	root.add_child(shell)
	await frames(5)
	if OS.get_environment("ANGLES")=="1":
		root.size = Vector2i(900,700)
		await frames(12)
		for q in 4:
			tag="q"+str(q)
			shell.start_level(catalog.entries[7].id)
			await frames(30)
			level=shell.adapter.level
			if level.host.runtime.get_state().camera_quadrant!=q:
				var change = level.host.runtime.request_action({"kind":9,"camera_quadrant":q})
				assert(change.status==0)
				await frames(40)
			assert(level.host.runtime.get_state().camera_quadrant==q)
			await route()
			shell.show_main_menu()
			await frames(8)
		save_report()
		print("AUDIT_DONE")
		shell.call_deferred("request_quit")
		return
	for index in [7,5,6,8,9,7]:
		tag = "S%02d"%(index-4)
		var repeat = index==7 and not rows.is_empty()
		if repeat: tag="quick"
		root.size = Vector2i(960,720)
		await frames(10)
		shell.start_level(catalog.entries[index].id)
		await frames(50)
		level = shell.adapter.level
		assert(level.host._reduced_motion==reduced)
		sample("spawn",true)
		for size in [Vector2i(900,700),Vector2i(1920,1080),Vector2i(960,720)]:
			root.size=size
			await frames(15)
			sample("width"+str(size.x),true)
		await route(repeat)
		shell.reset_current()
		await frames(4)
		sample("reset")
		await frames(45)
		sample("reset2",true)
		assert(shell.state==shell.State.PLAYING and level.host.runtime.is_idle())
		save_report()
		print(tag," done")
		shell.show_main_menu()
		await frames(10)
	print("AUDIT_DONE")
	shell.call_deferred("request_quit")

func save_report():
	var report = {"rows":rows,"pid":OS.get_process_id(),"driver":RenderingServer.get_current_rendering_driver_name(),
		"method":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"user_dir":OS.get_user_data_dir()}
	FileAccess.open(out.path_join("shots.json"),FileAccess.WRITE).store_string(JSON.stringify(report))
