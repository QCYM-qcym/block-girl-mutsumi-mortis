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
	var save = "user://mv49_art005/" + out.get_file() + ".json"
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
		if index == 5:
			# In the private test copy use known scene-linear gray levels on the
			# real unshaded background plane. Restore before the route starts.
			var plane = level.find_child("WorldAtmosphereBackdrop",true,false)
			var original = plane.material_override
			var probe = ShaderMaterial.new()
			probe.shader = Shader.new()
			probe.shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
void fragment() {
	float v = UV.x < 0.4 ? 0.075 : (UV.x < 0.5 ? 0.18 : (UV.x < 0.6 ? 0.39 : 0.66));
	ALBEDO = vec3(v);
}"""
			plane.material_override = probe
			await shot("linear_probe")
			plane.material_override = original
			await shot("restored")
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
	print("AUDIT_DONE")
	shell.call_deferred("request_quit")
