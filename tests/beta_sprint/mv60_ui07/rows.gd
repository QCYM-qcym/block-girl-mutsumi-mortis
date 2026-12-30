extends "res://tests/beta_sprint/mv37_ui07/controls.gd"
## Reuse the native keyboard, mouse and trace helpers, with a dedicated test slot.
const SLOT := "user://beta_sprint/mv60_ui07/rows.json"
const SIZES := [Vector2i(960,720),Vector2i(1280,720),Vector2i(1920,1080),Vector2i(900,700)]
var layout: Dictionary = {}
var active: Dictionary = {}

func run() -> void:
	out = OS.get_environment("MV60_OUT")
	var sandbox := OS.get_environment("APPDATA").replace("\\","/")
	var scene := str(ProjectSettings.get_setting("application/run/main_scene"))
	check(out.begins_with("E:/godot/qa/mv60-ui07-") and sandbox==out.get_base_dir().path_join("profile/APPDATA")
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
	game = null
	var info := {"checks":checks,"failures":failures,"finished":finished,"pid":OS.get_process_id(),
		"shots":shots,"trace":trace,"actions":actions,"layout":layout,"active":active,"save":ProjectSettings.globalize_path(SLOT),
		"end_sha":FileAccess.get_sha256(SLOT) if FileAccess.file_exists(SLOT) else "",
		"engine":Engine.get_version_info(),"gpu":RenderingServer.get_video_adapter_name()}
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(info,"\t"))
	print("MV60 rows ",checks," checks ",failures," finished=",finished)
	shell.call_deferred("request_quit")

func metrics() -> Dictionary:
	var result := {}
	for id in view.buttons:
		var row = view.buttons[id]
		result[id] = [str(row.get_global_rect()),str(row._title.get_global_rect()),row._title.text,
			str(row._detail.get_global_rect()),row._detail.text,row.tooltip_text,row.glyph.resource_path,
			row.disabled,row.focus_mode,row.mouse_filter,row.has_focus(),row.size.y]
	result["order"] = view.focus_order.map(name_of)
	result["toolbar"] = str(view._toolbar.get_global_rect())
	result["lab"] = str(host.lab_entry.get_global_rect())
	return result

