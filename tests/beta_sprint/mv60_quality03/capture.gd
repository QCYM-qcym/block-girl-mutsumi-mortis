extends "res://tests/beta_sprint/mv48_art05/audit.gd"
## Reuse the original routes and IDs. Add menu, selection and pause checkpoints.
var window: Vector2i
var records := []
var shell
var size_key := OS.get_environment("MV60_SIZE")

func run():
	assert(out.begins_with("E:/godot/qa/mv60-quality03-"))
	assert(size_key in ["960x720", "1920x1080"])
	window = Vector2i(960,720) if size_key == "960x720" else Vector2i(1920,1080)
	await super.run()

func settle_frames(n: int) -> void:
	for i in n: await RenderingServer.frame_post_draw

func capture(tag: String, screen: String) -> void:
	await settle_frames(30)
	assert(shell.view.screen == screen)
	var level = shell.adapter.level
	var world: int = shell.view._world_layer
	var state := ""
	if is_instance_valid(level):
		world = level.get_presentation_world()
		var spatial: bool = level.has_method("get_hint_presentation")
		var hud = level.hud if spatial else level.approved_hud
		assert(hud.visible == (screen == "playing"))
		if spatial:
			state = JSON.stringify(level.host.runtime.get_state())
		else:
			state = str([level.mover.cell,level.view.current,level.mover.orientation.key()])
	var image := root.get_texture().get_image()
	assert(image.get_size() == window)
	var path := out.path_join(tag + ".png")
	var err := image.save_png(path)
	assert(err == OK)
	records.append({"tag":tag,"screen":screen,"id":shell.current_id,"world":world,
		"state":state,"sha256":FileAccess.get_sha256(path),"draw":Engine.get_frames_drawn()})
	print("MV60 ",size_key," ",tag," ",world)
	var report := {"size":size_key,"pid":OS.get_process_id(),"driver":RenderingServer.get_current_rendering_driver_name(),
		"method":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),
		"user_dir":OS.get_user_data_dir(),"records":records}
	FileAccess.open(out.path_join("shots.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))

func shot(tag):
	if tag == "menu0":
		shell = root.get_child(-1)
		root.size = window
		await settle_frames(8)
	if tag in ["menu0","menu1"]:
		await capture(tag,"main")
		var bg: Dictionary = shell.view.backdrop.debug_state()
		assert(bg.rendering and bg.world_layer == int(tag.right(1)))
		if tag == "menu1":
			shell.show_level_select()
			await capture("selection","select")
			shell.show_main_menu()
			await settle_frames(12)
		return
	await capture(tag,"complete" if tag.ends_with("_result") else "playing")
	if tag.ends_with("_start"):
		shell.pause_game()
		await capture(tag.left(3)+"_pause","pause")
		shell.resume_game()
		await settle_frames(8)
		assert(shell.state == shell.State.PLAYING)
