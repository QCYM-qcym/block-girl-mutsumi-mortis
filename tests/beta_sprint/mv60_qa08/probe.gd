extends "res://tests/beta_sprint/mv49_quality03/probe.gd"

func run() -> void:
	var stage := out.get_file()
	var slot := "user://mv60_qa08/"+stage+".json"
	if not out.begins_with("E:/godot/qa/mv60-qa08-") or stage not in ["900","960"] \
			or not OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/") \
			or OS.get_cmdline_user_args()!=PackedStringArray(["--shell-save="+slot]) or FileAccess.file_exists(slot):
		quit(2)
		return
	var catalog = load("res://game/shell/level_catalog.gd").new()
	var store := Store.new(slot,catalog.first_id())
	var data := store.defaults()
	data.unlocked = catalog.entries.map(func(item): return item.id)
	if not store.save(data):
		quit(2)
		return
	change_scene_to_file("res://game/shell/game_feel_shell.tscn")
	await scene_changed
	shell = current_scene
	await wait_frames(12)
	var size := Vector2i(900,700) if stage=="900" else Vector2i(960,720)
	root.size = size
	await wait_frames(8)
	check(root.size==size and shell.save_path==slot,"size and slot")
	var view = shell.view
	var ui = shell.game_feel.ui
	await click(view.buttons.settings)
	for i in 11:
		var item := root.gui_get_focus_owner()
		check(item==ui.focus_order[i],"focus order "+str(i))
		var clip: Rect2 = ui.settings_scroll.get_global_rect() if ui.settings_scroll.is_ancestor_of(item) else root.get_visible_rect()
		check(clip.grow(1).encloses(item.get_global_rect()),"focus clipped "+str(i))
		rows.append({"tab":i,"rect":str(item.get_global_rect()),"clip":str(clip),"name":item.name})
		await shot("tab"+str(i))
		await tap(KEY_TAB)
	await tap(KEY_ESCAPE)
	await click(view.buttons.settings)
	ui.sliders.hint_strength.grab_focus()
	await tap(KEY_RIGHT)
	await click(ui.buttons.apply)
	check(store.load_save().settings.game_feel.hint_strength==2,"enhanced")
	for i in 10:
		var id: String = catalog.entries[i].id
		await click(view.buttons.select)
		view.buttons["level:"+id].grab_focus()
		await wait_frames()
		await tap(KEY_ENTER)
		await wait_frames(24)
		check(shell.current_id==id,"selected "+id)
		var level = shell.adapter.level
		var hud = level.hud if i>=5 else level.approved_hud
		await inspect_hud(hud,str(i)+"_entry")
		if i>=5:
			await tap(KEY_H)
			await wait_frames(10)
			await inspect_hud(hud,str(i)+"_hint")
		await tap(KEY_E)
		await wait_frames(42)
		await inspect_hud(hud,str(i)+"_east")
		await tap(KEY_ESCAPE)
		await click(view.buttons.main)
	var report := {"rows":rows,"checks":checks,"failures":failures,"frames":frames,"size":str(size)}
	var f := FileAccess.open(out.path_join("report.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report,"\t"))
	f.close()
	shell.call_deferred("request_quit")

func inspect_hud(hud,label: String) -> void:
	var items := []
	for item in [hud.title_label,hud.world_label,hud.objective_label,hud._strip,hud.footer,hud.feedback_label]:
		if not item.is_visible_in_tree() or item.modulate.a<0.5 or item.text.is_empty(): continue
		var rect: Rect2 = item.get_global_rect()
		check(root.get_visible_rect().grow(1).encloses(rect),label+" viewport "+item.name)
		check(item.get_visible_line_count()==item.get_line_count(),label+" lines "+item.name)
		items.append({"rect":str(rect),"text":item.text,"font":item.get_theme_font_size("font_size")})
	rows.append({"tag":label,"items":items})
	await shot(label)
