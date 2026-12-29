extends SceneTree
## Owner009 read-only observation of production wrapper, no gameplay/state writes.
const Level = preload("res://game/levels/mutsumi/spatial_chapter/spatial_level.gd")
const Maps = preload("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")
const Geometry = preload("res://foundation/spatial/surface_geometry.gd")
const Key = preload("res://foundation/contracts/state_key.gd")
var evidence := OS.get_environment("MV30_SPACE009_EVIDENCE")
var failures: Array = []
var rows: Array = []
var checks := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)
func settle(host) -> void:
	var deadline := Time.get_ticks_msec() + 5000
	while (not host.runtime.is_idle() or host.presenter.snapshot().phase != "IDLE" or not host._camera_motion.is_empty() or not host._shift_identity.is_empty()) and Time.get_ticks_msec() < deadline:
		await process_frame
	check(host.runtime.is_idle() and host.presenter.snapshot().phase == "IDLE" and host._camera_motion.is_empty() and host._shift_identity.is_empty(), "natural completion")
func action(host, value: Dictionary) -> void:
	var result: Dictionary = host.runtime.request_action(value)
	check(result.status == 0, "accepted action " + str(value))
	await settle(host)
func capture(level, stage: int, resolution: Vector2i) -> void:
	var host = level.host
	var state: Dictionary = host.runtime.get_state()
	var baked: Dictionary = host.runtime.get_level()
	var geometry: Dictionary = Geometry.snapshot(baked,state)
	check(geometry.ok,"geometry snapshot")
	var rect := root.get_visible_rect()
	check(rect.size == Vector2(resolution), "actual viewport " + str(resolution))
	var faces: Array = []
	for anchor in geometry.value.anchors:
		if anchor.layer != state.player.location.layer: continue
		var walkable := false
		for face in baked.faces:
			if face.face_id == anchor.face_id: walkable = face.walkable
		if not walkable: continue
		var position := Vector3(anchor.position2) * 0.5
		var normal := Vector3(anchor.frame.normal)
		var pixel: Vector2 = host.camera.unproject_position(position)
		var backface: bool = normal.dot(host.camera.global_position-position) <= 0
		var obscurers: Array = []
		for block in host.geometry_root.get_children():
			if not block is MeshInstance3D or not block.visible: continue
			if str(block.get_meta("cube_id","")) == str(anchor.face_id).get_slice("/",0): continue
			var inv: Transform3D = block.global_transform.affine_inverse()
			if block.get_aabb().intersects_segment(inv * host.camera.global_position,inv * (position+normal*0.01)) != null:
				obscurers.append(str(block.get_meta("cube_id","")))
		var hud_overlap: Array = []
		for control in [level.hud.title_label,level.hud.world_label,level.hud.objective_label,level.hud.footer,level.hud.feedback_label,level.hud._strip]:
			if control.is_visible_in_tree() and control.get_global_rect().has_point(pixel): hud_overlap.append(str(control.name))
		var outside_corners := 0
		for u in [-0.49,0.49]:
			for v in [-0.49,0.49]:
				var corner: Vector3 = position + Vector3(anchor.frame.u)*u + Vector3(anchor.frame.v)*v
				if not rect.has_point(host.camera.unproject_position(corner)): outside_corners += 1
		faces.append({"face":str(anchor.face_id),"pixel":[pixel.x,pixel.y],"backface":backface,"offscreen_corners":outside_corners,"center_obscurers":obscurers,"hud_center_overlap":hud_overlap,"is_player":anchor.face_id == Geometry.face_id(state.player.location.cube_id,state.player.location.face),"is_goal":anchor.face_id == baked.goal.face_id})
	var name := "%s_step%02d_%dx%d_q%d" % [str(level.map_id),stage,resolution.x,resolution.y,state.camera_quadrant]
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image != null and not image.is_empty(),"rendered image "+name)
	if image != null:
		check(image.save_png(evidence.path_join(name+".png")) == OK,"save "+name)
	rows.append({"name":name,"map":str(level.map_id),"step":stage,"size":[resolution.x,resolution.y],"quadrant":state.camera_quadrant,"layer":state.player.location.layer,"camera_size":host.camera.size,"state_key":Key.build(baked,state).key,"faces":faces})
func inspect(level, stage: int) -> void:
	var host = level.host
	var before: Dictionary = host.runtime.get_state().duplicate(true)
	for resolution in [Vector2i(960,720),Vector2i(1280,720)]:
		root.size = resolution
		for frame in 3: await process_frame
		for quadrant in 4:
			if host.runtime.get_state().camera_quadrant != quadrant:
				await action(host,{"kind":9,"camera_quadrant":quadrant})
			for frame in 2: await process_frame
			await capture(level,stage,resolution)
	if host.runtime.get_state().camera_quadrant != before.camera_quadrant:
		await action(host,{"kind":9,"camera_quadrant":before.camera_quadrant})
	check(host.runtime.get_state() == before,"camera sweep restores full authoritative state")
func run() -> void:
	if evidence.is_empty(): quit(2); return
	check(DisplayServer.get_name() != "headless","real graphical display")
	root.content_scale_size = Vector2i.ZERO
	for id in Maps.ids():
		var level = Level.new()
		level.map_id = id
		root.add_child(level)
		level.set_process_input(false); level.set_process_unhandled_key_input(false)
		await process_frame
		check(level.host.runtime.is_loaded() and level.host.host_issues.is_empty(),"formal wrapper loaded "+str(id))
		if not level.host.runtime.is_loaded(): level.free(); continue
		var witness: Array = []
		for label in Maps.witnesses(id):
			if str(label).begins_with("solution"):
				witness = Maps.witnesses(id)[label]; break
		check(not witness.is_empty(),"formal witness exists")
		await inspect(level,0)
		for step in witness.size():
			await action(level.host,witness[step])
			await inspect(level,step+1)
		check(level.host.host_issues.is_empty(),"no production host issues")
		level.free()
		await process_frame
	var report := {"checks":checks,"failures":failures,"rows":rows,"engine":Engine.get_version_info(),"display":DisplayServer.get_name(),"renderer":RenderingServer.get_current_rendering_method(),"human_qa":"NOT_RUN","scope":"first solution witness checkpoints, active worlds, four legal camera actions, center-ray AABB visibility proxy; not exhaustive reachability or pixel visibility"}
	FileAccess.open(evidence.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	quit(0 if failures.is_empty() else 1)
