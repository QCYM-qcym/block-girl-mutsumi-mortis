extends "res://tests/beta_sprint/mv37_ui07/controls.gd"

func run() -> void:
	if not out.begins_with("E:/godot/qa/mv67-inter001-") or not OS.get_user_data_dir().replace("\\","/").begins_with(out+"/APPDATA/"):
		quit(2)
		return
	change_scene_to_file("res://game/shell/game_feel_shell.tscn")
	await scene_changed
	shell = current_scene
	view = shell.view
	host = shell.game_feel
	ui = host.ui
	root.size = Vector2i(900,700)
	await frames(12)
	var actor = view.backdrop
	var bar = view._toolbar
	var hits := [0,0]
	bar.get_child(2).pressed.connect(func(): hits[0] += 1)
	bar.get_child(3).pressed.connect(func(): hits[1] += 1)
	await click(bar.get_child(2),12)
	check(actor._angles.x > 0.05,"short turn")
	await shot("turn")
	for i in [3,2,3,2,3,3]: await click(bar.get_child(i),0)
	await frames(12)
	check(hits==[3,4] and actor._angles.y>0.04,"seven taps")
	await shot("rapid")
	await click(view.world_buttons[1])
	check(actor._layer==1 and actor._angles==Vector2.ZERO,"switch clears")
	await click(bar.get_child(3),14)
	await click(view.buttons.new,20)
	check(view.screen=="playing" and not actor.is_processing() and actor._hold==0,"left menu")
	await press(KEY_ESCAPE)
	await click(view.buttons.main,12)
	check(view.screen=="main" and actor.is_processing() and actor._angles==Vector2.ZERO,"reentered")
	await click(view.buttons.settings)
	ui.buttons.reduced_motion.button_pressed = true
	await click(ui.buttons.apply,12)
	var pose = actor._character.transform
	await click(bar.get_child(2),12)
	await click(bar.get_child(3),12)
	check(actor._reduced and actor._character.transform==pose,"quiet")
	await shot("quiet")
	FileAccess.open(out+"/pointer.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"hits":hits,"shots":shots}))
	shell.call_deferred("request_quit")
