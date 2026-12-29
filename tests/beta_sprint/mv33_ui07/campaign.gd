extends "res://tests/beta_sprint/mv30_quality03/progression.gd"
## Three independent graphical processes share only their own naturally earned save.
var shots: Array[Dictionary] = []
var view

func run() -> void:
	campaign_stage = OS.get_environment("MV33_STAGE")
	evidence = OS.get_environment("MV33_OUT").replace("\\","/")
	var sandbox := OS.get_environment("APPDATA").replace("\\","/")
	save_path = "user://beta_sprint/spatial_formal/mv33_ui07.json"
	check(campaign_stage in ["fresh","continue","cold"],"explicit stage")
	check(sandbox.begins_with("E:/godot/qa/mv33-ui07-") and sandbox.ends_with("/profile/APPDATA")
		and evidence == sandbox.get_base_dir().get_base_dir().path_join(campaign_stage),"isolated QA folder")
	check(OS.get_user_data_dir().replace("\\","/").begins_with(sandbox+"/"),"private user data")
	check(DisplayServer.get_name()=="Windows" and RenderingServer.get_current_rendering_method()=="forward_plus",
		"Windows Forward+")
	check(FileAccess.file_exists(save_path) == (campaign_stage != "fresh"),"only earned progress survives")
	if not failures.is_empty():
		quit(1)
		return
	if campaign_stage != "fresh": boot_save_sha = FileAccess.get_sha256(save_path)
	for id in Factory.ids(): expected.append("spatial_"+str(id))
	shell = load("res://game/shell/game_feel_shell.tscn").instantiate()
	shell.save_path = save_path
	root.add_child(shell)
	view = shell.view
	shell.adapter.completed.connect(observe_completion)
	loaded_progress = shell.progress.duplicate(true)
	check(not shell.store.read_only and shell.store.last_error.is_empty(),"primary load")
	check(shell.catalog.entries.size() == 10 and view.screen == "main","formal launch")
	root.size = Vector2i(960,720)
	await frames()
	await capture("main")
	if campaign_stage == "fresh":
		await fresh_process()
	else:
		await continue_process()
	if campaign_stage == "cold" and failures.is_empty():
		await replay_and_review()
	await finish()

func frames() -> void:
	for frame in 6: await process_frame

func action(id: String) -> void:
	await super.action(id)
	# Render the actual level at gameplay size before its process is suspended.
	if shell.state == shell.State.PLAYING and shell.current_id == expected[9]:
		root.size = Vector2i(1920,1080) if campaign_stage == "continue" else Vector2i(960,720)
		await frames()

func press(code: int) -> void:
	await key(code,true)
	await key(code,false)
	await frames()

func click(control: Control) -> void:
	check(control.is_visible_in_tree() and not control.disabled,"usable mouse target")
	var point := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	Input.parse_input_event(motion)
	await process_frame
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
	await frames()

