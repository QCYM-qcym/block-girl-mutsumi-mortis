extends "res://tests/beta_sprint/mv37_ui07/controls.gd"
## No OS input. Only the game's own nonexclusive fullscreen toggle changes its window mode.
const SLOT := "user://beta_sprint/mv42_ui07/lower.json"
const SIZES := [Vector2i(900,700),Vector2i(960,720),Vector2i(1280,720),Vector2i(1920,1080)]
const TOGGLES := ["muted","fullscreen","reduced_motion","contrast","input_hints"]
var samples: Array[Dictionary] = []
var display: Dictionary
var findings: Array[Dictionary] = []

func monitor() -> Dictionary:
	var id := root.current_screen
	return {"id":id,"size":str(DisplayServer.screen_get_size(id)),
		"refresh":DisplayServer.screen_get_refresh_rate(id),"dpi":DisplayServer.screen_get_dpi(id)}

func run() -> void:
	var scene := str(ProjectSettings.get_setting("application/run/main_scene"))
	var sandbox := out.get_base_dir().path_join("profile/APPDATA")
	check(OS.get_environment("MV42_PRIVATE")=="1" and stage in ["panel","effects"] and
		out.begins_with("E:/godot/qa/mv42-ui07-") and OS.get_environment("APPDATA").replace("\\","/")==sandbox
		and OS.get_user_data_dir().replace("\\","/").begins_with(sandbox+"/"),"private test directory")
	check(OS.get_cmdline_user_args()==PackedStringArray(["--shell-save="+SLOT]),"isolated slot")
	check(scene=="res://game/shell/game_feel_shell.tscn" and DisplayServer.get_name()=="Windows"
		and RenderingServer.get_current_rendering_method()=="forward_plus","real graphical Shell")
	if not failures.is_empty():
		quit(2)
		return
	check(FileAccess.file_exists(SLOT)==(stage=="effects"),"fresh or saved presentation options")
	if not failures.is_empty():
		quit(2)
		return
	display = monitor()
	var boot := slot_sha()
	change_scene_to_file(scene)
	await scene_changed
	shell = current_scene
	view = shell.view
	host = shell.game_feel
	ui = host.ui
	check(shell.store.path==SLOT and shell.save_path==SLOT and not shell.store.read_only and shell.store.last_error.is_empty(),"private primary")
	var loaded: Dictionary = shell.progress.duplicate(true)
	ui.settings_apply.connect(func(_values): applied+=1)
	ui.settings_cancel.connect(func(): cancelled+=1)
	view.action_requested.connect(func(id,arg): actions.append(id+":"+arg))
	await frames(9)
	var finished := await panel_cases() if stage=="panel" else await effects()
	check(monitor()==display,"initial screen metrics retained")
	var report := {"stage":stage,"finished":finished,"checks":checks,"failures":failures,"pid":OS.get_process_id(),
		"engine":Engine.get_version_info(),"gpu":RenderingServer.get_video_adapter_name(),"screen":display,
		"shots":shots,"trace":trace,"actions":actions,"samples":samples,"findings":findings,"observed":observed,"apply":applied,"cancel":cancelled,
		"save":ProjectSettings.globalize_path(SLOT),"boot_sha":boot,"end_sha":slot_sha(),"loaded":loaded,"progress":shell.progress}
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("MV42 ",stage," finished=",finished," checks=",checks," failed=",failures.size())
	shell.call_deferred("request_quit")

func slot_sha() -> String:
	return FileAccess.get_sha256(SLOT) if FileAccess.file_exists(SLOT) else ""

func button(id: String) -> BaseButton:
	return ui.buttons[id] if ui.buttons.has(id) else host.extra_controls[id]

func values() -> Array:
	return [roundi(ui.sliders.master.value),roundi(ui.sliders.music.value),roundi(ui.sliders.sfx.value),roundi(ui.sliders.hint_strength.value)]

func audit(condition: bool, issue: String, details: Dictionary) -> void:
	if not condition: findings.append({"section":section,"issue":issue,"details":details})

