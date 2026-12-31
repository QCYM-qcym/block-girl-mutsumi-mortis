extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func capture(scene: Node) -> Array[WeakRef]:
	var refs: Array[WeakRef] = []
	for player in scene.find_children("*", "AudioStreamPlayer", true, false):
		if not player.has_stream_playback(): continue
		var playback = player.get_stream_playback()
		var cue = str(player.name)
		if player.has_meta("inner"):
			cue = "amb_inner" if player.get_meta("inner") else "amb_surface"
		print("VOICE ", cue, " ", player.stream.get_instance_id(), " ", playback.get_instance_id(), " ", player.bus, " ", player.stream_paused)
		refs.append(weakref(player.stream))
		refs.append(weakref(playback))
	return refs

func drain(refs: Array[WeakRef]) -> bool:
	var start := Time.get_ticks_msec()
	while refs.any(func(ref: WeakRef): return ref.get_ref() != null):
		if Time.get_ticks_msec() - start > 2000: return false
		await process_frame
	print("DRAIN ", refs.size(), " ", Time.get_ticks_msec() - start)
	return true

func run() -> void:
	var profile := OS.get_environment("APPDATA").replace("\\", "/")
	if not (profile.begins_with("E:/godot/qa/mv60-pack12-") and OS.get_user_data_dir().replace("\\", "/").begins_with(profile + "/") and AudioServer.get_driver_name() == "Dummy" and DisplayServer.get_name() == "headless"):
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	var mode := args[0]
	var scene = load(args[1]).instantiate()
	root.add_child(scene)
	current_scene = scene
	for frame in 15: await process_frame
	if mode in ["direct", "drain"]:
		var refs := capture(scene)
		if refs.size() != 4:
			quit(3)
			return
		if mode == "drain":
			scene.queue_free()
			if not await drain(refs):
				quit(4)
				return
		print("DIRECT_END")
		quit()
		return
	if scene.state != scene.State.MAIN_MENU or scene.game_feel.audio.snapshot().issues.size() > 0:
		quit(5)
		return
	print("MENU ", scene.game_feel.audio.snapshot().playing)
	if mode != "menu":
		var id := args[2]
		# Only the throwaway profile gets a spatial unlock. No runtime rule edits.
		if id not in scene.progress.unlocked: scene.progress.unlocked.append(id)
		for cycle in (4 if mode.ends_with("cycles") else 1):
			scene.start_level(id)
			for frame in 30: await process_frame
			if scene.current_id != id or scene.state != scene.State.PLAYING:
				quit(6)
				return
			var refs := capture(scene.adapter.level)
			print("LEVEL ", id, " ", scene.game_feel.audio.snapshot().playing)
			if mode.begins_with("pause"):
				scene.pause_game()
				if scene.state != scene.State.PAUSED:
					quit(8)
					return
				if mode != "pause": await create_timer(0.25).timeout
				if mode == "pause_resume":
					scene.resume_game()
			if mode.ends_with("cycles"):
				scene.show_main_menu()
				if refs.is_empty() or not await drain(refs):
					quit(7)
					return
				for frame in 15: await process_frame
				print("RETURN ", cycle, " ", scene.game_feel.audio.snapshot().playing)
	print("REQUEST")
	await scene.request_quit()
	print("GRACEFUL_END")
