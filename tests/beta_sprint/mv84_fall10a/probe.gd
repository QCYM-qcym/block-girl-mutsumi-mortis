extends SceneTree
## Adapted from mv83 and mv82_fall10a. Observe real rendered frames. No manual Presenter ticks or external input.
const Level = preload("res://game/levels/mutsumi/spatial_chapter/spatial_level.gd")
const Maps = preload("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")
var out := OS.get_environment("MV84_QA")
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

func inspect(level: Node, label: String) -> void:
	var h = level.host
	var layout = level.get_node("marker_layout")
	var viewport := root.get_visible_rect()
	var blocks := 0
	for mesh in h.geometry_root.get_children():
		if not mesh is MeshInstance3D or not mesh.is_visible_in_tree(): continue
		blocks += 1
		check(viewport.encloses(layout._mesh_bounds(mesh,h.camera)), label + " platform " + str(mesh.name))
	check(blocks > 0, label + " board")
	var rects := []
	var actor: Rect2 = layout._actor_bounds(h.actor,h.camera)
	for marker in h.geometry_root.get_node("ActionMarkers").get_children():
		for text in marker.get_children():
			if not text is Label3D or not text.is_visible_in_tree() or text.billboard != BaseMaterial3D.BILLBOARD_ENABLED: continue
			var scale: Vector2 = layout._pixel_scale(text,h.camera)
			var rect: Rect2 = layout._label_rect(text,h.camera,text.offset,scale)
			check(viewport.encloses(rect) and not rect.intersects(actor) and text.font_size * scale.y > 17.8, label + " marker " + text.text)
			for other in rects: check(not rect.intersects(other), label + " overlap")
			rects.append(rect)
	check(not rects.is_empty(), label + " marker count")

func run() -> void:
	for id in [&"perspective_fork_lab", &"rubik_spatial_puzzle_01"]:
		for reduced in [false,true]:
			await route(id,reduced)
	for i in 10: await process_frame
	var report := {"checks":checks,"failures":failures,"summary":summary,"rows":rows,"profile":OS.get_user_data_dir(),"viewport":str(root.get_visible_rect().size)}
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report))
	print("checks ",checks," failures ",failures.slice(0,5)," frames ",rows.size()," turns ",summary.size())
	quit(0 if failures.is_empty() else 1)

func route(id: StringName, reduced: bool) -> void:
	var level = Level.new()
	level.map_id = id
	root.add_child(level)
	level.set_reduced_motion(reduced)
	var h = level.host
	h.audio_bridge.close()
	var tag := ("04" if id == &"perspective_fork_lab" else "05") + ("R" if reduced else "N")
	for i in 5: await RenderingServer.frame_post_draw
	if id == &"rubik_spatial_puzzle_01":
		await sweep(level,tag+"surface")
	var actions: Array = Maps.witnesses(id).solution_south.duplicate(true)
	actions.resize(3 if id == &"perspective_fork_lab" else 8)
	for action in actions:
		if action.kind == 9:
			await sweep(level,tag+"fork")
		var result: Dictionary = h.runtime.request_action(action)
		check(result.status == 0 and result.changed,tag+" approach")
		for i in 120:
			await RenderingServer.frame_post_draw
			if h.runtime.is_idle() and h.presenter.snapshot().phase == "IDLE": break
		for i in (25 if action.kind == 1 else 3): await RenderingServer.frame_post_draw
	await sweep(level,tag+"ledge")
	level.free()
	await process_frame

func sweep(level: Node, tag: String) -> void:
	var h = level.host
	var initial: Dictionary = h.runtime.get_state()
	for direction in [1,-1]:
		for i in 4:
			var state: Dictionary = h.runtime.get_state()
			var start: int = state.camera_quadrant
			var goal := posmod(start+direction,4)
			var label := tag+"_"+str(start)+str(goal)
			var before := sample(h)
			var size0: float = before.size
			var count: int = h.runtime.get_commit_count()
			var key := InputEventKey.new()
			key.physical_keycode = KEY_E if direction == 1 else KEY_Q
			key.pressed = true
			level._unhandled_key_input(key)
			key.pressed = false
			level._unhandled_key_input(key)
			if h._camera_motion.is_empty():
				print("No native motion ",label)
				check(h.runtime.get_state()==state,label+" rejected safely")
				continue
			var peak := 0.0
			var sizes := []
			var idle := 0
			for frame in range(1,61):
				await RenderingServer.frame_post_draw
				var now := sample(h)
				var step: float = now.pixel.distance_to(before.pixel)
				peak = maxf(peak,step)
				sizes.append(now.size)
				rows.append([label,frame,now.size,now.pixel.x,now.pixel.y,step])
				check(now.pos == before.pos,label+" actor stable")
				inspect(level,label+"_"+str(frame))
				if frame in [1,7,8,15] and (tag.ends_with("ledge") or tag.ends_with("surface")):
					check(root.get_texture().get_image().save_png(out.path_join(label+"_"+str(frame)+".png"))==OK,"capture")
				before = now
				if h.runtime.is_idle(): idle += 1
				if idle >= 2: break
			check(idle == 2 and h.runtime.get_commit_count()==count+1 and h.runtime.get_state().camera_quadrant==goal,label+" native commit")
			summary.append([label,size0,sizes.min(),sizes.max(),h.camera.size,peak,minf(size0,h.camera.size)/sizes.min()])
		check(h.runtime.get_state().camera_quadrant == initial.camera_quadrant,tag+" full cycle")
