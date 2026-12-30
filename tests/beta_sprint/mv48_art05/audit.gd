extends SceneTree
const Catalog = preload("res://game/shell/level_catalog.gd")
const Store = preload("res://game/shell/save_store.gd")
const Maps = preload("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")
var out := OS.get_environment("ART05")

func _initialize():
	call_deferred("run")

func shot(tag):
	for frame in 10:
		await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	assert(image.get_size() == Vector2i(1280,900))
	var err = image.save_png(out.path_join(tag + ".png"))
	assert(err == OK)
	print(tag)

func run():
	assert(OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/"))
	assert(RenderingServer.get_current_rendering_method() == out.get_file())
	var catalog = Catalog.new()
	var save = "user://mv48_art05/" + out.get_file() + ".json"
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
	root.size = Vector2i(1280,900)
	for layer in [0,1]:
		shell.view.set_world_layer(layer)
		await shot("menu%d"%layer)
		print(shell.view.backdrop.debug_state().model_path)
	shell.view.set_world_layer(0)
	for index in [5,9]:
		shell.start_level(catalog.entries[index].id)
		var level = shell.adapter.level
		var host = level.host
		var tag = "S01" if index == 5 else "S05"
		await shot(tag+"_start")
		var paths = Maps.witnesses(level.map_id)
		var steps = paths.solution if index == 5 else paths.solution_east
		var i = 0
		for action in steps:
			i += 1
			var result = host.runtime.request_action(action)
			assert(result.status == 0)
			var deadline = Time.get_ticks_msec()+5000
			while not host.runtime.is_idle() or host.presenter.snapshot().phase != "IDLE" or not host._camera_motion.is_empty():
				assert(Time.get_ticks_msec()<deadline)
				await process_frame
			assert(host.runtime.get_state() == result.next_state)
			print(tag,i,host.runtime.get_state().player)
			if i < steps.size():
				await shot(tag+"_step%d"%i)
		await shot(tag+"_result")
		assert(shell.state == shell.State.LEVEL_COMPLETE)
		shell.show_main_menu()
		for frame in 5:
			await process_frame
	# The first chapter also uses the atmosphere shader, through a SubViewport.
	for index in [0, 3]:
		shell.start_level(catalog.entries[index].id)
		var classic = shell.adapter.level
		var scene_tag := "L01" if index == 0 else "L04"
		await shot(scene_tag+"_start")
		assert(classic.get_presentation_world() == 0)
		var path := [KEY_W,KEY_W,KEY_W] if index == 0 else [KEY_W,KEY_A]
		path.append(KEY_SPACE)
		for code in path:
			for down in [true,false]:
				var event := InputEventKey.new()
				event.pressed = down
				event.physical_keycode = code
				event.keycode = code
				Input.parse_input_event(event)
				await process_frame
			for frame in 50: await process_frame
		await shot(scene_tag+"_inner")
		assert(classic.get_presentation_world() == 1)
		shell.show_main_menu()
		for frame in 5: await process_frame
	print("AUDIT_DONE")
	shell.call_deferred("request_quit")
