extends "res://tests/beta_sprint/mv43_qa08/probe.gd"

const SMALL := Vector2i(900,700)
const LARGE := Vector2i(1920,1080)

func run() -> void:
	slot = "user://beta_sprint/mv44_qa08/main.json"
	var scene := str(ProjectSettings.get_setting("application/run/main_scene"))
	check(out.begins_with("E:/godot/qa/mv44-qa08-") and out.get_file()==stage,"stage")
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
		if stage=="resize":
			await resize_probe()
			check(digest()==before and earned(),"all restart input preserves earned slot")
		elif stage=="cold":
			await shot("cold")
		else:
			await settings_probe()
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
	shell.call_deferred("request_quit")

func resize_window(size: Vector2i) -> void:
	root.size = size
	await frames(7)
	check(root.size==size,"actual viewport "+str(size))

func resize_probe() -> void:
	for pair in [[SMALL,SMALL],[SMALL,LARGE],[LARGE,SMALL],[Vector2i(960,720),SMALL]]:
		if view.screen!="main": return
		await resize_window(pair[0])
		section = str(pair[0].x)+"_to_"+str(pair[1].x)
		var source: Rect2 = view.buttons.new.get_global_rect()
		var point := Vector2(165,288) if pair[0].x==960 else Vector2(source.get_center().x,source.end.y-2)
		await click_at(point)
		focus("cancel_new")
		await resize_window(pair[1])
		focus("cancel_new")
		var target: Rect2 = view.buttons.confirm_new.get_global_rect()
		var current: Rect2 = view.buttons.cancel_new.get_global_rect()
		check(not target.intersects(source),section+" no collision with old Start")
		await shot(section)
		await press(KEY_ESCAPE)
		focus("new")
		check(view.screen=="main" and earned(),"Esc restores")
		await resize_window(pair[0])
		await click_at(point)
		if pair[0]!=pair[1]: await resize_window(pair[1])
		var at := source.intersection(target).get_center() if target.intersects(source) else point
		await click_at(at)
		observed[section] = {"source":str(source),"confirm":str(target),"keep":str(current),"first":str(point),
			"second":str(at),"screen":view.screen,"focus":name_of(root.gui_get_focus_owner())}
		check("confirm_new:" not in actions and earned(),"old click harmless")
		if view.screen=="confirm_new": await press(KEY_ESCAPE)
	await resize_window(SMALL)
	if view.screen!="main": return
	section = "mixed"
	await key(KEY_ENTER,true)
	await frames(24)
	for i in 30:
		var event := InputEventKey.new()
		event.keycode = KEY_ENTER
		event.physical_keycode = KEY_ENTER
		event.pressed = true
		event.echo = true
		Input.parse_input_event(event)
		await frames(2)
	await key(KEY_ENTER,false)
	await frames()
	focus("cancel_new")
	await press(KEY_TAB)
	focus("confirm_new")
	await click_at(Vector2(165,288))
	check(earned() and view.screen=="main","old point cancels despite keyboard focus")
	if view.screen!="main": return
	focus("new")
	await click(view.buttons.new)
	focus("cancel_new")
	await press(KEY_ENTER)
	focus("new")
	check(earned() and "confirm_new:" not in actions,"mouse then Enter")
	await shot("mixed_back")

func settings_probe() -> void:
	var kind := stage.get_slice("_",0)
	var width := int(stage.get_slice("_",1))
	await resize_window(Vector2i(width,700 if width==900 else 1080 if width==1920 else 720))
	var prior: float = shell.progress.settings.master
	var quit_rect: Rect2 = view.buttons.quit.get_global_rect()
	await click(view.buttons.settings)
	if not modal(): return
	await press(KEY_LEFT)
	var source: Rect2 = ui.buttons[kind].get_global_rect()
	var overlap := source.intersection(quit_rect)
	var point := overlap.get_center() if overlap.has_area() else source.get_center()
	await motion(point)
	await shot("source")
	var start := Time.get_ticks_msec()
	await left(point,true)
	await left(point,false)
	await frames(3)
	check(view.screen=="main" and not shell.settings_open and not shell._quit_requested,"first click returns")
	focus("settings")
	var actual: Rect2 = view.buttons.quit.get_global_rect()
	var dest := root.get_texture().get_image()
	check(actual==quit_rect,"same quit geometry")
	var saved: float = shell.store.load_save().settings.master
	check(saved<prior if kind=="apply" else is_equal_approx(saved,prior),"save semantics")
	while Time.get_ticks_msec()-start<133: await process_frame
	var elapsed := Time.get_ticks_msec()-start
	await left(point,true)
	await left(point,false)
	await frames(2)
	observed[stage] = {"source":str(source),"target":str(actual),"at":str(point),"interval_ms":elapsed,
		"overlap":str(overlap),"before":prior,"saved":saved,"double":false}
	var path := out.path_join("returned.png")
	check(dest.get_size()==root.size and dest.save_png(path)==OK,"returned frame")
	shots.append({"name":"returned.png","size":str(dest.get_size()),"sha256":FileAccess.get_sha256(path)})
	check(not shell._quit_requested and "quit:" not in actions,"second ordinary click must not quit")
