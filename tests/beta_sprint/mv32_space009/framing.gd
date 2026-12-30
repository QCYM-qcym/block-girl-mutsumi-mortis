extends SceneTree
const Level = preload("res://game/levels/mutsumi/spatial_chapter/spatial_level.gd")
const Maps = preload("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")
const Geometry = preload("res://foundation/spatial/surface_geometry.gd")
const View = preload("res://foundation/game_feel/view_contract.gd")
const Goal = preload("res://foundation/rules/goal_evaluator.gd")
const Key = preload("res://foundation/contracts/state_key.gd")
var evidence := OS.get_environment("MV32_SPACE009_EVIDENCE")
var baseline := OS.get_environment("MV32_BASELINE") == "1"
var smoke := OS.get_environment("MV32_SMOKE") == "1"
var checks := 0
var failures: Array = []
var rows: Array = []
var transitions: Array = []
var layout
var motion_frames := 0
var max_turn_zoom_delta := 0.0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok: failures.append(label)
func settle(host) -> void:
	var deadline := Time.get_ticks_msec()+7000
	while (not host.runtime.is_idle() or host.presenter.snapshot().phase!="IDLE" or not host._camera_motion.is_empty() or not host._shift_identity.is_empty() or (is_instance_valid(layout) and not baseline and not layout._release.is_empty())) and Time.get_ticks_msec()<deadline:
		await process_frame
		await RenderingServer.frame_post_draw
		if not baseline and is_instance_valid(layout):
			motion_frames += 1
			var hud = host.get_parent().hud
			var size: Vector2 = host.camera.get_viewport().get_visible_rect().size
			var safe := Rect2(8,hud._header.end.y+6,size.x-16,minf(hud._strip.position.y,hud.footer.position.y)-hud._header.end.y-12)
			check(safe.grow(2).encloses(mesh_rect(host.actor,host.camera)),"moving actor clears HUD")
			check(safe.grow(2).encloses(mesh_rect(host.geometry_root,host.camera)),"landing platforms visible throughout native motion")
	check(host.runtime.is_idle() and host.presenter.snapshot().phase=="IDLE" and host._camera_motion.is_empty() and host._shift_identity.is_empty(),"native completion")
func action(host, value: Dictionary) -> void:
	var initial_size: float = host.camera.size
	var result: Dictionary = host.runtime.request_action(value)
	check(result.status==0,"native action accepted "+str(value))
	await settle(host)
	await RenderingServer.frame_post_draw
	if not baseline and int(value.kind)==9:
		var zoom_delta := absf(host.camera.size-initial_size)
		max_turn_zoom_delta = maxf(max_turn_zoom_delta,zoom_delta)
func mesh_rect(node: Node3D,camera: Camera3D) -> Rect2:
	var result := Rect2()
	var first := true
	var meshes: Array = node.find_children("*","MeshInstance3D",true,false)
	if node is MeshInstance3D: meshes.append(node)
	for mesh in meshes:
		if mesh.mesh==null or not mesh.is_visible_in_tree(): continue
		for corner in 8:
			var point: Vector2 = camera.unproject_position(mesh.global_transform*mesh.get_aabb().get_endpoint(corner))
			result = Rect2(point,Vector2.ZERO) if first else result.expand(point)
			first = false
	return result
func capture(level,stage: String,size: Vector2i) -> void:
	var h=level.host
	var state: Dictionary=h.runtime.get_state()
	var baked: Dictionary=h.runtime.get_level()
	var name := "%s_%s_%dx%d_q%d_w%d"%[level.map_id,stage,size.x,size.y,state.camera_quadrant,state.player.location.layer]
	if stage=="feedback":
		var denied: Dictionary=h.runtime.request_action({"kind":1})
		check(denied.status!=0,"S02 denied shift at every viewpoint")
		for frame in 4: await process_frame
	var hud=level.hud
	var safe := Rect2(10,hud._header.end.y+8,size.x-20,minf(hud._strip.position.y,hud.footer.position.y)-hud._header.end.y-16)
	var actor := mesh_rect(h.actor,h.camera)
	check(safe.encloses(actor),name+" actor clears HUD")
	var scenery := mesh_rect(h.geometry_root,h.camera)
	check(safe.grow(2).encloses(scenery),name+" every visible platform and marker mesh clears HUD")
	check(h.camera.projection==Camera3D.PROJECTION_ORTHOGONAL,name+" orthographic")
	check(h.camera.basis.is_equal_approx(View.basis(state.camera_quadrant)),name+" authoritative observation basis unchanged")
	var before: Dictionary=state.duplicate(true)
	var camera_size: float=h.camera.size
	var camera_pose: Transform3D=h.camera.transform
	var geometry: Dictionary=Geometry.snapshot(baked,state)
	check(geometry.ok,name+" geometry resolved")
	var faces: Array=[]
	for anchor in geometry.value.anchors:
		if anchor.layer!=state.player.location.layer: continue
		var center := Vector3(anchor.position2)*0.5
		var px: Vector2=h.camera.unproject_position(center)
		check(safe.grow(2).has_point(px),name+" all face anchors visible including landing targets")
		faces.append({"id":str(anchor.face_id),"pixel":[px.x,px.y]})
	for frame in 4: await process_frame
	check(h.runtime.get_state()==before,name+" runtime unchanged by idle framing")
	check(Geometry.snapshot(h.runtime.get_level(),h.runtime.get_state())==geometry,name+" logical geometry unchanged")
	check(is_equal_approx(camera_size,h.camera.size) and camera_pose.is_equal_approx(h.camera.transform),name+" no idle camera jitter")
	check(root.size==size and root.get_visible_rect().size==Vector2(size),name+" actual viewport size")
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(evidence.path_join(name+".png"))==OK,name+" capture")
	rows.append({"name":name,"map":str(level.map_id),"stage":stage,"size":[size.x,size.y],"world":state.player.location.layer,"q":state.camera_quadrant,"camera_size":camera_size,"actor":str(actor),"scenery":str(scenery),"safe":str(safe),"state_key":Key.build(baked,state).key,"faces":faces})
