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
	check(shift.volume_db==base and d._duck_elapsed<0,label)

func run() -> void:
	var profile := OS.get_environment("APPDATA").replace("\\","/")
	evidence = profile.get_base_dir()
	if not (profile.begins_with("E:/godot/qa/mv74-audio11-") and OS.get_user_data_dir().replace("\\","/").begins_with(profile+"/") and AudioServer.get_driver_name()=="Dummy" and DisplayServer.get_name()=="headless"):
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
		var label := "%d_6"%blocks
		mark("shift",label)
		d.play_ui("world_shift",identity())
		while shift.playing and shift.get_playback_position()<(blocks*4096-128)/44100.0:
			await process_frame
		check(shift.playing,"shift active")
		mark("disconnect",label)
		d.play_ui("perspective_disconnect",identity())
		await create_timer(0.14).timeout
		check(shift.volume_db==base-6 and disconnect_player.volume_db==other,"hold")
		await create_timer(0.14).timeout
		check(base-6<shift.volume_db and shift.volume_db<base,"release ramp")
		await create_timer(0.14).timeout
		restored("release")
		await create_timer(0.61).timeout
		d.clear()
		await create_timer(0.12).timeout
	stop_meter()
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
	await overlap()
	d.apply_settings({"muted":true,"sfx":0.5,"music":0.25,"master":0.75})
	await create_timer(0.11).timeout
	check(d.snapshot().master_muted and shift.volume_db==base-6,"muted hold")
	d.set_paused(true)
	await create_timer(0.40).timeout
	check(shift.volume_db==base-6,"muted pause")
	d.set_paused(false)
	await create_timer(0.31).timeout
	restored("restore while muted")
	check(d.snapshot().master_muted,"remain muted")
	d.apply_settings({"muted":false})
	var state = d.snapshot()
	check(not state.master_muted and is_equal_approx(state.bus_gains.SFX,gains.SFX+linear_to_db(0.5)),"independent sfx")
	check(is_equal_approx(state.bus_gains.Ambience,gains.Ambience+linear_to_db(0.25)),"independent music")
	check(is_equal_approx(state.bus_gains.Master,linear_to_db(0.75)),"independent master")
	d.clear()
	await overlap()
	d.apply_settings({"sfx":0.0})
	await create_timer(0.41).timeout
	restored("zero sfx")
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")),"still zero")
	d.apply_settings({"sfx":1.0,"music":1.0,"master":1.0})
	d.clear()
	var result: AudioStreamPlayer = d.get_node("music_complete")
	var trim := result.volume_db
	d.play_ui("goal",identity())
	await overlap()
	d.clear_for_classic_replay()
	d.set_music("exploration",0)
	restored("clear duck before result fade")
	check(result.playing and not shift.playing and not disconnect_player.playing,"only music carries")
	d.play_ui("world_shift",identity())
	await create_timer(0.1).timeout
	d.play_ui("perspective_disconnect",identity())
	await create_timer(0.18).timeout
	check(result.playing and result.volume_db<trim and shift.volume_db==base-6,"concurrent fades")
	await create_timer(0.27).timeout
	restored("independent recovery")
	check(not result.playing and result.volume_db==trim and d.get_node("music_surface").playing,"music transition")
	check(d.snapshot().voice_count==18 and d.get_child_count()==18,"same players")
	d.clear()
	check(d.snapshot().bus_gains==gains and d.snapshot().issues.is_empty(),"unchanged buses")
	await overlap()
	d.queue_free()
	await create_timer(0.35).timeout
	if not failed: print("LAB_PASS")
	quit(int(failed))
