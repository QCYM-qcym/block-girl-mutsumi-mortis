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

		level.layout()
		level.apply_accessibility({"reduced_motion":true})
		await frames(12)
		var veil
		for child in level.get_children():
			if child.get_script()==level.GateLight:
				veil=child._veils[0].node
		assert(veil!=null)
		var original = veil.material_override
		var trial = original.duplicate()
		var shader = Shader.new()
		shader.code = original.shader.code.replace("float crest=", '''
	float bezel=1.0-smoothstep(0.037,0.063,abs(drop-0.133));
	float crest=''').replace("ALBEDO=mix(tide,thread,crest);",'''
	ALBEDO=mix(mix(tide,tide*0.53,bezel),thread,crest);''').replace("0.41*crest","0.41*max(crest,0.87*bezel)")
		trial.shader=shader
		trial.set_shader_parameter("tide",original.get_shader_parameter("tide"))
		trial.set_shader_parameter("thread",original.get_shader_parameter("thread"))
		for angle in 4:
			if angle:
				assert(level.view.request_rotate_right())
				await frames(40)
			assert(not level.view.busy)
			level.process_mode=Node.PROCESS_MODE_DISABLED
			var pos=level.presenter.camera.unproject_position(veil.to_global(Vector3(0,0.47,0)))
			var tag="L0%d_%d"%[i+1,angle]
			print("GEM ",tag," ",roundi(pos.x)," ",roundi(pos.y)," ",veil.is_visible_in_tree())
			for variant in ["old","test"]:
				veil.material_override=original if variant=="old" else trial
				await frames(6)
				var img=root.get_texture().get_image()
				assert(img.save_png(out.path_join(method).path_join(tag+"_"+variant+".png"))==OK)
			veil.material_override=original
			level.process_mode=Node.PROCESS_MODE_INHERIT
		level.queue_free()
		await process_frame
	print("VEIL_OK")
	quit()
