extends "res://tests/beta_sprint/mv62_audio11/control.gd"

func run() -> void:
	var profile := OS.get_environment("APPDATA").replace("\\","/")
	evidence = profile.get_base_dir()
	if not (profile.begins_with("E:/godot/qa/mv63-audio11-") and OS.get_user_data_dir().replace("\\","/").begins_with(profile+"/") and AudioServer.get_driver_name()=="Dummy" and DisplayServer.get_name()=="headless"):
		quit(2)
		return
	var d = load("res://game/feel/audio/audio_director.gd").new()
	root.add_child(d)
	start_meter()
	gains=d.snapshot().bus_gains
	await create_timer(0.4).timeout
	for name in ["menu","surface","inner"]:
		d.set_music("menu" if name=="menu" else "exploration",int(name=="inner"))
		await create_timer(1.0).timeout
		mark(name,"")
		await create_timer(1.6).timeout
		d.clear()
		await create_timer(0.4).timeout
	var manifest = JSON.parse_string(FileAccess.get_file_as_string(d.manifest_path))
	for cue in d.SFX_CUES + ["discovery"]:
		if cue == "goal": continue
		var entry = manifest.music.discovery if cue=="discovery" else manifest.sfx[cue]
		mark(cue,"")
		d.play_ui(cue,cue)
		await create_timer(entry.length_seconds+0.35).timeout
		d.clear()
		await create_timer(0.3).timeout
	mark("goal","")
	d.play_ui("complete","result")
	d.play_ui("goal","result")
	await create_timer(5.6).timeout
	check(d.snapshot().cue_counts.get("goal")==1 and d.snapshot().cue_counts.get("music:complete")==1,"single completion")
	check(d.snapshot().issues.is_empty() and gains==d.snapshot().bus_gains,"stable gains")
	d.clear()
	d.queue_free()
	await create_timer(0.35).timeout
	stop_meter()
	if not failed: print("CONTROL_OK")
	quit(int(failed))
