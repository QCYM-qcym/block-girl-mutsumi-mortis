extends "res://tests/beta_sprint/mv37_ui07/controls.gd"

func run() -> void:
	var slot := "user://beta_sprint/mv50_qa08/"+stage+".json"
	var profile := out.get_base_dir()+"/profile/APPDATA/"
	if not out.begins_with("E:/godot/qa/mv50-qa08-") or stage!=out.get_file() \
			or not OS.get_user_data_dir().replace("\\","/").begins_with(profile) \
			or OS.get_cmdline_user_args()!=PackedStringArray(["--shell-save="+slot]) \
			or FileAccess.file_exists(slot):
		quit(2)
		return
	var size := Vector2i(960,720) if stage.begins_with("960x720_") else Vector2i(900,700)
	var mode := stage.get_slice("_",1)
	section = stage
	change_scene_to_file("res://game/shell/game_feel_shell.tscn")
	await scene_changed
	shell = current_scene
	view = shell.view
	host = shell.game_feel
	ui = host.ui
	await frames(10)
	root.size = size
	await frames(9)
	check(root.size==size and shell.store.path==slot and view.buttons.continue.disabled,"fresh viewport and slot")
	view.action_requested.connect(func(action,id): actions.append(action+":"+id))
	focus("new")
	await click(view.buttons.new,14)
	check(view.screen=="playing" and shell.current_id==L01,"new L01")
	game = shell.adapter.level
	var spawn: Vector2i = game.mover.cell
	await move(Vector2i.UP)
	var moved: Vector2i = game.mover.cell
	check(spawn!=moved,"progress at risk")
	await shot("moved")
	await press(KEY_ESCAPE)
	focus("resume")
	await click(view.buttons.settings)
	if not modal():
		quit(2)
		return
	var before := FileAccess.get_sha256(slot)
	var db := AudioServer.get_bus_volume_db(0)
	await press(KEY_LEFT)
	check(ui.sliders.master.value<100,"preview adjustment")
	var source: Rect2 = ui.buttons.cancel.get_global_rect()
	var point := source.get_center()
	if size.x==960: point.y -= 10
	check(source.has_point(point),"inside Cancel")
	await motion(point)
	await shot("settings")
	await left(point,true)
	var release := Time.get_ticks_msec()
	await left(point,false)
	await frames(3)
	if not returned("pause"):
		quit(2)
		return
	check(not before.is_empty() and before==FileAccess.get_sha256(slot)
		and is_equal_approx(db,AudioServer.get_bus_volume_db(0)),"cancel restores file and volume")
	var target: Rect2 = view.buttons.main.get_global_rect()
	await RenderingServer.frame_post_draw
	var back := root.get_texture().get_image()
	mark("back.png")
	var index := trace.size()-1
	var elapsed := 0
	if mode=="pair":
		# No motion and no double_click flag. Avoid PNG compression in the timed gap.
		while Time.get_ticks_msec()-release<120: await process_frame
		elapsed = Time.get_ticks_msec()-release
		check(elapsed<=350,"timing within probe window")
		await left(point,true,false)
		await left(point,false)
	elif mode=="mouse":
		await click(view.buttons.main)
	else:
		await press(KEY_DOWN)
		focus("select")
		await press(KEY_DOWN)
		focus("main")
		await press(KEY_ENTER)
	await frames(7)
	var path := out.path_join("back.png")
	check(back.get_size()==size and back.save_png(path)==OK,"returned pause frame")
	shots.append({"name":"back.png","size":str(back.get_size()),"sha256":FileAccess.get_sha256(path),"trace":index})
	var result: String = view.screen
	var main_count := actions.count("main:")
	observed = {"source":str(source),"point":str(point),"main":str(target),"inside_main":target.has_point(point),
		"release_to_press_ms":elapsed,"after_second":result,"spawn":str(spawn),"moved":str(moved),"mode":mode}
	if mode=="pair":
		check(result=="pause" and main_count==0,"ordinary repeat after Cancel must stay paused")
	else:
		check(result=="main" and main_count==1,"deliberate return to main")
	if result=="main":
		game = null
		check(not view.buttons.continue.disabled,"Continue enabled")
		await click(view.buttons.continue,14)
		check(view.screen=="playing" and shell.current_id==L01 and shell.adapter.level.mover.cell==spawn,"Continue at spawn")
	elif result=="pause":
		await press(KEY_ESCAPE)
		check(view.screen=="playing" and game.mover.cell==moved,"Resume retains move")
	if view.screen=="playing":
		observed.final_cell = str(shell.adapter.level.mover.cell)
	await shot("outcome")
	var report := {"stage":stage,"checks":checks,"failures":failures,"actions":actions,"trace":trace,
		"shots":shots,"observed":observed,"save_before":before,"save_after":FileAccess.get_sha256(slot)}
	var file := FileAccess.open(out.path_join("report.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t"))
	file.close()
	game = null
	shell.call_deferred("request_quit")
