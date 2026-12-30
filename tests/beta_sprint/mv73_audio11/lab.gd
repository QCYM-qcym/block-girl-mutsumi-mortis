extends "res://tests/beta_sprint/mv62_audio11/control.gd"

var d
var shift: AudioStreamPlayer
var disconnect_player: AudioStreamPlayer
var base: float
var seq := 0

func identity() -> Dictionary:
	seq += 1
	return {"session_id":"lab","level_run_id":"lab","generation":0,"attempt_id":seq}

func overlap() -> Dictionary:
	d.play_ui("world_shift",identity())
	await create_timer(0.25).timeout
	var id := identity()
	d.play_ui("perspective_disconnect",id)
	check(shift.volume_db==base-6,"only active competitor attenuated")
	return id

func restored(label: String) -> void:
	check(shift.volume_db==base and d.elapsed<0,label)

func run() -> void:
	var profile := OS.get_environment("APPDATA").replace("\\","/")
	evidence = profile.get_base_dir()
	if not (profile.begins_with("E:/godot/qa/mv73-audio11-") and OS.get_user_data_dir().replace("\\","/").begins_with(profile+"/") and AudioServer.get_driver_name()=="Dummy" and DisplayServer.get_name()=="headless"):
		quit(2)
		return
	d = load("res://game/feel/audio/audio_director.gd").new()
	root.add_child(d)
	shift = d.get_node("sfx_world_shift")
	disconnect_player = d.get_node("sfx_perspective_disconnect")
	base = shift.volume_db
	var other := disconnect_player.volume_db
	start_meter()
	gains = d.snapshot().bus_gains
	for blocks in [2,3,4]:
		for depth in [0.0,3.0,6.0,9.0]:
			d.depth = depth
			var label := "%d_%d"%[blocks,depth]
			mark("shift",label)
			d.play_ui("world_shift",identity())
			while shift.playing and shift.get_playback_position()<(blocks*4096-128)/44100.0:
				await process_frame
			check(shift.playing,"shift active")
			mark("disconnect",label)
			d.play_ui("perspective_disconnect",identity())
			check(shift.volume_db==base-depth and disconnect_player.volume_db==other,"target gain")
			await create_timer(0.28).timeout
			if depth>0: check(base-depth<shift.volume_db and shift.volume_db<base,"release ramp")
			await create_timer(0.14).timeout
			restored("release")
			await create_timer(0.61).timeout
			d.clear()
			await create_timer(0.12).timeout
	stop_meter()
	d.depth=6.0
	d.play_ui("perspective_disconnect",identity())
	restored("isolated disconnect")
	d.clear()
	var old := await overlap()
	d.set_paused(true)
	await create_timer(0.5).timeout
	check(shift.stream_paused and shift.volume_db==base-6,"pause freezes")
	d.set_paused(false)
	d.cancel(old)
	restored("disconnect cancellation")
	check(shift.playing and not disconnect_player.playing,"other voice survives")
	d.clear()
	var source := identity()
	d.play_ui("world_shift",source)
	await create_timer(0.2).timeout
	d.play_ui("perspective_disconnect",identity())
	d.cancel(source)
	restored("shift cancellation")
	check(not shift.playing and disconnect_player.playing,"disconnect survives")
	d.clear()
	var obsolete := await overlap()
	d.play_ui("world_shift",identity())
	d.cancel(obsolete)
	restored("replacement")
	await create_timer(0.45).timeout
	check(shift.playing and shift.volume_db==base,"no late callback")
	d.clear()
	await overlap()
	d.clear_for_classic_replay()
	restored("classic reset")
	await overlap()
	d.set_paused(true)
	d.clear()
	restored("paused clear")
	d.set_paused(false)
	check(d.snapshot().bus_gains==gains and d.snapshot().issues.is_empty(),"unchanged buses")
	await overlap()
	d.queue_free()
	await create_timer(0.35).timeout
	if not failed: print("LAB_PASS")
	quit(int(failed))
