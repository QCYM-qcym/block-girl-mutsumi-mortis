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

var pressed_count := 0
var initial_menu:String

func send_button(button:Button,method:String,down:bool,repeat_key:=false) -> void:
	if method=="mouse":
		var m:=InputEventMouseButton.new()
		m.position=button.get_global_rect().get_center()
		m.global_position=m.position
		m.button_index=MOUSE_BUTTON_LEFT
		m.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
		m.pressed=down
		root.push_input(m,true)
	else:
		var k:=InputEventKey.new()
		k.keycode=KEY_ENTER if method=="enter" else KEY_SPACE
		k.pressed=down
		k.echo=repeat_key
		root.push_input(k,true)

func trial(idx:int,method:String,mode:String) -> void:
	var label:="%s_%s_%d_%d"%[mode,method,idx,rows.size()]
	var view=shell.view
	var button:Button=view._toolbar.get_child(idx)
	var layer:int=view._world_layer
	var accepted:bool=idx!=layer if idx<2 else not view._reduced_motion
	var disk:=FileAccess.get_sha256(save_path)
	var before:=pressed_count
	var count:=cues.size()
	var base:=count_cue("ui_select")
	mark("start",label)
	if method=="mouse":
		var move:=InputEventMouseMotion.new()
		move.position=button.get_global_rect().get_center()
		move.global_position=move.position
		root.push_input(move,true)
	else:
		button.grab_focus()
	await delay(0.12)
	check(button.is_hovered() if method=="mouse" else button.has_focus(),"target "+label)
	send_button(button,method,true)
	await delay(0.06)
	if method!="mouse": send_button(button,method,true,true)
	mark("release",label)
	send_button(button,method,false)
	mark("after",label)
	var n:=count_cue("ui_select")-base
	check(pressed_count==before+1,"activation "+label)
	check(n==int(candidate and accepted) and cues.size()==count+n,"cue "+label)
	check(view._world_layer==(idx if idx<2 else layer),"world "+label)
	if idx>=2:
		var target:Vector2=view.backdrop._target
		check((target.x>0 if idx==2 else target.y>0)==accepted,"pose "+label)
	var snap:Dictionary=director.snapshot()
	rows.append([label,accepted,n,snap.bus_gains,snap.master_muted,AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX"))])
	await delay(0.55)
	mark("end",label)
	check(initial_menu==play_id("music_menu") and director.snapshot().context=="menu" and play_id("music_inner")=="" and play_id("music_surface")=="","music "+label)
	check(not director.get_node("sfx_ui_select").playing and FileAccess.get_sha256(save_path)==disk,"cleanup "+label)

func run() -> void:
	var profile:=OS.get_environment("APPDATA").replace("\\","/")
	evidence=profile.get_base_dir()
	save_path="user://beta_sprint/spatial_formal/mv84_audio11.json"
	if not (profile.begins_with("E:/godot/qa/mv84-audio11-") and OS.get_user_data_dir().replace("\\","/").begins_with(profile+"/") and not FileAccess.file_exists(save_path) and AudioServer.get_driver_name()=="Dummy" and DisplayServer.get_name()=="Windows"):
		quit(2)
		return
	campaign_stage=OS.get_environment("MV84_MODE")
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
	initial_menu=play_id("music_menu")
	check(not initial_menu.is_empty(),"menu playing")
	for button in shell.view._toolbar.get_children():
		button.pressed.connect(func(): pressed_count+=1)
	for method in ["mouse","enter","space"]:
		for idx in [1,1,2,3,0]: await trial(idx,method,"normal")
	for config in [["muted",true,100],["zero",false,0],["half",false,50],["restored",false,100]]:
		await set_audio(config[1],config[2])
		await trial(1,"mouse",config[0])
		await trial(2,"enter",config[0])
		await trial(0,"space",config[0])
	shell.open_settings()
	host.ui.buttons.reduced_motion.button_pressed=true
	shell.save_settings()
	await delay(0.6)
	check(shell.view._reduced_motion,"reduced")
	await trial(2,"mouse","reduced")
	await trial(3,"space","reduced")
	await trial(1,"enter","reduced")
	check(director.snapshot().voice_count==18 and director.snapshot().issues.is_empty(),"healthy director")
	shell.open_settings()
	var before:=count_cue("ui_back")
	await delay(0.2)
	stop_meter()
	FileAccess.open(evidence.path_join("trials.json"),FileAccess.WRITE).store_string(JSON.stringify(rows))
	await shell.request_quit()
	check(count_cue("ui_back")==before,"silent quit cancel")
	save_report()
