extends SceneTree
const Catalog = preload("res://game/shell/level_catalog.gd")
const Store = preload("res://game/shell/save_store.gd")
const Maps = preload("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")
var out := OS.get_environment("ART05")

func _initialize():
	call_deferred("run")

func run():
	assert(OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/"))
	assert(RenderingServer.get_current_rendering_method() == out.get_file())
	var catalog = Catalog.new()
	var save = "user://mv67_art005/" + out.get_file() + ".json"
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
	shell.start_level(catalog.entries[9].id)
	var level = shell.adapter.level
	level.apply_accessibility({"reduced_motion":true})
	var bg = level.get_node("world_atmosphere")
	var rid = bg._plane.get_viewport().get_viewport_rid()
	var shaders = [load("res://base.gdshader"),bg._material.shader]
	RenderingServer.viewport_set_measure_render_time(rid,true)
	for mode in [0,1,1,0,1,0,0,1]:
		bg._material.shader = shaders[mode]
		for i in 35:
			await RenderingServer.frame_post_draw
			if i>=15: print("GPU ",mode," ",RenderingServer.viewport_get_measured_render_time_gpu(rid))
	RenderingServer.viewport_set_measure_render_time(rid,false)
	print("AUDIT_DONE")
	shell.call_deferred("request_quit")
