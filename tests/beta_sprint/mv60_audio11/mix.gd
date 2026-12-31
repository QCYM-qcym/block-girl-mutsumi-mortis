extends SceneTree

const Director = preload("res://game/feel/audio/audio_director.gd")
var d
var failed := false
var capture := AudioEffectCapture.new()
var peak := 0.0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		print("FAIL: ", label)

func level(cue: String) -> float:
	var player = d.get_node("music_" + cue)
	return db_to_linear(player.volume_db + 3.0) if player.playing else 0.0

func power() -> float:
	return level("menu")**2 + level("surface")**2 + level("inner")**2

func measure(label: String) -> float:
	var block := capture.get_buffer(capture.get_frames_available())
	var high := 0.0
	for frame in block:
		high = maxf(high,maxf(absf(frame.x),absf(frame.y)))
	peak = maxf(peak,high)
	print("MV60 ",label," frames=",block.size()," peak=",high," power=",power())
	check(block.size()>1000 and capture.get_discarded_frames()==0,"valid PCM "+label)
	return high

func run() -> void:
	var app := OS.get_environment("APPDATA").replace("\\","/")
	if not (app.begins_with("E:/godot/qa/mv60-audio11-") and OS.get_user_data_dir().replace("\\","/").begins_with(app+"/") and DisplayServer.get_name()=="headless" and AudioServer.get_driver_name()=="Dummy"):
		quit(2)
		return
	capture.buffer_length = 5.0
	AudioServer.add_bus_effect(0,capture)
	d = Director.new()
	root.add_child(d)
	d.set_music("menu")
	await create_timer(0.2).timeout
	var start := power()
	check(start>0 and start<1,"menu easing")
	d.set_music("exploration",1)
	var low := start
	for i in 48:
		await process_frame
		low = minf(low,power())
	print("MV60 early entry power ",start," minimum ",low)
	check(low >= start-0.001 and level("inner")>0.99,"early entry without valley")
	check(measure("entry")>0.001,"audible entry")
	var before: float = d.snapshot().positions.inner
	for world in [0,1,0,1,0]:
		d.set_music("exploration",world)
		for i in 10:
			await process_frame
			check(absf(power()-1)<0.001,"equal power reversal")
			check(d.snapshot().positions.inner>=before,"no playhead restart")
			check(absf(d.snapshot().positions.inner-d.snapshot().positions.surface)<0.04,"paired clocks")
	d.set_music("menu")
	await create_timer(0.22).timeout
	var inner := level("inner")
	d.set_music("exploration",1)
	check(absf(level("inner")-inner)<0.001,"no jump on context reversal")
	d.set_paused(true)
	var pos = d.snapshot().positions.inner
	d.apply_settings({"music":0.4,"sfx":0.65})
	await create_timer(0.24).timeout
	check(absf(pos-d.snapshot().positions.inner)<0.04,"paused pair")
	d.set_paused(false)
	await create_timer(0.8).timeout
	check(absf(d.snapshot().bus_gains.Ambience-linear_to_db(0.4)+12)<0.01,"gain retained")
	check(measure("reverse")>0.001,"audible reverse")
	d.apply_settings({"muted":true})
	await create_timer(0.35).timeout
	capture.clear_buffer()
	await create_timer(0.35).timeout
	# Master effects run before mute. Check output mute directly.
	check(AudioServer.is_bus_mute(0),"master muted")
	d.apply_settings({"muted":false,"music":0.0})
	await create_timer(0.35).timeout
	capture.clear_buffer()
	await create_timer(0.35).timeout
	check(measure("zero music")<0.00001,"zero music isolates bed")
	d.apply_settings({"music":1.0})
	await create_timer(0.4).timeout
	check(measure("restore")>0.001,"music restored")
	d.play_ui("goal","end")
	d.play_ui("goal","end")
	await create_timer(0.36).timeout
	check(power()==0 and d.snapshot().cue_counts.get("music:complete")==1,"result alone")
	check(measure("goal")>0.001 and peak<0.95,"result and headroom")
	d.clear()
	check(d.snapshot().playing.is_empty(),"clear retires every voice")
	d.queue_free()
	await create_timer(0.35).timeout
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	if not failed: print("MV60 PASS")
	quit(int(failed))
