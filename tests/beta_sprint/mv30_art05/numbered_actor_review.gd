extends SceneTree
const ActorSkin = preload("res://game/levels/mutsumi/spatial_chapter/visuals/numbered_actor.gd")
const Maps = preload("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")
var host
var output := OS.get_environment("ART_OUTPUT")
func _initialize():
	assert(output.is_absolute_path() and DirAccess.dir_exists_absolute(output))
	call_deferred("run")

func capture(tag):
	await process_frame
	await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	var saved = image.save_png(output + "/" + tag + ".png")
	assert(saved == OK)
	print(tag, " ", host.actor.transform, " ", host.runtime.get_state().player)

func check_skin():
	var actor = host.actor
	var layer = host.runtime.get_state().player.location.layer
	var skin = actor.get_node("NumberedSkin")
	assert(skin.global_transform.is_equal_approx(actor.global_transform))
	assert(skin.get_child(layer).visible and not skin.get_child(1-layer).visible)
	for i in 6:
		var mark = actor.get_node("LocalFaceMarks/LocalFace%d"%i)
		assert(mark.is_visible_in_tree() and mark.get_child(0).text == str(i+1))
		assert(mark.get_meta("local_face") == i)

func run():
	var levels = JSON.parse_string(FileAccess.get_file_as_string("res://game/levels/mutsumi/spatial_chapter/level_order.json")).levels
	for i in levels.size():
		var level = load(levels[i].scene).instantiate()
		root.add_child(level)
		host = level.host
		var tag = "S0%d"%(i+1)
		await capture(tag+"_original")
		var skin = ActorSkin.new()
		level.add_child(skin)
		skin.bind(host)
		check_skin()
		await capture(tag+"_actor")
		var step := 0
		var routes = Maps.witnesses(level.map_id)
		for action in routes.get("solution", routes.get("solution_a", routes.get("solution_east", []))):
			var result = host.runtime.request_action(action)
			assert(result.status == 0)
			var deadline = Time.get_ticks_msec()+5000
			while not host.runtime.is_idle() or host.presenter.snapshot().phase != "IDLE":
				assert(Time.get_ticks_msec()<deadline)
				check_skin()
				await process_frame
			assert(host.runtime.get_state() == result.next_state)
			check_skin()
			step += 1
			assert(host.actor.transform.is_equal_approx(host.project_pose(result.next_state.player).transform))
			await capture(tag+"_step%d"%step)
		assert(step > 0)
		skin.free()
		await process_frame
		assert(host.actor.get_node("CubeBody").visible)
		level.queue_free()
		await process_frame
	print("NUMBERED_DONE")
	quit()
