extends "res://tests/beta_sprint/mv44_qa08/probe.gd"

func run() -> void:
	slot = "user://beta_sprint/mv46_qa08/main.json"
	var scene := str(ProjectSettings.get_setting("application/run/main_scene"))
	check(out.begins_with("E:/godot/qa/mv46-qa08-") and out.get_file()==stage,"stage")
	check(OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/"),"profile")
	check(OS.get_cmdline_user_args()==PackedStringArray(["--shell-save="+slot]),"slot")
	check(FileAccess.file_exists(slot)==(stage!="earn"),"isolated sequence")
	check(scene=="res://game/shell/game_feel_shell.tscn","scene")
	if not failures.is_empty():
		quit(2)
		return
	var before := digest()
	change_scene_to_file(scene)
	await scene_changed
	shell = current_scene
	view = shell.view
	host = shell.game_feel
	ui = host.ui
	view.action_requested.connect(func(action,id): actions.append(action+":"+id))
	shell.adapter.completed.connect(func(): goal_ids.append(shell.current_id))
	root.size = SMALL
	await frames(10)
	var loaded: Dictionary = shell.progress.duplicate(true)
	check(shell.save_path==slot and shell.store.path==slot,"dedicated slot")
	focus("new")
	section = stage
	if stage=="earn":
		await earn()
	elif earned():
		if stage=="cold":
			await shot("cold")
		elif stage.get_slice("_",0) in ["apply","cancel"]:
			await settings_probe()
		else:
			await followup()
	else:
		check(false,"earned slot missing")
	check(earned(),"L01 and L02 retained")
	observed.quit_requested = shell._quit_requested
	var report := {"checks":checks,"failures":failures,"shots":shots,"trace":trace,"stage":stage,"actions":actions,
		"loaded":loaded,"progress":shell.progress,"disk":shell.store.load_save(),"goals":goal_ids,"observed":observed,
		"before":before,"after":digest(),"engine":Engine.get_version_info()}
	var file := FileAccess.open(out.path_join("report.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t"))
	file.close()
	game = null
	if not shell._quit_requested: shell.call_deferred("request_quit")

func followup() -> void:
	var mode := stage.get_slice("_",0)
	var kind := stage.get_slice("_",1)
	var prior: float = shell.progress.settings.master
	check(root.size==SMALL,"actual 900x700")
	var target: Rect2 = view.buttons.quit.get_global_rect()
	await click(view.buttons.settings)
	if not modal(): return
	await press(KEY_LEFT)
	var source: Rect2 = ui.buttons[kind].get_global_rect()
	var point := source.intersection(target).get_center()
	check(source.has_point(point) and target.has_point(point),"footer overlaps quit")
	await motion(point)
	await shot("footer")
	var first := Time.get_ticks_msec()
	await left(point,true)
	var delay_ms := 650 if mode=="hold" else 220 if mode=="short" else 35
	while Time.get_ticks_msec()-first<delay_ms: await process_frame
	var release := Time.get_ticks_msec()
	check(shell.settings_open,"no transition during hold")
	await left(point,false)
	await frames(2)
	check(not shell._quit_requested and not shell.settings_open and view.screen=="main","release returns")
	focus("settings")
	var saved: float = shell.store.load_save().settings.master
	check(saved<prior if kind=="apply" else is_equal_approx(saved,prior),"disk setting")
	if mode=="keyboard":
		await press(KEY_DOWN)
		focus("quit")
	var dest := root.get_texture().get_image()
	var second := point
	if mode=="mouse":
		second = Vector2(target.position.x+10,target.get_center().y)
		await motion(second)
	elif mode=="short":
		second.x += 8
		await motion(second)
	while Time.get_ticks_msec()-release<140: await process_frame
	var at := Time.get_ticks_msec()
	if mode=="keyboard":
		await key(KEY_ENTER,true)
		await key(KEY_ENTER,false)
	else:
		await left(second,true)
		await left(second,false)
	await frames(2)
	var path := out.path_join("returned.png")
	check(dest.get_size()==root.size and dest.save_png(path)==OK,"native returned page")
	shots.append({"name":"returned.png","size":str(dest.get_size()),"sha256":FileAccess.get_sha256(path)})
	observed.merge({"hold_ms":release-first,"after_release_ms":at-release,"between_ms":at-first,
		"point":str(point),"second":str(second),"source":str(source),"target":str(target),"before":prior,"saved":saved})
	if mode in ["keyboard","mouse"]:
		check(shell._quit_requested and actions.count("quit:")==1,"intentional quit available")
	else:
		check(not shell._quit_requested and "quit:" not in actions,"repeat shortly after release must not quit")
