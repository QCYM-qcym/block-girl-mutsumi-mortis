extends "res://tests/beta_sprint/spatial_formal/shell_lifecycle.gd"

var mode := OS.get_environment("MV69")
var rows := []
var tag: String

func frames(n):
	for i in n: await RenderingServer.frame_post_draw

func box(r):
	return [r.position.x,r.position.y,r.end.x,r.end.y]

func bounds(node,cam):
	var meshes = node.find_children("*","MeshInstance3D",true,false)
	if node is MeshInstance3D: meshes.append(node)
	var rect = Rect2()
	var first = true
	for mesh in meshes:
		if not mesh.mesh or not mesh.is_visible_in_tree(): continue
		for j in 8:
			var point = cam.unproject_position(mesh.global_transform*mesh.get_aabb().get_endpoint(j))
			rect = Rect2(point,Vector2.ZERO) if first else rect.expand(point)
			first = false
	assert(not first)
	return box(rect)

func sample(stage):
	var classic = shell.adapter.kind=="p01"
	var host = game.presenter if classic else game.host
	var cam = host.camera
	var objects = {}
	var world = game.get_presentation_world()
	if classic:
		objects.actor = bounds(host.actor_visuals[world],cam)
		objects.exit = bounds(host.mechanisms[world].exit,cam)
		for asset in host.assets:
			if asset.walkable and asset.node.is_visible_in_tree():
				objects["road"+str(asset.cell)] = bounds(asset.node,cam)
	else:
		objects.actor = bounds(host.actor,cam)
		for block in host.geometry_root.get_children():
			if block is MeshInstance3D and block.is_visible_in_tree():
				var id = str(block.get_meta("cube_id"))
				objects["exit" if id==str(host.runtime.get_state().player.location.cube_id) else "road/"+id]=bounds(block,cam)
	assert("exit" in objects)
	var sheet = shell.view
	var name = tag+"_"+stage
	var image = root.get_texture().get_image()
	var path = evidence.path_join(name+".png")
	var err = image.save_png(path)
	assert(err==OK and image.get_size()==root.size)
	var vp = cam.get_viewport().get_visible_rect().size
	var container = game.visual_container.get_global_rect() if classic else root.get_visible_rect()
	var shift = 0.0
	if shell.result_framing.is_active():
		var original = shell.result_framing.original_transform()
		shift = (original.origin-cam.transform.origin).dot(cam.basis.x)*vp.y/cam.size
	var safe = box(host._camera_safe_rect(vp)) if classic else []
	var q = game.view.current if classic else host.runtime.get_state().camera_quadrant
	rows.append({"key":name,"objects":objects,"world":world,"q":q,"camera":str(cam.global_transform),
		"shift":shift,"safe":safe,"zoom":cam.size,"window":[root.size.x,root.size.y],"vp":[vp.x,vp.y],"container":box(container),
		"sheet":[10,14,sheet._panel.size.x-10,sheet._sheet_bottom],"sha":FileAccess.get_sha256(path),
		"disabled":not game.can_process(),"completed":shell.progress.completed.duplicate()})
	print(name," ",root.size," ",vp," ",q," ",objects.actor)

func run():
	evidence = OS.get_environment("ART05")
	assert(evidence.begins_with("E:/godot/qa/mv69-quality03-"))
	assert(OS.get_user_data_dir().replace("\\","/").begins_with(evidence.get_base_dir()+"/profile/APPDATA/"))
	save_path="user://mv69_quality03/fresh.json"
	assert(not FileAccess.file_exists(save_path))
	for id in Factory.ids(): expected.append("spatial_"+str(id))
	shell=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path=save_path
	root.add_child(shell)
	shell.adapter.completed.connect(observe_completion)
	await frames(10)
	var start = Vector2i(900,700) if mode=="narrow" else Vector2i(1920,1080)
	if mode=="mid": start=Vector2i(960,720)
	root.size=start
	await frames(10)
	assert(shell.progress.completed.is_empty() and shell.progress.unlocked==[expected[0]])
	await action("new")
	var recipes = JSON.parse_string(FileAccess.get_file_as_string("res://tests/beta_sprint/shell_batch_02/delivered_routes.json"))
	var count = 3 if mode in ["east","direct","mid"] else 10
	for index in count:
		tag = ("L" if index<5 else "S")+"%02d"%(index%5+1)
		await frames(25)
		game=shell.adapter.level
		assert(shell.current_id==expected[index] and shell.state==shell.State.PLAYING)
		match index:
			0: await route_l01("normal")
			1: await route_l02("normal")
			2: await route_l03("normal" if mode=="east" else "alternate_views")
			3,4: await delivered_route(recipes.routes[expected[index]])
			_: await spatial_route()
		await frames(40)
		assert(shell.state==shell.State.LEVEL_COMPLETE and completions.size()==index+1 and completions[-1].real_goal)
		assert(shell.store.load_save().completed==expected.slice(0,index+1))
		sample("first")
		var sizes = [Vector2i(1920,1080),Vector2i(1280,720),Vector2i(960,720),Vector2i(900,700),start]
		if mode in ["direct","mid"]: sizes = [Vector2i(900,700),start]
		for size in sizes:
			root.size=size
			await frames(18)
			sample("back" if size==start and rows[-1].key.ends_with("900") else str(size.x))
		var report = {"rows":rows,"checks":checks,"failures":failures,"goals":completions,
			"pid":OS.get_process_id(),"driver":RenderingServer.get_current_rendering_driver_name(),
			"method":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"user_dir":OS.get_user_data_dir()}
		FileAccess.open(evidence.path_join("shots.json"),FileAccess.WRITE).store_string(JSON.stringify(report))
		if index+1<count: await action("next")
	assert(failures.is_empty())
	print("AUDIT_DONE")
	shell.call_deferred("request_quit")
