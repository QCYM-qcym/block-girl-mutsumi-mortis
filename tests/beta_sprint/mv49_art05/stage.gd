extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var out := OS.get_environment("ART05")
	assert(out.begins_with("E:/godot/qa/mv49-art05-"))
	assert(OS.get_user_data_dir().replace("\\","/").begins_with(out + "/profile/APPDATA/"))
	var method = OS.get_environment("METHOD")
	assert(RenderingServer.get_current_rendering_method() == method)
	out = out.path_join(method)
	var shell = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path = "user://mv49_art05/" + method + "/" + OS.get_environment("ART_SIZE") + ".json"
	root.add_child(shell)
	await process_frame
	var dims := OS.get_environment("ART_SIZE").split("x")
	var size := Vector2i(int(dims[0]),int(dims[1]))
	root.size = size
	var backdrop = shell.view.backdrop
	backdrop.set_reduced_motion(true)
	for layer in 2:
		shell.view.set_world_layer(layer)
		for frame in 12:
			await RenderingServer.frame_post_draw
		var state = backdrop.debug_state()
		assert(state.world_layer == layer and state.reduced_motion and state.rendering)
		var image = root.get_texture().get_image()
		assert(image.get_size() == size)
		var path = out.path_join("%d_%d.png" % [size.x, layer])
		var result = image.save_png(path)
		assert(result == OK)
		var pixels = backdrop._viewport.get_texture().get_image().get_data()
		for frame in 6:
			await RenderingServer.frame_post_draw
		assert(backdrop.debug_state().pose == state.pose)
		assert(pixels == backdrop._viewport.get_texture().get_image().get_data())
		print(path, " static ",state.model_path)
	print("STAGE_OK")
	shell.call_deferred("request_quit")
