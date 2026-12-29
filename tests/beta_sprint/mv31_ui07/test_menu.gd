extends SceneTree
## Runs on a private desktop. No OS input, level mutation or SaveStore writes.
const ShellScene = preload("res://game/shell/game_feel_shell.tscn")
const SAVE := "user://mv31_ui07/unused.json"
var shell
var view
var out := ""
var checks := 0
var failures: Array[String] = []
var captures: Array[Dictionary] = []
var case := ""
var render := false

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--evidence="): out = arg.trim_prefix("--evidence=")
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(case+" "+label)
		printerr("FAIL: ",failures.back())

func frames(count := 5) -> void:
	for i in count: await process_frame

func key(code: int) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
	await frames()

func hover(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	Input.parse_input_event(motion)
	await frames()

func click(control: Control) -> void:
	var at := control.get_global_rect().get_center()
	await hover(at)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
	await frames()

func shot(name: String) -> void:
	if not render: return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.get_size() == root.size,"actual resolution "+name)
	var file := case+"_"+name+".png"
	check(image.save_png(out.path_join(file)) == OK,"write "+file)
	captures.append({"file":file,"sha256":FileAccess.get_sha256(out.path_join(file)),
		"size":root.size,"world":view._world_layer,"toolbar":view._toolbar.is_visible_in_tree(),
		"subtitle":view._subtitle.text,"focus":str(root.gui_get_focus_owner())})
	if name == "main_hover":
		var lit := 0
		var center := Vector2i(shell.game_feel.lab_entry.position)+Vector2i(19,28)
		for x in range(-10,11):
			for y in range(-10,11):
				if image.get_pixel(center.x+x,center.y+y).get_luminance() > 0.5: lit += 1
		check(lit > 10,"floating glyph has visible strokes inside medallion")

func toolbar_hidden(label: String) -> void:
	check(not view._toolbar.is_visible_in_tree(),label+" hides toolbar")
	for button in view._toolbar.get_children():
		check(button.disabled and not button.has_focus() and button not in view.focus_order,
			label+" inert "+button.text)

func toolbar_ready(world: int) -> void:
	check(view._toolbar.is_visible_in_tree(),"toolbar restored")
	for button in view._toolbar.get_children():
		check(not button.disabled and view.focus_order.count(button) == 1,"enabled once "+button.text)
		check(button.size == Vector2(48,48),"original circular target "+button.text)
		for state in ["normal","hover","pressed","hover_pressed","focus"]:
			var style: StyleBox = button.get_theme_stylebox(state)
			check(style is StyleBoxFlat and style.corner_radius_top_left >= 24,"round "+button.text+" "+state)
	check(view.world_buttons[world].button_pressed and not view.world_buttons[1-world].button_pressed,
		"persistent selected world only")
	check(view.backdrop.debug_state().world_layer == world,"character agrees with selection")

func subtitle_fits() -> void:
	var label: Label = view._subtitle
	check(label.get_line_count() == label.text.count("\n")+1,"no orphaned automatic line")
	check(label.get_line_count()*label.get_line_height() <= label.size.y,"subtitle fits height")
	check(label.get_global_rect().end.y <= view._select_scroll.position.y,"subtitle above levels")

