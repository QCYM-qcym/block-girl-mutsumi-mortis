extends "res://tests/beta_sprint/mv60_ui07/rows.gd"

const L02 := "mutsumi_l02"
const SECOND := "level:"+L02
var slot: String

func digest() -> String:
	return FileAccess.get_sha256(slot) if FileAccess.file_exists(slot) else ""

func run() -> void:
	var width := stage.get_slice("_",0)

	slot = "user://mv73_qa08/"+width+".json"
	if not out.begins_with("E:/godot/qa/mv73-qa08-") or width not in ["900","960"] \
			or not OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/") \
			or OS.get_cmdline_user_args()!=PackedStringArray(["--shell-save="+slot]) or FileAccess.file_exists(slot):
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
	var ok := await session()
	check(ok,"flow finished")
	var hashes := {}
	for frame in shots: hashes[frame.name.get_basename()]=frame.sha256
	var file := FileAccess.open(out.path_join("report.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"failures":failures,"frames":hashes,"pid":OS.get_process_id(),
		"boot":boot,"end":digest(),"disk":shell.store.load_save(),"trace":trace,"actions":actions,"observed":observed},"\t"))
	file.close()
	game = null
	shell.call_deferred("request_quit")

func inspect_page(label: String) -> void:
	await capture(label)
	var size := root.get_visible_rect()
	var data := {"rows":layout[label]}
	if view.screen in ["main","select"]:
		var back = view.backdrop
		var bounds := Rect2()
		for mesh in back._character.find_children("*","MeshInstance3D",true,false):
			if not mesh.is_visible_in_tree(): continue
			for i in 8:
				var pt: Vector2 = back._camera.unproject_position(mesh.global_transform*mesh.get_aabb().get_endpoint(i))
				pt = back.global_position+pt*back.size/Vector2(back._viewport.size)
				bounds = bounds.expand(pt) if bounds.has_area() else Rect2(pt,Vector2.ONE)
		data.actor = str(bounds)
		data.world = view._world_layer
		check(bounds.has_area(),label+" character")
		for control in [host.lab_entry,view._toolbar,view._preview_caption_line]:
			if not control.is_visible_in_tree(): continue
			var rect: Rect2 = control.get_global_rect()
			check(size.encloses(rect),label+" shortcut")
			check(not bounds.intersects(rect),label+" actor vs "+control.name)
			data[str(control.name)] = [str(rect),str(bounds.intersection(rect))]
	if view.screen=="pause":
		check(size.encloses(view._subtitle.get_global_rect()) and view._subtitle.get_visible_line_count()==view._subtitle.get_line_count(),label+" subtitle")
		for row in view.buttons.values():
			var title: Label = row._title
			var box: Rect2 = row.get_global_rect()
			check(size.encloses(box) and box.encloses(title.get_global_rect()) and title.get_visible_line_count()==title.get_line_count(),label+" pause row "+title.text)
	observed[label] = data

func scroll_end() -> void:
	var scroll: ScrollContainer = view._select_scroll
	var point := scroll.get_global_rect().get_center()
	await motion(point)
	for i in 24:
		if scroll.get_global_rect().encloses(view.buttons.settings.get_global_rect()): break
		for down in [true,false]:
			var event := InputEventMouseButton.new()
			event.position = point
			event.global_position = point
			event.button_index = MOUSE_BUTTON_WHEEL_DOWN
			event.factor = 1
			event.pressed = down
			Input.parse_input_event(event)
			await process_frame
		await frames(2)
	check(scroll.get_global_rect().encloses(view.buttons.settings.get_global_rect()),"wheel reveals navigation")
	await inspect_page(section+"_bottom")
	await click(view.buttons.settings)
	if not modal(): return
	await press(KEY_ESCAPE)
	check(returned("select"),"settings return")

func session() -> bool:
	for theme in 2:
		section = "theme"+str(theme)
		await click(view.world_buttons[theme],30)
		await motion(Vector2(840,70))
		check(view._world_layer==theme,section)
		await inspect_page(section+"_main")
		await click(view._toolbar.get_child(2),16)
		await inspect_page(section+"_turn")
		await frames(75)
		await click(view._toolbar.get_child(3),13)
		await inspect_page(section+"_lean")
		await click(view.buttons.select,8)
		focus(FIRST)
		await inspect_page(section+"_locked")
		await click(view.buttons[SECOND])
		check(view.screen=="select" and view.buttons[SECOND].disabled,"locked")
		await scroll_end()
		await press(KEY_ESCAPE)
		await click(host.lab_entry,24)
		check(host.lab_active,"entry")
		if not host.lab_active: return false
		await shot(section+"_lab")
		await press(KEY_ESCAPE)
		focus("resume")
		await inspect_page(section+"_lab_pause")
		await click(view.buttons.main,8)
		check(view.screen=="main" and not host.lab_active,"lab return")
	await click(view.buttons.new,18)
	game = shell.adapter.level
	await route_l01("normal")
	await frames(24)
	if view.screen!="complete": return false
	game = null
	await click(view.buttons.select,10)
	await inspect_page("earned")
	await press(KEY_ESCAPE)
	await click(view.buttons.settings)
	if not modal(): return false
	for i in 6: await press(KEY_TAB)
	focus("reduced_motion")
	await press(KEY_SPACE)
	await shot("reduced_settings")
	await click(ui.buttons.apply,20)
	check(shell.store.load_save().settings.game_feel.reduced_motion,"persisted")
	for theme in 2:
		section = "reduced"+str(theme)
		await click(view.world_buttons[theme],14)
		await inspect_page(section+"_main")
		var pose: Transform3D = view.backdrop._character.transform
		await click(view._toolbar.get_child(3),22)
		check(pose==view.backdrop._character.transform,section+" motion suppressed")
		await shot(section+"_still")
		await click(view.buttons.select,10)
		await click(view.world_buttons[theme],10)
		await motion(Vector2(840,70))
		await inspect_page(section+"_rows")
		var row = view.buttons[SECOND]
		var rect: Rect2 = row.get_global_rect()
		await motion(rect.get_center())
		await frames(8)
		await shot(section+"_hover")
		await left(rect.get_center(),true)
		await frames(8)
		await shot(section+"_held")
		check(row.reduced_motion and row.is_pressed() and row._press_amount==0 and rect==row.get_global_rect(),section+" static press")
		observed[section+"_target"] = [rect.position.x,rect.position.y,rect.size.x,rect.size.y]
		await left(rect.get_center(),false)
		await frames(22)
		if shell.current_id!=L02: return false
		game = shell.adapter.level
		if theme:
			await move(Vector2i.UP,2)
			await tap(KEY_SPACE)
		check(game.mover.world==theme,section+" world")
		await click(view.pause_button,8)
		focus("resume")
		await inspect_page(section+"_pause")
		await press(KEY_ESCAPE)
		check(view.screen=="playing" and game.mover.world==theme,section+" resume")
		await press(KEY_ESCAPE)
		await click(view.buttons.main,12)
		game = null
	return true
