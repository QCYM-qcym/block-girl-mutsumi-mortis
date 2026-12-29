extends SceneTree
const View = preload("res://game/shell/visual_02/menu_view.gd")
const Catalog = preload("res://game/shell/level_catalog.gd")
var view
var evidence := ""
var checks := 0
var failures: Array[String] = []
var events: Array[Dictionary] = []
var snapshots: Array[Dictionary] = []
var entries: Array[Dictionary] = []

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--evidence="): evidence = arg.trim_prefix("--evidence=")
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures.append(label); printerr("FAIL: ",label)

func settle() -> void:
	for frame in 6: await process_frame

func key(code: int) -> void:
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code; event.physical_keycode = code; event.pressed = pressed
		Input.parse_input_event(event); await process_frame
	await settle()

func click(control: Control) -> void:
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = control.get_global_rect().get_center(); event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT; event.pressed = pressed
		Input.parse_input_event(event); await process_frame
	await settle()

func payload() -> Dictionary:
	var unlocked: Array = []; var completed: Array = []
	for index in 6: unlocked.append(entries[index].id)
	for index in 5: completed.append(entries[index].id)
	return {"entries":entries,"unlocked":unlocked,"completed":completed,"recent":entries[5].id,"can_continue":true,"writable":true}

func record(label: String) -> void:
	var rows: Array = []
	for id in view.buttons:
		var button = view.buttons[id]
		rows.append({"id":id,"text":button.display_text if button.get("display_text") != null else button.text,"detail":button.get("detail"),"disabled":button.disabled})
	snapshots.append({"case":label,"area":root.size,"heading":view.heading.text,"subtitle":view._subtitle.text,"rows":rows,"focus":str(root.gui_get_focus_owner().get_path()) if root.gui_get_focus_owner() else ""})

