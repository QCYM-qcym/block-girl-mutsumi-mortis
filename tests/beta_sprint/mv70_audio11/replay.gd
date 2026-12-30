extends "res://tests/beta_sprint/mv67_audio11/boundary.gd"

func run() -> void:
	var profile := OS.get_environment("APPDATA").replace("\\","/")
	evidence = profile.get_base_dir()
	save_path = "user://beta_sprint/spatial_formal/mv70_audio11.json"
	if not (profile.begins_with("E:/godot/qa/mv70-audio11-") and OS.get_user_data_dir().replace("\\","/").begins_with(profile+"/") and not FileAccess.file_exists(save_path) and AudioServer.get_driver_name()=="Dummy" and DisplayServer.get_name()=="headless"):
		quit(2)
		return
	campaign_stage = OS.get_environment("MV70_ORDER")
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
	await transition("new")
	for index in [0,9]:
		if index==9:
			await transition("main")
			# Only the isolated in-memory progress is unlocked for the focused S05 route.
			shell.progress.unlocked.append(expected[index])
			await action("select")
			await transition("level:"+expected[index])
		var waits := [0.25,0.65,1.25,1.5]
		if campaign_stage=="reverse": waits.reverse()
		for cycle in 5:
			check(shell.current_id==expected[index],"correct level")
			check_pair()
			if index==0:
				game=shell.adapter.level
				await route_l01("normal")
				game=null
			else:
				await spatial_route()
			await settlement("result")
			sample("measured_result")
			check(trace[-1].active==["music_complete"],"one completion track")
			if cycle<4:
				await delay(waits[cycle])
				check(shell.game_feel.audio.get_node("music_complete").playing,"still sounding at replay")
				await transition("replay")
				var edge = trace[-2]
				var result = edge.outgoing.filter(func(v): return v[0].ends_with("/music_complete"))[0]
				var carried = edge.incoming.any(func(v): return v[4] == result[4])
				check(carried == (index==0),"classic-only completion tail")
			else:
				# Record an uninterrupted tail for comparison.
				await delay(4.8)
				check(not shell.game_feel.audio.get_node("music_complete").playing,"result ended")
				await transition("replay")
				check(not trace[-2].incoming.any(func(v): return v[0].ends_with("/music_complete")),"expired cue stays stopped")
				shell.pause_game()
				await process_frame
	await transition("main")
	check(streams.filter(func(ref):return ref.get_ref()!=null).size()==18,"only shell resources")
	stop_meter()
	await shell.request_quit()
	save_report()
