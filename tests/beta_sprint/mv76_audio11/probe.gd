extends "res://tests/beta_sprint/mv67_audio11/boundary.gd"

var menu_id := ""
var menu_wraps := 0
var last_head := 0.0
var tracking := false
var details := []

func playback(player:AudioStreamPlayer) -> String:
	return str(player.get_stream_playback().get_instance_id()) if player.has_stream_playback() else ""

func _process(delta:float) -> bool:
	if tracking:
		var player:AudioStreamPlayer=shell.game_feel.audio.get_node("music_menu")
		if playback(player)!=menu_id:
			tracking=false
			check(false,"menu head replaced")
		var pos:=player.get_playback_position()
		if pos+1.0<last_head:
			menu_wraps+=1
			mark("wrap",str(menu_wraps))
		last_head=pos
	return super._process(delta)

func focus(active:bool) -> void:
	shell.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN if active else Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)

func pair() -> Array:
	return [playback(director.get_node("music_surface")),playback(director.get_node("music_inner"))]

func observe(label:String,stage:String) -> void:
	mark(stage,label)
	var active := []
	for p in shell.find_children("*","AudioStreamPlayer",true,false):
		if p.playing and not p.stream_paused: active.append([p.name,playback(p),p.get_playback_position()])
	details.append([label,stage,active,director.snapshot().world_blend if director else null])

func check_pause(label:String,leave:bool) -> void:
	var ids:=pair()
	var before:float=director.snapshot().world_blend
	observe(label,"before")
	focus(false)
	focus(false)
	await delay(0.42)
	focus(true)
	await delay(0.55)
	observe(label,"paused")
	check(shell.state==shell.State.PAUSED and director.snapshot().paused,"focus stays paused")
	check(details[-1][2].is_empty(),"no active voices in pause")
	check(pair()==ids and director.snapshot().world_blend==before,"held mix and instances")
	if not leave:
		await action("resume")
		observe(label,"resume")
		await delay(1.45)
		observe(label,"settled")
		sample("pair")
		check_pair()
		check(pair()==ids and not director.snapshot().paused,"same pair after resume")
		check(absf(director.snapshot().world_blend-director.snapshot().target_world)<0.001,"blend settled")
		return
	var refs := []
	for p in shell.find_children("*","AudioStreamPlayer",true,false):
		if p.has_stream_playback(): refs.append(weakref(p.get_stream_playback()))
	game=null
	director=null
	await action("main")
	observe(label,"exit")
	await delay(1.3)
	observe(label,"returned")
	check(refs.all(func(r):return r.get_ref()==null),"retired playbacks")
	check(details[-1][2].size()==1 and details[-1][2][0][0]=="music_menu","only menu")
	check(streams.filter(func(r):return r.get_ref()!=null).size()==18,"only shell streams")

func run() -> void:
	var profile := OS.get_environment("APPDATA").replace("\\","/")
	evidence=profile.get_base_dir()
	save_path="user://beta_sprint/spatial_formal/mv76_audio11.json"
	if not (profile.begins_with("E:/godot/qa/mv76-audio11-") and OS.get_user_data_dir().replace("\\","/").begins_with(profile+"/") and not FileAccess.file_exists(save_path) and AudioServer.get_driver_name()=="Dummy" and DisplayServer.get_name()=="headless"):
		quit(2)
		return
	campaign_stage=OS.get_environment("MV76_MODE")
	for id in Factory.ids(): expected.append("spatial_"+str(id))
	shell=load("res://game/shell/game_feel_shell.tscn").instantiate()
	shell.save_path=save_path
	start_meter()
	root.add_child(shell)
	watch(shell.game_feel.audio,"shell")
	await delay(1.5)
	sample("menu")
	menu_id=playback(shell.game_feel.audio.get_node("music_menu"))
	tracking=true
	focus(false)
	await delay(0.8)
	focus(true)
	check(shell.state==shell.State.MAIN_MENU,"menu focus")
	if campaign_stage=="long":
		await delay(55.0)
		check(menu_wraps>=2,"two menu loops")
	tracking=false
	observe("menu","idle")
	await action("select")
	await delay(0.55)
	check(playback(shell.game_feel.audio.get_node("music_menu"))==menu_id,"catalog retains menu playback")
	await action("main")
	await delay(1.0)
	observe("menu","nav")
	check(playback(shell.game_feel.audio.get_node("music_menu"))==menu_id,"back retains menu playback")
	await action("new")
	game=shell.adapter.level
	director=shell.game_feel.audio
	await delay(1.3)
	var ids:=pair()
	await move(Vector2i.UP,3)
	await key(KEY_SPACE,true)
	await key(KEY_SPACE,false)
	await delay(0.32)
	check(pair()==ids and director.snapshot().target_world==1,"classic inner")
	await check_pause("L01_inner",false)
	await key(KEY_SPACE,true)
	await key(KEY_SPACE,false)
	await delay(0.39)
	check(pair()==ids and director.snapshot().target_world==0,"classic surface")
	await check_pause("L01_surface",true)
	shell.progress.unlocked.append(expected[5])
	await action("select")
	await delay(0.5)
	await action("level:"+expected[5])
	director=shell.adapter.level.host.audio_bridge.director
	await delay(1.4)
	ids=pair()
	for step in Factory.witnesses(shell.adapter.level.map_id).solution.slice(0,2):
		check(shell.adapter.level.host.runtime.request_action(step).status==0,"S01 witness")
		if step.kind==1:
			var deadline := Time.get_ticks_msec()+5000
			while director.snapshot().target_world!=1 and Time.get_ticks_msec()<deadline:
				await process_frame
			await delay(0.12)
		else: await settle(shell.adapter.level.host)
	check(pair()==ids and director.snapshot().target_world==1,"spatial inner")
	await check_pause("S01_inner",false)
	await check_pause("S01_exit",true)
	await delay(1.0)
	stop_meter()
	FileAccess.open(evidence.path_join("details.json"),FileAccess.WRITE).store_string(JSON.stringify(details))
	await shell.request_quit()
	save_report()
