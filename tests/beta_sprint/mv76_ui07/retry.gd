extends "res://tests/beta_sprint/mv75_qa08/probe.gd"
## Reuse the QA08 private-slot write failure and drive real controls via Godot events.

func run() -> void:
	slot = "user://mv76_ui07/retry.json"
	if stage!="retry" or not out.begins_with("E:/godot/qa/mv76-ui07-") \
			or not OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/") \
			or OS.get_cmdline_user_args()!=PackedStringArray(["--shell-save="+slot]) or FileAccess.file_exists(slot):
		quit(2)
		return
	change_scene_to_file("res://game/shell/game_feel_shell.tscn")
	await scene_changed
	shell = current_scene
	view = shell.view
	host = shell.game_feel
	ui = host.ui
	await frames(12)
	check(shell.store.path==slot and shell.store.last_error=="","private slot")
	# Establish an unmuted saved mix before inducing any failures.
	await click(view.buttons.settings,6)
	if modal(): await click(ui.buttons.apply,10)
	var before := digest()
	check(not before.is_empty() and not AudioServer.is_bus_mute(0),"initial save")
	if returned("main") and not before.is_empty():
		await exercise(Vector2i(1280,720),1,false)
		await exercise(Vector2i(1920,1080),0,true)
	var hashes := {}
	for frame in shots: hashes[frame.name.get_basename()]=frame.sha256
	var report := {"checks":checks,"failures":failures,"frames":hashes,"pid":OS.get_process_id(),
		"boot":before,"end":digest(),"trace":trace,"observed":observed}
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	shell.call_deferred("request_quit")

func expect_state(tag: String, message: String, badge: String, original: String) -> void:
	for key in ["apply","cancel"]:
		var row = ui.buttons[key]
		check(not row.disabled and row._title.get_theme_color("font_color")==row.presentation_colors.ink,tag+" "+key+" enabled ink")
	check(ui.error_label.is_visible_in_tree() and not message.is_empty() and ui.error_label.text==message,tag+" error preserved")
	check(AudioServer.is_bus_mute(0)==(badge!=""),tag+" master bus")
	check((ui._sound_status.text if ui._sound_status.is_visible_in_tree() else "")==badge,tag+" sound status")
	check(digest()==original,tag+" primary intact")

func exercise(size: Vector2i, layer: int, zero: bool) -> void:
	section = str(size.x)
	root.size = size
	await frames(8)
	await click(view.world_buttons[layer],8)
	check(root.size==size and view._world_layer==layer,section+" size and world")
	var original := digest()
	await click(view.buttons.settings,6)
	if not modal(): return
	check(not ui.error_label.is_visible_in_tree() and not ui._sound_status.is_visible_in_tree(),section+" clean reopen")
	if zero:
		await press(KEY_HOME)
	else:
		for i in 4: await press(KEY_TAB)
		focus("muted")
		await press(KEY_SPACE)
		for i in 2: await press(KEY_TAB)
		focus("reduced_motion")
		await press(KEY_SPACE)
	var badge := "总音量 0%" if zero else "已静音"
	check(ui._sound_status.is_visible_in_tree() and ui._sound_status.text==badge and AudioServer.is_bus_mute(0),section+" preview")
	await fail_write(section+"_rollback")
	var message: String = ui.error_label.text
	expect_state(section+" rollback",message,"",original)
	check(not host.options.reduced_motion and ui.buttons.reduced_motion.button_pressed==(not zero),section+" rollback retains draft")
	for i in FIELDS.find("apply")-FIELDS.find("contrast"): await press(KEY_TAB,true)
	focus("contrast")
	await press(KEY_SPACE)
	check(host.options.contrast,section+" high contrast")
	expect_state(section+" palette alone",message,"",original)
	# Unlike changing contrast, editing either channel re-previews the entire mix.
	var channel := "sfx" if zero else "music"
	for i in FIELDS.find("contrast")-FIELDS.find(channel): await press(KEY_TAB,true)
	focus(channel)
	await press(KEY_LEFT)
	expect_state(section+" channel",message,badge,original)
	await panel(section+"_preview")
	await fail_write(section+"_again")
	expect_state(section+" repeat",message,"",original)
	for i in FIELDS.find("apply")-FIELDS.find("muted"): await press(KEY_TAB,true)
	focus("muted")
	await press(KEY_SPACE)
	expect_state(section+" toggle",message,"已静音" if zero else "",original)
	await press(KEY_SPACE)
	expect_state(section+" reverse",message,badge,original)
	await panel(section+"_reedit")
	if zero: await press(KEY_ESCAPE)
	else: await click(ui.buttons.cancel,8)
	returned("main")
	check(digest()==original and not AudioServer.is_bus_mute(0) and not host.options.contrast,section+" cancel restores original")