func snapshot(label: String) -> void:
	var details := {}
	var scroll: ScrollContainer = ui.settings_scroll
	var clip := scroll.get_global_rect()
	var bar := scroll.get_v_scroll_bar()
	for id in TOGGLES:
		var item := button(id)
		var rect := item.get_global_rect()
		details[id] = {"caption":item.text,"checked":item.button_pressed,"box":str(rect),
			"visible":item.is_visible_in_tree() and clip.grow(1).encloses(rect),"focus":item.has_focus()}
	var owner := root.gui_get_focus_owner()
	var inside := owner != null and scroll.is_ancestor_of(owner)
	var owner_visible := owner!=null and owner.is_visible_in_tree() and (clip if inside else root.get_visible_rect()).grow(1).encloses(owner.get_global_rect())
	samples.append({"name":label,"view":view.screen,"mode":root.mode,"window":str(root.size),"screen":monitor(),
		"scroll":scroll.scroll_vertical,"limit":bar.max_value-bar.page,"bar":str(bar.get_global_rect()),"clip":str(clip),
		"focus":name_of(owner),"focus_visible":owner_visible,"hover":name_of(root.gui_get_hovered_control()),
		"controls":details,"values":values(),"master_db":AudioServer.get_bus_volume_db(0),"sfx_db":AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX")),"mute_bus":AudioServer.is_bus_mute(0),
		"options":host.options.duplicate(true),"menu_motion_reduced":view.backdrop.debug_state().reduced_motion,
		"panel_ink":button("input_hints").get_theme_color("font_color").to_html(),"save":slot_sha()})
	check(root.mode in [Window.MODE_WINDOWED,Window.MODE_FULLSCREEN] and monitor()==display,label+" screen metrics")

func capture(label: String) -> void:
	await frames()
	snapshot(label)
	await shot(label)

func layout_check() -> void:
	var rect := root.get_visible_rect()
	check(rect.encloses(ui.settings_panel.get_global_rect()),section+" complete settings panel")
	var previous: Rect2
	var labels: Array = []
	for item in ui.settings_scroll.get_parent().get_children():
		if not item.is_visible_in_tree(): continue
		var box: Rect2 = item.get_global_rect()
		check(rect.encloses(box) and not previous.intersects(box),section+" separate "+item.get_class())
		previous = box
		if item is Label:
			labels.append(item.text)
			check(item.get_combined_minimum_size().y<=box.size.y+1,section+" full label")
	observed["labels"] = labels
	var bar: VScrollBar = ui.settings_scroll.get_v_scroll_bar()
	for id in TOGGLES:
		var control := button(id)
		var area := control.get_global_rect()
		check(area.size.y>=44 and area.size.x>=control.get_minimum_size().x,section+" switch fit "+id)
		check(not bar.visible or area.end.x<=bar.get_global_rect().position.x,section+" switch clear of scrollbar "+id)
	for id in ["apply","cancel"]:
		check(rect.encloses(button(id).get_global_rect()) and not button(id).disabled,section+" footer "+id)

func drag_bottom() -> void:
	var scroll: ScrollContainer = ui.settings_scroll
	var bar := scroll.get_v_scroll_bar()
	if bar.visible and bar.value<bar.max_value-bar.page-1:
		var box := bar.get_global_rect()
		var from := Vector2(box.get_center().x,box.position.y+25)
		var to := Vector2(from.x,box.end.y-5)
		var before := values()
		await motion(from)
		await left(from,true)
		await motion(from.lerp(to,0.5),true)
		await motion(to,true)
		await left(to,false)
		await frames(4)
		check(absf(bar.value-bar.max_value+bar.page)<1,section+" scrollbar thumb reaches bottom")
		check(values()==before,section+" thumb drag preserves values")

