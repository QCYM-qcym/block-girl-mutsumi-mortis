extends "res://tests/beta_sprint/mv60_ui07/rows.gd"
## Drive the shipped Shell through Godot events. Never inject system input.
const PRIVATE_SLOT := "user://mv72_ui07/rows.json"

func run() -> void:
	out = OS.get_environment("MV72_OUT")
	var sandbox := OS.get_environment("APPDATA").replace("\\","/")
	var scene := str(ProjectSettings.get_setting("application/run/main_scene"))
	check(out.begins_with("E:/godot/qa/mv72-ui07-") and sandbox==out.get_base_dir().path_join("profile/APPDATA")
		and OS.get_user_data_dir().replace("\\","/").begins_with(sandbox+"/"),"temporary user profile")
	check(OS.get_cmdline_user_args()==PackedStringArray(["--shell-save="+PRIVATE_SLOT]) and not FileAccess.file_exists(PRIVATE_SLOT),"empty dedicated slot")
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
	check(shell.store.path==PRIVATE_SLOT and shell.store.last_error.is_empty(),"private save")
	view.action_requested.connect(func(action,id): actions.append(action+":"+id))
	await frames(12)
	var finished := await inspect()
	game = null
	var info := {"checks":checks,"failures":failures,"finished":finished,"pid":OS.get_process_id(),
		"shots":shots,"trace":trace,"actions":actions,"layout":layout,"active":active,"save":ProjectSettings.globalize_path(PRIVATE_SLOT),
		"end_sha":FileAccess.get_sha256(PRIVATE_SLOT) if FileAccess.file_exists(PRIVATE_SLOT) else "",
		"engine":Engine.get_version_info(),"gpu":RenderingServer.get_video_adapter_name()}
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(info,"\t"))
	print("MV72 rows ",checks," checks ",failures," finished=",finished)
	shell.call_deferred("request_quit")

func capture(label: String) -> void:
	await super.capture(label)
	if view.screen!="select":
		active[label+".png"] = {}
	if label!="in_progress": return

	var current: Button = view.buttons["level:mutsumi_l02"]
	await press(KEY_UP)
	focus(FIRST)
	var pointer := current.get_global_rect().get_center()
	await motion(pointer)
	await super.capture("current_hover")
	focus(FIRST)
	check_hover(current,1.0)
	var scroll: ScrollContainer = view._select_scroll
	var start := scroll.scroll_vertical
	await wheel(pointer,MOUSE_BUTTON_WHEEL_DOWN)
	check(scroll.scroll_vertical>start,"wheel scrolls in the list")
	await wheel(pointer,MOUSE_BUTTON_WHEEL_UP)
	check(scroll.scroll_vertical==start,"wheel returns to the same row")
	await motion(Vector2(800,60))
	await press(KEY_DOWN)
	focus("level:mutsumi_l02")
	check(shell.progress.recent=="mutsumi_l02" and shell.progress.completed==[L01],"browsing preserves progress")

func wheel(pointer: Vector2, direction: MouseButton) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = pointer
		event.global_position = pointer
		event.factor = 1.0
		event.button_index = direction
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
	await frames()
	mark("wheel "+str(direction))

func held(row: Button) -> void:
	if not row.catalog_row:
		await super.held(row)
		return
	var target := row.get_global_rect()
	check(row.reduced_motion and row.bracket_visible and row._focus_amount==1.0,"immediate focus")
	await motion(target.get_center())
	check_hover(row,1.0)
	await super.capture("rest_"+section)
	await left(target.get_center(),true)
	await super.capture("held_"+section)
	check(row.is_pressed() and row._press_amount==0 and (not row._focus_tween or not row._focus_tween.is_running())
		and (not row._press_tween or not row._press_tween.is_running()) and row.get_global_rect()==target,"reduced motion stays still")
	await left(target.get_center(),false)
	await frames()
