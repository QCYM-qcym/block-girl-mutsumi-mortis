extends "res://tests/beta_sprint/mv30_space009/camera_readability.gd"
var layout
var label_rows: Array = []
var baseline := OS.get_environment("MV30_MARKER_BASELINE") == "1"
func labels(host) -> Array:
	var found: Array = []
	var marks = host.geometry_root.get_node_or_null("ActionMarkers")
	if marks == null: return found
	for marker in marks.get_children():
		for child in marker.get_children():
			if child is Label3D and child.is_visible_in_tree(): found.append(child)
	return found
func text_rect(label: Label3D, camera: Camera3D) -> Rect2:
	var font: Font = label.font if label.font != null else ThemeDB.fallback_font
	var dimensions := Vector2.ZERO
	for line in label.text.split("\n"):
		dimensions.x = maxf(dimensions.x,font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,label.font_size).x)
		dimensions.y += font.get_height(label.font_size)
	dimensions += Vector2.ONE * label.outline_size * 2
	var p: Vector2 = camera.unproject_position(label.global_position)
	var scale_x := p.distance_to(camera.unproject_position(label.global_position+camera.global_basis.x*label.pixel_size))
	var scale_y := p.distance_to(camera.unproject_position(label.global_position+camera.global_basis.y*label.pixel_size))
	var size := dimensions * Vector2(scale_x,scale_y)
	return Rect2(p+Vector2(label.offset.x*scale_x,-label.offset.y*scale_y)-size*0.5,size)
func actor_rect(host) -> Rect2:
	var bounds := Rect2()
	var first := true
	for x in [-0.58,0.58]:
		for y in [-0.58,0.58]:
			for z in [-0.58,0.58]:
				var p: Vector2 = host.camera.unproject_position(host.actor.global_transform*Vector3(x,y,z))
				bounds = Rect2(p,Vector2.ZERO) if first else bounds.expand(p)
				first = false
	return bounds
func inspect(level,stage: int) -> void:
	if not baseline and not is_instance_valid(layout):
		layout = load("res://game/levels/mutsumi/spatial_chapter/visuals/marker_layout.gd").new()
		level.add_child(layout)
		layout.bind(level.host)
	await super.inspect(level,stage)
	if is_instance_valid(layout):
		var offsets: Array = []
		for label in labels(level.host): offsets.append(label.offset)
		layout.bind(level.host)
		await process_frame
		var after: Array = []
		for label in labels(level.host): after.append(label.offset)
		check(offsets == after,"idempotent binding without offset drift")
func capture(level,stage: int,resolution: Vector2i) -> void:
	var host = level.host
	var ls := labels(host)
	var rectangles: Array = []
	var before: Dictionary = host.runtime.get_state().duplicate(true)
	for label in ls: rectangles.append(text_rect(label,host.camera))
	var player := actor_rect(host)
	for i in ls.size():
		check(not rectangles[i].intersects(player),"marker clears actor: "+str(level.map_id)+"/"+str(stage)+"/q"+str(host.runtime.get_state().camera_quadrant))
		check(root.get_visible_rect().encloses(rectangles[i]),"marker within viewport")
		for block in host.geometry_root.get_children():
			if block is MeshInstance3D and block.is_visible_in_tree():
				var bounds := Rect2()
				for corner in 8:
					var projected: Vector2 = host.camera.unproject_position(block.global_transform*block.get_aabb().get_endpoint(corner))
					bounds = Rect2(projected,Vector2.ZERO) if corner == 0 else bounds.expand(projected)
				check(not rectangles[i].intersects(bounds),"marker avoids visible block projection")
		for j in range(i): check(not rectangles[i].intersects(rectangles[j]),"markers do not overlap")
		var offset_before: Vector2 = ls[i].offset
		for frame in 3: await process_frame
		check(ls[i].offset.is_equal_approx(offset_before),"stable layout no jitter")
	check(host.runtime.get_state() == before,"layout does not mutate Runtime")
	label_rows.append({"map":str(level.map_id),"stage":stage,"size":str(resolution),"quadrant":host.runtime.get_state().camera_quadrant,"actor_rect":str(player),"rects":rectangles.map(func(r):return str(r)),"offsets":ls.map(func(l):return str(l.offset))})
	await super.capture(level,stage,resolution)
	FileAccess.open(evidence.path_join("marker_rows.json"),FileAccess.WRITE).store_string(JSON.stringify(label_rows,"\t"))
func run() -> void:
	if not baseline:
		await super.run()
		return
	root.content_scale_size = Vector2i.ZERO
	var level = Level.new()
	level.map_id = &"world_shift_gate_lab"
	root.add_child(level)
	level.set_process_input(false);level.set_process_unhandled_key_input(false)
	await process_frame
	await inspect(level,0)
	FileAccess.open(evidence.path_join("baseline_failures.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	level.free()
	quit(0 if failures.is_empty() else 1)
