extends SceneTree
var folder := OS.get_environment("CAM_CHECK")
var shell
var v
var cam
var home
var original
var light

func _initialize():
	call_deferred("run")

func take(tag):
	var img=v._viewport.get_texture().get_image()
	assert(img.get_size()==root.size)
	assert(img.save_png(folder.path_join(tag+".png"))==OK)

func frames(n):
	for i in n: await RenderingServer.frame_post_draw

func run():
	create_timer(145).timeout.connect(func(): quit(2))
	assert(folder.begins_with("E:/godot/qa/mv82-art005-"))
	assert(OS.get_user_data_dir().replace(String.chr(92),"/").begins_with(folder.get_base_dir()+"/profile/APPDATA/"))
	assert(RenderingServer.get_current_rendering_method()==folder.get_file())
	shell=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path="user://"+folder.get_file()+".json"
	root.add_child(shell)
	v=shell.view.backdrop
	cam=v._camera
	home=cam.transform
	original=Transform3D(home.basis,Vector3(0,3.2,10))
	assert((home.origin-original.origin).is_equal_approx(home.basis.z*7))
	for child in v._stage.get_children():
		if child is DirectionalLight3D and child.shadow_enabled: light=child
	assert(light)
	var opts=shell.game_feel.options.duplicate()
	opts.reduced_motion=true
	shell.progress.settings.game_feel=opts.duplicate()
	shell.game_feel._route_options(opts)
	for world in 2:
		shell.view.world_buttons[world].pressed.emit()
		await frames(16)
		assert(v.get_node("MenuIris")._finish and v._reduced)
		var sizes=[Vector2i(900,900),Vector2i(1920,1080),Vector2i(960,720),Vector2i(1280,720),Vector2i(1920,800),Vector2i(900,1080),Vector2i(900,900)]
		for idx in sizes.size():
			var size=sizes[idx]
			var tag="%d_%d_%dx%d_"%[world,idx,size.x,size.y]
			root.size=size
			await frames(1)
			print("RESIZE ",tag,root.size,v._viewport.size)
			if v._viewport.size==size and root.size==size: take(tag+"first")
			await frames(7)
			assert(root.size==size and cam.transform==home and v._layer==world)
			assert(v._reduced)
			var pose=v._character.transform
			take(tag+"new")
			assert(root.get_texture().get_image().save_png(folder.path_join(tag+"menu.png"))==OK)
			var foot=cam.unproject_position(v._character.global_position)
			var origin=cam.project_ray_origin(Vector2(size.x*0.5,size.y-0.5))
			print("DEPTH ",tag," ",origin.y," ",cam.size," ",foot)
			light.shadow_enabled=false
			await frames(3)
			take(tag+"new_unlit")
			cam.transform=original
			await frames(3)
			take(tag+"old_unlit")
			print("DRIFT ",tag," ",foot.distance_to(cam.unproject_position(v._character.global_position)))
			light.shadow_enabled=true
			await frames(4)
			take(tag+"old")
			cam.transform=home
			await frames(4)
			take(tag+"back")
			assert(pose==v._character.transform)
			if origin.y<0.05:
				var extra=(0.10-origin.y)/cam.basis.z.y
				cam.translate_object_local(Vector3(0,0,extra))
				await frames(4)
				print("EXTRA ",tag," ",extra)
				take(tag+"fit")
				cam.transform=home
			if idx==0:
				shell.open_settings()
				await frames(18)
				assert(shell.settings_open)
				assert(root.get_texture().get_image().save_png(folder.path_join(tag+"settings.png"))==OK)
				shell.cancel_settings()
				await frames(12)
	print("AUDIT_DONE")
	shell.call_deferred("request_quit")
