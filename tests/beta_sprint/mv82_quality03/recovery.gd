extends "res://tests/beta_sprint/mv80_quality03/recovery.gd"

var trial := 1

func barrier(suffix):
	var path = evidence.path_join(str(trial)+"."+suffix)
	FileAccess.open(path,FileAccess.WRITE).store_string(ProjectSettings.globalize_path(save_path))
	var deadline = Time.get_ticks_msec()+10000
	while not FileAccess.file_exists(path+".ack"):
		if Time.get_ticks_msec()>deadline:
			printerr("FAIL: lock timeout")
			quit(2)
			return
		await process_frame

func checkpoint(label, dirty, warning, delay_frames=12):
	await wait_draw(delay_frames)
	var status = shell.view.status
	var visible = status.is_visible_in_tree() and status.modulate.a>0.5
	var actual = visible and status.text.contains("存档替换失败")
	var disk = Store.new(save_path,expected[0]).load_save()
	var sha = FileAccess.get_sha256(save_path)
	check(shell.dirty==dirty,label+" dirty")
	check(shell.progress.completed==[expected[0]] and shell.progress.unlocked==expected.slice(0,2),label+" progress")
	check(not shell.settings_open and shell.state in [shell.State.PAUSED,shell.State.PLAYING,shell.State.MAIN_MENU],label+" returned")
	if dirty:
		check(disk.completed.is_empty() and sha==baseline,label+" retained original")
	else:
		check(disk==JSON.parse_string(JSON.stringify(shell.progress)),label+" disk parity")
	if actual!=warning or (not warning and status.text.contains("存档替换失败")):
		stale.append(label)
	var file = label+".png"
	var path = evidence.path_join(file)
	var err = root.get_texture().get_image().save_png(path)
	check(err==OK,label+" image")
	frames.append({"file":file,"sha256":FileAccess.get_sha256(path)})
	rows.append({"label":label,"screen":shell.view.screen,"dirty":shell.dirty,"visible":visible,
		"text":status.text,"expected_warning":warning,"store_error":shell.store.last_error,
		"frame":Engine.get_process_frames(),"disk":disk,"sha":sha})
	print(label," ",shell.view.screen," ",shell.dirty," ",status.text)

func start_settings():
	await action("settings")
	await wait_draw(4)
	check(shell.settings_open and shell.game_feel.ui.settings_open,"settings opened")

func fresh():
	await action("new")
	await wait_draw(24)
	game=shell.adapter.level
	baseline=FileAccess.get_sha256(save_path)
	await barrier("lock")
	await route_l01("normal")
	check(shell.dirty and shell.view.buttons.has("retry_save") and completions[0].real_goal,"pending completion")
	await action("replay")
	shell.pause_game()
	await start_settings()
	var ui = shell.game_feel.ui
	ui.buttons.reduced_motion.button_pressed=true
	await tap(KEY_ESCAPE)
	check(not shell.game_feel.options.reduced_motion,"escape rolled back draft")
	await checkpoint("escape_pending",true,true)
	await action("resume")
	await checkpoint("fast_resume_pending",true,true,1)
	shell.pause_game()
	await start_settings()
	ui.buttons.reduced_motion.button_pressed=true
	ui.buttons.apply.pressed.emit()
	check(shell.settings_open and ui.error_label.visible and shell.dirty,"rejected apply")
	ui.buttons.cancel.pressed.emit()
	await checkpoint("cancel_pending",true,true)
	await barrier("release")
	await start_settings()
	ui.buttons.reduced_motion.button_pressed=true
	ui.buttons.apply.pressed.emit()
	check(not shell.settings_open and shell.game_feel.options.reduced_motion,"applied")
	await action("resume")
	await checkpoint("fast_resume_saved",false,false,1)
	shell.pause_game()
	await checkpoint("pause_saved",false,false)
	await action("resume")
	trial=2
	await barrier("lock")
	var before = FileAccess.get_sha256(save_path)
	await tap(KEY_M)
	check(not AudioServer.is_bus_mute(0) and FileAccess.get_sha256(save_path)==before and not shell.store.last_error.is_empty(),"M rejected")
	await checkpoint("mute_failed",false,true)
	shell.pause_game()
	await start_settings()
	ui.buttons.muted.button_pressed=true
	ui.buttons.cancel.pressed.emit()
	check(not AudioServer.is_bus_mute(0),"mute preview rolled back")
	await checkpoint("mute_cancel",false,true)
	await barrier("release")
	await start_settings()
	ui.buttons.muted.button_pressed=true
	ui.buttons.apply.pressed.emit()
	check(AudioServer.is_bus_mute(0) and shell.store.last_error.is_empty() and FileAccess.get_sha256(save_path)!=before,"mute committed")
	await checkpoint("mute_saved",false,false)
	await action("main")
	await checkpoint("menu_saved",false,false,1)
	await checkpoint("menu_settled",false,false,120)


func run():
	evidence=OS.get_environment("MV82_QUALITY03")
	var cold=OS.get_environment("MV82_COLD")=="yes"
	save_path="user://mv82_quality03/slot.json"
	if not evidence.begins_with("E:/godot/qa/mv82-quality03-") or not OS.get_user_data_dir().replace("\\","/").begins_with(evidence+"/profile/APPDATA/"):
		quit(2)
		return
	check(FileAccess.file_exists(save_path)==cold,"profile")
	shell=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path=save_path
	root.add_child(shell)
	shell.adapter.completed.connect(observe_completion)
	await wait_draw(16)
	boot=shell.progress.duplicate(true)
	if cold:
		OS.set_environment("MV80_HANDOFF",OS.get_environment("MV82_HANDOFF"))
		await restart()
	else: await fresh()
	var report={"stale":stale,"checks":checks,"failures":failures,"rows":rows,"frames":frames,"goals":completions,"boot":boot,
		"pid":OS.get_process_id(),"save":ProjectSettings.globalize_path(save_path),"progress":shell.progress,
		"save_sha256":FileAccess.get_sha256(save_path),"display":DisplayServer.get_name(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"renderer":RenderingServer.get_current_rendering_method()}
	FileAccess.open(evidence.path_join("cold.json" if cold else "report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	game=null
	shell.call_deferred("request_quit")
