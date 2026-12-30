extends "res://tests/beta_sprint/mv65_rt01/compare.gd"
## Same chapter-one input routes, observing the real Shell, GridMovement and rendered HUD.
const TEMP_SLOT := "user://mv66_rt01/test.json"
const BLOCK := "此处无法通过。"
const DENIED := "无法切换：另一世界此处没有落脚点。"
var integrated := false
var samples := {}
var watch := {}
var stale_shift_frames := {}
var changes := []
var last_sample := []
var busy_blocked := []
var expiry := {}
var tracked_key := 0
var rendered_hold := []


func run() -> void:
	out = OS.get_environment("MV66_RT01")
	integrated = out.get_file() == "after"
	candidate = true # Both revisions contain the MV65 movement signal.
	if not out.begins_with("E:/godot/qa/mv66-rt01-") or out.get_file() not in ["before", "after"] \
			or not OS.get_user_data_dir().replace("\\","/").begins_with(out.path_join("profile/APPDATA/")) \
			or DisplayServer.get_name() != "Windows" or OS.get_cmdline_user_args() != PackedStringArray(["--shell-save=" + TEMP_SLOT]) \
			or FileAccess.file_exists(TEMP_SLOT) or FileAccess.file_exists(TEMP_SLOT + ".bak"):
		quit(2)
		return
	create_timer(170).timeout.connect(func(): printerr("FAIL: timeout"); quit(2))
	var catalog := Catalog.new()
	var classic := catalog.entries.filter(func(entry): return entry.adapter == "p01")
	var store := Store.new(TEMP_SLOT, catalog.first_id())
	var progress := store.defaults()
	progress.unlocked = classic.map(func(entry): return entry.id)
	if classic.size() != 5 or not store.save(progress):
		quit(2)
		return
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	shell = current_scene
	check(shell.store.path == TEMP_SLOT and shell.progress.unlocked == progress.unlocked, "private save")
	for entry in classic:
		tag = entry.id.right(3).to_upper()
		shell.start_level(entry.id)
		level = shell.adapter.level
		mover = level.mover
		graph = level.graph
		view = level.view
		mover.committed.connect(func(): commits += 1)
		level.controls.shift_rejected.connect(func(): shifts_denied += 1)
		level.polish.audio.cue_played.connect(func(cue): cues.append(cue))
		root.size = Vector2i(960,720)
		await settle()
		check(shell.current_id == entry.id and shell.state == shell.State.PLAYING, "native Shell")
		check(level.using_3d and level.approved_hud.visible and root.size == Vector2i(960,720), "native 3D HUD")
		check(mover.get_script().resource_path == "res://prototype/perspective/grid_movement.gd", "real mover")
		check(feedback().is_empty(), "clean entry " + tag)
		var save_hash := FileAccess.get_sha256(TEMP_SLOT)
		RenderingServer.frame_post_draw.connect(record_frame)
		await blocked("spawn", KEY_A, 60)
		match tag:
			"L01", "L05": await gate_cases()
			"L02":
				await shore_cases()
				await input_order()
				await stale_shift()
				await hold_pause_reset()
			"L03": await link_cases()
			"L04":
				await shift_cases()
				await busy_cases()
		RenderingServer.frame_post_draw.disconnect(record_frame)
		check(FileAccess.get_sha256(TEMP_SLOT) == save_hash, "no progression writes")
		print(tag, " failures=", failures.size())
		shell.show_main_menu()
		await process_frame
	check(busy_blocked.is_empty(), "no frame displays a movement refusal during busy or paused")
	check(attempts.size() == 19 and "roll" in cues and "land" in cues, "MV64 cases and live cues")
	var report := {"checks":checks, "failures":failures, "images":images, "attempts":attempts,
		"activity":activity, "observed":observed, "controls":controls, "cues":cues, "commits":commits,
		"shift_rejections":shifts_denied, "changes":changes, "samples":samples, "watch":watch, "expiry":expiry,
		"busy_blocked":busy_blocked, "stale_shift_frames":stale_shift_frames,
		"driver":RenderingServer.get_current_rendering_driver_name(),
		"renderer":RenderingServer.get_current_rendering_method(), "pid":OS.get_process_id(),
		"save":ProjectSettings.globalize_path(TEMP_SLOT), "save_sha256":FileAccess.get_sha256(TEMP_SLOT), "doubles":[]}
	FileAccess.open(out.path_join("report.json"), FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("MV66 ", checks, " checks, failures=", failures)
	shell.call_deferred("request_quit")


func snapshot() -> Dictionary:
	return {"map":tag, "frame":Engine.get_process_frames(), "feedback":feedback(), "left":level.feedback_left,
		"cell":mover.cell, "phase":mover.phase, "world":mover.world, "camera":view.current, "busy":view.busy,
		"playing":shell.state == shell.State.PLAYING, "commits":commits, "blocked":observed.size(),
		"shift_rejections":shifts_denied, "can_shift_here":graph.can_stand(mover.cell,1 - mover.world)}


func record_frame() -> void:
	var visible := feedback()
	if tracked_key and mover.held.has(tracked_key):
		rendered_hold.append(visible)
	var key_now := [tag,visible,mover.cell,mover.world,mover.phase,view.busy,view.current,shell.state,observed.size(),shifts_denied]
	if key_now != last_sample:
		changes.append(snapshot())
		last_sample = key_now
	if visible == BLOCK and (mover.phase != "idle" or view.busy or shell.state != shell.State.PLAYING):
		busy_blocked.append(snapshot())
	if visible == DENIED and mover.phase == "idle" and graph.can_stand(mover.cell,1 - mover.world):
		var where := "%s %s world=%d" % [tag, mover.cell, mover.world]
		stale_shift_frames[where] = stale_shift_frames.get(where,0) + 1


func blocked(label: String, code: int, frames := 16) -> Dictionary:
	rendered_hold.clear()
	tracked_key = code
	var row := await super.blocked(label,code,frames)
	tracked_key = 0
	var expected: String = BLOCK if integrated else row.prior_feedback
	check(row.hud == expected, tag + " " + label + " visible result")
	# MV64 also samples process_frame before HUD sync. Only post-draw samples are player-visible.
	row.rendered_frames = rendered_hold.size()
	row.rendered_mismatches = rendered_hold.size() - rendered_hold.count(expected)
	check(row.rendered_frames >= frames - 1 and row.rendered_mismatches == 0, tag + " " + label + " every rendered hold frame")
	check(row.changed_frames == 0 and row.cues.is_empty(), tag + " " + label + " still and silent")
	return row


func sample(label: String, expected: String) -> void:
	await shot(label)
	samples[label] = snapshot()
	check(feedback() == expected, label + " rendered HUD, got " + feedback())


func observe_timer(label: String, expected: String, duration: float) -> void:
	var start: float = level.feedback_left
	var count := 0
	var correct := true
	var ended := false
	# Both runs use the same input frames, including the empty interval after expiry.
	for i in 160:
		if feedback().is_empty():
			ended = true
		else:
			correct = correct and not ended and feedback() == expected
			count += 1
		await RenderingServer.frame_post_draw
	expiry[label] = {"start":start, "frames":count, "end":level.feedback_left}
	check(correct and feedback().is_empty() and level.feedback_left == 0, label + " expires without reviving earlier text")
	check(absf(start - duration) <= 0.04 and absf(count - start * 60.0) <= 1.1, label + " timer at 60 fps")


func input_order() -> void:
	await advance(KEY_R)
	await advance(KEY_W)
	var before := state()
	var count := observed.size()
	var shifts := shifts_denied
	check(mover.cell == Vector2i(0,4) and not graph.can_stand(mover.cell,1), "L02 single-world tile")
	tap(KEY_SPACE)
	await sample("space_first",DENIED)
	tap(KEY_A)
	await sample("space_then_a",BLOCK if integrated else DENIED)
	await observe_timer("space_then_a",BLOCK if integrated else DENIED,1.15 if integrated else 2.5)
	key(KEY_A,true)
	await sample("a_first",BLOCK if integrated else "")
	tap(KEY_SPACE)
	await sample("held_a_then_space",DENIED)
	await observe_timer("held_a_then_space",DENIED,2.5)
	await sample("held_a_expired","")
	key(KEY_A,false)
	tap(KEY_SPACE)
	tap(KEY_A)
	await sample("same_frame_space_a",BLOCK if integrated else DENIED)
	tap(KEY_A)
	tap(KEY_SPACE)
	await sample("same_frame_a_space",DENIED)
	check(observed.size() == count + 4 and shifts_denied == shifts + 4, "four pairs, exactly one of each rejection per pair")
	check(state() == before, "both refusal orders leave gameplay unchanged")
	await advance(KEY_R)
	await sample("reset_after_space","")


func stale_shift() -> void:
	# Observe the existing Shift timer separately from the new movement message.
	await advance(KEY_W)
	tap(KEY_A)
	await sample("carry_a",BLOCK if integrated else "")
	tap(KEY_SPACE)
	await sample("carry_denial",DENIED)
	tap(KEY_ESCAPE)
	await sample("pause_shift","")
	tap(KEY_ESCAPE)
	await shot("resume_shift")
	watch.resume_shift = snapshot()
	await advance(KEY_W)
	check(mover.cell == Vector2i(0,3) and graph.can_stand(mover.cell,1), "legal Shift tile after roll")
	await shot("arrival")
	watch.legal_tile = snapshot()
	tap(KEY_SPACE)
	await shot("shift_running")
	watch.shift_running = snapshot()
	await settle()
	check(mover.world == 1, "real Shift succeeded")
	await shot("shift_done")
	watch.shift_done = snapshot()
	check(observed.size() == samples.carry_a.blocked and shifts_denied == samples.carry_denial.shift_rejections,
		"no new refusal after reaching valid tile")
	await advance(KEY_R)
	await sample("reset_shift","")
	# Minimal control with neither a move rejection nor a pause.
	var count := observed.size()
	var rejected := shifts_denied
	await advance(KEY_W)
	tap(KEY_SPACE)
	await sample("only_space",DENIED)
	await advance(KEY_W)
	await shot("only_arrival")
	watch.only_legal_tile = snapshot()
	await advance(KEY_SPACE)
	await shot("only_shift_done")
	watch.only_shift_done = snapshot()
	var remaining := 0
	for i in 155:
		if feedback() == DENIED: remaining += 1
		await RenderingServer.frame_post_draw
	watch.visible_after_settle = remaining
	await sample("shift_timeout","")
	check(mover.world == 1 and mover.cell == Vector2i(0,3) and shifts_denied == rejected + 1 and observed.size() == count,
		"minimal W Space W Space route, no A and no pause")
	await advance(KEY_R)


func hold_pause_reset() -> void:
	var count := observed.size()
	var shifts := shifts_denied
	var before := state()
	key(KEY_A,true)
	await sample("long_start",BLOCK if integrated else "")
	await observe_timer("long",BLOCK if integrated else "",1.15 if integrated else 0.0)
	await sample("long_held","")
	check(observed.size() == count + 1, "no repeat while held")
	key(KEY_A,false)
	key(KEY_A,true)
	await sample("long_rearmed",BLOCK if integrated else "")
	tap(KEY_ESCAPE)
	await sample("pause_block","")
	check(shell.state == shell.State.PAUSED and mover.order.is_empty(), "paused, hold cleared")
	key(KEY_A,false)
	tap(KEY_A)
	check(shell.state == shell.State.PAUSED and mover.order.is_empty(), "paused A goes nowhere")
	tap(KEY_SPACE)
	# Space can activate the focused Resume button as a menu command.
	await shot("menu_space")
	watch.space_resumed = shell.state == shell.State.PLAYING
	if shell.state == shell.State.PAUSED: tap(KEY_ESCAPE)
	await sample("resume_block","")
	check(shell.state == shell.State.PLAYING and observed.size() == count + 2 and shifts_denied == shifts,
		"pause routes neither A nor Space to gameplay")
	key(KEY_A,true)
	await sample("after_pause",BLOCK if integrated else "")
	tap(KEY_R)
	await sample("reset_block","")
	check(observed.size() == count + 3 and mover.order.is_empty() and mover.cell == before.cell and mover.moves == 0,
		"Reset clears a held input")
	key(KEY_A,false)
	tap(KEY_A)
	await sample("after_reset",BLOCK if integrated else "")
	check(observed.size() == count + 4, "release and reset rearm the notification")
	tap(KEY_W)
	await sample("roll_clears","")
	check(mover.moving, "real roll")
	tap(KEY_A)
	tap(KEY_SPACE)
	await settle()
	check(observed.size() == count + 4 and shifts_denied == shifts and feedback().is_empty(), "no roll tap replay")


func busy_cases() -> void:
	await advance(KEY_R)
	var count := observed.size()
	var shifts := shifts_denied
	var start := commits
	tap(KEY_A)
	await sample("before_camera",BLOCK if integrated else "")
	tap(KEY_E)
	await sample("camera_clears","")
	check(view.busy, "real camera motion")
	tap(KEY_A)
	tap(KEY_SPACE)
	await settle()
	check(view.current == 1 and feedback().is_empty() and observed.size() == count + 1, "no deferred camera tap")
	await advance(KEY_R)
	key(KEY_A,true)
	await sample("before_shift",BLOCK if integrated else "")
	tap(KEY_SPACE)
	await sample("shift_clears","")
	check(mover.phase == "shift", "live shift")
	tap(KEY_SPACE)
	tap(KEY_D)
	for i in 60:
		if mover.moving: break
		await process_frame
	check(mover.moving and mover.world == 1 and mover.destination == Vector2i(0,5), "A now legal")
	key(KEY_A,false)
	await settle()
	await sample("after_valid_move","")
	check(observed.size() == count + 2 and shifts_denied == shifts and commits == start + 2, "held A entered Inner without a stale denial")
	await advance(KEY_R)
	tap(KEY_W)
	key(KEY_D,true)
	await sample("roll_pending","")
	check(mover.moving and observed.size() == count + 2, "held action not evaluated mid-roll")
	await settle()
	await sample("landing", BLOCK if integrated else "")
	check(mover.cell == Vector2i(1,4) and commits == start + 3 and observed.size() == count + 3,
		"first real refusal after landing")
	key(KEY_D,false)
