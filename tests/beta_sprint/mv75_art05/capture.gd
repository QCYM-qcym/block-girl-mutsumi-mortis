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
	var levels = ["batch_01/l01_another_world","batch_01/l02_between_shores","batch_01/l03_lines_meet","batch_02/l04_borrowed_path","batch_02/l05_gate_home","spatial_chapter/world_shift_gate_lab","spatial_chapter/orientation_loop_lab","spatial_chapter/face_lock_lab","spatial_chapter/perspective_fork_lab","spatial_chapter/rubik_spatial_puzzle_01"]
	for i in levels.size():
		var level = load("res://game/levels/mutsumi/"+levels[i]+".tscn").instantiate()
		root.add_child(level)
		await process_frame
		root.size = Vector2i(960,720)
		if i<5:
			level.layout()
			level.apply_accessibility({"reduced_motion":true})
		else:
			level.set_reduced_motion(true)
		var sky = level._scenery if i<5 else level.get_node("world_atmosphere")
		await frames(9)
		var phase = sky._phase
		var tag = ("L" if i<5 else "S")+"0"+str(i%5+1)
		for j in (2 if i<5 else 1):
			if j:
				var ok = level.mover.shift()
				assert(ok)
				await frames(32)
			var file = out.path_join(method).path_join(tag+"_"+str(j))
			var img = root.get_texture().get_image()
			assert(img.get_size()==Vector2i(960,720))
			assert(img.save_png(file+".png")==OK)
			await frames(8)
			assert(sky._phase==phase)
			assert(root.get_texture().get_image().save_png(file+"_still.png")==OK)
			print(tag," layer ",sky._world," phase ",phase)
		level.queue_free()
		await process_frame
	print("SKY_OK")
	quit()
