extends SceneTree
const Maps = preload("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")
var host
var output := OS.get_environment("ART_OUTPUT")

func _initialize():
	call_deferred("run")

func act(action):
	var result = host.runtime.request_action(action)
	assert(result.status == 0)
	var deadline = Time.get_ticks_msec() + 4000
	while not host.runtime.is_idle() or host.presenter.snapshot().phase != "IDLE" or not host._camera_motion.is_empty():
		assert(Time.get_ticks_msec() < deadline)
		await process_frame
	assert(host.runtime.get_state() == result.next_state)

func views(tag):
	var player = host.runtime.get_state().player.duplicate(true)
	var cameras := []
	for quadrant in 4:
		if host.runtime.get_state().camera_quadrant != quadrant:
			await act({"kind":9, "camera_quadrant":quadrant})
		await process_frame
		await RenderingServer.frame_post_draw
		assert(host.runtime.get_state().player == player)
		assert(host.runtime.get_state().camera_quadrant == quadrant)
		assert(host.actor.transform.is_equal_approx(host.project_pose(player).transform))
		assert(not cameras.has(host.camera.basis))
		cameras.append(host.camera.basis)
		var normals = [Vector3.BACK, Vector3.FORWARD, Vector3.LEFT, Vector3.RIGHT, Vector3.UP, Vector3.DOWN]
		for i in 6:
			var mark = host.actor.get_node("LocalFaceMarks/LocalFace%d" % i)
			assert(mark.is_visible_in_tree() and mark.get_meta("local_face") == i)
			assert(mark.get_child(0).text == str(i+1))
			assert((-mark.basis.z).normalized().is_equal_approx(normals[i]))
		var image = root.get_texture().get_image()
		var path = output.path_join("%s_%d.png" % [tag,quadrant])
		var saved = image.save_png(path)
		assert(saved == OK)
		print(tag, " ", quadrant, " ", host.camera.unproject_position(host.actor.global_position), " layer=",player.location.layer, " orientation=",player.orientation)

func run():
	assert(output.is_absolute_path() and DirAccess.dir_exists_absolute(output))
	var levels = JSON.parse_string(FileAccess.get_file_as_string("res://game/levels/mutsumi/spatial_chapter/level_order.json")).levels
	for i in levels.size():
		var level = load(levels[i].scene).instantiate()
		root.add_child(level)
		host = level.host
		await views("S0%d" % (i+1))
		if i == 0:
			await act({"kind":9, "camera_quadrant":0})
			var actions = Maps.witnesses(level.map_id).solution
			await act(actions[0])
			await act(actions[1])
			assert(host.runtime.get_state().player.location.layer == 1)
			await views("Inner")
		level.queue_free()
		await process_frame
	print("VIEWS_DONE")
	quit()
