extends "res://tests/beta_sprint/mv47_quality03/settlement.gd"

var details := []
var tries := 0

func run() -> void:
	evidence = OS.get_environment("MV48_QUALITY03")
	cold = OS.get_environment("MV48_COLD") == "yes"
	save_path = "user://mv48_qa08/slot.json"
	if not evidence.begins_with("E:/godot/qa/mv48-qa08-") or not OS.get_user_data_dir().replace("\\","/").begins_with(evidence + "/profile/APPDATA/"):
		quit(2)
		return
	for id in Factory.ids(): expected.append("spatial_" + str(id))
	check(FileAccess.file_exists(save_path) == cold, "isolated profile generation")
	shell = load("res://game/shell/game_feel_shell.tscn").instantiate()
	shell.save_path = save_path
	root.add_child(shell)
	shell.adapter.completed.connect(observe_completion)
	await process_frame
	if cold:
		check(shell.store.last_error.is_empty() and not shell.store.read_only,"primary accepted")
		check(shell.progress.completed == expected and shell.progress.unlocked == expected,"ten unique persisted IDs")
		check(shell.progress.recent == expected[8] and not shell.view.buttons.continue.disabled,"replay recent")
		check(FileAccess.get_sha256(save_path) == OS.get_environment("MV48_HANDOFF"),"same primary before Continue")
		await action("continue")
		check(shell.current_id == expected[8] and shell.state == shell.State.PLAYING,"cold continue S04")
	else:
		await fresh_process()
		check(completions.size() == 11,"all first clears plus S01 replay")
		await action("continue")
		await spatial_route()
		await action("select")
		await action("level:" + expected[8])
		await spatial_route()
		check(completions.size() == 13 and rows.size() == 12,"four failures recovered without duplicate completions")
	var report := {"details":details,"checks":checks,"failures":failures,"rows":rows,"frames":frames,"goals":completions,
		"pid":OS.get_process_id(),"save":ProjectSettings.globalize_path(save_path),"progress":shell.progress,
		"save_sha256":FileAccess.get_sha256(save_path),"display":DisplayServer.get_name(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"renderer":RenderingServer.get_current_rendering_method()}
	FileAccess.open(evidence.path_join("cold.json" if cold else "report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	game = null
	shell.call_deferred("request_quit")

func spatial_route() -> void:
	var index := expected.find(shell.current_id)
	if index>=8:
		root.size = Vector2i(900,700) if trial<2 else Vector2i(960,720)
		for i in 6: await process_frame
		tries = 0
	await super.spatial_route()

func inspect_result(stage: String,index: int,prior: Dictionary,digest: String) -> void:
	await super.inspect_result(stage,index,prior,digest)
	var view = shell.view
	var sealed: bool = is_instance_valid(view._journey_seal) and view._journey_seal.is_visible_in_tree()
	check(sealed==(index==9 and stage=="saved"),"visible seal")
	check(root.size==(Vector2i(900,700) if trial<=2 else Vector2i(960,720)),"actual size")
	if stage!="saved":
		check(not view._select_scroll.get_global_rect().intersects(view.status.get_global_rect()),"error outside scroll")
	await record_frame(stage,false)

func record_frame(label: String,capture: bool) -> void:
	var view = shell.view
	var scroll = view._select_scroll
	var clip: Rect2 = scroll.get_global_rect()
	var item = view.buttons.get("retry_save")
	var rect: Rect2 = item.get_global_rect() if item else Rect2()
	var focus = root.gui_get_focus_owner()
	var stamp := str(trial)+"_"+label
	var image := root.get_texture().get_image()
	check(image.get_size()==root.size,stamp+" texture size")
	details.append({"label":stamp,"size":str(root.size),"scroll":scroll.scroll_vertical,"clip":str(clip),
		"status":str(view.status.get_global_rect()),"retry":str(rect),"focus":str(view.buttons.find_key(focus)),
		"visible_height":clip.intersection(rect).size.y,"fully_visible":item!=null and clip.encloses(rect)})
	if capture:
		var file := stamp+".png"
		check(image.save_png(evidence.path_join(file))==OK,stamp)
		frames.append({"file":file,"sha256":FileAccess.get_sha256(evidence.path_join(file))})
	await process_frame

func pointer(at: Vector2,code: int) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	motion.relative = at-root.get_mouse_position()
	Input.parse_input_event(motion)
	await process_frame
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = code
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down and code==MOUSE_BUTTON_LEFT else 0
		Input.parse_input_event(event)
		await process_frame
	for i in 4: await process_frame

func retry() -> void:
	tries += 1
	var view = shell.view
	var item = view.buttons.retry_save
	var scroll = view._select_scroll
	var clip: Rect2 = scroll.get_global_rect()
	var mouse := (tries==1)==(trial<=2)
	var label := "wheel" if mouse else "tab"
	var count := [0]
	var listener := func(): count[0]+=1
	item.pressed.connect(listener)
	if mouse:
		for i in 3: await pointer(clip.get_center(),MOUSE_BUTTON_WHEEL_DOWN)
	else:
		for i in 8:
			if item.has_focus(): break
			await key(KEY_TAB,true)
			await key(KEY_TAB,false)
			for j in 3: await process_frame
		check(item.has_focus(),"Tab reaches retry")
	await RenderingServer.frame_post_draw
	await record_frame(label,true)
	var rect: Rect2 = item.get_global_rect()
	check(clip.encloses(rect),label+" fully visible")
	if mouse and clip.intersects(rect):
		await pointer(clip.intersection(rect).get_center(),MOUSE_BUTTON_LEFT)
	elif not mouse and item.has_focus():
		await key(KEY_ENTER,true)
		await key(KEY_ENTER,false)
	check(count[0]==1,label+" actual activation")
	if count[0]==0:
		# Only continue collecting evidence after recording a failed user path.
		await super.retry()