func run() -> void:
	root.size = Vector2i(1280,720)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var catalog = Catalog.new()
	for entry in catalog.entries:
		var copy: Dictionary = entry.duplicate(true); copy.available = catalog.is_available(entry.id); entries.append(copy)
	check(entries.size() == 10,"real registered catalog contains ten levels")
	view = View.new(); root.add_child(view)
	view.action_requested.connect(func(action: String,id: String): events.append({"action":action,"id":id}))
	await settle()
	view.show_screen("select",payload()); await settle()
	var headers: Array = []
	for child in view.body.get_children():
		if child.get_meta("chapter_header",false): headers.append(child)
	check(headers.size() == 2,"ten-level select displays two distinct chapter summaries")
	if headers.size() == 2:
		check(headers[0].get_meta("completed") == 5 and headers[0].get_meta("total") == 5,"first chapter shows actual5/5")
		check(headers[1].get_meta("completed") == 0 and headers[1].get_meta("total") == 5,"second chapter shows actual0/5")
	check("上次游玩" in view.buttons["level:"+entries[5].id].detail,"recent level has explicit noncolor position label")
	check(root.gui_get_focus_owner() == view.buttons["level:"+entries[5].id],"select initially focuses actual recent playable row")
	check(view.buttons["level:"+entries[0].id].disabled == false and view.buttons["level:"+entries[6].id].disabled,"completed replay and locked gating preserved")
	check(view._select_scroll.scroll_vertical > 0,"recent in chapter two is scrolled into view")
	await key(KEY_DOWN)
	check(root.gui_get_focus_owner() == view.buttons.main,"native Down moves from last playable row to return navigation")
	await key(KEY_UP)
	check(root.gui_get_focus_owner() == view.buttons["level:"+entries[5].id],"native Up returns to recent; locked rows are skipped")
	await key(KEY_ENTER)
	check(events.back() == {"action":"level","id":entries[5].id},"native Enter preserves exact level ID")
	record("two chapters and recent")
	var main_data := payload()
	view.show_screen("main",main_data); await settle()
	check("5 / 10" in view._subtitle.text,"main progress reflects supplied completed intersection")
	check(entries[5].title in view.buttons.continue.detail,"continue identifies actual last level")
	check(view.world_buttons.size() == 2 and view.backdrop.visible,"approved character and world buttons retained")
	record("main progress")
	var final := payload()
	final.current_id = entries[9].id; final.has_next = false; final.saved = false; final.title = entries[9].title
	final.completed = entries.map(func(entry: Dictionary): return entry.id)
	view.show_screen("complete",final); await settle()
	check(view.heading.text == "旅程完成","identified final level has explicit journey ending")
	check(view.buttons.next.disabled and not view.buttons.select.disabled,"journey end preserves next gating and enabled catalog return")
	check(view.buttons.has("retry_save") and ("未" in view._subtitle.text),"journey ending never suppresses save failure/retry")
	check(root.gui_get_focus_owner() == view.buttons.select,"journey end focuses catalog return")
	view.buttons.select.pressed.emit(); view.buttons.replay.pressed.emit()
	check(events.slice(-2) == [{"action":"select","id":""},{"action":"reset","id":""}],"completion buttons preserve original action contract")
	record("journey end unsaved")
	view.show_screen("complete",{"has_next":false,"saved":true,"title":"关卡"}); await settle()
	check(view.heading.text == "关卡完成","missing next alone never fabricates final journey identity")
	view.show_screen("main",{"can_continue":false,"writable":false}); await settle()
	check(view.buttons.new.disabled and view.buttons.continue.disabled,"legacy payload retains read-only and continue gating")
	view.show_screen("playing"); await settle()
	check(not view.overlay.visible and view.pause_button.visible,"runtime overlay semantics preserved")
	check(view._pause_surface.color.a < 1.0 and view._pause_surface.color.get_luminance() < 0.15,"pause carries its own dark translucent glass")
	check(view.pause_button._title.get_theme_color("font_color").get_luminance() > 0.6,"pause label is light over dark glass")
	check(view.pause_button.size.x <= 144 and view.pause_button.size.y >= 44,"pause remains compact with usable target")
	await click(view.pause_button)
	check(events.back() == {"action":"pause","id":""},"native pause hit target preserves original pause action")
	for repeat in 4:
		view.show_screen("select",payload()); await settle()
		check(view.focus_order.size() == 12,"page rebuild does not accumulate toolbar focus entries")
		var ids: Array = []
		for control in view.focus_order: ids.append(control.get_instance_id())
		var unique: Dictionary = {}
		for id in ids: unique[id] = true
		check(ids.size() == unique.size(),"focus loop contains no duplicate controls")
	var unavailable := payload()
	unavailable.entries = entries.duplicate(true); unavailable.entries[5].available = false
	view.show_screen("select",unavailable); await settle()
	check(view.buttons["level:"+entries[5].id].disabled and "场景不可用" in view.buttons["level:"+entries[5].id].detail,"recent unavailable scene stays disabled with explanation")
	check(root.gui_get_focus_owner() != view.buttons["level:"+entries[5].id],"unavailable recent is never auto focused")
	var nonfinal := payload()
	nonfinal.current_id = entries[4].id; nonfinal.title = entries[4].title; nonfinal.has_next = false; nonfinal.saved = true
	view.show_screen("complete",nonfinal); await settle()
	check(view.heading.text == "关卡完成" and view.buttons.next.disabled,"blocked next before final is never described as journey end")
	nonfinal.has_next = true
	view.show_screen("complete",nonfinal); await settle()
	check(entries[5].title in view.buttons.next.detail and not view.buttons.next.disabled,"chapter transition identifies destination without changing controller gating")
	view.set_accessibility({"reduced_motion":true,"contrast":true})
	view.set_world_layer(1)
	view.show_screen("select",payload()); await settle()
	check(view._world_layer == 1 and view._contrast and view._reduced_motion,"world/contrast/reduced motion remain available")
	check(view.buttons["level:"+entries[0].id].completed and view.buttons["level:"+entries[5].id].recent,"semantic state badges survive theme change")
	view.queue_free(); await settle()
	var result := {"checks":checks,"failures":failures,"snapshots":snapshots,"engine":Engine.get_version_info(),"pid":OS.get_process_id(),"display":DisplayServer.get_name(),"human_qa":"NOT_RUN","scope":"real MenuView/catalog with presentation fixtures; no gameplay/Save acceptance"}
	DirAccess.make_dir_recursive_absolute(evidence)
	var file := FileAccess.open(evidence.path_join("report.json"),FileAccess.WRITE); file.store_string(JSON.stringify(result,"\t")); file.close()
	print("MV30_UI07 checks=",checks," failures=",failures.size())
	quit(0 if failures.is_empty() else 1)
