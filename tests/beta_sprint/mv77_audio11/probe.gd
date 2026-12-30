extends "res://tests/beta_sprint/mv67_audio11/boundary.gd"

var rows := []
var menu_id := ""
var envelope := []

func voice_id(p:AudioStreamPlayer) -> String:
	return str(p.get_stream_playback().get_instance_id()) if p.has_stream_playback() else ""

func _process(delta:float) -> bool:
	if not meters.is_empty() and is_instance_valid(director):
		var music := []
		for key in ["music_menu","music_surface","music_inner"]:
			var p:AudioStreamPlayer=director.get_node(key)
			if p.playing and not p.stream_paused: music.append([key,p.volume_db,p.get_playback_position(),voice_id(p)])
		envelope.append([Time.get_ticks_msec(),total+meters.Master.get_frames_available(),music])
	return super._process(delta)

func snap(label:String) -> void:
	var s=director.snapshot()
	var live := []
	for p in shell.find_children("*","AudioStreamPlayer",true,false):
		if p.playing and not p.stream_paused: live.append([p.name,p.bus,p.volume_db,voice_id(p)])
	rows.append([label,total+meters.Master.get_frames_available(),shell.view.screen,s.context,s.world_blend,live])
	check(s.issues.is_empty() and s.voice_count==18,"director "+label)

func menu(label:String,keep:bool) -> void:
	snap(label)
	var id:=voice_id(director.get_node("music_menu"))
	check(not id.is_empty() and rows[-1][5].size()==1 and rows[-1][5][0][0]=="music_menu","only menu "+label)
	if keep: check(id==menu_id,"continuous menu "+label)
	menu_id=id
	check(streams.filter(func(r):return r.get_ref()!=null).size()==18,"no extra streams")

func enter(label:String) -> void:
	var p:AudioStreamPlayer=director.get_node("music_menu")
	var ref:WeakRef=weakref(p.get_stream_playback())
	mark("press",label)
	if label=="lab":
		check(shell.game_feel.lab_entry.visible,"lab exposed")
		shell.game_feel.lab_entry.pressed.emit()
		await process_frame
	else:
		await action(label)
	await delay(1.35)
	snap(label)
	var world:int=shell.adapter.level.runtime.get_state().player.location.layer if label=="lab" else shell.adapter.level.mover.world
	check(shell.game_feel.lab_active==(label=="lab") and shell.state==shell.State.PLAYING,"entry "+label)
	check(ref.get_ref()==null,"menu retired "+label)
	check(rows[-1][5].size()==2 and director.snapshot().context=="exploration","two stems "+label)
	check(absf(director.snapshot().world_blend-world)<0.001,"correct layer "+label)
	var first:AudioStreamPlayer=director.get_node("music_surface")
	var second:AudioStreamPlayer=director.get_node("music_inner")
	check(first.playing and second.playing and absf(first.get_playback_position()-second.get_playback_position())<0.1,"aligned")
	check((first.volume_db>second.volume_db)==(world==0),"correct gain")
	var refs:=[weakref(first.get_stream_playback()),weakref(second.get_stream_playback()),weakref(shell.adapter.level)]
	shell.pause_game()
	await delay(0.48)
	snap(label+"_pause")
	check(rows[-1][5].is_empty(),"paused")
	mark("press",label+"_return")
	await action("main")
	await delay(1.25)
	menu(label+"_menu",false)
	check(refs.all(func(r):return r.get_ref()==null),"unloaded "+label)

func run() -> void:
	var profile:=OS.get_environment("APPDATA").replace("\\","/")
	evidence=profile.get_base_dir()
	save_path="user://beta_sprint/spatial_formal/mv77_audio11.json"
	if not (profile.begins_with("E:/godot/qa/mv77-audio11-") and OS.get_user_data_dir().replace("\\","/").begins_with(profile+"/") and not FileAccess.file_exists(save_path) and AudioServer.get_driver_name()=="Dummy" and DisplayServer.get_name()=="headless"):
		quit(2)
		return
	campaign_stage=OS.get_environment("MV77_MODE")
	shell=load("res://game/shell/game_feel_shell.tscn").instantiate()
	shell.save_path=save_path
	root.add_child(shell)
	director=shell.game_feel.audio
	start_meter()
	watch(director,"shell")
	gains=director.snapshot().bus_gains
	await delay(1.5)
	menu("boot",false)
	await enter("lab")
	await enter("new")
	var disk:=FileAccess.get_sha256(save_path)
	for button in ["new","cancel_new","settings","cancel"]:
		mark("press","dialog_"+button)
		if button=="cancel":
			shell.game_feel.ui.buttons.cancel.pressed.emit()
		else: await action(button)
		await delay(0.45)
		menu("dialog_"+button,true)
		if button=="new": check(shell.view.screen=="confirm_new","confirm")
		if button=="settings":
			check(shell.settings_open,"settings")
			shell.game_feel.ui.sliders.music.value=24
			shell.game_feel.ui.buttons.muted.button_pressed=true
			await delay(0.36)
			check(director.snapshot().master_muted,"preview")
	check(not shell.settings_open and not director.snapshot().master_muted and director.snapshot().bus_gains==gains,"preview restored")
	check(FileAccess.get_sha256(save_path)==disk,"cancelled save unchanged")
	var count:=20 if campaign_stage=="burst" else 3
	for i in count:
		for button in ["select","main"]:
			mark("press",button+str(i))
			await action(button)
			if campaign_stage!="burst": await delay(0.32)
			check(voice_id(director.get_node("music_menu"))==menu_id,"navigation head")
	await delay(0.7)
	menu("navigation",true)
	await enter("continue")
	await enter("lab")
	mark("quit","")
	var final_ref:WeakRef=weakref(director.get_node("music_menu").get_stream_playback())
	shell.view.buttons.quit.pressed.emit()
	await process_frame
	check(shell._quit_requested and director.snapshot().playing.is_empty(),"quit cleared")
	await create_timer(0.07).timeout
	snap("shutdown")
	rows.append(["quit_ref_pending_70ms",final_ref.get_ref()!=null])
	stop_meter()
	FileAccess.open(evidence.path_join("states.json"),FileAccess.WRITE).store_string(JSON.stringify({"rows":rows,"curve":envelope}))
	save_report()
