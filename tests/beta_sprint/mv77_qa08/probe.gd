extends "res://tests/beta_sprint/mv76_ui07/retry.gd"
## Run the MV75 campaign, inserting additional transitions at the original failure points.

func run() -> void:
	var width := stage.get_slice("_",0)
	var cold := stage.ends_with("_cold")
	slot = "user://mv75_qa08/"+width+".json"
	if not out.begins_with("E:/godot/qa/mv77-qa08-") or width not in ["960","900"] \
			or not OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/") \
			or OS.get_cmdline_user_args()!=PackedStringArray(["--shell-save="+slot]) or FileAccess.file_exists(slot)!=cold:
		quit(2)
		return
	var boot := digest()
	change_scene_to_file("res://game/shell/game_feel_shell.tscn")
	await scene_changed
	shell = current_scene
	view = shell.view
	host = shell.game_feel
	ui = host.ui
	await frames(12)
	root.size = Vector2i(int(width),700 if width=="900" else 720)
	await frames(8)
	check(root.size==Vector2i(int(width),700 if width=="900" else 720) and shell.store.path==slot and shell.store.last_error=="","size and slot")
	view.action_requested.connect(func(action,id): actions.append(action+":"+id))
	shell.adapter.completed.connect(func(): goal_ids.append(shell.current_id))
	section = stage
	focus("new")
	var ok: bool
	if cold: ok = await restart()
	else: ok = await session()
	check(ok,"flow finished")
	var hashes := {}
	for frame in shots: hashes[frame.name.get_basename()]=frame.sha256
	var file := FileAccess.open(out.path_join("report.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"failures":failures,"frames":hashes,"pid":OS.get_process_id(),
		"boot":boot,"end":digest(),"disk":shell.store.load_save(),"trace":trace,"actions":actions,"observed":observed},"\t"))
	file.close()
	game = null
	shell.call_deferred("request_quit")

func back_to(field: String) -> void:
	for i in FIELDS.find("apply")-FIELDS.find(field): await press(KEY_TAB,true)
	focus(field)

func fail_write(tag: String) -> void:
	var original := digest()
	await super.fail_write(tag)
	var message: String = ui.error_label.text
	if tag!="cold_failed": expect_state(tag,message,"",original)
	else: check(AudioServer.is_bus_mute(0),"cold rollback")
	if tag=="select_failed":
		await back_to("music")
		await press(KEY_LEFT)
		expect_state("select preview",message,"总音量 0%",original)
		await panel("select_edit")
		await super.fail_write("select_again")
		expect_state("select repeat",message,"",original)
	elif tag=="cold_failed":
		await back_to("muted")
		await press(KEY_SPACE)
		expect_state("cold remute",message,"已静音",original)
		await panel("cold_remute")
		await super.fail_write("cold_again")
		check(AudioServer.is_bus_mute(0) and ui.buttons.muted.button_pressed,"cold saved and draft mute")
		await back_to("muted")
		await press(KEY_SPACE)
		expect_state("cold unmute",message,"",original)
		await panel("cold_reedit")
		await super.fail_write("cold_third")
		check(AudioServer.is_bus_mute(0),"third rollback")

func panel(tag: String) -> void:
	await super.panel(tag)
	for id in ["apply","cancel"]:
		var row = ui.buttons[id]
		check(not row.disabled and row._title.get_theme_color("font_color")==row.presentation_colors.ink,tag+" "+id+" ink")
	if tag=="inner_edit":
		var original := digest()
		var message: String = ui.error_label.text
		expect_state(tag,message,"已静音",original)
		await super.fail_write("inner_again")
		expect_state("inner second",message,"",original)
		await back_to("muted")
		await press(KEY_SPACE)
		expect_state("inner unmuted",message,"",original)
		await panel("inner_unmute")
		await press(KEY_SPACE)
		expect_state("inner remute",message,"已静音",original)
		await panel("inner_remute")

func restart() -> bool:
	var original := digest()
	await click(view.buttons.settings,8)
	if not modal(): return false
	for i in 4: await press(KEY_TAB)
	focus("muted")
	await press(KEY_SPACE)
	await super.fail_write("menu_failed")
	await back_to("master")
	await press(KEY_LEFT)
	await panel("menu_edit")
	check(not AudioServer.is_bus_mute(0),"menu preview")
	await super.fail_write("menu_again")
	check(AudioServer.is_bus_mute(0),"menu rollback")
	await click(ui.buttons.cancel,10)
	if not returned("main"): return false
	check(original==digest() and AudioServer.is_bus_mute(0),"menu cancel")
	return await super.restart()
