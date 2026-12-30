extends "res://tests/beta_sprint/mv37_ui07/controls.gd"

const L02 := "mutsumi_l02"
const SECOND := "level:"+L02
var slot: String

func digest() -> String:
	return FileAccess.get_sha256(slot) if FileAccess.file_exists(slot) else ""

func run() -> void:
	var width := stage.get_slice("_",0)
	var cold := stage.ends_with("_cold")
	slot = "user://mv75_qa08/"+width+".json"
	if not out.begins_with("E:/godot/qa/mv75-qa08-") or width not in ["960","900"] \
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

func panel(tag: String) -> void:
	await frames(8)
	var badge = ui._sound_status
	var area := root.get_visible_rect()
	var controls := [ui._heading,ui.settings_scroll,ui.buttons.apply,ui.buttons.cancel]
	if ui.error_label.is_visible_in_tree(): controls.append(ui.error_label)
	for i in controls.size():
		var box: Rect2 = controls[i].get_global_rect()
		check(area.encloses(box),tag+" screen")
		for j in i: check(not box.intersects(controls[j].get_global_rect()),tag+" overlap")
	if badge.is_visible_in_tree():
		check(ui._heading.get_global_rect().encloses(badge.get_global_rect()),tag+" badge")
		check(badge.text==("已静音" if ui.buttons.muted.button_pressed else "总音量 0%"),tag+" text")
	observed[tag] = {"badge":badge.text if badge.is_visible_in_tree() else "",
		"mute":ui.buttons.muted.button_pressed,"slider":ui.sliders.master.value,
		"bus":AudioServer.is_bus_mute(0),"error":ui.error_label.text,
		"theme":view._world_layer,"saved":shell.progress.settings.duplicate(true),
		"reduced":ui.buttons.reduced_motion.button_pressed,"draft":host._draft_options.duplicate(true),
		"apply_disabled":ui.buttons.apply.disabled,"cancel_disabled":ui.buttons.cancel.disabled,
		"live_reduced":host.options.reduced_motion,"focus":name_of(root.gui_get_focus_owner())}
	await shot(tag)

func fail_write(tag: String) -> void:
	var before := digest()
	check(not before.is_empty(),tag+" existing file")
	# A normal file cannot be a parent directory. Never modify or lock the primary.
	shell.store.path = slot+"/unwritable.json"
	await click(ui.buttons.apply,10)
	shell.store.path = slot
	check(shell.settings_open and ui.error_label.is_visible_in_tree() and digest()==before,tag+" failure")
	focus("apply")
	check(not ui._sound_status.is_visible_in_tree(),tag+" no stale badge")
	await panel(tag)

