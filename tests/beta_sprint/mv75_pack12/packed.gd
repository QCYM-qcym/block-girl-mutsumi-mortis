extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var out := OS.get_environment("MV75_EVIDENCE")
	if out.is_empty() or not OS.get_user_data_dir().replace("\\", "/").begins_with(out + "/"):
		quit(2)
		return
	for path in FileAccess.get_file_as_string(out + "/resources.txt").split("\n", false):
		var resource := load(path)
		if resource == null or (resource is Shader and resource.get_shader_uniform_list().is_empty()):
			push_error(path)
			quit(3)
			return
	var guide = JSON.parse_string(FileAccess.get_file_as_string("res://game/levels/mutsumi/spatial_chapter/guidance/guide_zh.json"))
	var first = load("res://game/levels/mutsumi/batch_01/l01_another_world.tres")
	if not guide is Dictionary or not first or not guide.has(first.level_id):
		quit(9)
		return
	var shell = load("res://game/shell/game_feel_shell.tscn").instantiate()
	root.add_child(shell)
	current_scene = shell
	await process_frame
	var iris = shell.find_child("MenuIris", true, false)
	if not iris:
		quit(4)
		return
	var backdrop = iris.get_parent()
	for layer in [0, 1, 0]:
		backdrop.set_world_layer(layer)
		for frame in 300:
			await process_frame
			if iris._thread == null and iris._finish != null:
				break
		if iris._thread != null or iris._finish == null or iris._mesh.get_surface_override_material(iris._surface) != iris._finish or iris._source.resource_name != iris.FACE[layer]:
			quit(5)
			return
		print("FINISHED ", iris._source.resource_name)
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(out + "/menu%d.png" % layer) != OK:
			quit(6)
			return
	backdrop.set_world_layer(1)
	if not iris._thread:
		quit(7)
		return
	iris.unbind()
	if iris._thread != null or iris._finish != null:
		quit(8)
		return
	print("MV75_JOIN_PASS")
	await shell.request_quit()