func inspect(level,stage: String) -> void:
	var before: Dictionary=level.host.runtime.get_state()
	for size in [Vector2i(960,720),Vector2i(1280,720),Vector2i(1920,1080)]:
		root.size=size
		for frame in 5: await process_frame
		for quadrant in 4:
			if level.host.runtime.get_state().camera_quadrant!=quadrant: await action(level.host,{"kind":9,"camera_quadrant":quadrant})
			for frame in 3: await process_frame
			await capture(level,stage,size)
	if level.host.runtime.get_state().camera_quadrant!=before.camera_quadrant: await action(level.host,{"kind":9,"camera_quadrant":before.camera_quadrant})
	check(before==level.host.runtime.get_state(),"camera matrix restores full logical state")
func run() -> void:
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size=Vector2i.ZERO
	check(DisplayServer.get_name()!="headless","real rendering")
	for id in Maps.ids():
		var level=Level.new()
		level.map_id=id
		root.add_child(level)
		level.set_process_input(false); level.set_process_unhandled_key_input(false)
		await process_frame
		if not baseline:
			layout=load("res://game/levels/mutsumi/spatial_chapter/visuals/chapter_framing.gd").new()
			level.add_child(layout)
			for frame in 3: await process_frame
			var original_size: float=level.host.camera.size
			var original_basis: Basis=level.host.camera.basis
			var original_state: Dictionary=level.host.runtime.get_state()
			var probes := [Vector3.ZERO,Vector3.RIGHT,Vector3.UP,Vector3.FORWARD]
			var original_pixels: Array=[]
			for point in probes: original_pixels.append(level.host.camera.unproject_position(point))
			layout.bind(level.host)
			check(level.host.camera.basis==original_basis,"bind never rotates observation")
			check(level.host.runtime.get_state()==original_state,"bind does not alter authoritative state")
			var scale: float=original_size/level.host.camera.size
			var origin: Vector2=level.host.camera.unproject_position(probes[0])
			for i in range(1,probes.size()):
				var delta: Vector2=level.host.camera.unproject_position(probes[i])-origin
				check(delta.is_equal_approx((original_pixels[i]-original_pixels[0])*scale),"projection is uniform scale plus translation")
		await inspect(level,"start")
		if id==&"orientation_loop_lab":
			var denied: Dictionary=level.host.runtime.request_action({"kind":1})
			check(denied.status!=0,"S02 genuine denied world shift")
			for frame in 4: await process_frame
			await inspect(level,"feedback")
		if not baseline and not smoke:
			var witnesses: Dictionary=Maps.witnesses(id)
			for label in witnesses:
				if not str(label).begins_with("solution"): continue
				level.reset_level()
				await settle(level.host)
				for step in witnesses[label].size():
					await action(level.host,witnesses[label][step])
					await inspect(level,str(label)+"_"+str(step))
				check(Goal.is_goal(level.host.runtime.get_level(),level.host.runtime.get_state()).is_goal,"native goal reached "+str(id)+"/"+str(label))
				# S04/S05 both landing branches; other maps first solution suffices.
				if id not in [&"perspective_fork_lab",&"rubik_spatial_puzzle_01"]: break
		if not baseline:
			var camera: Camera3D=level.host.camera
			var fitted := camera.transform
			var fitted_size := camera.size
			layout.bind(level.host)
			await process_frame
			await RenderingServer.frame_post_draw
			check(camera.transform.is_equal_approx(fitted) and is_equal_approx(camera.size,fitted_size),"idempotent rebind")
			var expected_default: float=layout._native_size
			layout.bind(null)
			check(is_equal_approx(camera.size,expected_default),"unbind restores native size")
			check(camera.position.is_equal_approx(level.host._camera_center+camera.basis.z*25.0),"unbind restores native center")
			camera.projection=Camera3D.PROJECTION_PERSPECTIVE
			var untouched := camera.transform
			layout.bind(level.host)
			await process_frame
			check(camera.projection==Camera3D.PROJECTION_PERSPECTIVE and camera.transform==untouched,"unsupported projection stays native")
			camera.projection=Camera3D.PROJECTION_ORTHOGONAL
			layout.bind(null)
			layout.bind(level.host)
			await process_frame
		check(level.host.host_issues.is_empty(),"no host issues "+str(id))
		level.free()
		await process_frame
	FileAccess.open(evidence.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"rows":rows,"baseline":baseline,"motion_frames":motion_frames,"max_turn_zoom_delta":max_turn_zoom_delta,"renderer":RenderingServer.get_current_rendering_method(),"engine":Engine.get_version_info(),"human_qa":"NOT_RUN"},"\t"))
	quit(0 if failures.is_empty() else 1)
