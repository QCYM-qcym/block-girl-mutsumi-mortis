extends SceneTree
const Catalog = preload("res://game/shell/level_catalog.gd")
const Store = preload("res://game/shell/save_store.gd")
var out := OS.get_environment("MV65_OUT")
var shell
var records := []

func _initialize():
	call_deferred("run")

func capture(tag):
	for i in 45: await RenderingServer.frame_post_draw
	var sub: SubViewport
	var state := ""
	if tag=="menu":
		assert(shell.view.screen=="main" and shell.view.backdrop.debug_state().rendering)
		sub = shell.view.backdrop._viewport
		state = str(shell.view._world_layer)
	else:
		assert(shell.view.screen=="playing")
		var level = shell.adapter.level
		if tag=="L04":
			sub = level.visual_viewport
			state = str([level.mover.cell,level.view.current,level.mover.orientation.key()])
		else:
			state = JSON.stringify(level.host.runtime.get_state())
		state += str(shell.current_id)
	var rid := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid,true)
	var child := RID()
	if sub:
		child = sub.get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(child,true)
	for i in 240: await RenderingServer.frame_post_draw
	var samples := []
	var last := Time.get_ticks_usec()
	for i in 600:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		samples.append([now-last,RenderingServer.viewport_get_measured_render_time_gpu(rid),
			RenderingServer.viewport_get_measured_render_time_gpu(child) if sub else null,
			RenderingServer.viewport_get_measured_render_time_cpu(rid),
			RenderingServer.viewport_get_measured_render_time_cpu(child) if sub else null,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		last = now
	var image := root.get_texture().get_image()
	assert(image.get_size()==Vector2i(1920,1080))
	var path := out.path_join(tag+".png")
	var err := image.save_png(path)
	assert(err==OK)
	records.append({"tag":tag,"state":state,"sub":str(sub.size) if sub else "",
		"sha":FileAccess.get_sha256(path),"samples":samples})
	print(tag," ",samples[300]," ",state)
	var report := {"rows":records,"pid":OS.get_process_id(),"driver":RenderingServer.get_current_rendering_driver_name(),
		"method":RenderingServer.get_current_rendering_method(),"gpu":RenderingServer.get_video_adapter_name(),
		"display":DisplayServer.get_name(),"user_dir":OS.get_user_data_dir()}
	FileAccess.open(out.path_join("samples.json"),FileAccess.WRITE).store_string(JSON.stringify(report))

func run():
	assert(out.begins_with("E:/godot/qa/mv65-quality03-"))
	assert(OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/"))
	var catalog = Catalog.new()
	var save = "user://mv65_quality03/test.json"
	var store = Store.new(save,catalog.first_id())
	var fixture = store.defaults()
	fixture.unlocked = catalog.entries.map(func(e): return e.id)
	assert(not FileAccess.file_exists(save))
	var saved = store.save(fixture)
	assert(saved)
	shell = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path = save
	root.add_child(shell)
	await process_frame
	root.size = Vector2i(1920,1080)
	await capture("menu")
	for index in [9,3]:
		shell.start_level(catalog.entries[index].id)
		await capture("S05" if index==9 else "L04")
		shell.show_main_menu()
		for i in 10: await process_frame
	print("MV65_DONE")
	shell.call_deferred("request_quit")
