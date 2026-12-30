extends "res://tests/beta_sprint/mv30_quality03/progression.gd"

var frames: Array = []

func run() -> void:
	create_timer(300).timeout.connect(func(): quit(2))
	campaign_stage = OS.get_environment("MV31_STAGE")
	phase = "fresh" if campaign_stage == "fresh" else "continue"
	evidence = OS.get_environment("MV31_DIR")
	save_path = "user://beta_sprint/spatial_formal/mv31_quality03.json"
	check(DisplayServer.get_name() == "Windows" and RenderingServer.get_current_rendering_method() == "forward_plus", "Windows Forward+")
	check(not evidence.is_empty() and campaign_stage in ["fresh", "continue", "cold"], "isolated campaign")
	var sandbox := OS.get_environment("APPDATA").replace("\\", "/")
	check(sandbox.begins_with("E:/godot/qa/mv31-quality03-") and sandbox.ends_with("/profile/APPDATA"), "private QA only")
	check(evidence.replace("\\", "/") == sandbox.get_base_dir().get_base_dir().path_join(campaign_stage), "paired evidence")
	check(OS.get_user_data_dir().replace("\\", "/").begins_with(OS.get_environment("APPDATA").replace("\\", "/") + "/"), "private profile")
	check(FileAccess.file_exists(save_path) == (phase == "continue"), "earned save generation")
	if not failures.is_empty():
		quit(1)
		return
	boot_save_sha = FileAccess.get_sha256(save_path) if phase == "continue" else ""
	for id in Factory.ids():
		expected.append("spatial_" + str(id))
	shell = load("res://game/shell/game_feel_shell.tscn").instantiate()
	shell.save_path = save_path
	root.add_child(shell)
	boot_store_error = shell.store.last_error
	boot_read_only = shell.store.read_only
	check(boot_store_error.is_empty() and not boot_read_only, "healthy primary")
	shell.adapter.completed.connect(observe_completion)
	await process_frame
	loaded_progress = shell.progress.duplicate(true)
	check(shell.catalog.entries.size() == 10 and shell.state == shell.State.MAIN_MENU, "ten entries on boot")
	await capture("menu", "")
	if phase == "fresh":
		await fresh_process()
	else:
		await continue_process()
	await finish()

func action(id: String) -> void:
	await super.action(id)
	if id in ["new", "next", "continue"]:
		check(shell.state == shell.State.PLAYING, "entered gameplay via " + id)
		await capture("start", shell.current_id)

func checkpoint(index: int, label: String) -> void:
	await super.checkpoint(index, label)
	await capture("complete", shell.current_id)

func capture(kind: String, level_id: String) -> void:
	await delay(0.45)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var file := "%02d_%s_%s.png" % [frames.size(), kind, level_id]
	var path := evidence.path_join(file)
	check(image != null and not image.is_empty() and image.save_png(path) == OK, "real viewport " + file)
	frames.append({"file":file, "kind":kind, "id":level_id, "sha256":FileAccess.get_sha256(path), "draw":Engine.get_frames_drawn()})
	print("MV31 ", file)

func finish() -> void:
	var report := {
		"campaign_stage":campaign_stage, "stage_complete":stage_complete, "pid":OS.get_process_id(),
		"checks":checks, "failures":failures, "goal_records":goal_records, "snapshots":snapshots,
		"loaded_progress":loaded_progress, "progress":shell.progress, "boot_save_sha256":boot_save_sha,
		"final_save_sha256":FileAccess.get_sha256(save_path), "absolute_save_path":ProjectSettings.globalize_path(save_path),
		"user_data_dir":OS.get_user_data_dir(), "display":DisplayServer.get_name(), "engine":Engine.get_version_info(),
		"boot_store_error":boot_store_error, "boot_read_only":boot_read_only, "doubles":[],
		"method":RenderingServer.get_current_rendering_method(), "driver":RenderingServer.get_current_rendering_driver_name(),
		"gpu":RenderingServer.get_video_adapter_name(), "frames":frames, "human_qa":"NOT_RUN"
	}
	FileAccess.open(evidence.path_join("report.json"), FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	game = null
	if failures.is_empty():
		shell.call_deferred("request_quit")
	else:
		quit(1)
