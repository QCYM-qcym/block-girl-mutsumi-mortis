extends "res://tests/beta_sprint/mv62_audio11/meter.gd"

func run() -> void:
	var profile := OS.get_environment("APPDATA").replace("\\","/")
	evidence = profile.get_base_dir()
	save_path = "user://beta_sprint/spatial_formal/mv67_audio11.json"
	if not (profile.begins_with("E:/godot/qa/mv67-audio11-") and OS.get_user_data_dir().replace("\\","/").begins_with(profile+"/") and not FileAccess.file_exists(save_path) and AudioServer.get_driver_name()=="Dummy" and DisplayServer.get_name()=="headless"):
		quit(2)
		return
	campaign_stage = OS.get_environment("MV67_VARIANT")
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
		if i in [0,5,7,9]:
			await transition("replay")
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
	var long_stay := goal_records.size() == (7 if campaign_stage=="alternate" else 13)
	if long_stay:
		# Observe a result well beyond its five-second cue.
		await delay(6.5)
		sample("linger")
	else:
		await delay(0.25 if campaign_stage=="alternate" else 1.25)

func voices() -> Array:
	var data := []
	for player in shell.find_children("*","AudioStreamPlayer",true,false):
		if player.has_stream_playback() and player.bus=="Ambience":
			data.append([str(player.get_path()),player.stream_paused,player.volume_db,
				player.get_playback_position(),str(player.get_stream_playback().get_instance_id())])
	return data

func transition(button:String) -> void:
	var old_id:String = shell.current_id
	var refs := []
	if shell.adapter.level:
		refs.append(["level",weakref(shell.adapter.level)])
		for player in shell.adapter.level.find_children("*","AudioStreamPlayer",true,false):
			if player.bus=="Ambience" and player.stream:
				refs.append(["stream",weakref(player.stream)])
				if player.has_stream_playback():
					refs.append(["playback",weakref(player.get_stream_playback())])
	var complete = shell.game_feel.audio.get_node("music_complete")
	if complete.has_stream_playback():
		refs.append(["complete",weakref(complete.get_stream_playback())])
	var start := Time.get_ticks_msec()
	var state := {"button":button,"from":old_id,"outgoing":voices(),"released":[]}
	mark("before_"+button,old_id)
	await action(button)
	mark("after_"+button,shell.current_id)
	state["to"]=shell.current_id
	state["elapsed_ms"]=Time.get_ticks_msec()-start
	state["incoming"]=voices()
	var end := Time.get_ticks_msec()+1400
	var snapshot_at := 0
	state["curve"]=[]

	while Time.get_ticks_msec()<end:
		if Time.get_ticks_msec()>=snapshot_at:
			state.curve.append([Time.get_ticks_msec()-start,total+meters.Master.get_frames_available(),voices()])
			snapshot_at=Time.get_ticks_msec()+50
		for item in refs.duplicate():
			if item[1].get_ref()==null:
				state.released.append([item[0],Time.get_ticks_msec()-start])
				refs.erase(item)
		await process_frame
	state["retained"]=refs.map(func(item):return item[0])
	state["settled"]=voices()
	if button in ["next","main"]: check(refs.is_empty(),"unloaded "+old_id)
	check(not "complete" in state.retained,"result released")
	trace.append(state)
	sample("return" if button=="main" else "spawn")
