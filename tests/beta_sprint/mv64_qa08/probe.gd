extends "res://tests/beta_sprint/mv37_ui07/controls.gd"

const L02 := "mutsumi_l02"
const SECOND := "level:"+L02
var slot: String

func digest() -> String:
	return FileAccess.get_sha256(slot) if FileAccess.file_exists(slot) else ""

func run() -> void:
	var width := stage.get_slice("_",0)
	var cold := stage.ends_with("_cold")
	slot = "user://mv64_qa08/"+width+".json"
	if not out.begins_with("E:/godot/qa/mv64-qa08-") or width not in ["960","1280"] \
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
	root.size = Vector2i(int(width),720)
	await frames(8)
	check(root.size==Vector2i(int(width),720) and shell.store.path==slot and shell.store.last_error=="","size and slot")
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

func session() -> bool:
	check(view.buttons.continue.disabled,"fresh")
	await click(view.buttons.select)
	focus(FIRST)
	await shot("locked")
	await click_at(view.buttons[SECOND].get_global_rect().get_center())
	check(view.screen=="select" and view.buttons[SECOND].disabled,"locked row inert")
	await press(KEY_ESCAPE)
	await click(view.buttons.new,15)
	game = shell.adapter.level
	await route_l01("normal")
	await frames(10)
	check(goal_ids==[L01] and shell.progress.completed==[L01],"earned")
	if view.screen!="complete": return false
	game = null
	await click(view.buttons.select,8)
	focus(FIRST)
	await press(KEY_TAB)
	focus(SECOND)
	await shot("earned")
	await press(KEY_TAB)
	focus("main")
	await press(KEY_TAB)
	focus("settings")
	await press(KEY_ENTER)
	if not modal(): return false
	await press(KEY_LEFT)
	await press(KEY_ESCAPE)
	if not returned("select"): return false
	check(shell.progress.settings.master==1.0,"select preview rejected")
	await press(KEY_UP)
	focus("main")
	await press(KEY_UP)
	focus(SECOND)
	await press(KEY_ENTER,false,15)
	if shell.current_id!=L02: return false
	game = shell.adapter.level
	await move(Vector2i.UP,2)
	await tap(KEY_SPACE)
	await move(Vector2i.UP)
	var cell = game.mover.cell
	var pose = game.mover.orientation.key()
	check(game.mover.world==1 and cell!=game.content.spawn,"Inner reached")
	await click(view.pause_button)
	focus("resume")
	for kind in ["apply","cancel"]:
		await click(view.buttons.settings)
		if not modal(): return false
		await press(KEY_LEFT)
		for i in range(1,9):
			await press(KEY_TAB)
			focus(FIELDS[i])
		await shot(kind+"_settings")
		var main: Rect2 = view.buttons.main.get_global_rect()
		var source: Rect2 = ui.buttons[kind].get_global_rect()
		var overlap := main.intersection(source)
		var at := overlap.get_center() if overlap.has_area() else source.get_center()
		var before := digest()
		await motion(at)
		await left(at,true)
		var start := Time.get_ticks_msec()
		while Time.get_ticks_msec()-start<600: await process_frame
		var released := Time.get_ticks_msec()
		await left(at,false)
		await frames(4)
		if not returned("pause"): return false
		while Time.get_ticks_msec()-released<130: await process_frame
		var elapsed := Time.get_ticks_msec()-released
		var count := actions.size()
		await left(at,true)
		await left(at,false)
		await frames(6)
		observed[kind] = {"point":str(at),"hold":released-start,"delay":elapsed,"overlap":str(overlap),"page":view.screen}
		check(elapsed<500 and actions.size()==count and view.screen=="pause","protected "+kind)
		if view.screen!="pause": return false
		check((before==digest())==(kind=="cancel") and is_equal_approx(shell.store.load_save().settings.master,0.99),"disk "+kind)
		check(is_equal_approx(AudioServer.get_bus_volume_db(0),linear_to_db(0.99)),"bus "+kind)
	await press(KEY_ESCAPE)
	check(game.mover.cell==cell and game.mover.world==1 and game.mover.orientation.key()==pose,"pose preserved")
	await shot("resumed")
	await move(Vector2i.UP)
	check(game.mover.cell!=cell,"roll restored")
	await press(KEY_ESCAPE)
	await click(view.buttons.main)
	game = null
	await click(view.buttons.select,8)
	focus(SECOND)
	await shot("recent")
	await press(KEY_ESCAPE)
	return view.screen=="main"

func restart() -> bool:
	check(shell.progress.completed==[L01] and shell.progress.recent==L02 and shell.progress.unlocked==[L01,L02],"cold IDs")
	check(is_equal_approx(shell.progress.settings.master,0.99) and is_equal_approx(AudioServer.get_bus_volume_db(0),linear_to_db(0.99)),"cold volume")
	await shot("cold")
	await click(view.buttons.select,8)
	focus(SECOND)
	await shot("cold_select")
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
	await shot("bottom")
	await click(view.buttons.settings)
	if not modal(): return false
	await shot("cold_settings")
	check(is_equal_approx(ui.sliders.master.value,99.0),"cold control")
	await click(ui.buttons.cancel)
	if not returned("select"): return false
	await press(KEY_ESCAPE)
	await press(KEY_TAB)
	focus("continue")
	await press(KEY_ENTER,false,16)
	if shell.current_id!=L02: return false
	game = shell.adapter.level
	check(game.mover.cell==game.content.spawn and game.mover.world==0,"Continue L02 Surface spawn")
	await shot("continued")
	await tap(KEY_SPACE)
	check(game.mover.world==1,"shift after Continue")
	await tap(KEY_SPACE)
	check(game.mover.world==0,"return after Continue")
	return true
