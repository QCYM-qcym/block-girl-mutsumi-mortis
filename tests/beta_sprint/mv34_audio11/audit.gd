extends "res://tests/beta_sprint/mv30_quality03/progression.gd"

var trace := []
var cues := []
var issues := []
var streams: Array[WeakRef] = []
var last_counts := [0,0]
const GAINS = {"master":0.65,"music":0.35,"sfx":0.55}

func run() -> void:
	campaign_stage = OS.get_environment("MV34_STAGE")
	evidence = OS.get_environment("MV34_OUT").replace("\\","/")
	var profile := OS.get_environment("APPDATA").replace("\\","/")
	save_path = "user://beta_sprint/spatial_formal/mv34_audio11.json"
	if not (profile.begins_with("E:/godot/qa/mv34-audio11-") and evidence == profile.get_base_dir().path_join(campaign_stage) and OS.get_user_data_dir().replace("\\","/").begins_with(profile+"/") and AudioServer.get_driver_name()=="Dummy" and DisplayServer.get_name()=="headless"):
		quit(2)
		return
	check(FileAccess.file_exists(save_path)==(campaign_stage!="fresh"),"isolated earned save")
	for id in Factory.ids(): expected.append("spatial_"+str(id))
	shell=load("res://game/shell/game_feel_shell.tscn").instantiate()
	shell.save_path=save_path
	root.add_child(shell)
	shell.adapter.completed.connect(observe_completion)
	watch(shell.game_feel.audio,"shell")
	await delay(0.75)
	record("boot")
	check(shell.game_feel.audio.snapshot().playing==["music:menu"],"only menu loop")
	check(not shell.store.read_only and shell.store.last_error.is_empty(),"healthy store")
	if campaign_stage=="fresh":
		await fresh_process()
	else:
		verify_gain(true)
		await continue_process()
	if campaign_stage=="cold":
		shell.open_settings()
		shell.game_feel.ui.buttons.muted.button_pressed=false
		shell.save_settings()
		verify_gain(false)
		await action("replay")
		await delay(0.85)
		record("S05 replay spawn")
		await spatial_route()
		await settlement("S05 replay")
		await action("select")
		await action("level:"+expected[4])
		game=shell.adapter.level
		await classic_replay("L05 revisit")
		await action("replay")
		await delay(0.85)
		record("L05 replay spawn")
		await classic_replay("L05 replay")
		shell.show_main_menu()
	await delay(0.85)
	record("return")
	check(shell.game_feel.audio.snapshot().playing==["music:menu"],"restored menu alone")
	game=null
	check(streams.filter(func(ref):return ref.get_ref()!=null).size()==18,"only Shell WAVs retained after return")
	shell.request_quit()
	# Shell quits the tree itself. The runner also checks verbose native teardown.
	save_report()

func classic_replay(label:String) -> void:
	var recipes=JSON.parse_string(FileAccess.get_file_as_string("res://tests/beta_sprint/shell_batch_02/delivered_routes.json"))
	await delivered_route(recipes.routes[expected[4]])
	await settlement(label)

func watch(d:Node, owner:String) -> void:
	d.cue_played.connect(func(cue,identity):cues.append([Time.get_ticks_msec(),owner,shell.current_id,cue,str(identity)]))
	for child in d.get_children():
		if child is AudioStreamPlayer: streams.append(weakref(child.stream))

func action(id:String) -> void:
	await super.action(id)
	if shell.state==shell.State.PLAYING:
		if shell.adapter.kind=="signal":
			var d=shell.adapter.level.host.audio_bridge.director
			if id!="replay": watch(d,"spatial")
		record("enter "+id)

func record(label:String) -> void:
	var row={"label":label,"id":shell.current_id,"ms":Time.get_ticks_msec(),"shell":shell.game_feel.audio.snapshot(),"voices":[]}
	if shell.adapter.level!=null and shell.adapter.kind=="signal":
		row.spatial=shell.adapter.level.host.audio_bridge.director.snapshot()
	for player in shell.find_children("*","AudioStreamPlayer",true,false):
		if player.playing:
			row.voices.append([str(player.get_path()),player.stream_paused,player.volume_db])
	trace.append(row)

func tap(code:int, count:int=1) -> void:
	if code!=KEY_SPACE:
		await super.tap(code,count)
		return
	for i in count:
		var before:int=game.mover.world
		var audio=shell.game_feel.audio
		var n:int=audio.snapshot().cue_counts.get("world_shift",0)
		await super.tap(code,1)
		var changed:bool=game.mover.world!=before
		record("classic shift" if changed else "blocked shift")
		check(audio.snapshot().cue_counts.get("world_shift",0)-n==int(changed),"classic shift once only if changed")
		if not game.graph.complete:
			check(audio.snapshot().target_world==game.mover.world,"classic music follows world")

func settings_checks() -> void:
	await super.settings_checks()
	shell.open_settings()
	for key_name in GAINS: shell.game_feel.ui.sliders[key_name].value=GAINS[key_name]*100
	shell.save_settings()
	await process_frame
	verify_gain(true)
	shell.resume_game()

func verify_gain(mute:bool) -> void:
	var snap=shell.game_feel.audio.snapshot()
	check(snap.master_muted==mute,"Master mute persisted")
	for pair in [["master","Master",0],["music","Ambience",-12],["sfx","SFX",-6]]:
		check(absf(shell.progress.settings[pair[0]]-GAINS[pair[0]])<0.001 and absf(snap.bus_gains[pair[1]]-linear_to_db(GAINS[pair[0]])-pair[2])<0.01,"actual stored gain "+pair[0])

func settle(lab:Node) -> void:
	var world:int=lab.runtime.get_state().player.location.layer
	var d=lab.audio_bridge.director
	var before:int=d.snapshot().cue_counts.get("world_shift",0)
	await super.settle(lab)
	var now:int=lab.runtime.get_state().player.location.layer
	if now!=world:
		record("shift commit")
		check(d.snapshot().cue_counts.get("world_shift",0)==before+1 and d.snapshot().target_world==now,"one shift cue and correct target")
		if shell.state==shell.State.PLAYING:
			await delay(0.75)
			record("shift settled")
			check(absf(d.snapshot().world_blend-now)<0.01,"world fade settled")

func checkpoint(index:int,label:String) -> void:
	await super.checkpoint(index,label)
	await settlement(label)

func settlement(label:String) -> void:
	await delay(0.85)
	record(label)
	var n=[0,0]
	for entry in cues:
		if entry[3]=="goal": n[0]+=1
		if entry[3]=="music:complete": n[1]+=1
	if n[0]-last_counts[0]!=1 or n[1]-last_counts[1]!=1: issues.append([label,"completion delta",n,last_counts])
	last_counts=n
	check(shell.state==shell.State.LEVEL_COMPLETE and goal_records[-1].real_goal,"natural result "+label)
	save_report()

func save_report() -> void:
	var report={"finished":shell._quit_requested,"checks":checks,"failures":failures,"issues":issues,"trace":trace,"cues":cues,"goals":goal_records,"save":FileAccess.get_sha256(save_path),"engine":Engine.get_version_info(),"stage":campaign_stage,"pid":OS.get_process_id(),"driver":AudioServer.get_driver_name()}
	FileAccess.open(evidence.path_join("audit.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("AUDIO_AUDIT ",campaign_stage," checks=",checks," failures=",failures," issues=",issues)
