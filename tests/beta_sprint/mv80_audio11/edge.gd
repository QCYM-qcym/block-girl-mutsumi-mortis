extends "res://tests/beta_sprint/mv80_audio11/probe.gd"

func run() -> void:
	var profile := OS.get_environment("APPDATA").replace("\\","/")
	evidence = profile.get_base_dir()
	save_path = "user://beta_sprint/spatial_formal/mv80_audio11.json"
	if not (profile.begins_with("E:/godot/qa/mv80-audio11-") and OS.get_user_data_dir().replace("\\","/").begins_with(profile+"/") and not FileAccess.file_exists(save_path) and AudioServer.get_driver_name()=="Dummy" and DisplayServer.get_name()=="headless"):
		quit(2)
		return
	campaign_stage = OS.get_environment("MV80_VARIANT")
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
	var is_last := campaign_stage in ["edge","linger"]
	if is_last:
		shell.progress.unlocked.append(expected[9])
		await action("select")
		await transition("level:"+expected[9])
		await spatial_route()
	else:
		await transition("new")
		game=shell.adapter.level
		await route_l01("normal")
		game=null
	await settlement("result")
	var audio = shell.game_feel.audio
	var result: AudioStreamPlayer = audio.get_node("music_complete")
	check(result.playing,"result started")
	var original: WeakRef=weakref(result.get_stream_playback())
	var gain:=result.volume_db
	if campaign_stage=="rapid":
		await action("next")
		check(result.playing and result.get_stream_playback()==original.get_ref(),"next tail")
		shell.pause_game()
		await action("main")
		await delay(0.85)
		check(original.get_ref()==null and result.volume_db==gain,"quick return retires next tail")
		check(audio.snapshot().playing==["music:menu"],"quick return menu only")
	elif campaign_stage=="expired":
		await delay(5.1)
		check(not result.playing and original.get_ref()==null,"expired before next")
		await action("next")
		await delay(0.8)
		check(shell.current_id==expected[1] and not result.playing and audio.snapshot().context=="exploration","no revived result on next")
		shell.pause_game()
	elif campaign_stage=="linger":
		await delay(5.1)
		check(not result.playing and original.get_ref()==null,"natural release")
		await action("main")
		check(not result.playing and audio.snapshot().context=="menu","no revived tail")
	elif is_last:
		await action("main")
		check(result.playing and original.get_ref()==result.get_stream_playback(),"menu carries once")
		await action("select")
		check(not result.playing and result.volume_db==gain,"immediate selection retires tail")
		await action("main")
		check(not result.playing and audio.snapshot().context=="menu","no stale completion")
	else:
		var hash_before:=FileAccess.get_sha256(save_path)
		shell.store.read_only=true
		await action("next")
		check(shell.state==shell.State.LEVEL_COMPLETE and not shell.store.last_error.is_empty(),"save failure")
		check(not shell._next_result and FileAccess.get_sha256(save_path)==hash_before,"failure does not change save or latch")
		check(result.playing and result.volume_db==gain and result.get_stream_playback()==original.get_ref(),"failure preserves same result")
		shell.store.read_only=false
		await action("next")
		check(shell.current_id==expected[1] and result.playing and original.get_ref()==result.get_stream_playback(),"retry carries result")
		shell.pause_game()
		var held:=result.volume_db
		await delay(0.55)
		check(result.stream_paused and result.volume_db==held,"paused fade held")
		shell.resume_game()
		await delay(0.10)
		check(result.playing and result.volume_db<held,"fade resumes")
		shell.pause_game()
	if is_last:
		await delay(0.8)
		check(original.get_ref()==null and audio.snapshot().playing==["music:menu"],"menu alone")
	record("before_quit")
	stop_meter()
	await shell.request_quit()
	check(audio.snapshot().playing.is_empty() and result.volume_db==gain,"no stale gain after quit")
	save_report()
