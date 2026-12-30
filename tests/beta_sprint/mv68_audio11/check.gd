extends "res://tests/beta_sprint/mv67_audio11/boundary.gd"

func run() -> void:
	var profile := OS.get_environment("APPDATA").replace("\\","/")
	evidence = profile.get_base_dir()
	save_path = "user://beta_sprint/spatial_formal/mv68_audio11.json"
	if not (profile.begins_with("E:/godot/qa/mv68-audio11-") and OS.get_user_data_dir().replace("\\","/").begins_with(profile+"/") and not FileAccess.file_exists(save_path) and AudioServer.get_driver_name()=="Dummy" and DisplayServer.get_name()=="headless"):
		quit(2)
		return
	campaign_stage = OS.get_environment("MV67_VARIANT")
	for id in Factory.ids(): expected.append("spatial_"+str(id))
	shell = load("res://game/shell/game_feel_shell.tscn").instantiate()
	shell.save_path = save_path
	start_meter()
	root.add_child(shell)
	shell.adapter.completed.connect(observe_completion)
	shell.ui_cue_requested.connect(func(cue):
		if cue=="complete": mark("shell_complete",shell.current_id))
	watch(shell.game_feel.audio,"shell")
	await delay(4.0)
	sample("menu")
	check(trace[-1].active == ["music_menu"] and peak()>-100,"menu signal")
	var recipes = JSON.parse_string(FileAccess.get_file_as_string("res://tests/beta_sprint/shell_batch_02/delivered_routes.json"))
	if OS.get_environment("MV68_MODE")!="full":
		# Focused reset control on a throwaway profile. No progress claims.
		shell.progress.unlocked.append(expected[5])
		await action("select")
		await transition("level:"+expected[5])
		await spatial_route()
		await settlement("focus")
		await transition("replay")
		if OS.get_environment("MV68_MODE")=="focus":
			await shift_and_pause()
		stop_meter()
		await shell.request_quit()
		save_report()
		return
	for i in 10:
		await transition("new" if i==0 else "next")
		await solve(i,recipes)
		if i in [0,5,7,9]:
			await transition("replay")
			await solve(i,recipes)
	await transition("main")
	check(shell.state==shell.State.MAIN_MENU and trace[-1].active==["music_menu"],"return")
	check(streams.filter(func(ref):return ref.get_ref()!=null).size()==18,"only shell streams retained")
	stop_meter()
	await shell.request_quit()
	save_report()

var observations := []

func read_pair() -> Dictionary:
	var host = shell.adapter.level.host
	var d = host.audio_bridge.director
	var snap = d.snapshot()
	var ids := []
	var db := []
	for cue in ["music_surface","music_inner"]:
		var player = d.get_node(cue)
		ids.append(str(player.get_stream_playback().get_instance_id()))
		db.append(player.volume_db)
	return {"id":shell.current_id,"paused":snap.paused,"world":host.runtime.get_state().player.location.layer,
		"blend":snap.world_blend,"target":snap.target_world,"ids":ids,"db":db,"positions":snap.positions}

func action(id:String) -> void:
	if id=="reset":
		# The same director stays bound. Do not attach the MV34 watcher twice.
		check(not shell.view.buttons.reset.disabled,"reset available")
		shell.view.buttons.reset.pressed.emit()
		await process_frame
		return
	await super.action(id)

func transition(button:String) -> void:
	if button not in ["replay","reset"] or shell.adapter.kind!="signal":
		await super.transition(button)
		return
	var before := read_pair()
	var row := {"before":before}
	shell.adapter.level.host.runtime.committed.connect(func(_state):
		row["commit"]=read_pair(),CONNECT_ONE_SHOT)
	await super.transition(button)
	var after := read_pair()
	row["after"]=after
	observations.append(row)
	FileAccess.open(evidence.path_join("replays.json"),FileAccess.WRITE).store_string(JSON.stringify(observations,"\t"))
	check(row.has("commit"),"reset commit observed")
	if not row.has("commit"): return
	var c:Dictionary=row.commit
	check(before.paused and c.paused and not after.paused,"commit precedes resume")
	check(c.target==c.world and c.blend==c.world and c.db[c.world]>-10 and c.db[1-c.world]<-75,"spawn mix before resume "+shell.current_id)
	check(c.ids==before.ids and after.ids==before.ids,"same playback instances")
	for key in ["surface","inner"]:
		check(absf(c.positions[key]-before.positions[key])<0.04 and after.positions[key]>c.positions[key],"preserved "+key)
	check(after.blend==c.world and after.db==c.db,"stable spawn gains "+shell.current_id)

func shift_and_pause() -> void:
	var level = shell.adapter.level
	var lab = level.host
	var steps = Factory.witnesses(level.map_id).solution
	check(lab.runtime.request_action(steps[0]).status==0,"move to gate")
	await settle(lab)
	var base := read_pair()
	check(lab.runtime.request_action(steps[1]).status==0,"shift accepted")
	var end := Time.get_ticks_msec()+3000
	while lab.runtime.get_state().player.location.layer==0 and Time.get_ticks_msec()<end:
		await process_frame
	var start := read_pair()
	await delay(0.18)
	var mid := read_pair()
	check(start.target==1 and start.blend<0.15 and mid.blend>0 and mid.blend<1,"ordinary shift immediately targets Inner and blends")
	shell.pause_game()
	await delay(0.2)
	var paused := read_pair()
	check(paused.paused and paused.blend==mid.blend,"pause preserves partial fade")
	shell.resume_game()
	await delay(0.62)
	var resumed := read_pair()
	check(resumed.blend==1 and resumed.ids==base.ids,"resume finishes normal shift")
	shell.pause_game()
	await delay(0.2)
	await transition("reset")
	FileAccess.open(evidence.path_join("shift.json"),FileAccess.WRITE).store_string(JSON.stringify([base,start,mid,paused,resumed],"\t"))
