extends "res://tests/beta_sprint/spatial_formal/shell_lifecycle.gd"

var rows := []
var frames := []
var boot := {}
var baseline := ""
var pending := {}
var stale := []

func status_probe(label):
	await wait_draw(120)
	var status = shell.view.status
	var failed = status.is_visible_in_tree() and status.modulate.a>0.5 and status.text.contains("存档替换失败")
	check(not shell.dirty and shell.store.last_error.is_empty() and shell.progress.completed==[expected[0]],label+" saved")
	if failed: stale.append(label)
	var file = label+".png"
	var path = evidence.path_join(file)
	var err = root.get_texture().get_image().save_png(path)
	check(err==OK,label+" image")
	frames.append({"file":file,"sha256":FileAccess.get_sha256(path),"visible":status.is_visible_in_tree(),
		"text":status.text,"alpha":status.modulate.a,"dirty":shell.dirty,"store_error":shell.store.last_error})

func wait_draw(n):
	for i in n: await RenderingServer.frame_post_draw

func barrier(suffix):
	var path = evidence.path_join("1."+suffix)
	FileAccess.open(path,FileAccess.WRITE).store_string(ProjectSettings.globalize_path(save_path))
	var deadline = Time.get_ticks_msec()+10000
	while not FileAccess.file_exists(path+".ack"):
		if Time.get_ticks_msec()>deadline:
			printerr("FAIL: lock timeout")
			quit(2)
			return
		await process_frame

func inspect(label, blocked=true):
	await wait_draw(10)
	var ui = shell.game_feel.ui
	var sha = FileAccess.get_sha256(save_path)
	var backup = FileAccess.get_sha256(save_path+".bak")
	var disk = Store.new(save_path,expected[0]).load_save()
	check(shell.dirty==blocked,label+" dirty")
	check(shell.progress.completed==[expected[0]] and shell.progress.unlocked==expected.slice(0,2),label+" earned exactly once")
	check(shell.progress.recent==expected[0] and completions.size()==1,label+" recent and signal")
	if blocked:
		check(shell.progress==pending and baseline==sha,label+" retained pending and original")
		check(disk.completed.is_empty() and disk.unlocked==[expected[0]],label+" disk still before goal")
		check(not shell.game_feel.options.reduced_motion and not AudioServer.is_bus_mute(0),label+" effective rollback")
	else:
		check(disk==JSON.parse_string(JSON.stringify(shell.progress)) and sha!=baseline,label+" durable commit")
		check(disk.settings.muted and disk.settings.game_feel.reduced_motion,label+" settings persisted")
		check(shell.game_feel.options.reduced_motion and AudioServer.is_bus_mute(0),label+" effective after retry")
	check(backup==baseline,label+" valid prior backup")
	var file = label+".png"
	var path = evidence.path_join(file)
	var err = root.get_texture().get_image().save_png(path)
	check(err==OK,label+" screenshot")
	frames.append({"file":file,"sha256":FileAccess.get_sha256(path)})
	rows.append({"stage":label,"dirty":shell.dirty,"sha":sha,"backup":backup,"disk":disk,"memory":shell.progress.duplicate(true),
		"settings_open":shell.settings_open,"error":ui.error_label.text if ui.error_label.is_visible_in_tree() else "","muted":AudioServer.is_bus_mute(0),"reduced":shell.game_feel.options.reduced_motion})
	print(label," dirty=",shell.dirty," error=",ui.error_label.text)

func fail_settings(label):
	await action("settings")
	await wait_draw(10)
	var ui = shell.game_feel.ui
	check(shell.settings_open and ui.settings_open and not ui.buttons.muted.button_pressed and not ui.buttons.reduced_motion.button_pressed,label+" clean draft")
	ui.buttons.muted.button_pressed=true
	ui.buttons.reduced_motion.button_pressed=true
	await wait_draw(4)
	check(shell.game_feel.options.reduced_motion and AudioServer.is_bus_mute(0),label+" live preview")
	ui.buttons.apply.pressed.emit()
	await inspect(label)
	check(shell.settings_open and ui.error_label.is_visible_in_tree() and ui.error_label.text.contains("存档替换失败"),label+" error surfaced")
	check(ui.buttons.muted.button_pressed and ui.buttons.reduced_motion.button_pressed and not ui.buttons.apply.disabled,label+" retry retains draft")

