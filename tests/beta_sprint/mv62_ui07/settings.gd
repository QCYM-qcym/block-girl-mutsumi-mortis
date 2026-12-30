extends "res://tests/beta_sprint/mv37_ui07/controls.gd"
## Inspect all visible text, including both edges outside the focused row.
const SLOT := "user://beta_sprint/mv62_ui07/edges.json"
const WINDOWS := [Vector2i(900,700),Vector2i(960,720),Vector2i(1280,720),Vector2i(1920,1080)]
var positions: Array[Dictionary] = []

func run() -> void:
	var sandbox := out.get_base_dir().path_join("profile/APPDATA")
	var scene := str(ProjectSettings.get_setting("application/run/main_scene"))
	check(OS.get_environment("MV62_PRIVATE")=="1" and stage=="edges"
		and out.begins_with("E:/godot/qa/mv62-ui07-") and OS.get_environment("APPDATA").replace("\\","/")==sandbox
		and OS.get_user_data_dir().replace("\\","/").begins_with(sandbox+"/"),"isolated profile")
	check(OS.get_cmdline_user_args()==PackedStringArray(["--shell-save="+SLOT]) and not FileAccess.file_exists(SLOT),"fresh slot")
	check(scene=="res://game/shell/game_feel_shell.tscn" and DisplayServer.get_name()=="Windows"
		and RenderingServer.get_current_rendering_method()=="forward_plus","official graphical scene")
	if not failures.is_empty():
		quit(2)
		return
	change_scene_to_file(scene)
	await scene_changed
	shell = current_scene
	view = shell.view
	host = shell.game_feel
	ui = host.ui
	await frames(10)
	check(shell.store.path==SLOT and not shell.store.read_only,"primary slot")
	for size in WINDOWS:
		root.size = size
		await frames(6)
		for world in [0,1]:
			section = str(size.x)+("_inner" if world else "_surface")
			await click(view.world_buttons[world])
			await click(view.buttons.settings,6)
			await motion(Vector2(size.x-40,80))
			check(root.size==size and ui._presentation_world==world and ui.focus_order.map(name_of)==FIELDS,section+" presentation")
			for i in FIELDS.size():
				if i: await press(KEY_TAB)
				await inspect(i,"tab")
			for i in range(FIELDS.size()-2,-1,-1):
				await press(KEY_TAB,true)
				await inspect(i,"back")
			await press(KEY_ESCAPE)
			returned("main")
	check(not FileAccess.file_exists(SLOT),"navigation and cancel do not write")
	var info := {"stage":stage,"checks":checks,"failures":failures,"finished":true,"pid":OS.get_process_id(),
		"shots":shots,"trace":trace,"positions":positions,"save":ProjectSettings.globalize_path(SLOT),
		"end_sha":"","gpu":RenderingServer.get_video_adapter_name()}
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(info,"\t"))
	shell.call_deferred("request_quit")

func inspect(index: int, direction: String) -> void:
	var label := section+"_"+direction+str(index)
	var clip: Rect2 = ui.settings_scroll.get_global_rect()
	focus(FIELDS[index])
	var partial := []
	var visible := []
	for item in ui.focus_order:
		if not ui.settings_scroll.is_ancestor_of(item): continue
		var row: Control = item.get_parent().get_parent() if item is HSlider else item
		var rect := row.get_global_rect()
		if item.has_focus(): check(clip.encloses(rect),label+" complete active row")
		if not clip.intersects(rect): continue
		visible.append(name_of(item))
		# Include both slider labels and the central text line of each check.
		var text: Rect2 = item.get_parent().get_child(0).get_global_rect() if item is HSlider else rect.grow_individual(0,-6,0,-6)
		if text.intersects(clip) and not clip.encloses(text):
			partial.append([name_of(item),str(text)])
	check(partial.is_empty(),label+" clipped labels "+str(partial))
	positions.append({"name":label,"clip":str(clip),"partial":partial,"visible":visible,
		"scroll":ui.settings_scroll.scroll_vertical,"panel":str(ui.settings_panel.get_global_rect()),
		"apply":str(ui.buttons.apply.get_global_rect()),"cancel":str(ui.buttons.cancel.get_global_rect())})
	if direction=="tab" and (root.size.x==900 or index in [0,7,8]):
		await shot(label)
