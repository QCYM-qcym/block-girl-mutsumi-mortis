extends "res://tests/beta_sprint/mv83_qa08/probe.gd"
## Isolated MV83 stage with keyboard/scroll-thumb handoff.
const PRIVATE := "user://mv84_qa08/menu.json"

func run() -> void:
	if not out.begins_with("E:/godot/qa/mv84-qa08-") or stage!="menu" \
			or not OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/") \
			or OS.get_cmdline_user_args()!=PackedStringArray(["--shell-save="+PRIVATE]) or FileAccess.file_exists(PRIVATE):
		quit(2)
		return
	change_scene_to_file("res://game/shell/game_feel_shell.tscn")
	await scene_changed
	shell=current_scene
	view=shell.view
	host=shell.game_feel
	ui=host.ui
	await frames(12)
	check(shell.store.path==PRIVATE,"private save")
	await mixed("main")
	await click(view.buttons.new,20)
	game=shell.adapter.level
	await move(Vector2i.UP,3)
	await tap(KEY_SPACE)
	await click(view.pause_button,14)
	await mixed("pause")
	await press(KEY_ESCAPE,false,12)
	check(view.screen=="playing" and game.mover.world==1,"resumed")
	var hashes := {}
	for frame in shots: hashes[frame.name.get_basename()]=frame.sha256
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({
		"frames":hashes,"checks":checks,"failures":failures,"trace":trace,"observed":observed},"\t"))
	game=null
	shell.call_deferred("request_quit")


func record(tag: String) -> void:
	var id := section+"_"+tag
	var sc: ScrollContainer = ui.settings_scroll
	var owner := root.gui_get_focus_owner()
	observed[id]={"scroll":sc.scroll_vertical,"max":sc.get_v_scroll_bar().max_value,
		"clip":str(sc.get_global_rect()),"focus":name_of(owner),"rect":str(owner.get_global_rect()) if owner else "",
		"master":ui.sliders.master.value,"hints":host.extra_controls.input_hints.button_pressed}
	await shot(id)

func mixed(page: String) -> void:
	section=page
	await fit(Vector2i(960,720))
	var saved = shell.progress.settings.duplicate(true)
	await click(view.buttons.settings,12)
	if not modal(): return
	var sc: ScrollContainer = ui.settings_scroll
	var bar := sc.get_v_scroll_bar()
	var master: float = ui.sliders.master.value
	# MV83 repro, then deliberate wheel scroll without changing focus.
	await fit(Vector2i(900,1200))
	for i in 8: await press(KEY_TAB)
	focus("input_hints")
	await fit(Vector2i(960,720))
	focus("input_hints")
	await record("fixed")
	for i in 8: await press(KEY_TAB,true)
	focus("master")
	await wheel()
	await record("wheel")
	var at_bottom := sc.scroll_vertical
	await frames(40)
	check(sc.scroll_vertical==at_bottom and at_bottom>0,page+" wheel stable")
	await press(KEY_LEFT,false,8)
	focus("master")
	check(ui.sliders.master.value==master,page+" no hidden volume edit")
	await record("reveal")
	# Grab the real thumb, move down, then resize with the button held.
	var start := bar.get_global_rect().get_center()
	start.y=bar.global_position.y+30
	await motion(start)
	await left(start,true)
	for y in [30,70,120]: await motion(start+Vector2(0,y),true)
	await frames(4)
	await record("drag")
	check(sc.scroll_vertical>100,page+" dragged")
	root.size=Vector2i(900,800)
	await frames(12)
	await record("held")
	for y in [85,125,170]: await motion(start+Vector2(0,y),true)
	await frames(4)
	await record("redrag")
	for h in [780,760,800]:
		root.size=Vector2i(900,h)
		await frames(8)
		await record("held"+str(h))
		await motion(start+Vector2(0,168 if h!=760 else 170),true)
		await frames(5)
		await record("move"+str(h))
	# Check for another jump after the final release.
	var drag := sc.scroll_vertical
	await left(start+Vector2(0,168),false)
	await frames(36)
	await record("released")
	for h in [780,760,800]:
		check(observed[section+"_held"+str(h)].scroll>0,page+" held scroll reset "+str(h))
	check(sc.scroll_vertical==drag and drag>100,page+" release stable")
	check(ui.sliders.master.value==master,page+" drag preserves volume")
	if not sc.get_global_rect().intersects(ui.sliders.master.get_global_rect()):
		await press(KEY_LEFT,false,6)
		check(ui.sliders.master.value==master,page+" drag reveal only")
		focus("master")
	await record("keyboard")
	# Switch from wheel to pointer, then shrink again during tab traversal.
	await wheel()
	var control: CheckButton = host.extra_controls.input_hints
	check(sc.get_global_rect().encloses(control.get_global_rect()),page+" pointer target")
	var original := control.button_pressed
	await click(control,8)
	focus("input_hints")
	check(control.button_pressed!=original,page+" pointer toggle")
	await press(KEY_SPACE,false,6)
	check(control.button_pressed==original,page+" keyboard undo")
	await fit(Vector2i(900,1080))
	root.size=Vector2i(960,720)
	await press(KEY_TAB,true,14)
	focus("contrast")
	await record("changed")
	await frames(36)
	focus("contrast")
	await record("settled")
	await press(KEY_ESCAPE,false,12)
	returned(page)
	check(shell.progress.settings==saved,page+" unchanged")