func capture(label: String) -> void:
	await frames(10)
	layout[label] = metrics()
	var regions := {}
	for key in view.buttons:
		var row = view.buttons[key]
		if shell.settings_open or not (view.screen=="main" or row.catalog_row): continue
		var box: Rect2 = row.get_global_rect()
		for text in [row._title,row._detail,row._number]:
			if not text.visible: continue
			var font: Font = text.get_theme_font("font")
			var pixels: int = text.get_theme_font_size("font_size")
			check(font.get_string_size(text.text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x<=text.size.x+1
				and font.get_height(pixels)<=text.size.y+1 and box.grow(1).encloses(text.get_global_rect()),
				label+" caption fits "+key+" "+text.text)
		if row.catalog_row:
			check(row.disabled==(row not in view.focus_order) and row.completed==(key.trim_prefix("level:") in shell.progress.completed)
				and row.recent==(key=="level:"+str(shell.progress.recent)),label+" actual progress "+key)
			box = box.intersection(view._select_scroll.get_global_rect())
		if box.has_area():
			# Include the existing one-pixel catalogue separator drawn at y = height.
			regions[key] = [floori(box.position.x),floori(box.position.y),ceili(box.end.x),ceili(box.end.y)+int(row.catalog_row)]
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
			check(view._world_layer==world and root.size==size,section+" native viewport")
			for step in range(4+world): await press(KEY_TAB,true)
			focus("new")
			check(view.buttons.continue.disabled and view.buttons.continue not in view.focus_order,"locked Continue")
			await capture(section)
			var target: Rect2 = view.buttons.select.get_global_rect()
			await motion(target.get_center())
			focus("new")
			check(view.buttons.select.is_hovered(),"simultaneous mouse and keyboard")
			if size.x==960:
				await capture("hover_"+section)
				check_hover(view.buttons.select,1.0)
			await press(KEY_DOWN,false,0)
			focus("select")
			check(view.buttons.select._focus_amount>0 and view.buttons.select._focus_amount<1,"focus fades in")
			await motion(Vector2(size.x-40,60))
			if size.x==960:
				await capture("keys_"+section)
				check_hover(view.buttons.select,0.0)
			await motion(target.get_center())
			await left(target.get_center(),true)
			await frames(7)
			check(view.buttons.select._press_amount>0 and view.buttons.select.get_global_rect()==target,"fixed hit target")
			await left(target.get_center(),false)
			await frames()
			if view.screen!="select": return false
			focus(FIRST)
			await motion(Vector2(size.x-40,60))
			await capture("catalog_"+section)
			await click(view.buttons["level:mutsumi_l02"])
			check(view.screen=="select" and view.buttons["level:mutsumi_l02"].disabled,"locked level ignored")
			await press(KEY_ESCAPE)
			focus("new")
	section = "earned"
	root.size = Vector2i(960,720)
	await frames(6)
	await click(view.buttons.new)
	if view.screen!="playing" or shell.current_id!=L01: return false
	game = shell.adapter.level
	await route_l01("normal")
	await frames()
	check(shell.progress.completed==[L01],"earned L01")
	if view.screen!="complete": return false
	await capture("complete")
	await click(view.buttons.select)
	if view.screen!="select": return false
	focus(FIRST)
	var second := "level:mutsumi_l02"
	for size in SIZES:
		root.size = size
		await frames(6)
		for world in [0,1]:
			section = ("surface_" if world==0 else "inner_")+"%dx%d" % [size.x,size.y]
			await click(view.world_buttons[world])
			await motion(Vector2(size.x-40,60))
			for step in range(4+world): await press(KEY_TAB,true)
			focus(FIRST)
			check(view.buttons[FIRST].recent and view.buttons[FIRST].completed,"recent and completed")
			await capture("earned_"+section)
			await press(KEY_DOWN)
			focus(second)
			if size.x==960:
				await motion(view.buttons[FIRST].get_global_rect().get_center())
				await capture("next_"+section)
				focus(second)
				check_hover(view.buttons[FIRST],1.0)
				await motion(Vector2(size.x-40,60))
				await press(KEY_TAB)
				focus("main")
				await capture("chapter_two_"+section)
				await press(KEY_TAB,true)
				focus(second)
	await press(KEY_ENTER)
	if view.screen!="playing" or shell.current_id!="mutsumi_l02": return false
	await press(KEY_ESCAPE)
	focus("resume")
	await capture("pause")
	await click(view.buttons.select)
	if view.screen!="select": return false
	focus(second)
	check(view.buttons[FIRST].completed and not view.buttons[FIRST].recent and view.buttons[second].recent
		and not view.buttons[second].completed,"recent and completed independent")
	await capture("in_progress")
	await press(KEY_ESCAPE)
	focus("new")
	await press(KEY_DOWN)
	focus("continue")
	await capture("continue")
	await click(view.buttons.settings)
	if not modal(): return false
	await capture("settings")
	for step in 6: await press(KEY_TAB)
	focus("reduced_motion")
	await press(KEY_SPACE)
	await press(KEY_TAB)
	focus("contrast")
	await press(KEY_SPACE)
	await click(ui.buttons.apply)
	if not returned("main"): return false
	check(host.options.reduced_motion and host.options.contrast,"applied both settings")
	for world in [0,1]:
		section = "reduced_"+str(world)
		await click(view.world_buttons[world])
		await motion(Vector2(800,60))
		for step in range(3+world): await press(KEY_TAB,true)
		focus("select")
		await capture("main_"+section)
		await held(view.buttons.select)
		if view.screen!="select": return false
		if world==0:
			focus(second)
			await press(KEY_UP)
		focus(FIRST)
		await capture("catalog_"+section)
		await held(view.buttons[FIRST])
		if view.screen!="playing" or shell.current_id!=L01: return false
		await press(KEY_ESCAPE)
		await click(view.buttons.main)
		if view.screen!="main": return false
	return not shell._quit_requested and shell.progress.completed==[L01]

func held(row: Button) -> void:
	var target: Rect2 = row.get_global_rect()
	check(row.reduced_motion and row.bracket_visible and row._focus_amount==1.0,"immediate focus")
	await motion(target.get_center())
	check_hover(row,1.0)
	await left(target.get_center(),true)
	await frames(7)
	check(row._press_amount==0 and (not row._focus_tween or not row._focus_tween.is_running())
		and (not row._press_tween or not row._press_tween.is_running()) and row.get_global_rect()==target,"reduced motion stays still")
	await left(target.get_center(),false)
	await frames()

func check_hover(row: Button, target: float) -> void:
	# Baseline rows have no separate hover channel.
	if "_hover_amount" in row:
		check(is_equal_approx(row._hover_amount,target),section+" hover settled "+name_of(row))
