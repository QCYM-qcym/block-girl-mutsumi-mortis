extends "res://tests/beta_sprint/mv62_audio11/control.gd"

# Isolated feasibility control. No game code is patched, including in staging.
func run() -> void:
	var profile := OS.get_environment("APPDATA").replace("\\","/")
	evidence = profile.get_base_dir()
	if not (profile.begins_with("E:/godot/qa/mv69-audio11-") and OS.get_user_data_dir().replace("\\","/").begins_with(profile+"/") and AudioServer.get_driver_name()=="Dummy" and DisplayServer.get_name()=="headless"):
		quit(2)
		return
	var d = load("res://game/feel/audio/audio_director.gd").new()
	root.add_child(d)
	start_meter()
	gains = d.snapshot().bus_gains
	var result:AudioStreamPlayer = d.get_node("music_complete")
	var surface:AudioStreamPlayer = d.get_node("music_surface")
	var gain := result.volume_db
	for blocks in [14,18,25,28]:
		for method in ["clear","tail"]:
			var label: String = method+"_"+str(blocks)
			result.volume_db = gain
			d.play_ui("goal",label)
			# Align both cuts to the same observed one-shot playhead.
			while result.playing and result.get_playback_position() < (blocks * 4096 - 128) / 44100.0:
				await process_frame
			check(result.playing,"active result")
			mark(method,label)
			print("LAB_HEAD ",label," ",result.get_playback_position())
			if method=="clear":
				d.clear()
			else:
				# Retain only the one-shot music, never the goal SFX.
				d.get_node("sfx_goal").stop()
			d.set_music("exploration",0)
			if method=="tail":
				var start := Time.get_ticks_msec()
				while Time.get_ticks_msec()-start<450:
					var t := (Time.get_ticks_msec()-start)/450.0
					result.volume_db = gain + linear_to_db(maxf(0.0001,1.0-smoothstep(0.0,1.0,t)))
					await process_frame
				result.stop()
				result.volume_db = gain
			await create_timer(1.5 if method=="clear" else 1.05).timeout
			check(not result.playing and surface.playing,"completion retired")
			d.clear()
			await create_timer(0.35).timeout
	check(d.snapshot().issues.is_empty(),"director diagnostics")
	d.queue_free()
	await create_timer(0.35).timeout
	stop_meter()
	if not failed: print("LAB_PASS")
	quit(int(failed))
