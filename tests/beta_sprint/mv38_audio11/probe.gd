extends SceneTree

var failed := false

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		print("MV38 FAIL ", label)

func peak(bus: String) -> float:
	return AudioServer.get_bus_peak_volume_left_db(AudioServer.get_bus_index(bus), 0)

func run() -> void:
	var profile := OS.get_environment("APPDATA").replace("\\", "/")
	if not (profile.begins_with("E:/godot/qa/mv38-audio11-") and OS.get_user_data_dir().replace("\\", "/").begins_with(profile + "/") and AudioServer.get_driver_name() == "Dummy" and DisplayServer.get_name() == "headless"):
		quit(2)
		return
	var mode := OS.get_cmdline_user_args()[0]
	var shell = load("res://game/shell/game_feel_shell.tscn").instantiate()
	root.add_child(shell)
	current_scene = shell
	await create_timer(0.8).timeout
	var audio = shell.game_feel.audio
	var manifest = JSON.parse_string(FileAccess.get_file_as_string(audio.manifest_path))
	var count := 0
	for category in ["music", "sfx"]:
		for cue in manifest[category]:
			var entry = manifest[category][cue]
			var wav = audio.get_node(category + "_" + cue).stream
			check(FileAccess.file_exists(entry.path) == (mode == "raw"), cue + " storage")
			var imported = ResourceLoader.load(entry.path) if mode != "raw" else null
			if mode != "raw": check(imported is AudioStreamWAV, cue + " import")
			if imported:
				check(imported.loop_mode == AudioStreamWAV.LOOP_DISABLED, cue + " cache")
			if not wav is AudioStreamWAV:
				check(false, cue + " missing")
				wav = imported
				if wav == null: continue
			else:
				count += 1
			var frames := roundi(wav.get_length() * wav.mix_rate)
			print("MV38 WAV ", cue, " ", wav.mix_rate, " ", frames, "/", entry.frame_count)
			check(wav.mix_rate == manifest.sample_rate and frames == entry.frame_count, cue + " metadata")
			if entry.loop:
				check(wav != imported and wav.loop_mode == AudioStreamWAV.LOOP_FORWARD and wav.loop_begin == entry.loop_start_frame and wav.loop_end == entry.loop_end_frame, cue + " loop")
			else:
				check(wav.loop_mode == AudioStreamWAV.LOOP_DISABLED, cue + " one shot")
	var menu = audio.get_node("music_menu")
	check(count == 18 and audio.snapshot().issues.is_empty(), "resources")
	check(shell.state == shell.State.MAIN_MENU and menu.playing and menu.get_playback_position() > 0 and menu.volume_db > -60 and peak("Ambience") > -100, "menu")
	print("MV38 MENU ", count, " ", menu.get_playback_position(), " ", menu.volume_db, " peak ", peak("Ambience"))
	if not failed and mode == "play":
		shell.view.buttons.new.pressed.emit()
		await create_timer(0.85).timeout
		var state = audio.snapshot()
		print("MV38 PLAY ", state.playing, " peak ", peak("Ambience"))
		check(shell.current_id == "mutsumi_l01" and shell.state == shell.State.PLAYING and not menu.playing and "music:surface" in state.playing and "music:inner" in state.playing and peak("Ambience") > -100, "exploration")
		# L01: walk north, shift, rotate east, cross, shift back, plate and goal.
		for code in [KEY_W,KEY_W,KEY_W,KEY_SPACE,KEY_W,KEY_W,KEY_D,KEY_D,KEY_D,KEY_E,KEY_W,KEY_SPACE,KEY_W,KEY_W,KEY_W,KEY_W]:
			for down in [true, false]:
				var event := InputEventKey.new()
				event.physical_keycode = code
				event.keycode = code
				event.pressed = down
				Input.parse_input_event(event)
				await process_frame
			await create_timer(0.48).timeout
		state = audio.snapshot()
		print("MV38 GOAL ", shell.state, " ", state.playing, " ", state.cue_counts, " peak ", peak("SFX"))
		check(shell.state == shell.State.LEVEL_COMPLETE and "music:complete" in state.playing, "goal")
		for cue in ["cube_roll", "world_shift", "goal", "music:complete"]:
			check(state.cue_counts.get(cue, 0) > 0, cue)
		check(state.cue_counts.get("goal") == 1 and state.cue_counts.get("music:complete") == 1 and "sfx:goal" in state.playing and peak("SFX") > -100, "single completion")
		check(state.issues.is_empty(), "gameplay diagnostics")
	await shell.request_quit()
	check(audio.snapshot().playing.is_empty(), "shutdown")
	if not failed: print("MV38 PASS ", mode)
