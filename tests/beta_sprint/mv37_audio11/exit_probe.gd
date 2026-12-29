extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var profile := OS.get_environment("APPDATA").replace("\\","/")
	if not (profile.begins_with("E:/godot/qa/mv37-audio11-") and OS.get_user_data_dir().replace("\\","/").begins_with(profile + "/") and AudioServer.get_driver_name() == "Dummy" and DisplayServer.get_name() == "headless"):
		quit(2)
		return
	var mode := args[0]
	var scene = load(args[1]).instantiate()
	root.add_child(scene)
	current_scene = scene
	for frame in 15: await process_frame
	if mode.begins_with("shell"):
		print("COLD_MENU ", JSON.stringify(scene.game_feel.audio.snapshot()))
		print("FILES ", FileAccess.file_exists("res://production/experimental/game_feel_01/audio/exports/bgm_menu.wav"), " IMPORT ", ResourceLoader.exists("res://production/experimental/game_feel_01/audio/exports/bgm_menu.wav"))
		if scene.state != scene.State.MAIN_MENU:
			quit(3)
			return
		print("COLD_MENU_LOADED")
		var imported := 0
		for issue in scene.game_feel.audio.snapshot().issues:
			if issue.begins_with("missing audio resource: "):
				var resource = ResourceLoader.load(issue.trim_prefix("missing audio resource: "))
				if resource is AudioStreamWAV and resource.get_length() > 0:
					imported += 1
		print("IMPORT_CHECK ", imported)
		if mode == "shell_level":
			scene.view.buttons.new.pressed.emit()
			for frame in 45: await process_frame
			if scene.current_id != "mutsumi_l01" or scene.state != scene.State.PLAYING:
				quit(4)
				return
			print("SHELL_LEVEL ",scene.current_id," ",scene.game_feel.audio.snapshot().playing)
		print("REQUEST_QUIT")
		await scene.request_quit()
		print("REQUEST_RETURNED")
		return
	var refs: Array[WeakRef] = []
	for player in scene.polish.audio.ambience:
		if not player.playing or not player.has_stream_playback():
			quit(5)
			return
		print("LOOP ",player.stream.get_instance_id()," ",player.get_stream_playback().get_instance_id()," ",player.bus)
		refs.append(weakref(player.stream))
		refs.append(weakref(player.get_stream_playback()))
	if refs.size()!=4:
		quit(6)
		return
	if mode=="drain":
		scene.queue_free()
		var start := Time.get_ticks_msec()
		var frames := 0
		while refs.any(func(ref: WeakRef): return ref.get_ref()!=null):
			if Time.get_ticks_msec()-start > 2000:
				quit(7)
				return
			await process_frame
			frames += 1
		print("RELEASED_ALL frames=",frames," ms=",Time.get_ticks_msec()-start)
	quit()
