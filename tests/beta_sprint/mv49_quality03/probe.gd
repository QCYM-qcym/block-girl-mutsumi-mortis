extends SceneTree

const Store = preload("res://game/shell/save_store.gd")
var shell
var out := OS.get_environment("MV49_OUT")
var checks := 0
var failures := []
var frames := {}
var rows := []
var save := ""

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("FAIL: ", label)

func wait_frames(n := 6) -> void:
	for i in n: await process_frame

func click(control: Control) -> void:
	check(control.is_visible_in_tree() and not control.disabled, "enabled " + control.name)
	var point := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	Input.parse_input_event(motion)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
	await wait_frames()

func tap(code: int) -> void:
	for down in [true,false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = down
		Input.parse_input_event(key)
		await process_frame
	await wait_frames(2)

func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var path := out.path_join(label + ".png")
	check(root.get_texture().get_image().save_png(path) == OK, label + " viewport")
	frames[label] = FileAccess.get_sha256(path)

func wheel(scroll: ScrollContainer, down: bool) -> void:
	var at := scroll.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = at
	Input.parse_input_event(motion)
	await wait_frames(2)
	for i in 12:
		for pressed in [true,false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
			event.factor = 1
			event.position = at
			event.global_position = at
			event.pressed = pressed
			Input.parse_input_event(event)
			await process_frame
		await wait_frames(2)

func menu(world: int) -> void:
	var view = shell.view
	var ui = shell.game_feel.ui
	var tag := str(root.size.x) + "_" + str(world)
	await click(view.world_buttons[world])
	await wait_frames(15)
	var bg = view.backdrop
	var state: Dictionary = bg.debug_state()
	var model = bg._character.get_node("Model")
	var meshes: Array = model.find_children("*","MeshInstance3D",true,false)
	check(state.world_layer == world and state.active and state.rendering,tag+" active model")
	check(("WAKABA" if world == 0 else "MORTIS") in state.model_path and meshes.size() > 0,tag+" model")
	check(bg._viewport.size.x > 0 and bg._viewport.size.y > 0 and bg._camera.current,tag+" viewport")
	for index in [2,3]:
		await click(view._toolbar.get_child(index))
		check(bg._hold > 0 and (bg._target.x != 0 if index == 2 else bg._target.y != 0),tag+" motion")
	await shot(tag+"_model")
	var before := FileAccess.get_sha256(save)
	var options: Dictionary = shell.game_feel.options.duplicate(true)
	await click(view.buttons.settings)
	check(ui.settings_open and shell.settings_open and ui._presentation_world == world,tag+" settings")
	var scroll: ScrollContainer = ui.settings_scroll
	var bar := scroll.get_v_scroll_bar()
	var values := JSON.stringify([ui._draft,ui._options,shell.game_feel.options])
	await wheel(scroll,true)
	var bottom := bar.value
	check(bar.visible and bottom > 0 and absf(bottom-bar.max_value+bar.page)<1,tag+" bottom")
	check(JSON.stringify([ui._draft,ui._options,shell.game_feel.options]) == values,tag+" wheel values")
	for item in [ui.buttons.cancel,ui.buttons.apply,shell.game_feel.extra_controls.input_hints]:
		check(root.get_visible_rect().encloses(item.get_global_rect()),tag+" in bounds "+item.name)
	await shot(tag+"_bottom")
	await click(shell.game_feel.extra_controls.input_hints)
	check(shell.game_feel.options.input_hints != options.input_hints,tag+" preview")
	await wheel(scroll,false)
	check(bar.value < 1,tag+" top")
	await click(ui.buttons.cancel)
	check(not shell.settings_open and view.screen == "main" and view._world_layer == world,tag+" cancel")
	check(shell.game_feel.options == options and FileAccess.get_sha256(save) == before,tag+" rollback")
	rows.append({"tag":tag,"model":state.model_path,"meshes":meshes.size(),"bottom":bottom,"layer":view._world_layer})
	print("MV49 ",tag," ",state.model_path," bottom=",bottom)

func chapter(index: int) -> void:
	var spatial := index == 5
	var id: String = shell.catalog.entries[index].id
	await click(shell.view.buttons.select)
	await wait_frames()
	var button = shell.view.buttons["level:"+id]
	button.grab_focus()
	await wait_frames()
	await tap(KEY_ENTER)
	await wait_frames(18)
	check(shell.current_id == id and shell.state == shell.State.PLAYING,"entry "+id)
	var level = shell.adapter.level
	var hud = level.hud if spatial else level.approved_hud
	if spatial: await tap(KEY_H)
	for key in ([KEY_D] if spatial else [KEY_W,KEY_W,KEY_W]):
		await tap(key)
		await wait_frames(44)
	var cue: String = hud._strip.text
	var extra := "转换标记只管脚下这一格。" if spatial else "切换时，脚下的位置不变。"
	check(hud.visible and hud._strip.modulate.a > 0.9 and cue.ends_with("\n"+extra),id+" enhanced")
	check(hud._strip.get_visible_line_count() == hud._strip.get_line_count(),id+" fits")
	for item in [hud.title_label,hud.objective_label,hud._strip,hud.footer]:
		check(root.get_visible_rect().grow(1).encloses(item.get_global_rect()),id+" bounds "+item.name)
	await shot(id)
	rows.append({"tag":id,"cue":cue,"objective":hud.objective_label.text,"size":str(root.size)})
	if spatial:
		await tap(KEY_H)
		check(hud._strip.modulate.a == 0 and not extra in hud._strip.text,"H clears extra")
	await tap(KEY_ESCAPE)
	await click(shell.view.buttons.main)
	check(shell.view.screen == "main" and shell.view.backdrop.debug_state().active,"restored menu")

func run() -> void:
	if not out.begins_with("E:/godot/qa/mv49-quality03-") or not OS.get_user_data_dir().replace("\\","/").begins_with(out + "/profile/APPDATA/"):
		quit(2)
		return
	shell = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	save = ProjectSettings.globalize_path(shell.save_path)
	var catalog = load("res://game/shell/level_catalog.gd").new()
	var store := Store.new(shell.save_path,catalog.first_id())
	var fixture := store.defaults()
	fixture.unlocked = catalog.entries.map(func(item): return item.id)
	if not save.replace("\\","/").begins_with(out+"/profile/APPDATA/") or FileAccess.file_exists(save) or not store.save(fixture):
		quit(2)
		return
	root.add_child(shell)
	await wait_frames(24)
	for size in [Vector2i(900,700),Vector2i(960,720)]:
		root.size = size
		await wait_frames(10)
		check(root.size == size,"actual small window")
		for world in [0,1]: await menu(world)
	await click(shell.view.buttons.settings)
	var ui = shell.game_feel.ui
	ui.sliders.hint_strength.grab_focus()
	await tap(KEY_RIGHT)
	await click(ui.buttons.apply)
	check(store.load_save().settings.game_feel.hint_strength == 2,"saved enhanced")
	root.size = Vector2i(900,700)
	await wait_frames()
	for index in [0,5]: await chapter(index)
	var report := {"checks":checks,"failures":failures,"frames":frames,"rows":rows,"pid":OS.get_process_id(),
		"display":DisplayServer.get_name(),"method":RenderingServer.get_current_rendering_method(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"save":save,"digest":FileAccess.get_sha256(save)}
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	shell.call_deferred("request_quit")
