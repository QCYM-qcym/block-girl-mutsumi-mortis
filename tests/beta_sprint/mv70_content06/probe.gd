extends "res://tests/beta_sprint/mv49_quality03/probe.gd"

func run() -> void:
	var stage := out.get_file()
	var slot := "user://mv70_content06/"+stage+".json"
	if not out.begins_with("E:/godot/qa/mv70-content06-") or stage not in ["900","960"] \
			or not OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/") \
			or OS.get_cmdline_user_args()!=PackedStringArray(["--shell-save="+slot]) or FileAccess.file_exists(slot):
		quit(2)
		return
	var catalog = load("res://game/shell/level_catalog.gd").new()
	var store := Store.new(slot,catalog.first_id())
	var data := store.defaults()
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
	view.buttons["level:mutsumi_l01"].grab_focus()
	await wait_frames()
	await tap(KEY_ENTER)
	await wait_frames(24)
	var level = shell.adapter.level
	check(shell.current_id == "mutsumi_l01", "L01")
	var hud = level.approved_hud
	await strengths(level, "start")
	for i in 3: await step(KEY_W)
	await strengths(level, "shore")
	await step(KEY_SPACE)
	check(level.mover.world == 1, "Space changes world")
	for key in [KEY_W, KEY_W, KEY_D, KEY_D, KEY_D]: await step(key)
	check(level.hints.text.begins_with("Q / E"), "rotation cue")
	await inspect_hud(hud,"link")
	await step(KEY_E)
	await step(KEY_W)
	for world in [1,0]:
		if world == 0: await step(KEY_SPACE)
		check(level.mover.world == world and level.mover.cell == level.content.link_b, "far shore")
		check(not level.graph.door_open and "菱形" in hud.objective_label.text and "圆形" not in hud.objective_label.text, "plate marking "+str(world))
		await inspect_hud(hud,"gate"+str(world))
	await step(KEY_W)
	await step(KEY_W)
	check(level.graph.plate_pressed and level.graph.door_open and "已打开" in hud.objective_label.text, "open")
	await inspect_hud(hud,"pressed")
	await step(KEY_W)
	check("身后" in hud.objective_label.text, "past gate")
	await inspect_hud(hud,"past")
	await step(KEY_R)
	check(level.mover.cell == level.content.spawn and hud.objective_label.text == level.content.intent, "reset")
	await inspect_hud(hud,"reset")
	var report := {"rows":rows,"checks":checks,"failures":failures,"frames":frames,"size":str(size)}
	var f := FileAccess.open(out.path_join("report.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report,"\t"))
	f.close()
	shell.call_deferred("request_quit")

func step(key: int) -> void:
	await tap(key)
	await wait_frames(42)


func strengths(level, stage: String) -> void:
	var hud = level.approved_hud
	for strength in 3:
		level.apply_accessibility({"hint_strength":strength, "input_hints":true})
		await wait_frames(12)
		var tag := stage + str(strength)
		var objective: String = hud.objective_label.text
		check(hud.footer.visible and "WASD" in hud.footer.text and "Q/E" in hud.footer.text, tag+" controls")
		check((hud._strip.modulate.a > 0.5) == (strength > 0), tag+" hint visibility")
		if stage == "start":
			check(objective == level.content.intent and objective.length() <= 25 and "出口" in objective, tag+" short objective")
			check("WASD" not in objective and "Q / E" not in objective and "Space" not in objective, tag+" no key list")
			check(level.hints.text == "W A S D", tag+" roll")
		else:
			check(level.hints.text == "Space" and "Space" in hud.footer.text and "切换" in objective, tag+" shift")
			check(("脚下的位置" in hud._strip.text) == (strength == 2), tag+" extra")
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
