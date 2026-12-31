extends "res://tests/beta_sprint/mv46_audio11/check.gd"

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

func watch(d:Node, owner:String) -> void:
	super.watch(d,owner)
	d.cue_played.connect(func(cue,_identity): mark(cue,shell.current_id))

func _process(delta:float) -> bool:
	if not meters.is_empty():
		drain()
		if monitoring and shell.state == shell.State.PLAYING:
			marks.append([total,"world",shell.current_id,director.snapshot().world_blend])
	return super._process(delta)

func sample(label:String) -> void:
	super.sample(label)
	mark(label,shell.current_id)
	var gain = shell.game_feel.audio.snapshot().bus_gains
	if gains.is_empty(): gains=gain
	check(gain == gains and not AudioServer.is_bus_mute(0),"stable bus gains "+label)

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
	save_path = "user://beta_sprint/spatial_formal/mv62_audio11.json"
	if not (profile.begins_with("E:/godot/qa/mv62-audio11-") and OS.get_user_data_dir().replace("\\","/").begins_with(profile+"/") and not FileAccess.file_exists(save_path) and AudioServer.get_driver_name()=="Dummy" and DisplayServer.get_name()=="headless"):
		quit(2)
		return
	campaign_stage = "ten"
	for id in Factory.ids(): expected.append("spatial_"+str(id))
	shell = load("res://game/shell/game_feel_shell.tscn").instantiate()
	shell.save_path = save_path
	start_meter()
	root.add_child(shell)
	shell.adapter.completed.connect(observe_completion)
	watch(shell.game_feel.audio,"shell")
	await delay(4.0)
	sample("menu")
	check(trace[-1].active == ["music_menu"] and peak()>-100,"menu signal")
	var recipes = JSON.parse_string(FileAccess.get_file_as_string("res://tests/beta_sprint/shell_batch_02/delivered_routes.json"))
	for i in 10:
		mark("enter",expected[i])
		await action("new" if i==0 else "next")
		check(shell.current_id == expected[i],"level "+expected[i])
		director = shell.game_feel.audio if i<5 else shell.adapter.level.host.audio_bridge.director
		await delay(1.8)
		sample("spawn")
		check_pair()
		previous = director.snapshot().positions.surface
		longest = 0
		quiet = 0
		restarts = 0
		monitoring = true
		if i<5:
			game = shell.adapter.level
			if i==0: await route_l01("normal")
			elif i==1: await route_l02("normal")
			elif i==2: await route_l03("alternate_views")
			else: await delivered_route(recipes.routes[expected[i]])
		else:
			await spatial_route()
		monitoring = false
		await checkpoint(i,expected[i])
		sample("result")
		await delay(1.4)
		trace[-1].quiet_seconds = longest
		trace[-1].restarts = restarts
		check(restarts==0 and longest<0.5,"exploration continuity "+expected[i])
		check(trace[-1].active==["music_complete"] and peak()>-100,"result alone "+expected[i])
		check(director.snapshot().issues.is_empty(),"director diagnostics "+expected[i])
		game = null
		director = null
	mark("main","")
	await action("main")
	await delay(2.0)
	sample("return")
	check(shell.state==shell.State.MAIN_MENU and trace[-1].active==["music_menu"] and peak()>-100,"menu restored")
	stop_meter()
	await shell.request_quit()
	save_report()
