extends "res://tests/beta_sprint/mv68_inter001/probe.gd"
## Keep the original 10-goal progression + replay checks, with a dedicated MV72 profile.

func run() -> void:
	slot = "user://mv72_ui07/campaign.json"
	evidence = OS.get_environment("MV37_OUT")
	if not evidence.begins_with("E:/godot/qa/mv72-ui07-") or FileAccess.file_exists(slot) \
			or OS.get_cmdline_user_args()!=PackedStringArray(["--shell-save="+slot]) \
			or not OS.get_user_data_dir().replace("\\","/").begins_with(evidence.get_base_dir()+"/profile/APPDATA/"):
		quit(2)
		return
	for id in Factory.ids(): expected.append("spatial_"+str(id))
	shell = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path = slot
	root.add_child(shell)
	shell.adapter.completed.connect(observe_completion)
	root.size = Vector2i(width,700 if width==900 else 720)
	await process_frame
	await fresh_process()
	await reopen("finished",9)
	# Rapidly browse in both directions, including the transition between chapters.
	await browse(9,0)
	await browse(0,9)
	await browse(9,0)
	await key(KEY_ENTER,true)
	await key(KEY_ENTER,false)
	await process_frame
	check(shell.current_id==expected[0] and shell.adapter.level!=null,"Enter replays focused L01")
	shell.show_main_menu()
	await reopen("revisit",0)
	var data := {"checks":checks,"failures":failures,"goals":completions,"notes":notes,"frames":frames}
	data.save = ProjectSettings.globalize_path(slot)
	data.end_sha = FileAccess.get_sha256(slot)
	FileAccess.open(evidence.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(data,"\t"))
	game = null
	shell.call_deferred("request_quit")

func reopen(label: String, index: int) -> void:
	# The inherited select action takes the first-boot shot every time.
	var select: Button = shell.view.buttons.select
	check(not select.disabled and select.is_visible_in_tree(),label+" selection enabled")
	select.pressed.emit()
	await process_frame
	await capture(label,index)

func browse(first: int, last: int) -> void:
	var step := signi(last-first)
	var code := KEY_DOWN if step==1 else KEY_UP
	var view = shell.view
	for index in range(first+step,last+step,step):
		await key(code,true)
		await key(code,false)
		var item: Button = view.buttons["level:"+expected[index]]
		var clip: Rect2 = view._select_scroll.get_global_rect()
		check(item.has_focus() and clip.grow(1).encloses(item.get_global_rect()),"visible "+expected[index])
		check(shell.progress.recent==expected[9] and shell.progress.completed==expected,"browsing keeps progress")

func capture(label: String, index: int) -> void:
	await super.capture(label,index)
	var view = shell.view
	var clip: Rect2 = view._select_scroll.get_global_rect()
	var rect: Rect2 = view.buttons["level:"+expected[index]].get_global_rect()
	check(clip.grow(1).encloses(rect),label+" focused row visible")
	var visible_rows := {}
	for id in expected:
		var box := clip.intersection(view.buttons["level:"+id].get_global_rect())
		if box.has_area():
			visible_rows[id] = [floori(box.position.x),floori(box.position.y),ceili(box.end.x),ceili(box.end.y)]
	notes[label].visible_rows = visible_rows
