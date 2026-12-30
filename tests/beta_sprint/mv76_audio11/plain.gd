extends "res://tests/beta_sprint/mv62_audio11/control.gd"

func run() -> void:
	var profile := OS.get_environment("APPDATA").replace("\\","/")
	evidence=profile.get_base_dir()
	if not (profile.begins_with("E:/godot/qa/mv76-audio11-") and OS.get_user_data_dir().replace("\\","/").begins_with(profile+"/") and AudioServer.get_driver_name()=="Dummy" and DisplayServer.get_name()=="headless"):
		quit(2)
		return
	var stream := AudioStreamWAV.load_from_file("res://production/experimental/game_feel_01/audio/exports/bgm_menu.wav")
	stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin=0
	stream.loop_end=1176000
	check(stream.mix_rate==44100 and roundi(stream.get_length()*stream.mix_rate)==stream.loop_end,"original length")
	var p:=AudioStreamPlayer.new()
	root.add_child(p)
	p.stream=stream
	p.volume_db=-3
	p.bus="Ambience"
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Ambience"),-12)
	gains={"Master":0,"SFX":-6,"Ambience":-12}
	start_meter()
	p.play()
	await create_timer(56).timeout
	mark("idle","menu")
	stop_meter()
	p.stop()
	p.queue_free()
	await create_timer(0.4).timeout
	if not failed: print("PLAIN_PASS")
	quit(int(failed))
