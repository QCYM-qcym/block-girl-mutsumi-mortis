extends "res://tests/beta_sprint/mv34_audio11/audit.gd"

func run() -> void:
	evidence=OS.get_environment("MV34_OUT").replace("\\","/")
	var profile:=OS.get_environment("APPDATA").replace("\\","/")
	save_path="user://beta_sprint/spatial_formal/mv34_audio11.json"
	if not (profile.begins_with("E:/godot/qa/mv34-audio11-") and evidence==profile.get_base_dir().path_join("next") and OS.get_user_data_dir().replace("\\","/").begins_with(profile+"/") and FileAccess.file_exists(save_path) and DisplayServer.get_name()=="headless" and AudioServer.get_driver_name()=="Dummy"):
		quit(2)
		return
	campaign_stage="next"
	for id in Factory.ids():expected.append("spatial_"+str(id))
	shell=load("res://game/shell/game_feel_shell.tscn").instantiate()
	shell.save_path=save_path
	root.add_child(shell)
	shell.adapter.completed.connect(observe_completion)
	watch(shell.game_feel.audio,"shell")
	await process_frame
	check(shell.progress.completed==expected,"actual completed profile")
	shell.open_settings()
	shell.game_feel.ui.buttons.muted.button_pressed=false
	shell.save_settings()
	verify_gain(false)
	await action("select")
	await action("level:"+expected[5])
	await spatial_route()
	await settlement("S01")
	await action("next")
	check(shell.current_id==expected[6] and shell.state==shell.State.PLAYING,"S02 playing")
	for sample in 6:
		await delay(0.75)
		record("S02 +"+str((sample+1)*0.75))
		var old=shell.game_feel.audio.get_node("music_complete")
		var current=shell.adapter.level.host.audio_bridge.director.get_node("music_surface")
		if old.playing and current.playing and not old.stream_paused and not current.stream_paused and minf(old.volume_db,current.volume_db)>-60 and not AudioServer.is_bus_mute(0) and not AudioServer.is_bus_mute(AudioServer.get_bus_index("Ambience")):
			issues.append([trace[-1].label,"overlap",old.volume_db,current.volume_db])
	shell.show_main_menu()
	await delay(0.85)
	record("return")
	shell.request_quit()
	save_report()
