extends "res://tests/beta_sprint/mv62_audio11/control.gd"

var shell
var d
var shift: AudioStreamPlayer
var disconnect_voice: AudioStreamPlayer
var rows := []
var sequence := 0
const DEFAULTS := [100,100,100,false]
const SETTINGS := ["master","music","sfx"]
const BUSES := ["Master","Ambience","SFX"]
const TRIM := [0.0,-12.0,-6.0]

func values(levels: Array) -> Dictionary:
	return {"master":levels[0]/100.0,"music":levels[1]/100.0,"sfx":levels[2]/100.0,"muted":levels[3]}

func sample(label: String, levels: Array, gain: float) -> void:
	var snap: Dictionary = d.snapshot()
	var muted := []
	for j in 3:
		var index := AudioServer.get_bus_index(BUSES[j])
		var expected: float = TRIM[j]+linear_to_db(maxf(levels[j]/100.0,0.0001))
		check(absf(snap.bus_gains[BUSES[j]]-expected)<0.001,label+" gain "+BUSES[j])
		muted.append(AudioServer.is_bus_mute(index))
		check(muted[j]==(levels[j]==0 or (j==0 and levels[3])),label+" mute "+BUSES[j])
	check(shift.volume_db==gain and disconnect_voice.volume_db==-2.0,label+" trims")
	check(snap.voice_count==18 and snap.issues.is_empty(),label+" director")
	rows.append([sequence,label,levels,shift.volume_db,disconnect_voice.volume_db,snap.paused,snap.bus_gains,muted])

func begin_overlap() -> void:
	sequence+=1
	d.play_ui("world_shift","shift_"+str(sequence))
	await create_timer(0.25).timeout
	d.play_ui("perspective_disconnect","disc_"+str(sequence))
	check(shift.playing and disconnect_voice.playing and shift.volume_db==-8.0,"overlap")

func panel(levels: Array, save: bool) -> void:
	shell.open_settings()
	var ui = shell.game_feel.ui
	for j in 3: ui.sliders[SETTINGS[j]].value=levels[j]
	ui.buttons.muted.button_pressed=levels[3]
	await create_timer(0.45).timeout
	check(shell.settings_open and d.snapshot().paused and shift.stream_paused,"panel paused")
	sample("preview",levels,-8.0)
	if save: shell.save_settings()
	else: shell.cancel_settings()
	check(not shell.settings_open,"panel closed")
	shell.resume_game()
	await process_frame

func run() -> void:
	var profile := OS.get_environment("APPDATA").replace("\\","/")
	evidence = profile.get_base_dir()
	var save := "user://beta_sprint/spatial_formal/mv75_audio11.json"
	if not (profile.begins_with("E:/godot/qa/mv75-audio11-") and OS.get_user_data_dir().replace("\\","/").begins_with(profile+"/") and not FileAccess.file_exists(save) and AudioServer.get_driver_name()=="Dummy" and DisplayServer.get_name()=="headless"):
		quit(2)
		return
	shell = load("res://game/shell/game_feel_shell.tscn").instantiate()
	shell.save_path=save
	root.add_child(shell)
	await create_timer(0.5).timeout
	shell.view.buttons["new"].pressed.emit()
	await create_timer(1.5).timeout
	check(shell.current_id=="mutsumi_l01","L01")
	d=shell.game_feel.audio
	shift=d.get_node("sfx_world_shift")
	disconnect_voice=d.get_node("sfx_perspective_disconnect")
	start_meter()
	gains=d.snapshot().bus_gains
	var saved := DEFAULTS
	for levels in [[70,30,45,true],[0,80,90,false],[80,0,0,false],[30,90,25,false],DEFAULTS]:
		await begin_overlap()
		var accept: bool = levels[0]!=0
		await panel(levels,accept)
		if accept: saved=levels
		var disk: Dictionary=shell.store.load_save().settings
		for key in values(saved):
			check(is_equal_approx(float(disk[key]),float(values(saved)[key])),"persist "+key)
		sample("save" if accept else "cancel",saved,-8.0)
		await create_timer(0.46).timeout
		sample("resumed",saved,-2.0)
		check(shift.playing,"resumed same cue still active")
		await create_timer(0.64).timeout
	for levels in [[25,75,10,false],[100,0,100,true],[0,100,50,false],[100,100,0,false],[80,60,35,true]]:
		await begin_overlap()
		d.apply_settings(values(levels))
		sample("hold",levels,-8.0)
		await create_timer(0.27).timeout
		var mid := shift.volume_db
		check(mid>-8.0 and mid<-2.0,"release")
		var flipped: Array=levels.duplicate()
		flipped[3]=not levels[3]
		d.apply_settings(values(flipped))
		sample("flip",flipped,mid)
		await create_timer(0.22).timeout
		sample("released",flipped,-2.0)
		d.apply_settings(values(DEFAULTS))
		sample("normal",DEFAULTS,-2.0)
		await create_timer(0.67).timeout
	# Check actual SFX-bus delivery into Master after the last unmute.
	mark("probe","")
	d.play_ui("world_shift","post_restore")
	await create_timer(1.25).timeout
	stop_meter()
	FileAccess.open(evidence.path_join("volume.json"),FileAccess.WRITE).store_string(JSON.stringify(rows))
	if not failed: print("LAB_PASS")
	await shell.request_quit()