func inspect_world(world: int) -> void:
	case = "%dx%d_w%d" % [root.size.x,root.size.y,world]
	await click(view.world_buttons[world])
	check(view.world_buttons[world].is_hovered(),"genuine mouse hover")
	check(view.buttons.continue.disabled and shell.game_feel.lab_entry.visible,"fresh menu and shortcut")
	check(view.buttons.quit.get_global_rect().end.y < view._toolbar.position.y,"main actions above toolbar")
	await shot("main_hover")
	await hover(Vector2(450,40))
	toolbar_ready(world)
	view.buttons.quit.grab_focus()
	await key(KEY_TAB)
	check(view.world_buttons[0].has_focus(),"Tab reaches toolbar")
	if world == 0: await key(KEY_RIGHT)
	check(view.world_buttons[1-world].has_focus(),"keyboard focus independent from selection")
	await shot("focus")
	await key(KEY_ENTER)
	check(view._world_layer == 1-world,"keyboard activates other world")
	await key(KEY_LEFT if world == 0 else KEY_RIGHT)
	await key(KEY_ENTER)
	check(view._world_layer == world and view.world_buttons[world].has_focus(),"keyboard reselects original")
	await shot("focus_selected")
	view._toolbar.get_child(3).grab_focus()
	await key(KEY_RIGHT)
	check(shell.game_feel.lab_entry.has_focus(),"Right from lean reaches lab")
	await shot("lab_focus")
	await key(KEY_LEFT)
	check(view._toolbar.get_child(3).has_focus(),"Left from lab returns to lean")
	await key(KEY_TAB)
	check(shell.game_feel.lab_entry.has_focus(),"Tab reaches shortcut")
	await key(KEY_TAB)
	check(view.buttons.new.has_focus(),"Tab from shortcut wraps to first enabled action")
	await click(view.buttons.settings)
	check(shell.settings_open,"mouse opens Host settings")
	check(shell.game_feel.lab_entry not in view.focus_order,"modal excludes shortcut from focus order")
	toolbar_hidden("settings")
	await shot("settings")
	await key(KEY_ESCAPE)
	check(not shell.settings_open and view.buttons.settings.has_focus(),"settings return focus")
	toolbar_ready(world)
	await key(KEY_TAB)
	await key(KEY_TAB)
	check(view.world_buttons[0].has_focus(),"Tab reaches toolbar after cancel")
	await click(view.buttons.select)
	check(view.screen == "select","mouse opens catalog")
	check(not "上次" in view._subtitle.text and not "继续" in view._subtitle.text,"fresh catalog makes no resume promise")
	subtitle_fits()
	await shot("select_fresh")
	# The Shell passes recent only when continuation is available. Fixture payloads
	# here exercise additional display branches without starting a saved level.
	var data: Dictionary = view._data.duplicate(true)
	data.recent = data.entries[5].id
	data.unlocked = data.entries.slice(0,6).map(func(e): return e.id)
	data.completed = data.unlocked.slice(0,5)
	view.show_screen("select",data)
	await frames()
	check("最近关卡" in view._subtitle.text and "起点" in view._subtitle.text and not "上次位置" in view._subtitle.text,
		"recent starts at level origin")
	check(view.buttons["level:"+data.recent].has_focus(),"recent focus")
	var recent: Control = view.buttons["level:"+data.recent]
	var header: Control = view.body.get_child(recent.get_index()-1)
	var clip: Rect2 = view._select_scroll.get_global_rect()
	check(header.get_meta("chapter_header",false) and clip.encloses(header.get_global_rect())
		and clip.encloses(recent.get_global_rect()),"opening %s and focused row %s in %s" % [
			header.get_global_rect(),recent.get_global_rect(),clip])
	subtitle_fits()
	await shot("select_recent")
	data.entries[5].available = false
	view.show_screen("select",data)
	await frames()
	check(not "继续" in view._subtitle.text and view.buttons["level:"+data.recent].disabled,
		"unavailable row cannot promise continue")
	data.entries[5].available = true
	data.unlocked.clear()
	view.show_screen("select",data)
	await frames()
	check(not "继续" in view._subtitle.text and view.buttons["level:"+data.recent].disabled,
		"locked recent cannot promise continue")
	data.unlocked = data.entries.slice(0,6).map(func(e): return e.id)
	data.can_continue = true
	shell.show_main_menu()
	await frames()
	view.show_screen("main",data)
	await frames()
	var detail: Label = view.buttons.continue._detail
	check("起点" in detail.text and data.entries[5].title in detail.text,"main identifies recent level and start")
	check(detail.get_theme_font("font").get_string_size(detail.text,HORIZONTAL_ALIGNMENT_LEFT,-1,
		detail.get_theme_font_size("font_size")).x <= detail.size.x+1,"recent detail fits")
	await shot("main_recent")
	shell.show_level_select()
	await frames()
	view.show_screen("complete",{"title":data.entries[9].title,"saved":true,"is_final_level":true})
	await frames()
	toolbar_hidden("completion")
	await shot("complete")
	shell.show_main_menu()
	await frames()
	toolbar_ready(world)
	view.set_accessibility({"contrast":true,"reduced_motion":true})
	toolbar_ready(world)
	view.set_accessibility(shell.game_feel.options)

func inspect_pause() -> void:
	case = "%dx%d_lab" % [root.size.x,root.size.y]
	if root.size.x == 960:
		view._toolbar.get_child(3).grab_focus()
		await key(KEY_TAB)
		check(shell.game_feel.lab_entry.has_focus(),"shortcut focus restored on main")
		await key(KEY_ENTER)
	else:
		await click(shell.game_feel.lab_entry)
	check(shell.game_feel.lab_active and view.screen == "playing","shortcut opens actual lab")
	await key(KEY_ESCAPE)
	check(view.screen == "pause","Esc pauses")
	toolbar_hidden("pause")
	await shot("pause")
	await click(view.buttons.settings)
	check(shell.settings_open,"pause opens actual settings")
	toolbar_hidden("pause settings")
	await shot("pause_settings")
	await key(KEY_ESCAPE)
	toolbar_hidden("pause after settings")
	await click(view.buttons.main)
	check(view.screen == "main" and view.buttons.new.has_focus(),"pause returns to main with initial focus")
	toolbar_ready(view._world_layer)
	await click(view.world_buttons[1])
	check(view._world_layer == 1,"world selector clickable after return")

func run() -> void:
	render = DisplayServer.get_name() != "headless"
	if out.is_empty() or FileAccess.file_exists(SAVE):
		quit(2)
		return
	shell = ShellScene.instantiate()
	shell.save_path = SAVE
	root.add_child(shell)
	view = shell.view
	await frames()
	for size in [Vector2i(1920,1080),Vector2i(1280,720),Vector2i(960,720)]:
		root.size = size
		await frames()
		check(root.size == size,"requested size")
		for world in [0,1]:
			await inspect_world(world)
		await inspect_pause()
	check(not FileAccess.file_exists(SAVE) and not shell.progress.has_progress,"no save created")
	var report := {"checks":checks,"failures":failures,"captures":captures,"pid":OS.get_process_id(),
		"engine":Engine.get_version_info(),"renderer":RenderingServer.get_current_rendering_method(),
		"display":DisplayServer.get_name(),"human_qa":"NOT_RUN"}
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("MV31 UI07 checks=",checks," failures=",failures.size())
	if failures.is_empty():
		shell.call_deferred("request_quit")
	else:
		shell.queue_free()
		await frames()
		await create_timer(0.15).timeout
		quit(1)
