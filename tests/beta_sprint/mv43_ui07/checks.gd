extends "res://tests/beta_sprint/mv42_ui07/lower.gd"
## Same gameplay entry and GUI event helpers as MV42. Never substitute Host or SaveStore values.

func run() -> void:
	var sandbox := out.get_base_dir().path_join("profile/APPDATA")
	var scene := str(ProjectSettings.get_setting("application/run/main_scene"))
	check(OS.get_environment("MV43_PRIVATE")=="1" and stage=="checks"
		and out.begins_with("E:/godot/qa/mv43-ui07-") and OS.get_environment("APPDATA").replace("\\","/")==sandbox
		and OS.get_user_data_dir().replace("\\","/").begins_with(sandbox+"/"),"isolated profile")
	check(OS.get_cmdline_user_args()==PackedStringArray(["--shell-save="+SLOT]),"test slot")
	check(scene=="res://game/shell/game_feel_shell.tscn" and DisplayServer.get_name()=="Windows"
		and RenderingServer.get_current_rendering_method()=="forward_plus","formal graphical scene")
	if not failures.is_empty() or FileAccess.file_exists(SLOT):
		quit(2)
		return
	display = monitor()
	change_scene_to_file(scene)
	await scene_changed
	shell = current_scene
	view = shell.view
	host = shell.game_feel
	ui = host.ui
	if not is_instance_valid(ui):
		quit(2)
		return
	check(shell.store.path==SLOT and not shell.store.read_only and shell.store.last_error.is_empty(),"fresh save")
	ui.settings_apply.connect(func(_values): applied+=1)
	ui.settings_cancel.connect(func(): cancelled+=1)
	await frames(9)
	var finished := await scenarios()
	check(monitor()==display,"screen metrics unchanged")
	check(findings.is_empty(),"unexpected MV42 issues "+str(findings))
	var report := {"stage":stage,"finished":finished,"checks":checks,"failures":failures,"pid":OS.get_process_id(),
		"engine":Engine.get_version_info(),"gpu":RenderingServer.get_video_adapter_name(),"screen":display,
		"shots":shots,"trace":trace,"samples":samples,"findings":findings,"observed":observed,"apply":applied,"cancel":cancelled,
		"save":ProjectSettings.globalize_path(SLOT),"end_sha":slot_sha(),"progress":shell.progress}
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("MV43 finished=",finished," checks=",checks," failures=",failures.size())
	shell.call_deferred("request_quit")

func read_help() -> void:
	var help: Label = ui.buttons.apply.get_parent().get_parent().get_child(3)
	check(help.get_line_count()==3 and help.text.contains("选中") and help.text.contains("保存")
		and help.text.contains("Esc 取消") and help.text.contains("空格") and help.text.contains("Tab"),section+" help fits")
	if OS.get_environment("MV43_HOST")=="1":
		var notice: Label = ui.buttons.apply.get_parent().get_parent().get_child(-1)
		check(notice.get_line_count()==2 and notice.text.contains("第一章随操作提示")
			and notice.text.contains("第二章按 H") and notice.text.contains("最少关闭提示")
			and notice.text.contains("情境与加强效果相同"),section+" integrated chapter guidance")
		check(button("input_hints").text=="操作提示（保留教程）",section+" integrated scope")
	check(ui.focus_order.map(name_of)==FIELDS,section+" focus order unchanged")

func focus_pixels(id: String) -> void:
	var label := section+"_"+id
	focus(id)
	await capture(label)
	check_frame(id,label)

func check_frame(id: String, label: String) -> void:
	var rect := Rect2i(button(id).get_global_rect())
	var img := Image.load_from_file(out.path_join(label+".png"))
	var bright := 0
	for x in range(rect.position.x+14,rect.end.x-14):
		var color := img.get_pixel(x,rect.position.y+1)
		if color.r>0.44 and color.g>0.58 and color.b>0.62: bright+=1
	var coverage := float(bright)/(rect.size.x-28)
	check(coverage>0.9,label+" visible frame inside row")
	observed[label] = coverage

