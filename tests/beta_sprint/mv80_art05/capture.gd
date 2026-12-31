extends SceneTree
func _initialize():
	call_deferred("run")

func frames(count):
	for i in count:
		await RenderingServer.frame_post_draw

func run():
	var out = OS.get_environment("ART05")
	var method = OS.get_environment("METHOD")
	assert(OS.get_user_data_dir().replace("\\","/").begins_with(out+"/profile/APPDATA/"))
	assert(RenderingServer.get_current_rendering_method()==method)
	var levels = ["batch_01/l01_another_world","batch_01/l02_between_shores","batch_01/l03_lines_meet","batch_02/l04_borrowed_path","batch_02/l05_gate_home"]
	for i in 5:
		var level = load("res://game/levels/mutsumi/"+levels[i]+".tscn").instantiate()
		root.add_child(level)
		await process_frame
		root.size = Vector2i(960,720)

		await frames(30)
		for world in 2:
			if world:
				assert(level.mover.shift())
				await frames(45)
			for angle in 4:
				if angle!=level.view.current:
					assert(level.view.request_rotate_right())
					await frames(36)
				assert(level.view.current==angle and not level.view.busy)
				assert(level.mover.world==world and not level.presenter.shift_active)
				var p=level.presenter
				var pos=p.camera.unproject_position(p.actor.global_position)
				var goal=p.camera.unproject_position(p.mechanisms[0].exit.global_position+Vector3.UP)
				var tag="L0%d_%d_%d"%[i+1,world,angle]
				print("PAIR ",tag," ",roundi(pos.x)," ",roundi(pos.y)," ",roundi(goal.x)," ",roundi(goal.y)," ",p.camera.size," ",level._scenery._phase)
				var image=root.get_texture().get_image()
				assert(image.get_size()==Vector2i(960,720))
				assert(image.save_png(out.path_join(method).path_join(tag+".png"))==OK)
		level.queue_free()
		await process_frame
	print("PAIR_OK")
	quit()
