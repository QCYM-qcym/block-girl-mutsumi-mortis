extends "res://tests/beta_sprint/mv43_ui07/checks.gd"
## Test the checked-out Host. No replacement files, fake controls or save fixtures.
const COPY := "第一章随操作提示显示，第二章按 H。\n最少关闭提示，加强会在关键处补充线索。"
const SMALL := [Vector2i(900,700),Vector2i(960,720)]
var measurements: Array[Dictionary] = []
var hit_log: Array[Dictionary] = []
const SHORTER := "最少关闭提示，加强补充关键线索。"

func run() -> void:
	var sandbox := out.get_base_dir().path_join("profile/APPDATA")
	var scene := str(ProjectSettings.get_setting("application/run/main_scene"))
	check(OS.get_environment("MV45_PRIVATE")=="1" and stage=="checks"
		and out.begins_with("E:/godot/qa/mv45-ui07-") and OS.get_environment("APPDATA").replace("\\","/")==sandbox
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
	check(shell.store.path==SLOT and not shell.store.read_only and shell.store.last_error.is_empty(),"fresh save")
	ui.settings_apply.connect(func(_values): applied+=1)
	ui.settings_cancel.connect(func(): cancelled+=1)
	await frames(9)
	var finished := await audit_layout()
	if finished: finished = await scenarios() # Inherited MV43 keyboard, mouse, wheel and fullscreen checks.
	check(monitor()==display,"screen metrics unchanged")
	check(findings.is_empty(),"unexpected MV42 issues "+str(findings))
	var report := {"stage":stage,"finished":finished,"checks":checks,"failures":failures,"pid":OS.get_process_id(),
		"engine":Engine.get_version_info(),"gpu":RenderingServer.get_video_adapter_name(),"screen":display,
		"measurements":measurements,"hits":hit_log,"shots":shots,"trace":trace,"samples":samples,"findings":findings,"observed":observed,"apply":applied,"cancel":cancelled,
		"save":ProjectSettings.globalize_path(SLOT),"end_sha":slot_sha(),"progress":shell.progress}
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("MV45 finished=",finished," checks=",checks," failures=",failures.size())
	shell.call_deferred("request_quit")

func read_help() -> void:
	super.read_help()
	if section in ["1280","1920"]:
		inspect_copy(section+"_comparison")

func measure(label: Label, lines: int, tag: String) -> Dictionary:
	var box := label.get_global_rect()
	var font := label.get_theme_font("font")
	var pixels := label.get_theme_font_size("font_size")
	var widths := []
	for line in label.text.split("\n"):
		var width := font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x
		widths.append(width)
		check(width<=box.size.x,tag+" fits width "+str(width))
		for i in line.length():
			if line[i]!=" ": check(font.has_char(line.unicode_at(i)),tag+" glyph "+line[i])
	check(label.is_visible_in_tree() and label.get_line_count()==lines and label.get_visible_line_count()==lines,
		tag+" line count and complete visibility")
	check(label.get_combined_minimum_size().y<=box.size.y and ui.settings_panel.get_global_rect().encloses(box)
		and root.get_visible_rect().encloses(box),tag+" inside drawer and viewport")
	return {"text":label.text,"lines":label.get_line_count(),"visible_lines":label.get_visible_line_count(),
		"font_px":pixels,"box":str(box),"widths":widths,"slack":box.size.x-float(widths.max())}

func inspect_copy(tag: String) -> void:
	var footer: HBoxContainer = ui.buttons.apply.get_parent()
	var help: Label = footer.get_parent().get_child(3)
	var notice: Label = footer.get_parent().get_child(-1)
	var a := button("apply").get_global_rect()
	var b := button("cancel").get_global_rect()
	var gap := notice.get_global_rect().position.y-footer.get_global_rect().end.y
	var bottom: float = ui.settings_panel.get_global_rect().end.y-notice.get_global_rect().end.y
	check(notice.text==COPY and notice.text.count("\n")==1,tag+" current Host copy")
	check(help.get_global_rect().end.y<=footer.get_global_rect().position.y and gap>=0 and bottom>=0,tag+" vertical separation")
	check(not a.intersects(b) and minf(a.size.y,b.size.y)>=44,tag+" separate footer targets")
	check(button("input_hints").text=="操作提示（保留教程）",tag+" input scope")
	measurements.append({"name":tag,"window":str(root.size),"world":view._world_layer,"contrast":host.options.contrast,
		"help":measure(help,3,tag+" help"),"notice":measure(notice,2,tag+" notice"),
		"suggestion":SHORTER,"suggested_width":notice.get_theme_font("font").get_string_size(
			SHORTER,HORIZONTAL_ALIGNMENT_LEFT,-1,notice.get_theme_font_size("font_size")).x,
		"footer_gap":gap,"bottom":bottom,"apply":str(a),"cancel":str(b),"focus":name_of(root.gui_get_focus_owner())})

func hit(id: String, at: Vector2, tag: String, click_it: bool) -> void:
	var item := button(id)
	await motion(at)
	var actual := root.gui_get_hovered_control()
	var before := item.button_pressed
	hit_log.append({"tag":tag,"id":id,"point":str(at),"box":str(item.get_global_rect()),"hover":name_of(actual),"requested":click_it,"clicked":click_it and actual==item})
	check(item.get_global_rect().has_point(at) and actual==item,tag+" real pointer owner "+id)
	if not click_it or actual!=item: return
	await left(at,true)
	await left(at,false)
	await frames(4)
	if id in TOGGLES:
		check(before!=item.button_pressed,tag+" toggle "+id)
		focus(id)

func mute_recovery() -> void:
	var item := button("muted")
	var rect := item.get_global_rect()
	var clip: Rect2 = ui.settings_scroll.get_global_rect()
	var exposed := rect.intersection(clip)
	var before := AudioServer.is_bus_mute(0)
	var center := rect.get_center()
	var mouse_center := Vector2(rect.end.x-24,center.y)
	var result := {"rect":str(rect),"clip":str(clip),"exposed":str(exposed),"height":exposed.size.y,
		"center":str(mouse_center),"center_inside":clip.has_point(mouse_center)}
	# Both points are inside the modal drawer. Dispatch at the nominal center even if clipped.
	await click_at(mouse_center)
	result["center_activated"] = AudioServer.is_bus_mute(0)!=before
	check(result.center_activated==result.center_inside,section+" clipping matches actual hit")
	if not result.center_activated:
		var target := Vector2(mouse_center.x,exposed.get_center().y)
		result["visible_point"] = str(target)
		await click_at(target)
	check(item.has_focus() and item.button_pressed!=before and AudioServer.is_bus_mute(0)!=before,section+" exposed mute responds")
	await capture(section+"_mute")
	check_frame("muted",section+"_mute")
	await press(KEY_SPACE)
	check(item.button_pressed==before and AudioServer.is_bus_mute(0)==before,section+" keyboard restores mute")
	result["restored"] = AudioServer.is_bus_mute(0)==before
	observed[section+"_mute_access"] = result
	# A click may reveal the top of the muted row, displacing the last switch.
	# Re-align with one genuine wheel event over the checkboxes, not a top-only thumb drag.
	var at := clip.get_center()
	await motion(at)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_WHEEL_DOWN
		event.factor = 1
		event.position = at
		event.global_position = at
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
	await frames()
	var bar: VScrollBar = ui.settings_scroll.get_v_scroll_bar()
	check(absf(bar.value-bar.max_value+bar.page)<1,section+" return to bottom")

func target_checks() -> void:
	var scroll: ScrollContainer = ui.settings_scroll
	var rail := scroll.get_v_scroll_bar().get_global_rect()
	for id in TOGGLES:
		var rect := button(id).get_global_rect()
		check(scroll.get_global_rect().encloses(rect) and not rail.intersects(rect),section+" complete targets "+id)
		for offset in [Vector2(2,2),rect.size-Vector2(3,3)]:
			await hit(id,rect.position+offset,section+"_inset",false)
		if id=="fullscreen": continue # The inherited suite exercises real mode changes.
		await hit(id,Vector2(rect.position.x+20,rect.get_center().y),section+"_text",true)
		await hit(id,Vector2(rect.end.x-24,rect.get_center().y),section+"_box",true)
		if id=="muted" and scroll.get_global_rect().has_point(rect.get_center()):
			await capture(section+"_after_mute_focus")
	for id in ["apply","cancel"]:
		var rect := button(id).get_global_rect()
		for offset in [Vector2(2,2),rect.size-Vector2(3,3)]:
			await hit(id,rect.position+offset,section+"_footer",false)
	var help: Label = ui.buttons.apply.get_parent().get_parent().get_child(3)
	var notice: Label = ui.buttons.apply.get_parent().get_parent().get_child(-1)
	var start := [applied,cancelled,values(),host.options.duplicate(true),slot_sha(),view._world_layer]
	for point in [help.get_global_rect().get_center(),notice.get_global_rect().get_center(),
			Vector2(notice.global_position.x+12,notice.global_position.y-6)]:
		await click_at(point)
		check(shell.settings_open and start==[applied,cancelled,values(),host.options,slot_sha(),view._world_layer],
			section+" copy and gap do not invoke actions")

func focus_cycle() -> void:
	# Engine notifications only. Never move the OS foreground window.
	var before := [values(),host.options.duplicate(true),slot_sha(),view._world_layer,ui.settings_scroll.scroll_vertical]
	shell.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	await frames(5)
	check(shell.settings_open and ui.settings_open,section+" focus out keeps dialog")
	shell.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	await frames(5)
	focus("input_hints")
	check(before==[values(),host.options,slot_sha(),view._world_layer,ui.settings_scroll.scroll_vertical],section+" focus roundtrip")
	await capture(section+"_refocus")
	check_frame("input_hints",section+"_refocus")
	await press(KEY_TAB)
	focus("apply")
	await capture(section+"_blur")
	var delta := changed_pixels(section+"_refocus",section+"_blur",Rect2i(button("input_hints").get_global_rect()))
	check(delta>button("input_hints").size.x*2,section+" visible focus change")
	observed[section+"_focus_delta"] = delta
	await press(KEY_TAB,true)
	focus("input_hints")

func audit_layout() -> bool:
	for size in SMALL:
		root.size = size
		await frames(8)
		for world in [0,1]:
			section = ("surface_" if world==0 else "inner_")+str(size.x)
			await click(view.world_buttons[world])
			if not await open_panel(): return false
			check(root.size==size and view._world_layer==world and ui._presentation_world==world,section+" palette")
			var original := values()
			var prior := slot_sha()
			read_help()
			inspect_copy(section+"_initial")
			await capture(section+"_initial")
			await wheel_bottom()
			check(values()==original,section+" wheel leaves values")
			await capture(section+"_bottom")
			await mute_recovery()
			await target_checks()
			await motion(Vector2(size.x-28,120))
			focus("input_hints")
			await press(KEY_TAB,true)
			focus("contrast")
			await press(KEY_SPACE)
			await press(KEY_TAB)
			focus("input_hints")
			check(host.options.contrast,section+" high contrast")
			inspect_copy(section+"_contrast")
			await focus_cycle()
			await press(KEY_ESCAPE)
			if not returned("main"): return false
			check(slot_sha()==prior and not host.options.contrast and view._world_layer==world,section+" Esc restores")
			await capture(section+"_returned")
			if not await open_panel(): return false
			await drag_bottom()
			var rect := button("cancel").get_global_rect()
			var previous := cancelled
			await hit("cancel",rect.end-Vector2(4,4),section+"_cancel",true)
			if not returned("main"): return false
			check(cancelled==previous+1 and slot_sha()==prior,section+" footer cancel edge")
			if not await open_panel(): return false
			await wheel_bottom()
			rect = button("apply").get_global_rect()
			previous = applied
			await hit("apply",rect.position+Vector2(3,3),section+"_apply",true)
			if not returned("main"): return false
			check(applied==previous+1 and slot_sha()!="" and shell.progress.settings.sfx==1.0
				and shell.progress.settings.game_feel.hint_strength==1,section+" Apply edge and unchanged data")
	return true