func checkpoint(index: int,label: String) -> void:
	await super.checkpoint(index,label)
	await frames()
	check(view.screen == "complete","actual completion page")
	if index < 9:
		check(view.heading.text == "关卡完成" and not "全部章节" in view._subtitle.text,"partial progress is not the ending")
		check(view.buttons.next.visible and view.buttons.next.has_focus(),"next retained for unplayed successor")
		if index in [2,3,4]:
			var presenter = shell.adapter.level.presenter
			check(not presenter.get_node("EndpointPair").is_visible_in_tree(), "hide pair behind result")
			for mark in presenter.link_markers:
				check(not mark.node.is_visible_in_tree(), "hide endpoint behind result")
		if index in [4,5,8]: await capture("partial_"+str(index))
		return
	check(view.heading.text == "旅程完成" and "全部章节" in view._subtitle.text and "10 / 10" in view._subtitle.text,
		"all ten registered IDs appear as completed")
	check(not view.buttons.next.visible and not view.buttons.next in view.focus_order,"no terminal Next")
	check(view.buttons.select.has_focus() and view.buttons.replay.visible,"review and replay")
	await capture("goal")
	for size in [Vector2i(1920,1080),Vector2i(1280,720),Vector2i(900,700),Vector2i(960,720)]:
		root.size = size
		await frames()
		check(root.size == size,"actual resolution")
		check(view._subtitle.get_line_count() == 3,"title, total and save each fit one line")
		for row in view.body.get_children():
			if not row.visible: continue
			check(view._select_scroll.get_global_rect().grow(1).encloses(row.get_global_rect()),"completion content fully visible")
			for caption in row.find_children("*","Label",true,false):
				if not caption.is_visible_in_tree(): continue
				var font: Font = caption.get_theme_font("font")
				var px: int = caption.get_theme_font_size("font_size")
				check(font.get_string_size(caption.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x <= caption.size.x+1
					and font.get_height(px) <= caption.size.y+1,"label fits "+caption.text)
		await capture("ending_%dx%d" % [size.x,size.y])

func replay_and_review() -> void:
	check(view.buttons.select.has_focus(),"review focused after completing S05 again")
	await press(KEY_TAB)
	check(view.buttons.replay.has_focus(),"Tab reaches replay")
	await click(view.buttons.replay)
	check(shell.state == shell.State.PLAYING and shell.current_id == expected[9],"mouse replays S05")
	if not failures.is_empty(): return
	root.size = Vector2i(900,700)
	await frames()
	await spatial_route()
	await frames()
	check(shell.state == shell.State.LEVEL_COMPLETE and goal_records.size() == 2,"second S05 Goal")
	check(view.heading.text == "旅程完成" and not "首次" in view._subtitle.text and not view.buttons.next.visible,
		"replaying final retains the status without a first-clear announcement")
	await capture("replay_goal")
	await press(KEY_ENTER)
	check(view.screen == "select" and "全部章节" in view._subtitle.text and "重玩" in view._subtitle.text,
		"keyboard opens completed catalog")
	if not failures.is_empty(): return
	check(view.buttons["level:"+expected[9]].has_focus(),"recent S05 focused")
	var chapters := 0
	for row in view.body.get_children():
		if row.get_meta("chapter_header",false):
			chapters += 1
			check(row.completed == 5 and row.total == 5,"review has five actual completions per chapter")
	check(chapters == 2,"review both chapters")
	for id in expected:
		var row = view.buttons["level:"+id]
		check(row.completed and not row.disabled and "已完成" in row.detail,"playable and completed "+id)
		var title: Rect2 = row._title.get_global_rect()
		var clip: Rect2 = view._select_scroll.get_global_rect()
		check(not title.intersects(clip) or clip.grow(1).encloses(title),"visible review titles are complete "+id)
	await capture("review_min")
	root.size = Vector2i(960,720)
	await frames()
	check(view._select_scroll.get_global_rect().grow(1).encloses(view.buttons["level:"+expected[9]].get_global_rect()),
		"review focus is fully readable after live resize")
	await capture("review")
	await press(KEY_UP)
	check(view.buttons["level:"+expected[8]].has_focus(),"Up selects older S04")
	await press(KEY_ENTER)
	check(shell.current_id == expected[8] and shell.state == shell.State.PLAYING,"keyboard replays older S04")
	if not failures.is_empty(): return
	await spatial_route()
	await frames()
	check(shell.state == shell.State.LEVEL_COMPLETE and goal_records.size() == 3,"real S04 Goal after all clear")
	check(view.heading.text == "关卡完成" and "10 / 10" in view._subtitle.text,"replay of older level retains ten without ending again")
	check(view.buttons.next.visible and view.buttons.next.has_focus() and "重玩" in view.buttons.next.display_text,
		"already completed S05 remains replayable")
	check(shell.store.load_save().completed == expected and shell.progress.completed == expected,"still exactly ten unique completions")
	await capture("older_replay")
	await click(view.buttons.select)
	check(view.screen == "select" and view.buttons["level:"+expected[8]].has_focus(),"mouse returns to recent S04")
	await press(KEY_ESCAPE)
	check(view.screen == "main" and "10 / 10" in view._subtitle.text,"return to unchanged main with real progress")
	await capture("returned")

func capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var name := label+".png"
	var path := evidence.path_join(name)
	check(image.get_size() == root.size and image.save_png(path) == OK,"native frame "+label)
	shots.append({"name":name,"size":root.size,"screen":view.screen,"heading":view.heading.text,
		"subtitle":view._subtitle.text,"sha256":FileAccess.get_sha256(path)})
	print("MV33 ",campaign_stage," ",label)

func finish() -> void:
	for record in goal_records: check(record.real_goal,"real goal "+record.id)
	check(stage_complete,"earned campaign stage")
	var report := {"checks":checks,"failures":failures,"pid":OS.get_process_id(),"shots":shots,
		"save":ProjectSettings.globalize_path(save_path),"boot_sha":boot_save_sha,"end_sha":FileAccess.get_sha256(save_path),
		"loaded":loaded_progress,"progress":shell.progress,"goals":goal_records,"snapshots":snapshots,
		"engine":Engine.get_version_info(),"gpu":RenderingServer.get_video_adapter_name(),"human_qa":"NOT_RUN"}
	FileAccess.open(evidence.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	game = null
	if failures.is_empty():
		shell.call_deferred("request_quit")
	else:
		shell.queue_free()
		await delay(0.2)
		quit(1)
