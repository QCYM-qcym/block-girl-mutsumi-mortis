extends "res://tests/beta_sprint/mv84_qa08/probe.gd"
## Isolated MV83 stage with keyboard/scroll-thumb handoff.
const TEST_SLOT := "user://mv85_qa08/menu.json"

func run() -> void:
	if not out.begins_with("E:/godot/qa/mv85-qa08-") or stage!="menu" \
			or not OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/") \
			or OS.get_cmdline_user_args()!=PackedStringArray(["--shell-save="+TEST_SLOT]) or FileAccess.file_exists(TEST_SLOT):
		quit(2)
		return
	change_scene_to_file("res://game/shell/game_feel_shell.tscn")
	await scene_changed
	shell=current_scene
	view=shell.view
	host=shell.game_feel
	ui=host.ui
	await frames(12)
	check(shell.store.path==TEST_SLOT,"private save")
	await mixed("main")
	await interruptions("main")
	await click(view.buttons.new,20)
	game=shell.adapter.level
	await move(Vector2i.UP,3)
	await tap(KEY_SPACE)
	await click(view.pause_button,14)
	await mixed("pause")
	await interruptions("pause")
	await press(KEY_ESCAPE,false,12)
	check(view.screen=="playing" and game.mover.world==1,"resumed")
	var hashes := {}
	for frame in shots: hashes[frame.name.get_basename()]=frame.sha256
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({
		"frames":hashes,"checks":checks,"failures":failures,"trace":trace,"observed":observed},"\t"))
	game=null
	shell.call_deferred("request_quit")


func interruptions(page: String) -> void:
	var saved = shell.progress.settings.duplicate(true)
	for mode in ["loss","close"]:
		section=page+"_"+mode
		await fit(Vector2i(960,720))
		await click(view.buttons.settings,12)
		if not modal(): return
		var sc: ScrollContainer = ui.settings_scroll
		var bar := sc.get_v_scroll_bar()
		var start := bar.get_global_rect().get_center()
		start.y=bar.global_position.y+30
		await motion(start)
		await left(start,true)
		for y in [30,70,120]: await motion(start+Vector2(0,y),true)
		await frames(4)
		await record("before")
		check(sc.scroll_vertical>100 and ui._scroll_pressed,section+" active drag")
		if mode=="loss":
			# Simulate only the Window signals. No OS focus change or mouse-up.
			root.focus_exited.emit()
			await frames(3)
			check(not ui._scroll_pressed,section+" loss cleared drag guard")
			root.focus_entered.emit()
			await fit(Vector2i(900,780))
			focus("master")
			await record("restored")
			await left(start+Vector2(0,120),false)
			await press(KEY_ESCAPE,false,12)
		else:
			await press(KEY_ESCAPE,false,12)
			check(not ui._scroll_pressed,section+" close cleared drag guard")
			await left(start+Vector2(0,120),false)
			await frames(10)
		if not returned(page): return
		await press(KEY_ENTER,false,15)
		if not modal(): return
		await record("reopened")
		for i in 8: await press(KEY_TAB)
		await fit(Vector2i(900,700))
		focus("input_hints")
		await record("last")
		await press(KEY_ESCAPE,false,12)
		returned(page)
		check(shell.progress.settings==saved,section+" unchanged")