func wheel_bottom() -> void:
	var scroll: ScrollContainer = ui.settings_scroll
	var bar := scroll.get_v_scroll_bar()
	var at := scroll.get_global_rect().get_center()
	var history := []
	var before := values()
	await motion(at)
	for i in 12:
		if not bar.visible or bar.value>=bar.max_value-bar.page-1: break
		var hovered := name_of(root.gui_get_hovered_control())
		for down in [true,false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_WHEEL_DOWN
			event.factor = 1
			event.position = at
			event.global_position = at
			event.pressed = down
			Input.parse_input_event(event)
			await process_frame
		await frames(2)
		history.append({"hover":hovered,"scroll":bar.value,"values":values(),"focus":name_of(root.gui_get_focus_owner())})
		mark("wheel down")
	await motion(Vector2(root.size.x-42,138))
	await frames(3)
	check(not bar.visible or absf(bar.value-bar.max_value+bar.page)<1,section+" wheel reaches bottom")
	for id in TOGGLES:
		var box := button(id).get_global_rect()
		var clip := scroll.get_global_rect()
		check(clip.has_point(box.get_center()),section+" switch center in view "+id)
		audit(clip.encloses(box),"PARTIAL_ROW",{"id":id,"box":str(box),"clip":str(clip)})
	observed[section+"_wheel"] = history
	audit(values()==before,"WHEEL_EDIT",{"before":before,"after":values(),"at":str(at)})

func toggle_mouse(id: String, icon := false) -> void:
	var item := button(id)
	var before := item.button_pressed
	var box := item.get_global_rect()
	var target := Vector2(box.end.x-16 if icon else box.position.x+22,box.get_center().y)
	check(ui.settings_scroll.get_global_rect().has_point(target),section+" click within viewport "+id)
	await click_at(target,9 if id=="fullscreen" else 3)
	check(item.button_pressed!=before,section+" click "+id)
	if id=="fullscreen" and not item.button_pressed:
		check(item.has_focus(),section+" retains fullscreen focus")
		var clip: Rect2 = ui.settings_scroll.get_global_rect()
		audit(clip.encloses(item.get_global_rect()),"FULLSCREEN_OFFSCREEN",{"row":str(item.get_global_rect()),"clip":str(clip)})
	else:
		focus(id)

func match_effects(muted: bool, full: bool, reduced: bool, contrast: bool, hints: bool) -> void:
	check(AudioServer.is_bus_mute(0)==muted,section+" Master bus")
	check(root.mode==(Window.MODE_FULLSCREEN if full else Window.MODE_WINDOWED),section+" live window mode")
	check(host.options.reduced_motion==reduced and view.backdrop.debug_state().reduced_motion==reduced
		and ui.buttons.apply.reduced_motion==reduced and ui.buttons.cancel.reduced_motion==reduced,section+" reduced motion recipients")
	check(host.options.contrast==contrast and ui._presentation_contrast==contrast and view._contrast==contrast
		and (button("input_hints").get_theme_color("font_color")==Color.WHITE)==contrast,section+" palette and text")
	check(host.options.input_hints==hints,section+" hints route")
	if shell.settings_open:
		var expected := [muted,full,reduced,contrast,hints]
		for i in TOGGLES.size():
			check(button(TOGGLES[i]).button_pressed==expected[i],section+" checkmark state "+TOGGLES[i])

func open_panel() -> bool:
	await click(view.buttons.settings,7)
	if not modal(): return false
	check(ui.settings_scroll.scroll_vertical==0,section+" reopen at top")
	layout_check()
	return true

func tabs(first: int, last: int) -> void:
	for i in range(first,last+1):
		await press(KEY_TAB)
		focus(FIELDS[i])

# Compare viewport captures at the same scroll offset, with the pointer outside the list.
func changed_pixels(first: String, second: String, rect: Rect2i) -> int:
	var a := Image.load_from_file(out.path_join(first+".png"))
	var b := Image.load_from_file(out.path_join(second+".png"))
	if a.get_size()!=b.get_size() or not Rect2i(Vector2i.ZERO,a.get_size()).encloses(rect):
		check(false,"invalid screenshots for "+first)
		return -1
	var count := 0
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			var delta := a.get_pixel(x,y)-b.get_pixel(x,y)
			if maxf(absf(delta.r),maxf(absf(delta.g),absf(delta.b)))>30.0/255: count+=1
	return count

func panel_cases() -> bool:
	var before: Dictionary = shell.progress.duplicate(true)
	for size in SIZES:
		var prior := slot_sha()
		var tag := str(size.x)
		section = tag+"_scroll"
		root.size = size
		await frames(8)
		check(root.size==size,section+" actual resolution")
		await click(view.world_buttons[1 if size.x in [900,1280] else 0])
		if not await open_panel(): return false
		match_effects(false,false,false,false,true)
		await capture(tag+"_initial")
		await wheel_bottom()
		await capture(tag+"_bottom")
		if size.x==960:
			var end := values()
			await click(ui.buttons.apply,6)
			if not returned("main"): return false
			var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SLOT))
			var persisted: Dictionary = JSON.parse_string(file.payload).settings
			var disk := [roundi(persisted.master*100),roundi(persisted.music*100),roundi(persisted.sfx*100),int(persisted.game_feel.hint_strength)]
			observed.wheel_save = {"after":end,"disk":disk,"hash":slot_sha()}
			check(slot_sha()!="" and disk==end,"wheel-only actual Apply")
			if not await open_panel(): return false
			await capture("960_wheel_saved")
			check(values()==disk,"wheel-only reopen matches save")
			# Restore via keyboard only so subsequent controls start with the same defaults.
			for i in 4:
				if i: await press(KEY_TAB)
				var target := 100 if i<3 else 1
				for step in absi(int(values()[i])-target):
					await press(KEY_RIGHT if values()[i]<target else KEY_LEFT)
			await click(ui.buttons.apply,6)
			if not returned("main"): return false
			before = shell.progress.duplicate(true)
			if not await open_panel(): return false
			check(values()==[100,100,100,1],"restored baseline using real controls")
			await drag_bottom()
			await capture("960_thumb_bottom")
			prior = slot_sha()
		# Wheel can move the focused slider out of sight. Observe the next key, then undo via Cancel.
		var old := values()
		var hidden: bool = not samples[-1].focus_visible
		var arrow := KEY_RIGHT if name_of(root.gui_get_focus_owner())=="hint_strength" else KEY_LEFT
		await press(arrow)
		await capture(tag+"_arrow")
		audit(not hidden or old==values() or samples[-1].focus_visible,"HIDDEN_EDIT",
			{"key":OS.get_keycode_string(arrow),"before":old,"after":values(),"focus":samples[-1].focus})
		if size.x==960:
			await press(KEY_TAB)
			focus("music")
			await capture("960_arrow_revealed")
			observed.hidden_key_pixels = changed_pixels("960_thumb_bottom","960_arrow",Rect2i(ui.settings_scroll.get_global_rect()))
		await drag_bottom()
		await toggle_mouse("input_hints",true)
		await toggle_mouse("contrast")
		await toggle_mouse("reduced_motion",true)
		await toggle_mouse("muted")
		match_effects(true,false,true,true,false)
		await capture(tag+"_mouse")
		check(slot_sha()==prior and shell.progress==before,section+" preview only")
		var start_cancel := cancelled
		await click(ui.buttons.cancel,6)
		if not returned("main"): return false
		check(cancelled==start_cancel+1 and slot_sha()==prior and shell.progress==before,section+" mouse cancel")
		match_effects(false,false,false,false,true)

		section = tag+"_keyboard"
		if not await open_panel(): return false
		await motion(Vector2(size.x-30,120))
		await tabs(1,4)
		await capture(tag+"_mute_focus")
		await press(KEY_SPACE)
		await tabs(5,5)
		await capture(tag+"_fullscreen_focus")
		await tabs(6,6)
		await press(KEY_SPACE)
		await tabs(7,7)
		await press(KEY_SPACE)
		await tabs(8,8)
		await press(KEY_SPACE)
		await capture(tag+"_input_focus")
		if size.x==960:
			await press(KEY_TAB)
			await capture("960_input_blur")
			var box := Rect2i(button("input_hints").get_global_rect())
			var clip := Rect2i(ui.settings_scroll.get_global_rect())
			var row_delta := changed_pixels("960_input_focus","960_input_blur",box)
			observed.focus_pixels = {"row":row_delta,"list":changed_pixels("960_input_focus","960_input_blur",clip),
				"row_box":str(box),"clip_box":str(clip)}
			audit(row_delta>0,"FOCUS_OUTSIDE_ROW",observed.focus_pixels)
			await press(KEY_TAB,true)
			focus("input_hints")
		match_effects(true,false,true,true,false)
		await tabs(9,10)
		await capture(tag+"_cancel_focus")
		for i in range(9,3,-1):
			await press(KEY_TAB,true)
			focus(FIELDS[i])
		await press(KEY_ESCAPE)
		if not returned("main"): return false
		match_effects(false,false,false,false,true)
		check(cancelled==start_cancel+2 and slot_sha()==prior and shell.progress==before,section+" Esc rollback")
		if size.x in [900,960,1280]:
			if not await window_cycle(size,size.x==960): return false
	section = "help"
	root.size = Vector2i(960,720)
	await frames(7)
	if not await open_panel(): return false
	var count := applied
	await press(KEY_ENTER)
	await capture("enter_master")
	observed.enter_master = {"apply":applied,"still_open":shell.settings_open}
	if not shell.settings_open: return false
	await tabs(1,4)
	await press(KEY_ENTER)
	await capture("enter_mute")
	observed.enter_mute = {"apply":applied,"still_open":shell.settings_open,"muted":AudioServer.is_bus_mute(0)}
	audit(not shell.settings_open or applied!=count or not AudioServer.is_bus_mute(0),"ENTER_SCOPE",{"from_slider":observed.enter_master,"from_checkbox":observed.enter_mute})
	await press(KEY_ESCAPE)
	if not returned("main"): return false
	if not await fullscreen_saved(): return false
	section = "commit"
	var previous := applied
	if not await open_panel(): return false
	await tabs(1,3)
	await press(KEY_RIGHT)
	await drag_bottom()
	await toggle_mouse("reduced_motion")
	await toggle_mouse("contrast",true)
	await toggle_mouse("input_hints")
	await press(KEY_TAB)
	focus("apply")
	await capture("before_apply")
	await press(KEY_ENTER,false,7)
	if not returned("main"): return false
	check(applied==previous+1 and slot_sha()!="" and shell.progress.settings.game_feel.hint_strength==2,"Enter applies from Apply")
	match_effects(false,false,true,true,false)
	if not await open_panel(): return false
	await drag_bottom()
	await capture("reopened")
	match_effects(false,false,true,true,false)
	await click(ui.buttons.cancel)
	return returned("main")