func fresh():
	await action("new")
	await wait_draw(25)
	game=shell.adapter.level
	baseline=FileAccess.get_sha256(save_path)
	await barrier("lock")
	await route_l01("normal")
	pending=shell.progress.duplicate(true)
	await inspect("goal_failed")
	check(shell.view.buttons.has("retry_save") and completions[0].real_goal,"real failed completion")
	await action("replay")
	await inspect("replayed")
	check(shell.state==shell.State.PLAYING and game.mover.cell==game.content.spawn,"replay start")
	await move(Vector2i.UP)
	var cell = game.mover.cell
	var pose = game.mover.orientation.key()
	check(cell!=game.content.spawn,"replay input")
	shell.pause_game()
	await fail_settings("settings_failed")
	shell.game_feel.ui.buttons.cancel.pressed.emit()
	await inspect("cancelled")
	check(shell.state==shell.State.PAUSED and not shell.settings_open,"cancel stays paused")
	await fail_settings("failed_again")
	await barrier("release")
	shell.game_feel.ui.buttons.apply.pressed.emit()
	await inspect("recovered",false)
	check(shell.state==shell.State.PAUSED and not shell.settings_open,"retry closed")
	await status_probe("pause_after_retry")
	await action("resume")
	await wait_draw(8)
	check(shell.state==shell.State.PLAYING and game.mover.cell==cell and game.mover.orientation.key()==pose,"resumed exact pose")

	await status_probe("playing_after_retry")
	shell.pause_game()
	await status_probe("reopened_pause")

func restart():
	check(FileAccess.get_sha256(save_path)==OS.get_environment("MV80_HANDOFF"),"same slot")
	check(shell.progress.completed==[expected[0]] and shell.progress.unlocked==expected.slice(0,2),"cold earned unlock")
	check(shell.progress.recent==expected[0] and shell.store.last_error.is_empty(),"primary recent")
	check(AudioServer.is_bus_mute(0) and shell.game_feel.options.reduced_motion,"cold effective settings")
	await action("continue")
	await wait_draw(18)
	game=shell.adapter.level
	check(shell.current_id==expected[0] and game.mover.cell==game.content.spawn,"continue replayed level spawn")
	shell.pause_game()
	await action("select")
	await wait_draw(12)
	check(shell.view.buttons["level:"+expected[2]].disabled,"L03 locked")
	await action("level:"+expected[1])
	await wait_draw(16)
	check(shell.state==shell.State.PLAYING and shell.current_id==expected[1],"L02 enterable")
	check(shell.store.load_save().completed==[expected[0]],"no duplicate completion")

func run():
	evidence=OS.get_environment("MV80_QUALITY03")
	var cold=OS.get_environment("MV80_COLD")=="yes"
	save_path="user://mv80_quality03/slot.json"
	if not evidence.begins_with("E:/godot/qa/mv80-quality03-") or not OS.get_user_data_dir().replace("\\","/").begins_with(evidence+"/profile/APPDATA/"):
		quit(2)
		return
	check(FileAccess.file_exists(save_path)==cold,"profile")
	shell=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path=save_path
	root.add_child(shell)
	shell.adapter.completed.connect(observe_completion)
	await wait_draw(16)
	boot=shell.progress.duplicate(true)
	if cold: await restart()
	else: await fresh()
	var report={"stale":stale,"checks":checks,"failures":failures,"rows":rows,"frames":frames,"goals":completions,"boot":boot,
		"pid":OS.get_process_id(),"save":ProjectSettings.globalize_path(save_path),"progress":shell.progress,
		"save_sha256":FileAccess.get_sha256(save_path),"display":DisplayServer.get_name(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"renderer":RenderingServer.get_current_rendering_method()}
	FileAccess.open(evidence.path_join("cold.json" if cold else "report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	game=null
	shell.call_deferred("request_quit")
