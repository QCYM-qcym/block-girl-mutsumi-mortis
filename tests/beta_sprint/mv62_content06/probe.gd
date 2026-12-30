extends "res://tests/beta_sprint/mv49_quality03/probe.gd"

func run() -> void:
	var stage := out.get_file()
	var slot := "user://mv62_content06/"+stage+".json"
	if not out.begins_with("E:/godot/qa/mv62-content06-") or stage not in ["900","960"] \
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
	await click(view.buttons.select)
	view.buttons["level:mutsumi_l03"].grab_focus()
	await wait_frames()
	await tap(KEY_ENTER)
	await wait_frames(24)
	var level = shell.adapter.level
	check(shell.current_id == "mutsumi_l03", "L03")
	await observe(level, "start", false)
	await step(KEY_E)
	await observe(level, "connected", true)
	await step(KEY_Q)
	await observe(level, "disconnected", false)
	await step(KEY_E)
	await step(KEY_W)
	await observe(level, "approach", true)
	await step(KEY_W)
	await step(KEY_W)
	await observe(level, "entrance", true)
	await step(KEY_Q)
	await observe(level, "entrance_off", false)
	await step(KEY_E)
	await observe(level, "reconnected", true)
	await step(KEY_W)
	await observe(level, "crossed", true)
	await step(KEY_Q)
	await observe(level, "far_off", false)
	await step(KEY_R)
	await observe(level, "reset", false)
	var report := {"rows":rows,"checks":checks,"failures":failures,"frames":frames,"size":str(size)}
	var f := FileAccess.open(out.path_join("report.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report,"\t"))
	f.close()
	shell.call_deferred("request_quit")

func step(key: int) -> void:
	await tap(key)
	await wait_frames(42)


func observe(level, tag: String, active: bool) -> void:
	var hud = level.approved_hud
	var objective: String = hud.objective_label.text
	var cue: String = level.hints.text
	var data = level.content
	var cell: Vector2i = level.mover.cell
	check(level.graph.link.active == active, tag+" link")
	check(not level.view.busy and level.mover.phase == "idle", tag+" settled")
	check("WASD" in hud.footer.text and "Q/E" in hud.footer.text, tag+" controls")
	check(objective == level.hints.objective(level.mover, level.view), tag+" sync")
	match tag:
		"start", "reset", "disconnected":
			check(cell == data.spawn and objective == data.intent and cue == "W A S D", tag+" original")
		"connected", "approach":
			check(cell == data.spawn if tag == "connected" else cell != data.spawn and cell != data.link_a, tag+" approach")
			check("连接已成立" in objective and "标记" in objective and "转动" not in objective, tag+" active guidance")
			check(cue.is_empty() and hud._strip.modulate.a == 0.0, tag+" no repeated movement cue")
		"entrance", "reconnected":
			check(cell == data.link_a and "另一端" in objective and "通过连接" in hud.footer.text, tag+" cross")
		"entrance_off":
			check(cell == data.link_a and "转动" in objective and cue.begins_with("Q / E"), "restore rotation")
		"crossed", "far_off":
			check(cell == data.link_b and "出口" in objective and cue.is_empty(), tag+" exit")
	rows.append({"stage":tag, "cell":str(cell), "active":level.graph.link.active, "cue":cue, "objective":objective})
	await inspect_hud(hud, tag)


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
