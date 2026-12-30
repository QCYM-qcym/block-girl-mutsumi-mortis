extends "res://tests/beta_sprint/mv37_ui07/controls.gd"

var corners := []

func run() -> void:
	var slot := "user://mv62_qa08/"+stage+".json"
	if not out.begins_with("E:/godot/qa/mv62-qa08-") or stage not in ["960","1280"] \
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
	root.size = Vector2i(int(stage),720)
	await frames(8)
	check(shell.store.path==slot and view.buttons.continue.disabled,"fresh")
	focus("new")
	await shot("menu")
	await click(view.world_buttons[1],18)
	await shot("inner_menu")
	await click(view.buttons.settings)
	modal()
	await shot("settings")
	for i in range(1,10):
		await press(KEY_TAB)
		focus(FIELDS[i])
	await shot("settings_end")
	await press(KEY_ESCAPE)
	returned("main")
	await click(view.world_buttons[0])
	await click(view.buttons.select,8)
	focus(FIRST)
	await shot("select")
	await press(KEY_ESCAPE)
	await click(view.buttons.new,24)
	game = shell.adapter.level
	check(view.screen=="playing" and shell.current_id==L01,"actual L01")
	await shot("surface")
	await route_l01("normal")
	await frames(12)
	check(view.screen=="complete" and shell.progress.completed==[L01],"earned")
	focus("next")
	await shot("complete")
	game = null
	await click(view.buttons.select,8)
	focus(FIRST)
	await shot("earned")
	await press(KEY_ESCAPE)
	await shot("continue")
	await click(view.buttons.continue,18)
	await press(KEY_ESCAPE)
	focus("resume")
	await shot("pause")
	await click(view.buttons.settings)
	modal()
	await shot("pause_settings")
	await press(KEY_ESCAPE)
	returned("pause")
	var hashes := {}
	for frame in shots: hashes[frame.name.get_basename()]=frame.sha256
	var file := FileAccess.open(out.path_join("report.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"failures":failures,"frames":hashes,"trace":trace,"corners":corners},"\t"))
	file.close()
	shell.call_deferred("request_quit")

func shot(label: String) -> void:
	check(root.size==Vector2i(int(stage),720),"viewport "+label)
	var areas := {}
	if view.screen=="playing":
		var hud = game.approved_hud
		for item in [hud.title_label,hud.world_label,hud.objective_label,hud._strip,hud.footer,hud.feedback_label,view.pause_button]:
			if not item.is_visible_in_tree() or item.modulate.a<0.5: continue
			if item is Label:
				if item.text.is_empty(): continue
				check(item.get_line_count()==item.get_visible_line_count(),"lines "+label+" "+item.name)
			areas[item.name]=item.get_global_rect()
	elif shell.settings_open:
		areas.panel=ui.settings_panel.get_global_rect()
	else:
		for item in [view.heading,view._subtitle,view._toolbar,host.lab_entry,view.status]:
			if item.is_visible_in_tree(): areas[item.name]=item.get_global_rect()
		for id in view.buttons:
			var item = view.buttons[id]
			if item.is_visible_in_tree() and not view._select_scroll.is_ancestor_of(item):
				areas[id]=item.get_global_rect()
	for id in areas:
		check(root.get_visible_rect().grow(1).encloses(areas[id]),label+" bounds "+str(id))
	corners.append({"label":label,"areas":areas})
	await super.shot(label)
