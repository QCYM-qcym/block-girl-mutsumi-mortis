extends "res://tests/beta_sprint/mv37_ui07/controls.gd"
## Reuse the native keyboard, mouse and trace helpers, with a dedicated test slot.
const SLOT := "user://beta_sprint/mv39_ui07/rows.json"
const SIZES := [Vector2i(960,720),Vector2i(1280,720),Vector2i(1920,1080),Vector2i(1280,900)]
var layout: Dictionary = {}
var active: Dictionary = {}

func run() -> void:
	out = OS.get_environment("MV39_OUT")
	var sandbox := OS.get_environment("APPDATA").replace("\\","/")
	var scene := str(ProjectSettings.get_setting("application/run/main_scene"))
	check(out.begins_with("E:/godot/qa/mv39-ui07-") and sandbox==out.get_base_dir().path_join("profile/APPDATA")
		and OS.get_user_data_dir().replace("\\","/").begins_with(sandbox+"/"),"temporary user profile")
	check(OS.get_cmdline_user_args()==PackedStringArray(["--shell-save="+SLOT]) and not FileAccess.file_exists(SLOT),"empty dedicated slot")
	check(DisplayServer.get_name()=="Windows" and RenderingServer.get_current_rendering_method()=="forward_plus","Windows Forward+")
	check(scene=="res://game/shell/game_feel_shell.tscn","official entry")
	if not failures.is_empty():
		quit(2)
		return
	change_scene_to_file(scene)
	await scene_changed
	shell = current_scene
	view = shell.view
	host = shell.game_feel
	ui = host.ui
	check(shell.store.path==SLOT and shell.store.last_error.is_empty(),"private save")
	view.action_requested.connect(func(action,id): actions.append(action+":"+id))
	await frames(12)
	var finished := await inspect()
	var info := {"checks":checks,"failures":failures,"finished":finished,"pid":OS.get_process_id(),
		"shots":shots,"trace":trace,"actions":actions,"layout":layout,"active":active,"save":ProjectSettings.globalize_path(SLOT),
		"end_sha":FileAccess.get_sha256(SLOT) if FileAccess.file_exists(SLOT) else "",
		"engine":Engine.get_version_info(),"gpu":RenderingServer.get_video_adapter_name()}
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(info,"\t"))
	print("MV39 rows ",checks," checks ",failures," finished=",finished)
	shell.call_deferred("request_quit")

func metrics() -> Dictionary:
	var result := {}
	for id in view.buttons:
		var row = view.buttons[id]
		result[id] = [str(row.get_global_rect()),str(row._title.get_global_rect()),row._title.text,
			str(row._detail.get_global_rect()),row._detail.text,row.tooltip_text,row.glyph.resource_path,
			row.disabled,row.focus_mode,row.mouse_filter,row.has_focus()]
	result["order"] = view.focus_order.map(name_of)
	result["toolbar"] = str(view._toolbar.get_global_rect())
	result["lab"] = str(host.lab_entry.get_global_rect())
	return result

func capture(label: String) -> void:
	await frames(11)
	layout[label] = metrics()
	var regions := {}
	if view.screen=="main" and not shell.settings_open:
		for key in view.buttons:
			var row = view.buttons[key]
			if not row.disabled and (row.has_focus() or row.is_hovered()):
				var box: Rect2 = row.get_global_rect()
				regions[key] = [floori(box.position.x),floori(box.position.y),ceili(box.end.x),ceili(box.end.y)]
	check(regions.is_empty()==label.begins_with("unchanged_"),"active row coverage "+label)
	active[label+".png"] = regions
	await shot(label)

func inspect() -> bool:
	for size in SIZES:
		root.size = size
		await frames(8)
		for world in [0,1]:
			section = ("surface_" if world==0 else "inner_")+"%dx%d" % [size.x,size.y]
			await click(view.world_buttons[world])
			await motion(Vector2(size.x-40,60))
			check(view._world_layer==world and root.size==size,section+" native presentation")
			await capture("unchanged_idle_"+section)
			# Reverse navigation starts on the world selector and ends at New.
			for step in range(4+world): await press(KEY_TAB,true)
			focus("new")
			check(view.buttons.continue.disabled and view.buttons.continue not in view.focus_order,section+" locked continue")
			await capture(section)
			var start: Rect2 = view.buttons.select.get_global_rect()
			await motion(start.get_center())
			focus("new")
			check(view.buttons.select.is_hovered(),section+" hover independent of focus")
			await capture("hover_"+section)
			await press(KEY_DOWN)
			focus("select")
			await motion(Vector2(size.x-40,60))
			await capture("keys_"+section)
			# A held pointer moves the ink, never the native hit target.
			await motion(start.get_center())
			await left(start.get_center(),true)
			await frames(7)
			check(view.buttons.select._press_amount>0 and view.buttons.select.get_global_rect()==start,section+" press target")
			await left(start.get_center(),false)
			await frames()
			if view.screen!="select": return false
			focus("level:mutsumi_l01")
			if size.x==960: await capture("unchanged_select_"+section)
			await press(KEY_ESCAPE)
			focus("new")
			await click(view.buttons.settings)
			if not modal(): return false
			if size.x==960: await capture("unchanged_settings_"+section)
			await press(KEY_ESCAPE)
			if not returned("main"): return false
			await press(KEY_DOWN)
			focus("quit")
			check(not shell._quit_requested,section+" focus only")
	section = "with progress"
	root.size = Vector2i(960,720)
	await frames(6)
	await click(view.buttons.new)
	if view.screen!="playing": return false
	await press(KEY_ESCAPE)
	if view.screen!="pause": return false
	focus("resume")
	await capture("unchanged_pause")
	await click(view.buttons.main)
	if view.screen!="main": return false
	await press(KEY_ENTER)
	if view.screen!="confirm_new": return false
	focus("cancel_new")
	await capture("unchanged_confirm")
	await press(KEY_ESCAPE)
	await press(KEY_DOWN)
	focus("continue")
	check(view._world_layer==0,"L01 returns to surface")
	await capture("continue_surface")
	await click(view.buttons.settings)
	if not modal(): return false
	for i in 6: await press(KEY_TAB)
	focus("reduced_motion")
	await press(KEY_SPACE)
	await press(KEY_TAB)
	focus("contrast")
	await press(KEY_SPACE)
	await click(ui.buttons.apply)
	if not returned("main"): return false
	check(host.options.reduced_motion and host.options.contrast,"saved reduced motion and contrast")
	for world in [0,1]:
		section = "reduced_"+str(world)
		await click(view.world_buttons[world])
		await motion(Vector2(800,60))
		for step in range(3+world): await press(KEY_TAB,true)
		focus("select")
		var row = view.buttons.select
		check(row.reduced_motion and row.bracket_visible and row._focus_amount==1.0,"immediate keyboard focus")
		await capture(section)
		await motion(row.get_global_rect().get_center())
		await left(row.get_global_rect().get_center(),true)
		await frames(7)
		check(row._press_amount==0 and (not row._focus_tween or not row._focus_tween.is_running())
			and (not row._press_tween or not row._press_tween.is_running()),"no reduced motion tween")
		await left(row.get_global_rect().get_center(),false)
		await frames()
		if view.screen!="select": return false
		await press(KEY_ESCAPE)
		focus("new")
	return not shell._quit_requested and shell.progress.completed.is_empty()
