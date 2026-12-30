extends SceneTree
const Catalog = preload("res://game/shell/level_catalog.gd")
const Store = preload("res://game/shell/save_store.gd")
const Maps = preload("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")
var out := OS.get_environment("ART05")

func _initialize():
	call_deferred("run")

func shot(tag):
	for frame in 4:
		await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	assert(image.get_size() == root.size)
	var err = image.save_png(out.path_join(tag + ".png"))
	assert(err == OK)
	print(tag)
	if tag.begins_with("S"):
		for block in host.geometry_root.get_children():
			if not block.has_meta("road_finish_09") or not block.is_visible_in_tree(): continue
			var corners = []
			for v in [Vector3(-1,1,-1),Vector3(1,1,-1),Vector3(1,1,1),Vector3(-1,1,1)]:
				var pt = host.camera.unproject_position(block.global_transform * (v*0.5))
				corners.append([pt.x,pt.y])
			print("ROAD ", JSON.stringify([tag,str(block.get_meta("cube_id")),block.material_override.next_pass.get_shader_parameter("inner_world"),corners]))

func run():
	assert(OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/"))
	assert(RenderingServer.get_current_rendering_method() == out.get_file())
	var catalog = Catalog.new()
	var save = "user://mv66_art005/" + out.get_file() + ".json"
	var store = Store.new(save,catalog.first_id())
	var fixture = store.defaults()
	fixture.unlocked = catalog.entries.map(func(e): return e.id)
	assert(not FileAccess.file_exists(save))
	var saved = store.save(fixture)
	assert(saved)
	var shell = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path = save
	root.add_child(shell)
	await process_frame
	root.size = Vector2i(960,720)
	shell.start_level(catalog.entries[3].id)
	var classic = shell.adapter.level
	await shot("L04_start")
	for direction in [0,3]:
		var key = [KEY_W,KEY_D,KEY_S,KEY_A][direction]
		classic.mover.press(key,direction)
		await process_frame
		classic.mover.release(key)
		while classic.mover.phase!="idle": await process_frame
		await process_frame
	var accepted=classic.mover.shift()
	assert(accepted)
	while classic.mover.phase!="idle": await process_frame
	await shot("L04_inner")
	shell.show_main_menu()
	for frame in 5: await process_frame
	for index in range(5,10):
		var tag = "S0"+str(index-4)
		root.size = Vector2i(960,720)
		shell.start_level(catalog.entries[index].id)
		var level = shell.adapter.level
		host = level.host
		await shot(tag+"_start")
		check_actor()
		if index == 9:
			for size in [Vector2i(1920,1080),Vector2i(1280,900),Vector2i(960,720)]:
				root.size = size
				await shot(tag+"_"+str(size.x))
			await views(tag)
		var paths = Maps.witnesses(level.map_id)
		var steps = paths.get("solution", paths.get("solution_a",paths.get("solution_east",[])))
		assert(not steps.is_empty())
		var step := 0
		for action in steps:
			await act(action)
			check_actor()
			step += 1
			await shot(tag+"_step"+str(step))
			if index == 9 and action.kind == 1:
				await views(tag+"_inner")
		shell.show_main_menu()
		for frame in 5: await process_frame
	print("AUDIT_DONE")
	shell.call_deferred("request_quit")

var host

func check_actor():
	var state = host.runtime.get_state()
	var skin = host.actor.get_node("NumberedSkin")
	assert(host.actor.transform.is_equal_approx(host.project_pose(state.player).transform))
	assert(skin.get_child(state.player.location.layer).visible)
	var normals = [Vector3.BACK,Vector3.FORWARD,Vector3.LEFT,Vector3.RIGHT,Vector3.UP,Vector3.DOWN]
	for i in 6:
		var mark = host.actor.get_node("LocalFaceMarks/LocalFace%d"%i)
		var label = mark.get_child(0)
		assert(mark.get_meta("local_face")==i and label.text==str(i+1))
		assert(mark.visible and label.visible)
		assert((-mark.basis.z).normalized().is_equal_approx(normals[i]))
		assert(label.global_basis.z.normalized().is_equal_approx(host.actor.global_basis*normals[i]))
		assert(label.global_basis.y.normalized().is_equal_approx(host.actor.global_basis*(Vector3.FORWARD if i>=4 else Vector3.UP)))

func act(action):
	var result = host.runtime.request_action(action)
	assert(result.status == 0)
	var deadline = Time.get_ticks_msec()+6000
	while not host.runtime.is_idle() or host.presenter.snapshot().phase!="IDLE" or not host._camera_motion.is_empty():
		assert(Time.get_ticks_msec()<deadline)
		await process_frame
	assert(host.runtime.get_state()==result.next_state)

func views(tag):
	var state = host.runtime.get_state().duplicate(true)
	for q in 4:
		if host.runtime.get_state().camera_quadrant != q:
			await act({"kind":9,"camera_quadrant":q})
		assert(host.runtime.get_state().player==state.player)
		check_actor()
		await shot(tag+"_view"+str(q))
	if state.camera_quadrant!=3:
		await act({"kind":9,"camera_quadrant":state.camera_quadrant})
