extends "res://tests/beta_sprint/mv62_audio11/meter.gd"

var samples := []

func _process(delta: float) -> bool:
	if monitoring and director:
		var shift = director.get_node("sfx_world_shift")
		var disconnect = director.get_node("sfx_perspective_disconnect")
		if shift.playing or disconnect.playing:
			samples.append([shell.current_id,Time.get_ticks_usec(),total+meters.Master.get_frames_available(),
				shift.playing,disconnect.playing,shift.volume_db,disconnect.volume_db])
	return super._process(delta)

func run() -> void:
	var profile := OS.get_environment("APPDATA").replace("\\","/")
	evidence = profile.get_base_dir()
	save_path = "user://beta_sprint/spatial_formal/mv73_audio11.json"
	if not (profile.begins_with("E:/godot/qa/mv73-audio11-") and OS.get_user_data_dir().replace("\\","/").begins_with(profile+"/") and not FileAccess.file_exists(save_path) and AudioServer.get_driver_name()=="Dummy" and DisplayServer.get_name()=="headless"):
		quit(2)
		return
	campaign_stage = "ten"
	for id in Factory.ids(): expected.append("spatial_"+str(id))
	shell = load("res://game/shell/game_feel_shell.tscn").instantiate()
	shell.save_path = save_path
	start_meter()
	root.add_child(shell)
	shell.adapter.completed.connect(observe_completion)
	watch(shell.game_feel.audio,"shell")
	await delay(4.0)
	sample("menu")
	check(trace[-1].active == ["music_menu"] and peak()>-100,"menu signal")
	var recipes = JSON.parse_string(FileAccess.get_file_as_string("res://tests/beta_sprint/shell_batch_02/delivered_routes.json"))
	for i in 10:
		mark("enter",expected[i])
		await action("new" if i==0 else "next")
		check(shell.current_id == expected[i],"level "+expected[i])
		director = shell.game_feel.audio if i<5 else shell.adapter.level.host.audio_bridge.director
		await delay(1.8)
		sample("spawn")
		check_pair()
		previous = director.snapshot().positions.surface
		longest = 0
		quiet = 0
		restarts = 0
		monitoring = true
		if i<5:
			game = shell.adapter.level
			if i==0: await route_l01("normal")
			elif i==1: await route_l02("normal")
			elif i==2: await route_l03("alternate_views")
			else: await delivered_route(recipes.routes[expected[i]])
		else:
			await spatial_route()
		monitoring = false
		await checkpoint(i,expected[i])
		sample("result")
		await delay(1.4)
		trace[-1].quiet_seconds = longest
		trace[-1].restarts = restarts
		check(restarts==0 and longest<0.5,"exploration continuity "+expected[i])
		check(trace[-1].active==["music_complete"] and peak()>-100,"result alone "+expected[i])
		check(director.snapshot().issues.is_empty(),"director diagnostics "+expected[i])
		game = null
		director = null
	mark("main","")
	await action("main")
	await delay(2.0)
	sample("return")
	check(shell.state==shell.State.MAIN_MENU and trace[-1].active==["music_menu"] and peak()>-100,"menu restored")
	FileAccess.open(evidence.path_join("samples.json"),FileAccess.WRITE).store_string(JSON.stringify(samples))
	stop_meter()
	await shell.request_quit()
	save_report()
