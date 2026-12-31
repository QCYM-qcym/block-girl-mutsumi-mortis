extends "res://tests/beta_sprint/mv79_qa08/probe.gd"
## Reuse MV79's empty-slot guard and earned campaign; only exercise the live resize paths.
var ui

func run() -> void:
	evidence = OS.get_environment("MV81_OUT")
	cold = evidence.get_file()=="cold"
	save_path = "user://mv81_qa08/ten.json"
	if not evidence.begins_with("E:/godot/qa/mv81-qa08-") or FileAccess.file_exists(save_path)!=cold \
			or not OS.get_user_data_dir().replace("\\","/").begins_with(evidence.get_base_dir()+"/profile/APPDATA/") \
			or OS.get_cmdline_user_args()!=PackedStringArray(["--shell-save="+save_path]):
		quit(2)
		return
	var boot := FileAccess.get_sha256(save_path) if cold else ""
	for id in Factory.ids(): expected.append("spatial_"+str(id))
	change_scene_to_file("res://game/shell/game_feel_shell.tscn")
	await scene_changed
	shell = current_scene
	check(shell.store.path==save_path,"slot")
	shell.adapter.completed.connect(observe_completion)
	view=shell.view
	ui=shell.game_feel.ui
	await fit(initial)
	if cold: await review()
	else: await fresh_process()
	check(shell.store.load_save().completed==expected,"ten complete")
	var f := FileAccess.open(evidence.path_join("report.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"boot":boot,"end":FileAccess.get_sha256(save_path),"frames":hashes,"checks":checks,"failures":failures,"rows":rows,"goals":completions},"\t"))
	f.close()
	game = null
	shell.call_deferred("request_quit")

func settings_checks() -> void:
	pass # Keep defaults while earning progress.

func action(id: String) -> void:
	check(shell.view.buttons.has(id) and not shell.view.buttons[id].disabled,"progress "+id)
	shell.view.buttons[id].pressed.emit()
	await delay(0.22)

func menu_capacity() -> void:
	await capture("earned")

func pointer(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position=at
	event.global_position=at
	event.relative=at-root.get_mouse_position()
	Input.parse_input_event(event)
	await delay(0.1)

func click(item: Control) -> void:
	var at := item.get_global_rect().get_center()
	var inside := item.is_visible_in_tree() and root.get_visible_rect().has_point(at)
	check(inside,"visible click "+str(at))
	if not inside: return
	await pointer(at)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position=at
		event.global_position=at
		event.pressed=down
		event.button_index=MOUSE_BUTTON_LEFT
		event.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
		Input.parse_input_event(event)
		await process_frame
	await delay(0.3)

func inspect(tag: String, page: String, overlay: bool, wanted: Control=null) -> void:
	var bar: bool = not overlay and page in ["main","select"]
	var shade: bool = bar and view._world_layer==0
	check(shell.settings_open==overlay and ui.settings_panel.is_visible_in_tree()==overlay,tag+" overlay")
	check(view.screen==page,tag+" page")
	check(view._toolbar.is_visible_in_tree()==bar and view._preview_caption_line.is_visible_in_tree()==bar,tag+" bar")
	check(view._caption_shade.is_visible_in_tree()==shade,tag+" shade")
	check(view._caption_shade.mouse_filter==Control.MOUSE_FILTER_IGNORE,tag+" passive")
	var owner := root.gui_get_focus_owner()
	if wanted: check(owner==wanted,tag+" focus")
	if owner:
		check(owner.is_visible_in_tree() and root.get_visible_rect().grow(1).encloses(owner.get_global_rect()),tag+" visible")
		if overlay: check(ui.settings_panel.is_ancestor_of(owner),tag+" modal")
	if page=="select" and not overlay and owner and view.body.is_ancestor_of(owner):
		check(view._select_scroll.get_global_rect().grow(1).encloses(owner.get_global_rect()),tag+" scroll clip "+str(root.size))
	if shade:
		check(view._caption_shade.get_global_rect().end.y==root.size.y,tag+" anchored")
		var alpha: float = view._caption_shade.modulate.a
		check((alpha>0.8 and alpha<0.9) if root.size.x==960 else alpha==(1.0 if root.size.x==900 else 0.0),tag+" alpha")
	await capture(tag)
	rows.back()["clip"]=str(view._select_scroll.get_global_rect())
	if overlay and tag=="main_settings" and root.size.x==900:
		var raw: Image = view.backdrop._viewport.get_texture().get_image()
		var path := evidence.path_join("ground.png")
		check(raw.get_size()==root.size and raw.save_png(path)==OK,"backdrop")
		hashes["ground"]=FileAccess.get_sha256(path)
	rows.back().merge({"focus":str(owner.get_path()) if owner else "","focus_rect":str(owner.get_global_rect()) if owner else "",
		"overlay":shell.settings_open,"bar":view._toolbar.is_visible_in_tree(),"shade":view._caption_shade.is_visible_in_tree(),
		"alpha":view._caption_shade.modulate.a,"layer":view._world_layer,"scroll":view._select_scroll.scroll_vertical})

func cycle(tag: String, page: String, overlay: bool, wanted: Control) -> void:
	for index in [0,3,1,2,0]:
		await fit(SIZES[index])
		await inspect(tag+("_back" if index==0 and hashes.has("900_"+tag) else ""),page,overlay,wanted)

func settings(page: String, apply: bool) -> void:
	await click(view.buttons.settings)
	if not shell.settings_open:
		check(false,page+" open")
		return
	await cycle(page+"_settings",page,true,ui.sliders.master)
	await tap(KEY_TAB)
	await inspect(page+"_tab",page,true,ui.sliders.music)
	if apply: await click(ui.buttons.apply)
	else: await tap(KEY_ESCAPE)
	await inspect(page+"_closed",page,false,view.buttons.settings)

func review() -> void:
	check(shell.progress.completed==expected and shell.progress.recent==expected.back(),"earned cold")
	await fit(SIZES[0])
	await pointer(Vector2(850,200))
	await inspect("initial","main",false,view.buttons.new)
	await tap(KEY_DOWN)
	await cycle("continue","main",false,view.buttons.continue)
	await click(view.world_buttons[1])
	await inspect("inner","main",false)
	await click(view.world_buttons[0])
	await pointer(Vector2(850,100))
	await inspect("surface","main",false)
	await tap(KEY_TAB)
	await cycle("switch","main",false,view.world_buttons[1])
	await settings("main",false)
	await click(view.buttons.select)
	var last = view.buttons["level:"+expected.back()]
	check(last.has_focus(),"recent auto focus")
	await delay(0.3)
	await cycle("last","select",false,last)
	await tap(KEY_DOWN)
	await tap(KEY_DOWN)
	await cycle("select_focus","select",false,view.buttons.settings)
	await delay(0.9)
	await inspect("select_wait","select",false,view.buttons.settings)
	await tap(KEY_ENTER)
	await inspect("select_enter","select",true,ui.sliders.master)
	await tap(KEY_ESCAPE)
	await inspect("select_cancel","select",false,view.buttons.settings)
	await settings("select",true)
	await tap(KEY_ESCAPE)
	await inspect("returned","main",false)
	await click(view.buttons.continue)
	if shell.state!=shell.State.PLAYING:
		check(false,"continue")
		return
	var level = shell.adapter.level
	var state = level.host.runtime.get_state().duplicate(true)
	await tap(KEY_ESCAPE)
	await inspect("pause","pause",false)
	await settings("pause",false)
	await tap(KEY_ESCAPE)
	await inspect("resumed","playing",false)
	check(shell.state==shell.State.PLAYING and level.host.runtime.get_state()==state,"S05 preserved")
	await tap(KEY_ESCAPE)
	await click(view.buttons.main)
	await inspect("home","main",false)
