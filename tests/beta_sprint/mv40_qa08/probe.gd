extends "res://tests/beta_sprint/mv37_ui07/controls.gd"

const SIZES := [Vector2i(960,720),Vector2i(1280,720),Vector2i(1920,1080)]

func run() -> void:
	var slot := "user://beta_sprint/mv40_qa08/"+stage+".json"
	var scene := str(ProjectSettings.get_setting("application/run/main_scene"))
	check(out.begins_with("E:/godot/qa/mv40-qa08-") and stage in ["loaded","future","broken"],"stage")
	check(OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/"),"profile")
	check(OS.get_cmdline_user_args()==PackedStringArray(["--shell-save="+slot]) and not FileAccess.file_exists(slot),"slot")
	check(scene=="res://game/shell/game_feel_shell.tscn","formal scene")
	if not failures.is_empty():
		quit(2)
		return
	if stage=="loaded":
		var catalog = load("res://game/shell/level_catalog.gd").new()
		var store = load("res://game/shell/save_store.gd").new(slot,catalog.first_id())
		var data: Dictionary = store.defaults()
		data.has_progress = true
		data.unlocked = catalog.entries.map(func(e): return e.id)
		data.completed = data.unlocked.duplicate()
		data.recent = data.completed.back()
		check(store.save(data),"private display fixture")
	else:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(slot.get_base_dir()))
		var file := FileAccess.open(slot,FileAccess.WRITE)
		file.store_string('{"version":99}' if stage=="future" else 'broken')
		file.close()
	var before := FileAccess.get_sha256(slot)
	change_scene_to_file(scene)
	await scene_changed
	shell = current_scene
	view = shell.view
	host = shell.game_feel
	ui = host.ui
	await frames(12)
	check(shell.save_path==slot and shell.store.read_only==(stage=="future"),"slot policy")
	check(shell.progress.completed.size()==(10 if stage=="loaded" else 0),"load")
	var error: String = shell.store.last_error
	check(error.is_empty()==(stage=="loaded"),"load diagnostic")
	for size in SIZES:
		await resize_to(size)
		focus("select" if stage=="future" else "new")
		if not error.is_empty():
			var notice: Rect2 = view.status.get_global_rect()
			check(view.status.is_visible_in_tree() and view.status.text == error,"original warning visible")
			check(notice.end.y + 8 <= view._toolbar.get_global_rect().position.y,"warning clears toolbar")
			check(notice.position.y >= view.buttons.quit.get_global_rect().end.y + 4,"warning clears quit")
			check(view.status.get_visible_line_count() == view.status.get_line_count(),"all warning lines fit")
		await shot(section+"_boot")
	if stage!="broken":
		for size in SIZES:
			await resize_to(size)
			if stage=="loaded":
				shell.show_main_menu()
				await frames(6)
				focus("new")
				await press(KEY_DOWN)
				focus("continue")
				await shot(section+"_continue")
				await click(view.world_buttons[1])
				check(view.world_buttons[1].has_focus(),"inner focus")
				await shot(section+"_inner")
				await click(view.world_buttons[0])
				await click(view.buttons.select,8)
				focus("level:"+str(shell.progress.recent))
				await shot(section+"_recent")
				await press(KEY_TAB,true)
				focus("level:"+str(shell.progress.completed[-2]))
				await shot(section+"_previous")
				await press(KEY_ESCAPE)
			await click(view.buttons.settings,6)
			modal()
			await shot(section+"_settings")
			for i in range(1,10):
				await press(KEY_TAB)
				focus(FIELDS[i])
			await shot(section+"_apply")
			if stage=="future":
				await press(KEY_ENTER)
				check(shell.settings_open,"rejected save stays open")
				focus("apply")
				await shot(section+"_refused")
			await press(KEY_ESCAPE)
			returned("main")
			if stage=="loaded":
				# Inject only display state. No Goal, progress or persistence claim.
				shell.current_id = shell.progress.recent
				shell._set_state(shell.State.LEVEL_COMPLETE)
				for saved in [true,false]:
					shell.dirty = not saved
					shell._render_state()
					await frames(8)
					focus("select")
					await shot(section+("_end" if saved else "_unsaved"))
				shell.dirty = false
				await press(KEY_TAB)
				focus(name_of(root.gui_get_focus_owner()))
				check(root.gui_get_focus_owner()!=null and not view.buttons.select.has_focus(),"end tab moves")
				await shot(section+"_end_tab")
				shell.show_main_menu()
				await frames(5)
	var after := FileAccess.get_sha256(slot)
	check(before==after and not before.is_empty(),"fixture unchanged")
	var report := {"checks":checks,"failures":failures,"shots":shots,"trace":trace,"stage":stage,
		"error":error,"before":before,"after":after,"engine":Engine.get_version_info(),"gpu":RenderingServer.get_video_adapter_name()}
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	game = null
	shell.call_deferred("request_quit")

func resize_to(size: Vector2i) -> void:
	root.size = size
	await frames(8)
	section = str(size.x)
	check(root.size==size,"viewport "+section)
