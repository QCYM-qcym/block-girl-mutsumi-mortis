extends SceneTree
## Adapted from mv82_fall10a. Observe real rendered frames. No manual Presenter ticks or external input.
const Level = preload("res://game/levels/mutsumi/spatial_chapter/spatial_level.gd")
const Maps = preload("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")
var out := OS.get_environment("MV83_QA")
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
			await run_route(id,reduced)
	for i in 10: await process_frame
	var report := {"checks":checks,"failures":failures,"summary":summary,"rows":rows,"profile":OS.get_user_data_dir()}
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report))
	print("checks ",checks," failures ",failures.slice(0,5)," frames ",rows.size())
	quit(0 if failures.is_empty() else 1)

func run_route(id: StringName, reduced: bool) -> void:
	var level = Level.new()
	level.map_id = id
	root.add_child(level)
	level.set_reduced_motion(reduced)
	var h = level.host
	h.audio_bridge.close()
	var tag := ("04" if id == &"perspective_fork_lab" else "05") + ("R" if reduced else "N")
	for i in 5: await RenderingServer.frame_post_draw
	var initial: Transform3D = h.camera.transform
	var initial_size: float = h.camera.size
	var actions: Array = Maps.witnesses(id).solution_south.duplicate(true)
	var reversal := 3 if id == &"perspective_fork_lab" else 8
	actions.resize(reversal)
	for quadrant in [3,0,3,0,1]: actions.append({"kind":9,"camera_quadrant":quadrant})
	var index := 0
	for action in actions:
		var label := tag+"_"+str(index)
		index += 1
		var before := sample(h)
		var start_size: float = before.size
		var start_view: int = h.runtime.get_state().camera_quadrant
		var count: int = h.runtime.get_commit_count()
		var result: Dictionary = h.runtime.request_action(action)
		check(result.status == 0 and result.changed, label+" accepted")
		var idle := 0
		var sizes := []
		var peak := 0.0
		for frame in range(1, 120):
			await RenderingServer.frame_post_draw
			var now := sample(h)
			if h.runtime.is_idle() and now.phase == "IDLE": idle += 1
			if action.kind == 9:
				var step: float = now.pixel.distance_to(before.pixel)
				peak = maxf(peak,step)
				sizes.append(now.size)
				rows.append([label,frame,now.size,now.pixel.x,now.pixel.y,step,str(h.camera.basis)])
				inspect(level,label+"_"+str(frame))
				if index == reversal+2 and frame in [1,5,6,7,8,9,11,15]:
					var path := out.path_join(tag+"_"+str(frame)+".png")
					check(root.get_texture().get_image().save_png(path)==OK,"capture")
			before = now
			if idle >= (25 if action.kind == 1 else 3): break
		check(idle > 0 and h.runtime.get_commit_count()==count+1,label+" commit")
		if action.kind == 9:
			summary.append([label,start_view,action.camera_quadrant,start_size,sizes.min(),h.camera.size,peak,str(h.camera.transform)])
			if start_view == 3 and action.camera_quadrant == 0:
				check(sizes.min() >= minf(start_size,h.camera.size)-0.001,label+" west-north zoom")
	level.reset_level()
	for i in 5: await RenderingServer.frame_post_draw
	for q in [2,3,0]:
		h.runtime.request_action({"kind":9,"camera_quadrant":q})
		for i in (7 if q==0 else 18): await RenderingServer.frame_post_draw
	check(not h._camera_motion.is_empty(), tag+" active turn")
	level.reset_level()
	for i in 5: await RenderingServer.frame_post_draw
	check(h._camera_motion.is_empty() and h.camera.transform.is_equal_approx(initial) and is_equal_approx(h.camera.size,initial_size),tag+" reset")
	level.free()
	await process_frame
