extends "res://tests/beta_sprint/mv34_inter001/motion.gd"

func run() -> void:
	out = OS.get_environment("MV36_QUALITY03")
	create_timer(200).timeout.connect(func(): printerr("KEY PROBE TIMEOUT"); quit(2))
	var profile := out.path_join("profile/APPDATA")
	if not out.begins_with("E:/godot/qa/mv36-quality03-") or not OS.get_user_data_dir().replace("\\","/").begins_with(profile + "/"):
		printerr("Expected private user data directory")
		quit(2)
		return
	var catalog := Catalog.new()
	var store := Store.new(SAVE, catalog.first_id())
	var fixture := store.defaults()
	fixture.unlocked = catalog.entries.map(func(entry): return entry.id)
	if FileAccess.file_exists(SAVE) or FileAccess.file_exists(SAVE + ".bak") or catalog.entries.size() != 10 or not store.save(fixture):
		printerr("Expected clean test-only save for direct level selection")
		quit(2)
		return
	shell = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path = SAVE
	root.add_child(shell)
	await process_frame
	check(shell.progress.unlocked == fixture.unlocked and shell.progress.completed.is_empty(), "selection fixture loaded")
	check(root.size == Vector2i(1280,900), "formal window")
	await audit(catalog, store)
	var report := {"checks":checks,"failures":failures,"levels":levels,"rows":rows,"frames":frames,
		"pid":OS.get_process_id(),"engine":Engine.get_version_info(),"display":DisplayServer.get_name(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"renderer":RenderingServer.get_current_rendering_method(),
		"gpu":RenderingServer.get_video_adapter_name(),"profile":OS.get_user_data_dir(),
		"save":ProjectSettings.globalize_path(SAVE),"save_sha256":FileAccess.get_sha256(SAVE),
		"save_fixture":"test-only unlocked catalog, zero initial completions","human_qa":"NOT_RUN","doubles":[]}
	FileAccess.open(out.path_join("report.json"), FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	shell.call_deferred("request_quit")

func ticks(count: int) -> void:
	for i in count: await process_frame

func bind_level(index: int) -> void:
	level = shell.adapter.level
	rt = level.host.runtime if index > 0 else null
	await ticks(30)

func snapshot() -> Dictionary:
	var cam: Camera3D = level.host.camera if rt else level.presenter.camera
	var hud = level.hud if rt else level.approved_hud
	var data: Dictionary = rt.get_state() if rt else {}
	return {
		"q":data.camera_quadrant if rt else level.view.current,
		"at":str(data.player.location.cube_id) if rt else str(level.mover.cell),
		"world":data.player.location.layer if rt else level.mover.world,
		"orientation":data.player.orientation if rt else level.mover.orientation.key(),
		"camera":cam.global_transform, "size":cam.size, "current":cam.is_current(),
		"hud":hud.visible, "title":hud.title_label.text,
		"objective":hud.objective_label.text, "footer":hud.footer.text, "layer":hud.world_label.text,
		"idle":rt.is_idle() and level.host.presenter.snapshot().phase == "IDLE" if rt else not level.view.busy,
		"commits":rt.get_commit_count() if rt else level.mover.moves
	}

func compare(actual: Dictionary, reference: Dictionary, label: String) -> void:
	for field in reference:
		if field == "commits": continue
		var ok: bool = actual[field] == reference[field]
		if field == "camera": ok = actual.camera.is_equal_approx(reference.camera)
		if field == "size": ok = is_equal_approx(actual.size,reference.size)
		check(ok, label + " " + field + " expected=" + str(reference[field]) + " actual=" + str(actual[field]))

func play(code: int) -> void:
	send_key(code)
	await ticks(65)

func begin(index: int) -> void:
	if index == 5: await play(KEY_D)
	if index == 8:
		check(snapshot().q == 1,"east spawn")
		await play(KEY_E)
	if index == 5: check(snapshot().at == "gate","shift gate reached")
	if index == 8: check(snapshot().q == 2,"south camera")
	send_key({0:KEY_E,5:KEY_SPACE,8:KEY_F}[index])
	await ticks(4)
	check(not snapshot().idle,"interrupted during transition")

func burst() -> void:
	for code in [KEY_Q,KEY_E,KEY_W,KEY_D,KEY_SPACE,KEY_F,KEY_F]:
		send_key(code)

func audit(catalog, store) -> void:
	# Separate menu confirmation from keys which must not resume the level.
	tag = "menu_accept"
	shell.start_level(catalog.entries[0].id)
	await bind_level(0)
	send_key(KEY_E)
	await ticks(4)
	send_key(KEY_ESCAPE)
	await ticks(4)
	var focused: bool = root.gui_get_focus_owner() == shell.view.buttons.resume
	check(focused and shell.state == shell.State.PAUSED, "Resume focused")
	send_key(KEY_SPACE)
	await ticks(4)
	check(shell.state == shell.State.PLAYING, "Space confirms focused Resume")
	print("MV36 Space focused Resume=",focused," playing=",shell.state == shell.State.PLAYING)
	shell.show_main_menu()
	await ticks(5)
	for index in [0,5,8]:
		var id: String = catalog.entries[index].id
		var spawn := {}
		var target := {}
		var moved := {}
		for mode in ["control","rapid","pause","focus","reset","menu"]:
			tag = id + "_" + mode
			shell.start_level(id)
			await bind_level(index)
			if mode == "control": spawn = snapshot()
			compare(snapshot(),spawn,"initial")
			await begin(index)
			var active := snapshot()
			if mode != "control": burst()
			if mode in ["pause","focus","reset","menu"]:
				if mode == "focus": shell.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
				else: send_key(KEY_ESCAPE)
				await ticks(3)
				var paused := snapshot()
				check(shell.state == shell.State.PAUSED and not paused.hud and not paused.idle,"paused mid-action without gameplay HUD")
				for key in [KEY_Q,KEY_E,KEY_W,KEY_D,KEY_F,KEY_F]: send_key(key)
				await ticks(45)
				check(shell.state == shell.State.PAUSED,"non-confirm keys leave pause active")
				compare(snapshot(),paused,"frozen")
				if mode == "focus": shell.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
				if mode == "reset": shell.reset_current()
				elif mode == "menu":
					var old: WeakRef = weakref(level)
					shell.show_main_menu()
					await ticks(8)
					check(old.get_ref() == null and shell.state == shell.State.MAIN_MENU,"unloaded pending level")
					shell.continue_game()
					await bind_level(index)
				else: send_key(KEY_ESCAPE)
			await ticks(80)
			var restored := snapshot()
			check(shell.current_id == id and shell.state == shell.State.PLAYING and restored.hud and restored.current and restored.idle,"foreground ready")
			if mode in ["reset","menu"]:
				compare(restored,spawn,"return to spawn")
				await begin(index)
				await ticks(80)
			var result := snapshot()
			if mode == "control":
				target = result
				check((index == 0 and result.q == 1) or (index == 5 and result.at == "inner_gate") or (index == 8 and result.at == "target_b"),"expected uninterrupted result")
			compare(result,target,"settled")
			if mode in ["rapid","pause","focus"]:
				check(result.commits == target.commits,"no extra commits")
			await shot("settled")
			if index == 5:
				await play(KEY_SPACE)
				check(snapshot().at == "gate","reverse shift before return")
			await play(KEY_F if index == 5 else KEY_A)
			var after := snapshot()
			if mode == "control": moved = after
			check(after.at == {0:"(0, 4)",5:"source",8:"return"}[index] and after.idle and after.hud,"subsequent movement accepted")
			compare(after,moved,"next move")
			rows.append({"tag":tag,"active":active,"restored":restored,"result":result,"after":after})
			print("MV36 ",tag," ",result.at," -> ",after.at)
			shell.show_main_menu()
			rt = null
			level = null
			await ticks(6)
		levels += 1
	check(store.load_save().completed.is_empty(),"no invented wins")
