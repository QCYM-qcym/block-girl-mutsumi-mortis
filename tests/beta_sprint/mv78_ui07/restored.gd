extends "res://tests/beta_sprint/mv75_qa08/probe.gd"
## Verify the *visible* rollback message and its lifetime, separately from the error string.

func run() -> void:
	slot = "user://mv78_ui07/saved.json"
	if stage!="restored" or not out.begins_with("E:/godot/qa/mv78-ui07-") \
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
	# The second pass starts with the explicit mute saved by the first.
	await exercise(false)
	await exercise(true)
	var hashes := {}
	for frame in shots: hashes[frame.name.get_basename()]=frame.sha256
	var report := {"checks":checks,"failures":failures,"frames":hashes,"pid":OS.get_process_id(),
		"disk":shell.store.load_save(),"trace":trace,"observed":observed}
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	shell.call_deferred("request_quit")

func panel(tag: String) -> void:
	await super.panel(tag)
	var badge = ui._restored_sound
	var row: Dictionary = observed[tag]
	row.restored = badge.text if badge.is_visible_in_tree() else ""
	var restored := tag.ends_with("_failed") or tag.ends_with("_contrast") or tag.ends_with("_again")
	if not restored:
		check(row.restored=="",tag+" no stale rollback message")
		return
	check(row.bus and not row.mute and row.slider>0 and row.badge=="",tag+" restored bus and retained draft")
	check(row.restored==("已恢复静音" if row.saved.muted else "总音量已恢复为 0%"),tag+" restored cause")
	check(badge.position.x-35>=60 and ui._heading.get_global_rect().encloses(badge.get_global_rect()),
		tag+" rollback fits between heading and icon")
	check(ui.error_label.get_parent().get_global_rect().encloses(ui.error_label.get_global_rect())
		and ui.error_label.text.begins_with("无法写入临时存档，原存档未修改。"),tag+" visible cause and retry help")

func exercise(zero: bool) -> void:
	section = "zero" if zero else "mute"
	var layer := 0 if zero else 1
	root.size = Vector2i(900,700)
	await frames(8)
	await click(view.world_buttons[layer],8)
	check(view._world_layer==layer and root.size==Vector2i(900,700),section+" compact world")
	await click(view.buttons.settings,8)
	if not modal(): return
	if zero: await press(KEY_HOME)
	for i in 4: await press(KEY_TAB)
	focus("muted")
	await press(KEY_SPACE)
	await click(ui.buttons.apply,10)
	if not returned("main"): return
	var original := digest()
	var saved: Dictionary = shell.store.load_save().settings
	check(not original.is_empty() and saved.muted==(not zero) and (saved.master==0)==zero,section+" saved mix")
	await click(view.buttons.settings,8)
	if not modal(): return
	if zero: await press(KEY_END)
	else:
		for i in 4: await press(KEY_TAB)
		focus("muted")
		await press(KEY_SPACE)
	check(not AudioServer.is_bus_mute(0),section+" audible draft")
	await fail_write(section+"_failed")
	var message: String = ui.error_label.text
	for i in 2: await press(KEY_TAB,true)
	focus("contrast")
	await press(KEY_SPACE)
	check(host.options.contrast,section+" contrast only")
	await panel(section+"_contrast")
	for i in FIELDS.find("contrast")-FIELDS.find("music"): await press(KEY_TAB,true)
	focus("music")
	await press(KEY_LEFT)
	await panel(section+"_edit")
	check(not AudioServer.is_bus_mute(0) and ui.error_label.text==message,section+" new preview keeps save error")
	root.size = Vector2i(1920,1080) if zero else Vector2i(1280,720)
	await frames(8)
	await fail_write(section+"_again")
	check(digest()==original,section+" failures leave original file intact")
	if zero: await press(KEY_ENTER,false,12)
	else: await press(KEY_ESCAPE,false,12)
	if not returned("main"): return
	check((digest()!=original)==zero and AudioServer.is_bus_mute(0)!=zero,section+" retry or cancel")
	await click(view.buttons.settings,8)
	if not modal(): return
	await panel(section+"_reopen")
	check(not ui.error_label.is_visible_in_tree() and observed[section+"_reopen"].badge==("" if zero else "已静音"),
		section+" reopened saved settings")
	await press(KEY_ESCAPE,false,8)
	returned("main")