func session() -> bool:
	await click(view.world_buttons[1],12)
	await shot("inner_main")
	await click(view.buttons.new,15)
	game = shell.adapter.level
	await route_l01("normal")
	await frames(16)
	if view.screen!="complete": return false
	game = null
	await click(view.buttons.select,8)
	await shot("earned")
	focus(FIRST)
	for i in 3: await press(KEY_TAB)
	focus("settings")
	await press(KEY_ENTER)
	if not modal(): return false
	await press(KEY_HOME)
	await panel("select_zero")
	check(AudioServer.is_bus_mute(0) and not ui.buttons.muted.button_pressed,"zero preview")
	await fail_write("select_failed")
	check(not AudioServer.is_bus_mute(0),"rollback")
	await press(KEY_ENTER,false,12)
	if not returned("select"): return false
	check(shell.store.load_save().settings.master==0 and AudioServer.is_bus_mute(0),"zero retry")
	await press(KEY_UP)
	await press(KEY_UP)
	focus(SECOND)
	await press(KEY_ENTER,false,20)
	if shell.current_id!=L02: return false
	game = shell.adapter.level
	await click(view.pause_button,8)
	await click(view.buttons.settings)
	if not modal(): return false
	await panel("surface_zero")
	await press(KEY_END)
	await panel("surface_full")
	await click(ui.buttons.apply,10)
	if not returned("pause"): return false
	check(not AudioServer.is_bus_mute(0) and shell.store.load_save().settings.master==1,"full")
	await press(KEY_ESCAPE)
	await move(Vector2i.UP,2)
	await tap(KEY_SPACE)
	var cell = game.mover.cell
	var pose = game.mover.orientation.key()
	check(game.mover.world==1,"inner")
	await press(KEY_ESCAPE)
	await shot("inner_pause")
	await click(view.buttons.settings)
	if not modal(): return false
	await press(KEY_LEFT)
	for i in 4: await press(KEY_TAB)
	focus("muted")
	await press(KEY_SPACE)
	await press(KEY_TAB)
	await press(KEY_TAB)
	focus("reduced_motion")
	await press(KEY_SPACE)
	await panel("inner_mute")
	await fail_write("inner_failed")
	check(not AudioServer.is_bus_mute(0),"inner rollback")
	await frames(50)
	await panel("inner_delayed")
	check(not ui.buttons.apply.disabled and not ui.buttons.cancel.disabled,"editable")
	await press(KEY_TAB,true)
	await press(KEY_TAB,true)
	await press(KEY_TAB,true)
	await press(KEY_TAB,true)
	await press(KEY_TAB,true)
	focus("muted")
	await press(KEY_TAB,true)
	await press(KEY_TAB,true)
	await press(KEY_TAB,true)
	await press(KEY_TAB,true)
	focus("master")
	await press(KEY_LEFT)
	await panel("inner_edit")
	await click(ui.buttons.apply,10)
	if not returned("pause"): return false
	await press(KEY_ESCAPE)
	check(game.mover.cell==cell and game.mover.world==1 and game.mover.orientation.key()==pose,"pose")
	await shot("resumed")
	await press(KEY_ESCAPE)
	await click(view.buttons.main,12)
	game = null
	await click(view.buttons.settings)
	if not modal(): return false
	await panel("main_saved")
	check(ui.buttons.reduced_motion.button_pressed and ui.sliders.master.value==98 and ui._sound_status.is_visible_in_tree(),"retry persisted")
	await click(ui.buttons.cancel)
	return view.screen=="main"

func restart() -> bool:
	check(shell.progress.completed==[L01] and shell.progress.recent==L02,"cold progress")
	check(shell.progress.settings.muted and AudioServer.is_bus_mute(0),"cold mute")
	await click(view.world_buttons[0],10)
	await click(view.buttons.settings)
	if not modal(): return false
	await panel("cold")
	check(ui.buttons.reduced_motion.button_pressed and ui.sliders.master.value==98 and host.options.reduced_motion,"cold values")
	var before := digest()
	for i in 4: await press(KEY_TAB)
	await press(KEY_SPACE)
	await panel("cold_unmute")
	await press(KEY_ESCAPE)
	check(digest()==before and AudioServer.is_bus_mute(0),"cold cancel")
	await click(view.buttons.continue,20)
	game=shell.adapter.level
	check(shell.current_id==L02 and game.mover.cell==game.content.spawn,"continue")
	await click(view.pause_button)
	await click(view.buttons.settings)
	if not modal(): return false
	await panel("continued")
	for i in 4: await press(KEY_TAB)
	await press(KEY_SPACE)
	await press(KEY_TAB)
	await press(KEY_TAB)
	await press(KEY_SPACE)
	await fail_write("cold_failed")
	check(AudioServer.is_bus_mute(0),"cold rollback")
	await press(KEY_ENTER,false,15)
	if not returned("pause"): return false
	await click(view.buttons.settings)
	if not modal(): return false
	await panel("cold_retry")
	check(not AudioServer.is_bus_mute(0) and not shell.store.load_save().settings.muted,"cold retry unmute")
	check(not ui.buttons.reduced_motion.button_pressed and not host.options.reduced_motion,"cold retry motion")
	await press(KEY_ESCAPE)
	await press(KEY_ESCAPE)
	return view.screen=="playing"
