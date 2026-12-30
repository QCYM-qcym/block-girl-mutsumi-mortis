extends "res://tests/beta_sprint/mv37_ui07/controls.gd"

func digest() -> String:
	return FileAccess.get_sha256(shell.save_path) if FileAccess.file_exists(shell.save_path) else ""

func run() -> void:
	var slot := "user://mv64_inter001/"+stage+".json"
	if not out.begins_with("E:/godot/qa/mv64-inter001-") or stage not in ["900","960","1280"] \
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
	root.size = Vector2i(int(stage),700 if stage=="900" else 720)
	await frames(8)
	check(shell.store.path==slot and view.buttons.continue.disabled,"fresh")
	var bar = view._toolbar
	var lab = host.lab_entry
	check(lab.size == Vector2(220,56),"lab size")
	for i in 4:
		var button = bar.get_child(i)
		check(button.size == Vector2(48,48) and button.global_position == Vector2(28+i*60,root.size.y-72),"disc "+str(i))
	for control in [lab] + bar.get_children():
		var ink = control.get_node_or_null("PreviewMark")
		check(ink != null and ink.mouse_filter == Control.MOUSE_FILTER_IGNORE and ink.focus_mode == Control.FOCUS_NONE,"passive")
	await shot("surface")
	await click(view.world_buttons[1],18)
	check(view._world_layer == 1 and view.world_buttons[1].button_pressed,"inner")
	await shot("inner")
	await click(bar.get_child(2),12)
	check(view.backdrop._angles.x > 0.05,"turn")
	await shot("turn")
	await click(bar.get_child(3),12)
	check(view.backdrop._angles.y > 0.04,"lean")
	await shot("lean")
	await motion(Vector2(400,100))
	await press(KEY_RIGHT,false,12)
	focus("lab")
	await shot("lab_focus")
	await press(KEY_ENTER)
	if not await lab_pause(true): quit(3); return
	await motion(lab.get_global_rect().get_center())
	await frames(2)
	var mark_node = lab.get_node("PreviewMark")
	check(mark_node.amount > 0 and mark_node.amount < 1,"arrow moving")
	await frames(15)
	check(mark_node.amount == 1,"arrow settled")
	await shot("lab_hover")
	await click(lab)
	if not await lab_pause(false): quit(3); return
	check(not shell.progress.has_progress,"no progress")
	await click(view.buttons.settings)
	modal()
	ui.buttons.reduced_motion.button_pressed = true
	await click(ui.buttons.apply,12)
	check(view._reduced_motion and lab.reduced_motion,"reduced")
	var pose: Transform3D = view.backdrop._character.transform
	await click(bar.get_child(2),12)
	check(view.backdrop._character.transform == pose,"static")
	await shot("reduced")
	await click(view.world_buttons[0],12)
	await motion(lab.get_global_rect().get_center())
	await frames(12)
	await shot("reduced_lab")
	for control in [lab] + bar.get_children():
		var ink = control.get_node("PreviewMark")
		check(ink.reduced and (not ink.motion or not ink.motion.is_valid()),"reduced static")
	view.action_requested.connect(func(action,id): actions.append(action+":"+id))
	await click(view.buttons.new,24)
	game = shell.adapter.level
	await route_l01("normal")
	await frames(12)
	check(view.screen=="complete" and shell.progress.completed==[L01],"earned progress")
	game = null
	await click(view.buttons.main,10)
	var before := digest()
	stage = "new_"+stage+"_earned"
	check(await double_click_probe(),"new game guard")
	check(not before.is_empty() and before==digest() and shell.store.load_save().completed==[L01],"earned save unchanged")
	var hashes := {}
	for frame in shots: hashes[frame.name.get_basename()]=frame.sha256
	var file := FileAccess.open(out.path_join("report.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"failures":failures,"frames":hashes,"trace":trace,"double_click":observed},"\t"))
	file.close()
	shell.call_deferred("request_quit")
