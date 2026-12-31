extends "res://tests/beta_sprint/mv82_quality03/recovery.gd"

func observe(label, expected_text, dirty=false, ticks=15):
	await wait_draw(ticks)
	var status = shell.view.status
	var visible = status.is_visible_in_tree() and status.modulate.a>0.5
	var match_status = status.text==expected_text and visible==(not expected_text.is_empty())
	if not match_status: stale.append(label)
	var disk = Store.new(save_path,expected[0]).load_save()
	check(shell.dirty==dirty and not shell.settings_open,label+" lifecycle")
	if dirty:
		check(disk.completed.is_empty() and shell.progress.completed==[expected[0]],label+" pending")
	else:
		check(disk==JSON.parse_string(JSON.stringify(shell.progress)),label+" durable")
	var file = label+".png"
	var path = evidence.path_join(file)
	var err = root.get_texture().get_image().save_png(path)
	check(err==OK,label+" image")
	frames.append({"file":file,"sha256":FileAccess.get_sha256(path)})
	rows.append({"label":label,"screen":shell.view.screen,"dirty":shell.dirty,"visible":visible,
		"text":status.text,"expected":expected_text,"match":match_status,"store_error":shell.store.last_error,
		"frame":Engine.get_process_frames(),"disk":disk,"sha":FileAccess.get_sha256(save_path)})
	print(label," ",match_status," ",status.text)

func locked_notice():
	var id = shell.current_id
	var active = shell.adapter.level
	var state = shell.state
	var prior = FileAccess.get_sha256(save_path)
	# Invoke the real guard directly. The disabled menu item cannot be clicked.
	shell.start_level(expected[2])
	check(shell.view.status.text.contains("尚未解锁"),"unrelated notice produced")
	check(shell.current_id==id and shell.adapter.level==active and shell.state==state,"rejected entry")
	check(FileAccess.get_sha256(save_path)==prior,"rejection did not save")
	return shell.view.status.text

func fresh():
	await action("new")
	await wait_draw(25)
	game=shell.adapter.level
	var ui = shell.game_feel.ui
	var before = FileAccess.get_sha256(save_path)
	await barrier("lock")
	await tap(KEY_M)
	var error = shell.store.last_error
	check(error.contains("存档替换失败") and not AudioServer.is_bus_mute(0),"real M failure")
	await observe("m_failed",error)
	shell.pause_game()
	await start_settings()
	ui.buttons.muted.button_pressed=true
	check(AudioServer.is_bus_mute(0),"preview")
	ui.buttons.cancel.pressed.emit()
	await observe("cancel",error)
	check(not AudioServer.is_bus_mute(0),"preview rollback")
	await start_settings()
	ui.buttons.reduced_motion.button_pressed=true
	await tap(KEY_ESCAPE)
	await observe("escape",error)
	check(not shell.game_feel.options.reduced_motion and FileAccess.get_sha256(save_path)==before,"escape unchanged")
	await barrier("release")
	await action("resume")
	await tap(KEY_M)
	check(shell.store.last_error.is_empty() and AudioServer.is_bus_mute(0) and FileAccess.get_sha256(save_path)!=before,"M saved")
	await observe("m_retry","")
	shell.pause_game()
	await observe("m_pause","",false,60)
	await action("resume")
	var notice = locked_notice()
	await observe("unrelated",notice)
	await tap(KEY_M)
	check(not AudioServer.is_bus_mute(0) and shell.store.last_error.is_empty(),"M unmuted")
	await observe("unrelated_m",notice)
	shell.pause_game()
	await start_settings()
	ui.buttons.muted.button_pressed=true
	ui.buttons.apply.pressed.emit()
	check(AudioServer.is_bus_mute(0) and shell.store.last_error.is_empty(),"settings saved")
	await observe("unrelated_settings",notice)
	await action("resume")
	trial=2
	await barrier("lock")
	await route_l01("normal")
	check(shell.dirty and shell.store.last_error==error and completions[0].real_goal,"failed goal")
	await action("replay")
	shell.pause_game()
	notice=locked_notice()
	await observe("replaced_warning",notice,true)
	await barrier("release")
	await start_settings()
	ui.buttons.reduced_motion.button_pressed=true
	ui.buttons.apply.pressed.emit()
	check(shell.store.last_error.is_empty() and shell.game_feel.options.reduced_motion,"saved dirty")
	await observe("unrelated_dirty",notice)
	await action("resume")
	await observe("unrelated_resume",notice,false,60)


func run():
	evidence=OS.get_environment("MV83_QUALITY03")
	var cold=OS.get_environment("MV83_COLD")=="yes"
	save_path="user://mv83_quality03/slot.json"
	if not evidence.begins_with("E:/godot/qa/mv83-quality03-") or not OS.get_user_data_dir().replace("\\","/").begins_with(evidence+"/profile/APPDATA/"):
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
		OS.set_environment("MV80_HANDOFF",OS.get_environment("MV83_HANDOFF"))
		await restart()
	else: await fresh()
	var report={"stale":stale,"checks":checks,"failures":failures,"rows":rows,"frames":frames,"goals":completions,"boot":boot,
		"pid":OS.get_process_id(),"save":ProjectSettings.globalize_path(save_path),"progress":shell.progress,
		"save_sha256":FileAccess.get_sha256(save_path),"display":DisplayServer.get_name(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"renderer":RenderingServer.get_current_rendering_method()}
	FileAccess.open(evidence.path_join("cold.json" if cold else "report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	game=null
	shell.call_deferred("request_quit")
