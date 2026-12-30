extends SceneTree
const Catalog = preload("res://game/shell/level_catalog.gd")
const Store = preload("res://game/shell/save_store.gd")
const Maps = preload("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")
var out := OS.get_environment("ART05")

func _initialize():
	call_deferred("run")

func shot(tag):
	for frame in 5:
		await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	assert(image.get_size() == root.size)
	var err = image.save_png(out.path_join(tag + ".png"))
	assert(err == OK)
	print(tag)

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
	for index in [3,9,0,5]:
		var tag = ("L0" if index < 5 else "S0")+str(index%5+1)
		shell.start_level(catalog.entries[index].id)
		var level = shell.adapter.level
		var bg = level._scenery if index<5 else level.get_node("world_atmosphere")
		assert(bg._plane.visible)
		var initial = bg._phase
		await shot(tag+"_surface")
		assert(bg._phase>initial)
		level.apply_accessibility({"reduced_motion":true})
		await shot(tag+"_still")
		var frozen=bg._phase
		await shot(tag+"_held")
		assert(bg._phase==frozen)
		level.apply_accessibility({"reduced_motion":false})
		for frame in 4: await process_frame
		assert(bg._phase>frozen)
		if index==9:
			var rid = bg._plane.get_viewport().get_viewport_rid()
			RenderingServer.viewport_set_measure_render_time(rid,true)
			for i in 45:
				await RenderingServer.frame_post_draw
				if i>=15: print("GPU ",RenderingServer.viewport_get_measured_render_time_gpu(rid))
			RenderingServer.viewport_set_measure_render_time(rid,false)
			await shot(tag+"_drift")
			root.size=Vector2i(1920,1080)
			await shot(tag+"_wide")
			root.size=Vector2i(1280,900)
			for i in 4: await process_frame
		if index in [0,1,3,4]:
			var actions = [[0,0,0],[0,0],[],[0,3],[0,0]][index]
			for direction in actions:
				var key = [KEY_W,KEY_D,KEY_S,KEY_A][direction]
				level.mover.press(key,direction)
				await process_frame
				level.mover.release(key)
				while level.mover.phase!="idle": await process_frame
				await process_frame
			var accepted=level.mover.shift()
			assert(accepted)
			while level.mover.phase!="idle": await process_frame
			await shot(tag+"_inner")
			assert(bg._world==1)
			await freeze_inner(level,bg,tag)
		if index in [5,9]:
			var host=level.host
			var paths=Maps.witnesses(level.map_id)
			var steps=paths.solution if index==5 else paths.solution_east
			for action in steps:
				var result=host.runtime.request_action(action)
				assert(result.status==0)
				var deadline=Time.get_ticks_msec()+5000
				while not host.runtime.is_idle() or host.presenter.snapshot().phase!="IDLE" or not host._camera_motion.is_empty():
					assert(Time.get_ticks_msec()<deadline)
					await process_frame
				assert(host.runtime.get_state()==result.next_state)
				if action.kind==1:
					assert(bg._world==1)
					await shot(tag+"_inner")
					await freeze_inner(level,bg,tag)
					root.size=Vector2i(960,720)
					await shot(tag+"_compact")
					root.size=Vector2i(1280,900)
					await shot(tag+"_back")
			await shot(tag+"_complete")
			assert(shell.state==shell.State.LEVEL_COMPLETE)
		shell.show_main_menu()
		for frame in 5: await process_frame
	print("AUDIT_DONE")
	shell.call_deferred("request_quit")

func freeze_inner(level,bg,tag):
	level.apply_accessibility({"reduced_motion":true})
	await shot(tag+"_inner_still")
	var frozen=bg._phase
	for i in 15: await process_frame
	await shot(tag+"_inner_held")
	assert(bg._phase==frozen)
	level.apply_accessibility({"reduced_motion":false})
	for i in 3: await process_frame
	assert(bg._phase>frozen)
