extends "res://tests/beta_sprint/mv67_audio11/boundary.gd"

func run() -> void:
	var profile := OS.get_environment("APPDATA").replace("\\","/")
	evidence = profile.get_base_dir()
	save_path = "user://beta_sprint/spatial_formal/mv79_audio11.json"
	if not (profile.begins_with("E:/godot/qa/mv79-audio11-") and OS.get_user_data_dir().replace("\\","/").begins_with(profile+"/") and not FileAccess.file_exists(save_path) and AudioServer.get_driver_name()=="Dummy" and DisplayServer.get_name()=="headless"):
		quit(2)
		return
	campaign_stage = OS.get_environment("MV79_VARIANT")
	for id in Factory.ids(): expected.append("spatial_"+str(id))
	shell = load("res://game/shell/game_feel_shell.tscn").instantiate()
	shell.save_path = save_path
	start_meter()
	root.add_child(shell)
	shell.adapter.completed.connect(observe_completion)
	shell.ui_cue_requested.connect(func(cue):
		if cue=="complete": mark("shell_complete",shell.current_id))
	watch(shell.game_feel.audio,"shell")
	await delay(4.0)
	sample("menu")
	check(trace[-1].active == ["music_menu"] and peak()>-100,"menu signal")
	var recipes = JSON.parse_string(FileAccess.get_file_as_string("res://tests/beta_sprint/shell_batch_02/delivered_routes.json"))
	for i in 10:
		await transition("new" if i==0 else "next")
		await solve(i,recipes)
	await transition("main")
	check(shell.state==shell.State.MAIN_MENU and trace[-1].active==["music_menu"],"return")
	check(streams.filter(func(ref):return ref.get_ref()!=null).size()==18,"only shell streams retained")
	stop_meter()
	await shell.request_quit()
	save_report()

func solve(i:int, recipes:Dictionary) -> void:
	check(shell.current_id == expected[i],"level "+expected[i])
	director = shell.game_feel.audio if i<5 else shell.adapter.level.host.audio_bridge.director
	if i>=5:
		shell.adapter.level.completed.connect(mark.bind("native_goal",shell.current_id),CONNECT_ONE_SHOT)
	check_pair()
	if i<5:
		game = shell.adapter.level
		if i==0: await route_l01("normal")
		elif i==1: await route_l02("normal")
		elif i==2: await route_l03("alternate_views")
		else: await delivered_route(recipes.routes[expected[i]])
	else:
		await spatial_route()
	await checkpoint(i,expected[i])
	sample("result")
	check(trace[-1].active==["music_complete"],"single result")
	check(director.snapshot().issues.is_empty(),"healthy director")
	game = null
	director = null
	await delay(0.25 if i%2==0 else 1.25)
	check(shell.game_feel.audio.get_node("music_complete").playing,"live result at handoff")
