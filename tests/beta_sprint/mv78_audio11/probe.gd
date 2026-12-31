extends "res://tests/beta_sprint/mv67_audio11/boundary.gd"

var rows := []
var host
var candidate := false

func play_id(key:String) -> String:
	var p:AudioStreamPlayer=director.get_node(key)
	return str(p.get_stream_playback().get_instance_id()) if p.has_stream_playback() else ""

func count_cue(key:String) -> int:
	return director.snapshot().cue_counts.get(key,0)

func set_audio(muted:bool,sfx:int) -> void:
	shell.open_settings()
	host.ui.buttons.muted.button_pressed=muted
	host.ui.sliders.sfx.value=sfx
	shell.save_settings()
	await delay(0.5)
	check(not shell.settings_open and shell.progress.settings.muted==muted,"saved audio")
	check(AudioServer.is_bus_mute(0)==muted,"master state")
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX"))==(sfx==0),"sfx state")

func trial(label:String,kind:String,mode:String) -> void:
	var lab:=kind=="lab"
	var cue:="ui_select" if lab else "ui_back"
	var player:="sfx_"+cue
	var menu:=play_id("music_menu")
	var disk:=FileAccess.get_sha256(save_path)
	if not lab:
		shell.open_settings()
		await delay(0.15)
		if kind=="preview":
			host.ui.buttons.muted.button_pressed=not shell.progress.settings.muted
			host.ui.sliders.sfx.value=0
			await delay(0.35)
		if kind=="button":
			var prior:=count_cue("ui_select")
			host.lab_entry.pressed.emit()
			check(shell.settings_open and not host.lab_active and count_cue("ui_select")==prior,"blocked lab")
	var base:=count_cue(cue)
	var total_before:=cues.size()
	var start:=Time.get_ticks_usec()
	mark("press",label)
	match kind:
		"lab": host.lab_entry.pressed.emit()
		"escape":
			var event:=InputEventKey.new()
			event.keycode=KEY_ESCAPE
			event.pressed=true
			shell.handle_shell_input(event)
		_:
			host.ui.buttons.cancel.pressed.emit()
			host.ui.buttons.cancel.pressed.emit()
	mark("after",label)
	var dt:=Time.get_ticks_usec()-start
	var ref:WeakRef
	if play_id(player)!="": ref=weakref(director.get_node(player).get_stream_playback())
	var delta_count:=count_cue(cue)-base
	check(delta_count==int(candidate) and cues.size()-total_before==delta_count,"one request "+label)
	check(not shell.settings_open and host.lab_active==lab,"state "+label)
	check(not menu.is_empty() and (menu==play_id("music_menu"))!=lab,"menu head "+label)
	var snap:Dictionary=director.snapshot()
	rows.append([label,kind,mode,dt,delta_count,snap.bus_gains,snap.master_muted,
		AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX"))])
	await delay(1.15 if lab else 0.65)
	check(ref==null or ref.get_ref()==null,"cue released "+label)
	check(not director.get_node(player).playing,"cue stopped")
	check(FileAccess.get_sha256(save_path)==disk,"disk unchanged")
	mark("end",label)
	if lab:
		check(director.snapshot().context=="exploration" and play_id("music_menu")=="","lab exploration")
		shell.pause_game()
		await delay(0.3)
		await action("main")
		await delay(1.1)
	check(director.snapshot().context=="menu" and play_id("music_surface")=="" and play_id("music_inner")=="","clean menu")

func run() -> void:
	var profile:=OS.get_environment("APPDATA").replace("\\","/")
	evidence=profile.get_base_dir()
	save_path="user://beta_sprint/spatial_formal/mv78_audio11.json"
	if not (profile.begins_with("E:/godot/qa/mv78-audio11-") and OS.get_user_data_dir().replace("\\","/").begins_with(profile+"/") and not FileAccess.file_exists(save_path) and AudioServer.get_driver_name()=="Dummy" and DisplayServer.get_name()=="headless"):
		quit(2)
		return
	campaign_stage=OS.get_environment("MV78_MODE")
	candidate=campaign_stage=="candidate"
	shell=load("res://game/shell/game_feel_shell.tscn").instantiate()
	shell.save_path=save_path
	root.add_child(shell)
	host=shell.game_feel
	director=host.audio
	start_meter()
	watch(director,"shell")
	gains=director.snapshot().bus_gains
	await delay(1.3)
	for config in [["normal",false,100],["muted",true,100],["zero",false,0],["half",false,50],["restored",false,100]]:
		var mode:String=config[0]
		await set_audio(config[1],config[2])
		for kind in ["lab","button","preview","escape"]:
			await trial(mode+"_"+kind,kind,mode)
	await action("select")
	await delay(0.55)
	await trial("select_button","button","normal")
	await action("main")
	await delay(0.6)
	check(director.snapshot().voice_count==18 and director.snapshot().issues.is_empty(),"healthy director")
	shell.open_settings()
	var before:=count_cue("ui_back")
	await delay(0.2)
	stop_meter()
	FileAccess.open(evidence.path_join("trials.json"),FileAccess.WRITE).store_string(JSON.stringify(rows))
	await shell.request_quit()
	check(count_cue("ui_back")==before,"silent quit cancel")
	save_report()
