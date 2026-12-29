extends "res://tests/beta_sprint/mv32_space009/framing.gd"
## Visible-HUD follow-up: both cue and rejection feedback must actually be drawn.
func capture(level,stage: String,size: Vector2i) -> void:
	await super.capture(level,stage,size)
	if stage=="feedback":
		check(level.hud.feedback_label.visible and level.hud._strip.modulate.a>0.0,"cue and rejection visible in captured frame")
func run() -> void:
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size=Vector2i.ZERO
	for id in [&"orientation_loop_lab",&"perspective_fork_lab",&"rubik_spatial_puzzle_01"]:
		if baseline and id!=&"orientation_loop_lab": continue
		var level=Level.new()
		level.map_id=id
		root.add_child(level)
		level.set_process_input(false);level.set_process_unhandled_key_input(false)
		level.host.toggle_hint()
		for frame in 4: await process_frame
		check(level.hud._strip.modulate.a>0.0,"native cue actually visible")
		if not baseline:
			layout=load("res://game/levels/mutsumi/spatial_chapter/visuals/chapter_framing.gd").new()
			level.add_child(layout)
			layout.bind(level.host)
		if not baseline: await inspect(level,"start")
		if id==&"orientation_loop_lab":
			await inspect(level,"feedback")
		if id==&"rubik_spatial_puzzle_01":
			for value in Maps.witnesses(id).solution_east.slice(0,5): await action(level.host,value)
			check(level.host.runtime.get_state().player.location.layer==1,"native inner world reached")
			await inspect(level,"inner")
		if not baseline:
			var before: Transform3D=level.host.camera.transform
			var size: float=level.host.camera.size
			level.host.toggle_hint()
			for frame in 5: await process_frame
			check(before.is_equal_approx(level.host.camera.transform) and is_equal_approx(size,level.host.camera.size),"hiding cue does not pump camera")
			level.host.toggle_hint()
			for frame in 5: await process_frame
			check(before.is_equal_approx(level.host.camera.transform) and is_equal_approx(size,level.host.camera.size),"restoring cue does not pump camera")
		level.free()
		await process_frame
	FileAccess.open(evidence.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"rows":rows,"baseline":baseline,"motion_frames":motion_frames,"renderer":RenderingServer.get_current_rendering_method(),"human_qa":"NOT_RUN"},"\t"))
	quit(0 if failures.is_empty() else 1)
