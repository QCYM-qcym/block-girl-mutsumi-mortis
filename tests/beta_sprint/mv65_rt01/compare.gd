extends "res://tests/beta_sprint/mv64_rt01/probe.gd"
## Retain MV64's actual catalog routes, sampling and assertions in a fresh MV65 sandbox.
const SAVE := "user://mv65_rt01/probe.json"
var observed := []
var candidate := false


func on_blocked(direction: Vector2i) -> void:
	check(shell.state == shell.State.PLAYING and mover.phase == "idle" and not view.busy, "only idle attempts")
	check(not mover.order.is_empty() and view.world_direction(mover.held[mover.order.back()]) == direction, "active world direction")
	check(graph.neighbor(mover.cell,direction,view) == mover.cell, "same-cell result")
	observed.append({"level":tag,"cell":mover.cell,"world":mover.world,"view":view.current,
		"direction":direction,"phase":mover.phase,"busy":view.busy,"commits":commits})


func blocked(label: String, code: int, frames := 16) -> Dictionary:
	if label == "spawn" and candidate: mover.move_blocked.connect(on_blocked)
	var count := observed.size()
	var row := await super.blocked(label,code,frames)
	if candidate:
		check(observed.size() == count + 1 and observed.back().direction == row.desired, label + " one notification")
		check(observed.size() > count and observed.back().commits == commits, label + " no commit")
	return row


func run() -> void:
	out = OS.get_environment("MV65_RT01")
	var profile := out.path_join("profile/APPDATA/")
	if not out.begins_with("E:/godot/qa/mv65-rt01-") or not OS.get_user_data_dir().replace("\\","/").begins_with(profile):
		quit(2)
		return
	candidate = out.get_file() == "candidate"
	if not (candidate or out.get_file() == "baseline") or DisplayServer.get_name() != "Windows" or FileAccess.file_exists(SAVE) or FileAccess.file_exists(SAVE+".bak"):
		quit(2)
		return
	create_timer(160).timeout.connect(func(): printerr("FAIL: timeout"); quit(2))
	var catalog := Catalog.new()
	var classic := catalog.entries.filter(func(entry): return entry.adapter == "p01")
	var store := Store.new(SAVE,catalog.first_id())
	var progress := store.defaults()
	progress.unlocked = classic.map(func(entry): return entry.id)
	if classic.size() != 5 or not store.save(progress):
		quit(2)
		return
	shell = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path = SAVE
	root.add_child(shell)
	await process_frame
	check(shell.store.path == SAVE and shell.progress.unlocked == progress.unlocked, "private five-level selection")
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
		check(level.using_3d and level.approved_hud.visible and root.size == Vector2i(960,720), "native 3D and HUD")
		check(mover.has_signal("move_blocked") == candidate and mover.get_script().resource_path.ends_with("/grid_movement.gd") and graph.get_script().resource_path.ends_with("/content_state.gd"), "expected P01 source")
		var save_hash := FileAccess.get_sha256(SAVE)
		await blocked("spawn",KEY_A,60)
		match tag:
			"L01","L05": await gate_cases()
			"L02": await shore_cases()
			"L03": await link_cases()
			"L04": await shift_cases()
		check(FileAccess.get_sha256(SAVE) == save_hash, "no progression writes during probes")
		shell.show_main_menu()
		await process_frame
	check(commits == 50 and shifts_denied == 1 and "roll" in cues and "land" in cues, "MV64 controls")
	if candidate:
		# MV64 also holds W until the shore and presses A just before Reset.
		var extra := observed.filter(func(e): return e.level == "L02")
		check(observed.size() == 21 and extra.size() == 4, "19 paired holds and two additional L02 refusals")
		check(extra.size() == 4 and extra[2].direction == Vector2i.UP and extra[2].cell == Vector2i(0,3) and extra[3].direction == Vector2i.LEFT and extra[3].cell == Vector2i(0,5), "shore and prior to reset")
	var report := {"checks":checks,"failures":failures,"attempts":attempts,"activity":activity,
		"controls":controls,"images":images,"observed":observed,"cues":cues,"commits":commits,
		"shift_rejections":shifts_denied,"pid":OS.get_process_id(),"driver":RenderingServer.get_current_rendering_driver_name(),
		"renderer":RenderingServer.get_current_rendering_method(),"save":ProjectSettings.globalize_path(SAVE),"doubles":[]}
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("MV65 comparison ",checks," checks, failures=",failures)
	shell.call_deferred("request_quit")
