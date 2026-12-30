extends SceneTree

var evidence := ""
var failed := false

func _initialize() -> void:
	call_deferred("run")

func check(ok:bool,label:String) -> void:
	if not ok:
		failed=true
		printerr("FAIL: ",label)

var meters := {}
var files := {}
var marks := []
var gains := {}
var total := 0

func start_meter() -> void:
	for name in ["Master","Ambience","SFX"]:
		var bus := AudioServer.get_bus_index(name)
		check(AudioServer.get_bus_effect_count(bus)==0,"dry bus "+name)
		var effect := AudioEffectCapture.new()
		effect.buffer_length = 4.0
		meters[name] = effect
		files[name] = FileAccess.open(evidence.path_join(name+".f32"),FileAccess.WRITE)
		AudioServer.add_bus_effect(bus,effect)

func drain() -> void:
	for name in meters:
		var n:int = meters[name].get_frames_available()
		if n > 0:
			files[name].store_buffer(meters[name].get_buffer(n).to_byte_array())
			if name=="Master": total += n

func mark(label:String,id:String) -> void:
	marks.append([total+meters.Master.get_frames_available(),label,id])

func _process(_delta:float) -> bool:
	if not meters.is_empty(): drain()
	return false

func stop_meter() -> void:
	drain()
	for name in meters:
		check(meters[name].get_discarded_frames()==0,"no missing samples "+name)
		AudioServer.remove_bus_effect(AudioServer.get_bus_index(name),0)
		files[name].close()
	meters.clear()
	var data = {"marks":marks,"rate":AudioServer.get_mix_rate(),"gains":gains,"frames":total}
	FileAccess.open(evidence.path_join("meter.json"),FileAccess.WRITE).store_string(JSON.stringify(data))

func run() -> void:
	var profile := OS.get_environment("APPDATA").replace("\\","/")
	evidence = profile.get_base_dir()
	var save_path := "user://beta_sprint/spatial_formal/mv62_audio11.json"
	if not (profile.begins_with("E:/godot/qa/mv62-audio11-") and OS.get_user_data_dir().replace("\\","/").begins_with(profile+"/") and not FileAccess.file_exists(save_path) and AudioServer.get_driver_name()=="Dummy" and DisplayServer.get_name()=="headless"):
		quit(2)
		return
	var d = load("res://game/feel/audio/audio_director.gd").new()
	root.add_child(d)
	start_meter()
	gains=d.snapshot().bus_gains
	for name in ["menu","surface","inner"]:
		d.clear()
		d.set_music("menu" if name=="menu" else "exploration",int(name=="inner"))
		await create_timer(1.0).timeout
		mark(name,"")
		await create_timer(10.5).timeout
	d.clear()
	await create_timer(0.5).timeout
	for cue in ["cube_roll","cube_contact","world_shift","goal"]:
		mark(cue,"")
		d.play_ui(cue,cue)
		await create_timer(5.4 if cue=="goal" else 1.5).timeout
	check(d.snapshot().issues.is_empty(),"no missing cues")
	d.clear()
	d.queue_free()
	await create_timer(0.35).timeout
	stop_meter()
	if not failed: print("CONTROL_OK")
	quit(int(failed))