func window_cycle(size: Vector2i, pointer: bool) -> bool:
	section = str(size.x)+"_window"
	var original := slot_sha()
	var saved: Dictionary = shell.progress.duplicate(true)
	if not await open_panel(): return false
	if pointer:
		await drag_bottom()
		await toggle_mouse("muted")
		await toggle_mouse("fullscreen",true)
	else:
		await tabs(1,4)
		await press(KEY_SPACE)
		await tabs(5,5)
		await press(KEY_SPACE,false,10)
	await capture(section+"_full")
	layout_check()
	match_effects(true,true,false,false,true)
	focus("fullscreen")
	check(original==slot_sha() and shell.progress==saved,section+" fullscreen remains preview")
	if pointer:
		await click(ui.buttons.cancel,10)
	else:
		await press(KEY_ESCAPE,false,10)
	if not returned("main"): return false
	match_effects(false,false,false,false,true)
	await capture(section+"_restored")
	check(root.size==size and original==slot_sha() and shell.progress==saved,section+" size and durable state restored")
	if not await open_panel(): return false
	await drag_bottom()
	match_effects(false,false,false,false,true)
	await capture(section+"_reopened")
	await press(KEY_ESCAPE)
	return returned("main")

func fullscreen_saved() -> bool:
	section = "saved_full"
	if not await open_panel(): return false
	await tabs(1,5)
	await press(KEY_SPACE,false,9)
	await click(ui.buttons.apply,8)
	if not returned("main"): return false
	var full_sha := slot_sha()
	check(root.mode==Window.MODE_FULLSCREEN and shell.progress.settings.fullscreen,"fullscreen applied")
	if not await open_panel(): return false
	await toggle_mouse("fullscreen")
	await capture("windowed_preview")
	await press(KEY_TAB)
	focus("reduced_motion")
	await capture("windowed_tab")
	match_effects(false,false,false,false,true)
	await press(KEY_ESCAPE,false,10)
	if not returned("main"): return false
	check(slot_sha()==full_sha and root.mode==Window.MODE_FULLSCREEN,"cancel windowed returns to saved fullscreen")
	if not await open_panel(): return false
	await capture("saved_fullscreen")
	await toggle_mouse("fullscreen",true)
	await click(ui.buttons.apply,8)
	if not returned("main"): return false
	check(root.mode==Window.MODE_WINDOWED and not shell.progress.settings.fullscreen,"restore windowed")
	await capture("saved_windowed")
	return true

