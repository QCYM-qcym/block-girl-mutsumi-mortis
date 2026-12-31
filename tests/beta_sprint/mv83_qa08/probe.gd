extends "res://tests/beta_sprint/mv37_ui07/controls.gd"
## MV83 portrait pause and settings. Native Godot events within the isolated process.
const SLOT := "user://mv83_qa08/menu.json"
const SIZES := [Vector2i(900,1080),Vector2i(900,1200),Vector2i(900,900),Vector2i(960,720),Vector2i(1280,720),Vector2i(1920,1080)]

func run() -> void:
	if not out.begins_with("E:/godot/qa/mv83-qa08-") or stage!="menu" \
			or not OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/") \
			or OS.get_cmdline_user_args()!=PackedStringArray(["--shell-save="+SLOT]) or FileAccess.file_exists(SLOT):
		quit(2)
		return
	change_scene_to_file("res://game/shell/game_feel_shell.tscn")
	await scene_changed
	shell=current_scene
	view=shell.view
	host=shell.game_feel
	ui=host.ui
	await frames(12)
	check(shell.store.path==SLOT,"private save")
	await click(view.buttons.new,20)
	game=shell.adapter.level
	await move(Vector2i.UP,3)
	for i in SIZES.size():
		if i==1 or i==4: await tap(KEY_SPACE)
		await exercise(i)
		print(section," ",checks," ",failures.size())
	var hashes := {}
	for frame in shots: hashes[frame.name.get_basename()]=frame.sha256
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({
		"frames":hashes,"checks":checks,"failures":failures,"trace":trace,"observed":observed},"\t"))
	game=null
	shell.call_deferred("request_quit")

func fit(size: Vector2i) -> void:
	root.size=size
	await frames(15)
	check(root.size==size,"native "+str(size))

func sample(id: String) -> void:
	await frames(8)
	var name := section+"_"+id
	var area := root.get_visible_rect()
	var boxes := {}
	var list := []
	if shell.settings_open:
		list=[ui._heading,ui.settings_scroll,ui.buttons.apply,ui.buttons.cancel,ui._help]
		check(not view._content.is_visible_in_tree() and not view.pause_button.is_visible_in_tree(),name+" hidden background controls")
	elif view.screen=="pause":
		list=view.buttons.values()
	else:
		list=[view.pause_button]
		check(not ui.settings_panel.is_visible_in_tree() and not view._toolbar.is_visible_in_tree(),name+" dismissed")
	for item in list:
		if not item.is_visible_in_tree(): continue
		var rect: Rect2 = item.get_global_rect()
		var key_name := name_of(item)
		check(area.grow(1).encloses(rect),name+" bounds "+key_name)
		for other in boxes:
			check(not boxes[other].intersects(rect),name+" overlap "+key_name+" "+other)
		boxes[key_name]=rect
	observed[name]={"world":game.mover.world,"boxes":boxes,"scroll":ui.settings_scroll.scroll_vertical,
		"focus":name_of(root.gui_get_focus_owner()),"last":str(host.extra_controls.input_hints.get_global_rect())}
	await shot(name)

func wheel() -> void:
	var at: Vector2 = ui.settings_scroll.get_global_rect().get_center()
	await motion(at)
	for i in 8:
		for down in [true,false]:
			var event := InputEventMouseButton.new()
			event.button_index=MOUSE_BUTTON_WHEEL_DOWN
			event.pressed=down
			event.position=at
			event.global_position=at
			Input.parse_input_event(event)
			await process_frame

func check_hidden(id: String) -> void:
	var field = host.extra_controls.input_hints
	var hidden: bool = not ui.settings_scroll.get_global_rect().grow(1).encloses(field.get_global_rect())
	if not hidden: return
	await frames(45)
	await sample(id+"_wait")
	if ui.settings_scroll.get_global_rect().grow(1).encloses(field.get_global_rect()): return
	var original: bool = field.button_pressed
	await press(KEY_SPACE,false,10)
	focus("input_hints")
	check(original==field.button_pressed,section+" no hidden edit")
	await sample(id+"_revealed")
	await press(KEY_SPACE,false,10)
	check(original!=field.button_pressed,section+" visible toggle")
	if field.button_pressed!=original: await press(KEY_SPACE,false,8)

func exercise(i: int) -> void:
	var size: Vector2i = SIZES[i]
	section="%dx%d"%[size.x,size.y]
	await fit(size)
	var state = [game.mover.cell,game.mover.world,game.mover.orientation.key()]
	await click(view.pause_button,18)
	focus("resume")
	await sample("pause")
	await click(view.buttons.settings,12)
	if not modal(): return
	await sample("top")
	if size.y<=900:
		await wheel()
		await sample("wheel")
		var hidden: bool = not ui.settings_scroll.get_global_rect().intersects(ui.sliders.master.get_global_rect())
		check(hidden,section+" wheel hides master")
		var before = ui.sliders.master.value
		await press(KEY_LEFT,false,8)
		focus("master")
		check(before==ui.sliders.master.value,section+" reveal only")
	for index in range(1,FIELDS.size()):
		await press(KEY_TAB,false,6)
		focus(FIELDS[index])
		if FIELDS[index]=="input_hints":
			await sample("bottom")
			await fit(Vector2i(960,720) if size.y>900 else Vector2i(900,1200))
			focus("input_hints")
			await sample("resize")
			await check_hidden("resize")
			await fit(size)
			focus("input_hints")
			await sample("restore")
			await check_hidden("restore")
	if i%2==0: await click(ui.buttons.apply,15)
	else: await press(KEY_ESCAPE,false,15)
	if not returned("pause"): return
	await sample("closed")
	if i%2==0: await press(KEY_ESCAPE,false,18)
	else: await click(view.buttons.resume,18)
	check(view.screen=="playing" and [game.mover.cell,game.mover.world,game.mover.orientation.key()]==state,section+" restored")
	await sample("playing")
