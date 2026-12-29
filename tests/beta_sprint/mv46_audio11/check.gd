extends "res://tests/beta_sprint/mv34_audio11/audit.gd"

var director
var monitoring := false
var quiet := 0.0
var longest := 0.0
var previous := 0.0
var restarts := 0

func _process(delta: float) -> bool:
	if monitoring and shell.state == shell.State.PLAYING:
		var player = director.get_node("music_surface")
		var pos: float = player.get_playback_position()
		if pos + 0.05 < previous and previous < player.stream.get_length() - 0.2:
			restarts += 1
		previous = pos
		quiet = quiet + delta if peak() < -100 else 0.0
		longest = maxf(longest, quiet)
	return false

func peak() -> float:
	var bus := AudioServer.get_bus_index("Ambience")
	return maxf(AudioServer.get_bus_peak_volume_left_db(bus,0), AudioServer.get_bus_peak_volume_right_db(bus,0))

func sample(label: String) -> void:
	record(label)
	trace[-1].peak = peak()
	var active := []
	for player in shell.find_children("*","AudioStreamPlayer",true,false):
		if player.bus == "Ambience" and player.playing and not player.stream_paused:
			active.append(str(player.name))
	trace[-1].active = active
	print("MV46 ", shell.current_id, " ", label, " ", active, " ", peak())

func run() -> void:
	var profile := OS.get_environment("APPDATA").replace("\\","/")
	evidence = profile.get_base_dir()
	save_path = "user://beta_sprint/spatial_formal/mv46_audio11.json"
	if not (profile.begins_with("E:/godot/qa/mv46-audio11-") and OS.get_user_data_dir().replace("\\","/").begins_with(profile+"/") and not FileAccess.file_exists(save_path) and AudioServer.get_driver_name()=="Dummy" and DisplayServer.get_name()=="headless"):
		quit(2)
		return
	campaign_stage = "ten"
	for id in Factory.ids(): expected.append("spatial_"+str(id))
	shell = load("res://game/shell/game_feel_shell.tscn").instantiate()
	shell.save_path = save_path
	root.add_child(shell)
	shell.adapter.completed.connect(observe_completion)
	watch(shell.game_feel.audio,"shell")
	for bus in AudioServer.bus_count:
		check(AudioServer.get_bus_effect_count(bus)==0,"dry bus "+AudioServer.get_bus_name(bus))
	await delay(0.85)
	sample("menu")
	check(trace[-1].active == ["music_menu"] and peak()>-100,"menu signal")
	var recipes = JSON.parse_string(FileAccess.get_file_as_string("res://tests/beta_sprint/shell_batch_02/delivered_routes.json"))
	for i in 10:
		await action("new" if i==0 else "next")
		check(shell.current_id == expected[i],"level "+expected[i])
		director = shell.game_feel.audio if i<5 else shell.adapter.level.host.audio_bridge.director
		await delay(0.85)
		sample("spawn")
		check_pair()
		shell.pause_game()
		await delay(0.15)
		var pos = director.snapshot().positions.surface
		await delay(0.32)
		sample("pause")
		check(director.snapshot().paused and trace[-1].active.is_empty() and absf(director.snapshot().positions.surface-pos)<0.05,"paused "+expected[i])
		shell.resume_game()
		await delay(0.36)
		sample("resume")
		check_pair()
		check(director.snapshot().positions.surface > pos,"advancing "+expected[i])
		if i in [0,5]:
			for mute in [true,false]:
				shell.open_settings()
				for key_name in GAINS: shell.game_feel.ui.sliders[key_name].value = GAINS[key_name]*100
				shell.game_feel.ui.buttons.muted.button_pressed = mute
				shell.save_settings()
				shell.resume_game()
				await delay(0.42)
				verify_gain(mute)
				sample("mute" if mute else "unmute")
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
		trace[-1].quiet_seconds = longest
		trace[-1].restarts = restarts
		check(restarts==0 and longest<0.5,"exploration continuity "+expected[i])
		check(trace[-1].active==["music_complete"] and peak()>-100,"result alone "+expected[i])
		check(director.snapshot().issues.is_empty(),"director diagnostics "+expected[i])
		game = null
		director = null
	await action("main")
	await delay(0.85)
	sample("return")
	check(shell.state==shell.State.MAIN_MENU and trace[-1].active==["music_menu"] and peak()>-100,"menu restored")
	verify_gain(false)
	await shell.request_quit()
	save_report()

func check_pair() -> void:
	var active = trace[-1].active
	check(active.size()==2 and "music_surface" in active and "music_inner" in active and peak()>-100,"exploration pair "+shell.current_id)