func effects() -> bool:
	section = "cold"
	root.size = Vector2i(960,720)
	await frames(10)
	match_effects(false,false,true,true,false)
	check(host.options.hint_strength==2 and shell.progress.settings.sfx==1.0,"cold restored clean values")
	var pose: Transform3D = view.backdrop.debug_state().pose
	await frames(18)
	check(pose.is_equal_approx(view.backdrop.debug_state().pose),"cold reduced menu model held still")
	if not await open_panel(): return false
	await drag_bottom()
	match_effects(false,false,true,true,false)
	await capture("cold_bottom")
	await click(ui.buttons.cancel)
	if not returned("main"): return false
	await click(host.lab_entry,12)
	if not host.lab_active or not shell.adapter.level.runtime.is_loaded(): return false
	if not await lab_motion(true): return false
	if not await pause_panel(): return false
	await tabs(1,6)
	await press(KEY_SPACE)
	await tabs(7,7)
	await press(KEY_SPACE)
	await tabs(8,8)
	await press(KEY_SPACE)
	await click(ui.buttons.apply,6)
	if not returned("pause"): return false
	await press(KEY_ESCAPE)
	await press(KEY_R,false,10)
	if not await lab_motion(false): return false
	var guide: Label = shell.adapter.level._guide
	await press(KEY_R,false,10)
	var prior: Dictionary = host.options.duplicate(true)
	var old_text := guide.text
	if not await pause_panel(): return false
	await drag_bottom()
	await toggle_mouse("input_hints")
	await click(ui.buttons.apply,6)
	if not returned("pause"): return false
	await press(KEY_ESCAPE,false,5)
	prior.input_hints = false
	check(host.options==prior,"isolated lab input toggle")
	await capture("lab_only_hints_off")
	observed.lab_same_guide = guide.is_visible_in_tree() and old_text==guide.text
	await press(KEY_F,false,10)
	check(shell.adapter.level.presenter.snapshot().phase=="FALL" and not ui.input_label.is_visible_in_tree(),"only hints off hides Fall controls")
	await shot("lab_only_hints_off_fall")
	await frames(110)
	await press(KEY_ESCAPE)
	if view.screen!="pause": return false
	await click(view.buttons.main,6)
	if view.screen!="main": return false
	if not await open_panel(): return false
	await drag_bottom()
	await toggle_mouse("input_hints")
	await click(ui.buttons.apply,6)
	if not returned("main"): return false
	await click(view.buttons.new,15)
	if view.screen!="playing" or shell.current_id!=L01: return false
	return await classic_checks()

