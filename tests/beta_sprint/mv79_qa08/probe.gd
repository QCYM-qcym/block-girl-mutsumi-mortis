extends "res://tests/beta_sprint/spatial_formal/shell_lifecycle.gd"
## Reuse real campaign progression and mv66_qa08 staging.
const SIZES := [Vector2i(900,900),Vector2i(960,720),Vector2i(1280,720),Vector2i(1920,1080)]
var rows := []
var hashes := {}
var initial := Vector2i(960,720)
var view
var cold := false

func run() -> void:
	evidence = OS.get_environment("MV79_OUT")
	cold = evidence.get_file()=="cold"
	save_path = "user://mv79_qa08/ten.json"
	if not evidence.begins_with("E:/godot/qa/mv79-qa08-") or FileAccess.file_exists(save_path)!=cold \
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
	await fit(initial)
	if cold: await review()
	else: await fresh_process()
	check(shell.store.load_save().completed==expected,"ten complete")
	var f := FileAccess.open(evidence.path_join("report.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"boot":boot,"end":FileAccess.get_sha256(save_path),"frames":hashes,"checks":checks,"failures":failures,"rows":rows,"goals":completions},"\t"))
	f.close()
	game = null
	shell.call_deferred("request_quit")

func fit(size: Vector2i) -> void:
	root.size=size
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	check(root.size==size,"viewport")

func action(id: String) -> void:
	if not cold:
		if id=="main": await sweep_page("locked")
		if id=="next": await sweep_page("goal"+str(expected.find(shell.current_id)))
	await super.action(id)
	await delay(0.22)

func menu_capacity() -> void:
	await sweep_page("final")

func sweep_page(page: String) -> void:
	for size in SIZES:
		await fit(size)
		await capture(page)
	await fit(initial)

func review() -> void:
	check(shell.progress.completed==expected and shell.progress.recent==expected.back(),"earned cold")
	for size in SIZES:
		await fit(size)
		for layer in [0,1]:
			view.world_buttons[layer].pressed.emit()
			await delay(0.3)
			check(view._world_layer==layer and not view.buttons.continue.disabled,"continue available")
			await capture("main"+str(layer))
			await action("select")
			for i in expected.size():
				var row = view.buttons["level:"+expected[i]]
				check(not row.disabled and row.completed,"completed "+expected[i])
				if i==0: row.grab_focus()
				else:
					await key(KEY_DOWN,true)
					await key(KEY_DOWN,false)
				await delay(0.08)
				check(row.has_focus() and view._select_scroll.get_global_rect().grow(1).encloses(row.get_global_rect()),"focus "+expected[i])
				if i in [0,5,9]: await capture("catalog%d_%d"%[layer,i])
			await action("main")
	shell.open_settings()
	shell.game_feel.extra_controls.contrast.button_pressed=false
	shell.game_feel.extra_controls.input_hints.button_pressed=true
	shell.save_settings()
	await delay(0.4)
	check(not view._contrast,"standard colors")
	for size in SIZES:
		await fit(size)
		view.world_buttons[0].pressed.emit()
		await delay(0.3)
		await capture("standard")
		view._toolbar.get_child(1).grab_focus()
		await delay(0.18)
		await capture("switch")
	await action("continue")
	check(shell.current_id==expected.back(),"continue S05")
	await spatial_route()
	await delay(0.4)
	await sweep_page("continued")
	await action("replay")
	await spatial_route()
	await delay(0.4)
	await sweep_page("replayed")
	await action("select")
	await action("level:"+expected[0])
	game=shell.adapter.level
	await route_l01("again")
	await delay(0.4)
	await sweep_page("again")
	await action("main")
	await sweep_page("recentL01")
	await action("select")
	await action("level:"+expected[4])
	game=shell.adapter.level
	var recipes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/beta_sprint/shell_batch_02/delivered_routes.json"))
	await delivered_route(recipes.routes[expected[4]])
	await delay(0.5)
	await sweep_page("L05repeat")
	await action("next")
	check(shell.current_id==expected[5],"replay next enters S01")
	shell.pause_game()
	await action("main")
	await sweep_page("recentS01")
	check(completions.size()==4,"four goals")
	for item in completions: check(item.real_goal,"goal")

func capture(page: String) -> void:
	await RenderingServer.frame_post_draw
	var tag := str(root.size.x)+"_"+page
	var labels := []
	for info in view._rows:
		var item = info.node
		if not item.has_method("_text_end") or not item.is_visible_in_tree(): continue
		for label in [item._title,item._detail]:
			if not label.is_visible_in_tree(): continue
			var font_size: int = label.get_theme_font_size("font_size")
			var width: float = label.get_theme_font("font").get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
			labels.append([label.text,font_size,label.size.x-width,label.get_line_count(),label.get_visible_line_count(),str(label.get_global_rect())])
	var image := root.get_texture().get_image()
	var path := evidence.path_join(tag+".png")
	check(image.get_size()==root.size and image.save_png(path)==OK,tag)
	hashes[tag]=FileAccess.get_sha256(path)
	var caption = view._preview_caption_line
	rows.append({"tag":tag,"size":str(root.size),"screen":view.screen,"subtitle":view._subtitle.text,
		"caption":caption.text if caption.is_visible_in_tree() else "","rect":str(caption.get_global_rect()),
		"color":caption.get_theme_color("font_color").to_html(),"rows":labels})
