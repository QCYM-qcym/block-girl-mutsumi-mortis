extends "res://tests/beta_sprint/mv62_audio11/control.gd"

var d
var result: AudioStreamPlayer
var trim: float

func start_tail(id: Variant) -> void:
	d.play_ui("goal",id)
	await create_timer(0.15).timeout
	var voice := result.get_stream_playback().get_instance_id()
	d.clear_for_classic_replay()
	d.set_music("exploration",0)
	check(result.playing and result.get_stream_playback().get_instance_id()==voice,"carry same completion")
	check(not d.get_node("sfx_goal").playing,"no stale goal")
	await create_timer(0.12).timeout
	check(result.volume_db < trim,"gain falling")

func stopped(label: String) -> void:
	check(not result.playing and result.volume_db==trim,label)

func run() -> void:
	var profile := OS.get_environment("APPDATA").replace("\\","/")
	if not (profile.begins_with("E:/godot/qa/mv70-audio11-") and OS.get_user_data_dir().replace("\\","/").begins_with(profile+"/") and AudioServer.get_driver_name()=="Dummy" and DisplayServer.get_name()=="headless"):
		quit(2)
		return
	d = load("res://game/feel/audio/audio_director.gd").new()
	root.add_child(d)
	result = d.get_node("music_complete")
	trim = result.volume_db
	await start_tail("pause")
	d.set_paused(true)
	var held := result.volume_db
	await create_timer(0.6).timeout
	check(result.stream_paused and result.volume_db==held,"freeze")
	d.set_paused(false)
	await create_timer(0.12).timeout
	check(result.playing and result.volume_db<held,"resume")
	d.clear_for_classic_replay()
	d.set_music("exploration",1)
	await create_timer(0.28).timeout
	stopped("repeated call does not extend")
	await start_tail("menu")
	d.set_music("menu")
	stopped("menu")
	await start_tail("unload")
	d.clear()
	stopped("unload")
	var old := {"session_id":"qa","level_run_id":"old","generation":1,"attempt_id":1}
	await start_tail(old)
	d.play_ui("goal","replacement")
	var replacement := result.get_stream_playback().get_instance_id()
	d.cancel(old)
	d.play_ui("goal",old)
	await create_timer(0.6).timeout
	check(result.playing and result.volume_db==trim and result.get_stream_playback().get_instance_id()==replacement,"replacement survives old cancellation and deadline")
	d.clear()
	d.cue_played.connect(_on_first_goal,CONNECT_ONE_SHOT)
	d.play_ui("goal","reentrant")
	stopped("epoch invalidates pending completion")
	await start_tail("paused_clear")
	d.set_paused(true)
	d.clear()
	stopped("paused teardown")
	d.set_paused(false)
	await start_tail("exit")
	var ref: WeakRef = weakref(result.get_stream_playback())
	check(d.snapshot().issues.is_empty(),"director diagnostics")
	d.set_paused(true)
	d.queue_free()
	await create_timer(0.4).timeout
	check(ref.get_ref()==null,"paused exit released playback")
	if not failed: print("LIFECYCLE_PASS")
	quit(int(failed))


func _on_first_goal(cue: String, _id: Variant) -> void:
	if cue=="goal": d.clear_for_classic_replay()
