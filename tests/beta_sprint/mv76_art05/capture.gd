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
		var sky = level._scenery if i<5 else level.get_node("world_atmosphere")
		var tag = ("L" if i<5 else "S")+"0"+str(i%5+1)
		var path = out.path_join(method).path_join(tag)
		await frames(8)
		var start = sky._phase
		assert(root.get_texture().get_image().save_png(path+"_normal.png")==OK)
		await frames(20)
		assert(sky._phase>start)
		assert(root.get_texture().get_image().save_png(path+"_moving.png")==OK)
		if i<5:
			for target in [1,0]:
				var shifted = level.mover.shift()
				assert(shifted)
				await frames(12)
				assert(root.get_texture().get_image().save_png(path+"_shift"+str(target)+".png")==OK)
				await frames(26)
				assert(sky._world==target)
			level.apply_accessibility({"reduced_motion":true})
		else:
			level.set_reduced_motion(true)
		await frames(9)
		var phase = sky._phase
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
		if i in [0,5] and FileAccess.file_exists(out+"/original.txt"):
			await bench(sky, out, path)
		if i==5:
			level.set_reduced_motion(false)
			for action in [{"kind":0,"face_axis":0},{"kind":1}]:
				level.host.runtime.request_action(action)
				await frames(12)
				if action.kind==1:
					assert(root.get_texture().get_image().save_png(path+"_shift1.png")==OK)
				await frames(40)
				assert(level.host.runtime.is_idle())
			assert(sky._world==1 and level.host.runtime.get_state().player.location.layer==1)
			assert(root.get_texture().get_image().save_png(path+"_inner.png")==OK)
		level.queue_free()
		await process_frame
	print("SKY_OK")
	quit()

func bench(sky, out, path):
	var old = Shader.new()
	old.code = FileAccess.get_file_as_string(out+"/original.txt")
	var current = sky._material.shader
	var timings = PackedStringArray(["variant,block,frame,us"])
	var block = 0
	for idx in [0,1,1,0,1,0,0,1]:
		sky._material.shader = [old,current][idx]
		await frames(18)
		var prev = Time.get_ticks_usec()
		for n in 60:
			await RenderingServer.frame_post_draw
			var now = Time.get_ticks_usec()
			timings.append("%d,%d,%d,%d" % [idx,block,n,now-prev])
			prev = now
		block += 1
	var file = FileAccess.open(path+"_times.csv", FileAccess.WRITE)
	file.store_string("\n".join(timings))
	file.close()