func pause_panel() -> bool:
	await press(KEY_ESCAPE,false,5)
	if view.screen!="pause": return false
	return await open_panel()

func lab_motion(reduced: bool) -> bool:
	section = "lab_reduced" if reduced else "lab_normal"
	var lab: Node = shell.adapter.level
	check(lab.presenter.reduced_motion_enabled()==reduced and host.options.input_hints!=reduced,section+" route")
	var guide: Label = lab._guide
	var state: Dictionary = lab.runtime.get_state()
	var pose: Transform3D = lab.actor.transform
	var count: int = lab.runtime.get_commit_count()
	await capture(section+"_idle")
	observed[section+"_guide"] = {"visible":guide.is_visible_in_tree(),"text":guide.text,"hints":host.options.input_hints}
	audit(host.options.input_hints or not (guide.is_visible_in_tree() and guide.text.contains("F")),"LAB_GUIDE",observed[section+"_guide"])
	await press(KEY_D,false,3)
	check(lab.presenter.snapshot().phase=="EDGE" and not ui.feedback_panel.visible,section+" real edge without popup")
	var neutral := pose.is_equal_approx(lab.actor.transform)
	check(neutral==reduced and lab.runtime.get_state()==state,section+" recoil and state")
	await shot(section+"_edge")
	await frames(40)
	check(lab.presenter.snapshot().phase=="IDLE" and pose.is_equal_approx(lab.actor.transform),section+" settled")
	await press(KEY_F,false,1)
	if lab.presenter.snapshot().phase!="FALL": return false
	var tilt := 0.0
	var start := pose.basis.get_rotation_quaternion()
	var visible: bool = ui.input_label.is_visible_in_tree()
	check(ui.feedback_panel.visible and visible==host.options.input_hints,section+" scoped Fall controls")
	for i in 145:
		var phase: String = lab.presenter.snapshot().phase
		if phase=="IDLE": break
		if phase=="FALL":
			var angle := rad_to_deg(start.angle_to(lab.actor.transform.basis.get_rotation_quaternion()))
			tilt = maxf(angle,tilt)
			if i==8: await shot(section+"_fall")
		await process_frame
	var end: Dictionary = lab.runtime.get_state()
	check(lab.presenter.snapshot().phase=="IDLE" and lab.runtime.get_commit_count()==count+1
		and end.player.location.cube_id==&"target" and end.player.orientation==state.player.orientation,section+" native landing")
	check((tilt<0.1)==reduced,section+" tilt reduction")
	observed[section] = {"edge_neutral":neutral,"max_fall_tilt_degrees":tilt,"fall_key_label_visible":visible,
		"source":state.player,"landing":end.player,"commits":lab.runtime.get_commit_count()-count}
	return true

