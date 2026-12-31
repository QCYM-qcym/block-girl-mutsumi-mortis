extends "res://tests/beta_sprint/mv62_audio11/meter.gd"

var frames := []
var actions := []
var events := []
var gpu := OS.get_environment("MV72_GPU")=="1"

func stamp() -> Array:
	return [Time.get_ticks_usec(),total+meters.Master.get_frames_available(),AudioServer.get_time_since_last_mix()]

func _process(delta: float) -> bool:
	if not meters.is_empty() and shell.current_id==expected[9]:
		frames.append(stamp())
	return super._process(delta)

func run() -> void:
	var profile := OS.get_environment("APPDATA").replace("\\","/")
	evidence = profile.get_base_dir()
	save_path = "user://beta_sprint/spatial_formal/mv72_audio11.json"
	if not (profile.begins_with("E:/godot/qa/mv72-audio11-") and OS.get_user_data_dir().replace("\\","/").begins_with(profile+"/") and not FileAccess.file_exists(save_path) and AudioServer.get_driver_name()=="Dummy" and (DisplayServer.get_name()=="headless")!=gpu):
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
	if gpu:
		shell.progress.unlocked.append(expected[9])
		await action("select")
	for i in range(9 if gpu else 0,10):
		mark("enter",expected[i])
		await action("level:"+expected[9] if gpu else "new" if i==0 else "next")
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
		if gpu: await settlement(expected[i])
		else: await checkpoint(i,expected[i])
		if i>=5:
			events.append(["result",shell.current_id,director.snapshot(),director.get_node("sfx_world_shift").stream_paused])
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
	FileAccess.open(evidence.path_join("frames.json"),FileAccess.WRITE).store_string(JSON.stringify({
		"events":events,"frames":frames,"actions":actions,"display":DisplayServer.get_name(),"renderer":RenderingServer.get_current_rendering_method()}))
	stop_meter()
	await shell.request_quit()
	save_report()

# Same formal witness as shell_lifecycle, instrument synchronous request and settlement.
func spatial_route() -> void:
	var level = shell.adapter.level
	var recipes: Dictionary = Factory.witnesses(level.map_id)
	var route: Array = recipes.get("solution", recipes.get("solution_a", recipes.get("solution_east", [])))
	check(not route.is_empty(), "published tested witness exists: " + str(level.map_id))
	if gpu or shell.current_id==expected[9]:
		level.host.runtime.committed.connect(func(_s): events.append(["committed",stamp()]))
		level.host.native_motion_completed.connect(func(_id,_data): events.append(["native_end",stamp()]))
		director.cue_played.connect(func(cue,_id): events.append([cue,stamp()]))
		RenderingServer.frame_post_draw.connect(after_draw)
	for step in route:
		var before := stamp()
		var result: Dictionary = level.host.runtime.request_action(step)
		check(result.status == 0, "actual Runtime accepts witness: " + str(step))
		var after := stamp()
		await settle(level.host)
		actions.append([shell.current_id,step,before,after,stamp()])
	await process_frame

func after_draw() -> void:
	if not meters.is_empty(): events.append(["draw",stamp()])
