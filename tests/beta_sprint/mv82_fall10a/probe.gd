extends SceneTree
## Observe real rendered frames. No manual Presenter ticks or external input.
const Level = preload("res://game/levels/mutsumi/spatial_chapter/spatial_level.gd")
const Maps = preload("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")
var out := OS.get_environment("MV82_QA")
var checks := 0
var failures := []
var rows := []
var summary := []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures.append(label)

func sample(h: Node) -> Dictionary:
	var p: Vector3 = h.actor.global_position
	return {"pos":p, "pixel":h.camera.unproject_position(p), "size":h.camera.size,
		"actor":h.actor.global_basis.orthonormalized().get_rotation_quaternion(),
		"camera":h.camera.global_basis.get_rotation_quaternion(), "scale":h.actor.scale,
		"phase":h.presenter.snapshot().phase, "layer":h.runtime.get_state().player.location.layer}

func run() -> void:
	for id in [&"perspective_fork_lab", &"rubik_spatial_puzzle_01"]:
		for reduced in [false, true]:
			for route in ["solution_east", "solution_south", "adjacent"]:
				await run_route(id, reduced, route)
	for i in 15: await process_frame
	var report := {"checks":checks, "failures":failures, "viewport":str(root.get_visible_rect().size),"profile":OS.get_user_data_dir(), "summary":summary, "rows":rows}
	FileAccess.open(out.path_join("report.json"), FileAccess.WRITE).store_string(JSON.stringify(report))
	print("checks ",checks," failures ",failures," frames ",rows.size())
	quit(0 if failures.is_empty() else 1)

func run_route(id: StringName, reduced: bool, route: String) -> void:
	var level = Level.new()
	level.map_id = id
	root.add_child(level)
	level.set_reduced_motion(reduced)
	var h = level.host
	h.audio_bridge.close()
	var echo = level.get_node("landing_echo")
	var tag := ("04" if id == &"perspective_fork_lab" else "05") + ("R" if reduced else "N") + route.trim_prefix("solution_")
	for i in 5: await RenderingServer.frame_post_draw
	var index := 0
	var actions: Array = Maps.witnesses(id)["solution_south" if route == "adjacent" else route].duplicate(true)
	if route == "adjacent":
		# Split the south witness reversal into the two legal E quadrants.
		var turn_index := 3 if id == &"perspective_fork_lab" else 8
		actions.insert(turn_index, {"kind":9, "camera_quadrant":3})
	for action in actions:
		var label := tag + "_" + str(index)
		index += 1
		var before: Dictionary = sample(h)
		var count: int = h.runtime.get_commit_count()
		if action.kind == 9 and action.camera_quadrant == h.runtime.get_state().camera_quadrant:
			# The east witness may already face east. No native transition is due.
			continue
		var result: Dictionary = h.runtime.request_action(action)
		check(result.status == 0 and result.changed, label + " accepted")
		var kind: String = "camera" if action.kind == 9 else ("shift" if action.kind == 1 else h.presenter.snapshot().phase)
		var peak := 0.0
		var rotation := 0.0
		var view := 0.0
		var final_step := 0.0
		var impact := -1
		var rings := 0
		var idle := 0
		for frame in range(1, 151):
			await RenderingServer.frame_post_draw
			var now := sample(h)
			var step: float = now.pixel.distance_to(before.pixel)
			var angle := rad_to_deg(now.actor.angle_to(before.actor))
			var turn := rad_to_deg(now.camera.angle_to(before.camera))
			peak = maxf(peak, step)
			rotation = maxf(rotation, angle)
			view = maxf(view, turn)
			if now.phase == "LANDING" and impact < 0: impact = frame
			if echo.snapshot().active: rings += 1
			if h.runtime.is_idle() and now.phase == "IDLE":
				idle += 1
				if idle == 1: final_step = step
			rows.append([label,kind,frame,now.phase,now.layer,now.pixel.x,now.pixel.y,step,angle,turn,now.size,now.scale.y,now.pos.distance_to(before.pos)])
			var capture: bool = (kind == "shift" or kind == "camera" and frame in [1,7,14,15,16] or kind == "ROLL" and frame in [1,6,11,12] or kind == "FALL" and (now.phase == "FALL" or frame-impact in [0,1,3,8,14,21]))
			if (capture and route == "solution_east") or (route != "solution_east" and kind == "camera" and frame <= 16):
				var img := root.get_texture().get_image()
				var center := Vector2i(now.pixel * Vector2(img.get_size()) / root.get_visible_rect().size)
				var path := out.path_join(label + "_" + str(frame))
				img.get_region(Rect2i(center-Vector2i(115,115),Vector2i(230,180))).save_png(path+".png")
				if (kind == "shift" and frame in [7,8,9,19,20,21]) or frame == impact or (frame in [8,9,10,11,12] and kind == "camera" and action.camera_quadrant == 0): img.save_png(path+"_full.png")
			before = now
			if idle >= (25 if kind == "shift" else 3): break
		check(idle > 0 and h.runtime.get_commit_count() == count + 1, label + " single native commit")
		check(h.actor.transform.is_equal_approx(h.project_pose(h.runtime.get_state().player).transform), label + " pose")
		check(not echo.snapshot().active, label + " no residue")
		if kind == "FALL":
			check(impact > 0 and (rings == 0 if reduced else rings > 0), label + " impact and echo")
		summary.append([label,kind,peak,rotation,view,final_step,impact,rings])
	check(level._completed, tag + " goal")
	level.free()
	await process_frame