func classic_checks() -> bool:
	section = "classic"
	var level: Node = shell.adapter.level
	var hud: CanvasLayer = level.approved_hud
	var original := slot_sha()
	var size := root.size
	check(hud.footer.is_visible_in_tree() and not hud.footer.text.is_empty(),"L01 controls on")
	await capture("l01_on")
	var prior: Dictionary = host.options.duplicate(true)
	var objective: String = hud.objective_label.text
	observed.l01_initial = {"footer":hud.footer.is_visible_in_tree(),"objective":objective,"contrast":hud._contrast,
		"reduced":level.presenter._reduced_motion}
	if not await pause_panel(): return false
	await drag_bottom()
	await toggle_mouse("reduced_motion",true)
	await toggle_mouse("contrast")
	await toggle_mouse("input_hints",true)
	await toggle_mouse("fullscreen")
	await capture("paused_preview")
	check(level.presenter._reduced_motion and hud._contrast and not hud.footer.visible,"paused preview received")
	await click(ui.buttons.cancel,10)
	if not returned("pause"): return false
	check(slot_sha()==original and root.size==size and root.mode==Window.MODE_WINDOWED,"cancel returns to paused window unchanged")
	check(not level.presenter._reduced_motion and not hud._contrast and hud.footer.visible,"paused options restored")
	await press(KEY_ESCAPE,false,5)
	await capture("l01_cancelled")
	if not await pause_panel(): return false
	await drag_bottom()
	await toggle_mouse("input_hints")
	await click(ui.buttons.apply,5)
	if not returned("pause"): return false
	await press(KEY_ESCAPE,false,7)
	prior.input_hints = false
	check(host.options==prior and not hud.footer.is_visible_in_tree(),"L01 only HUD controls off")
	await capture("l01_off")
	audit(not (hud.objective_label.is_visible_in_tree() and hud.objective_label.text==objective and objective.contains("WASD")),
		"L01_OBJECTIVE",{"text":hud.objective_label.text})
	if not await pause_panel(): return false
	await drag_bottom()
	await toggle_mouse("reduced_motion")
	await toggle_mouse("contrast")
	await click(ui.buttons.apply,5)
	if not returned("pause"): return false
	await press(KEY_ESCAPE,false,7)
	check(level.presenter._reduced_motion and hud._contrast and not hud.footer.is_visible_in_tree(),"L01 applied accessibility")
	await capture("l01_contrast")
	observed.classic = {"footer":hud.footer.text,"footer_visible":hud.footer.is_visible_in_tree(),
		"cue_alpha":hud._strip.modulate.a,"contrast":hud._contrast,"reduced":level.presenter._reduced_motion}
	await press(KEY_ESCAPE,false,4)
	if view.screen!="pause": return false
	await click(view.buttons.main,6)
	return view.screen=="main"