func scenarios() -> bool:
	for size in SIZES:
		root.size = size
		await frames(6)
		section = str(size.x)
		await click(view.world_buttons[1 if size.x in [900,1280] else 0])
		if not await open_panel(): return false
		check(root.size==size,section+" dimensions")
		read_help()
		var initial := values()
		var previous := slot_sha()
		var gain := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX"))
		await capture(section+"_initial")
		for slider in ui.sliders.values(): check(not slider.scrollable,section+" wheel disabled")
		await wheel_bottom()
		await capture(section+"_bottom")
		check(values()==initial and AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX"))==gain,section+" wheel only scrolls")
		if size.x==960:
			await click(ui.buttons.apply)
			if not returned("main"): return false
			var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SLOT))
			var saved: Dictionary = JSON.parse_string(file.payload).settings
			check(saved.sfx==1 and saved.game_feel.hint_strength==1,"wheel then Apply unchanged on disk")
			previous = slot_sha()
			if not await open_panel(): return false
			await capture("960_saved")
			await drag_bottom()
		if ui.settings_scroll.get_v_scroll_bar().visible:
			var before := values()
			await press(KEY_LEFT)
			await capture(section+"_recover")
			check(values()==before and samples[-1].focus_visible,section+" first key reveals only")
			focus("master")
			await press(KEY_LEFT)
			check(ui.sliders.master.value==before[0]-1,section+" visible slider edits on next key")
			await press(KEY_RIGHT)
			await drag_bottom()
		await toggle_mouse("input_hints",true)
		await toggle_mouse("contrast")
		await toggle_mouse("reduced_motion",true)
		await toggle_mouse("muted")
		match_effects(true,false,true,true,false)
		await capture(section+"_mouse")
		check_frame("muted",section+"_mouse")
		await click(ui.buttons.cancel)
		if not returned("main"): return false
		match_effects(false,false,false,false,true)
		check(slot_sha()==previous,section+" cancel preserves disk")
		if not await open_panel(): return false
		await motion(Vector2(size.x-45,50))
		await tabs(1,3)
		for id in TOGGLES:
			await press(KEY_TAB)
			if id!="fullscreen": await press(KEY_SPACE)
			await focus_pixels(id)
		match_effects(true,false,true,true,false)
		var row := Rect2i(button("input_hints").get_global_rect())
		await press(KEY_TAB)
		focus("apply")
		await capture(section+"_blur")
		var delta := changed_pixels(section+"_input_hints",section+"_blur",row)
		check(delta>row.size.x*2,section+" focus changes row pixels")
		observed[section+"_delta"] = delta
		if size.x==960:
			await press(KEY_TAB,true)
			focus("input_hints")
			await scroll_to_top()
			var original: bool = host.options.input_hints
			await press(KEY_SPACE)
			focus("input_hints")
			check(host.options.input_hints==original,"hidden check reveals only")
			await press(KEY_SPACE)
			check(host.options.input_hints!=original,"second space toggles")
		await press(KEY_ESCAPE)
		if not returned("main"): return false
		match_effects(false,false,false,false,true)
		if size.x in [900,960,1280]:
			if not await window_cycle(size,size.x==960): return false
	root.size = Vector2i(960,720)
	await frames(6)
	if not await fullscreen_saved(): return false
	check_frame("fullscreen","windowed_preview")
	return root.mode==Window.MODE_WINDOWED

func scroll_to_top() -> void:
	var bar: VScrollBar = ui.settings_scroll.get_v_scroll_bar()
	var box := bar.get_global_rect()
	var start := Vector2(box.get_center().x,box.end.y-26)
	await motion(start)
	await left(start,true)
	await motion(Vector2(start.x,box.position.y+4),true)
	await left(Vector2(start.x,box.position.y+4),false)
	await frames()
	check(bar.value==0,"drag scroll to top")
