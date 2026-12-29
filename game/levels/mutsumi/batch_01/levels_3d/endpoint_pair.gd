extends Node2D
## Add directly under the presenter in its presentation SubViewport.
## Label ownership, anchors and link authority stay with the presenter.
const RIM := Color("203944")
const A := Color("a4e0ce")
const B := Color("efe3b9")
var _source: WeakRef
var _saved: Array[Dictionary] = []
var _marks: Array[Dictionary] = []
var _active := true

func bind(presenter: Node) -> void:
	_restore()
	_source = weakref(presenter) if is_instance_valid(presenter) else null
	process_priority = 110
	if _source != null:
		for row in presenter.get("link_markers"):
			var label: Label3D = row.node
			_saved.append({"node":weakref(label),"offset":label.offset,"pixel":label.pixel_size})
	_process(0.0)

func set_active(value: bool) -> void:
	_active = value
	visible = value
	if value: _process(0.0)

func _restore() -> void:
	for item in _saved:
		var label = item.node.get_ref()
		if is_instance_valid(label):
			label.offset = item.offset
			label.pixel_size = item.pixel
	_saved.clear()
	_marks.clear()
	queue_redraw()

func _exit_tree() -> void:
	_restore()
	_source = null

func _process(_delta: float) -> void:
	if not _active: return
	_marks.clear()
	queue_redraw()
	var p = _source.get_ref() if _source != null else null
	if not is_instance_valid(p) or _saved.size() != 2 or not p.is_inside_tree(): return
	var cam: Camera3D = p.camera
	var area := cam.get_viewport().get_visible_rect()
	if area.size.y < 1.0: return
	var joined: bool = p.graph.link.active and not p.view.busy
	var edges: Array[Vector2] = []
	var labels: Array[Label3D] = []
	for i in 2:
		var label: Label3D = _saved[i].node.get_ref()
		if not is_instance_valid(label): return
		if not label.is_visible_in_tree(): continue
		var anchor = p.link_markers[i].anchor
		var point: Vector3 = p.to_global(p.displayed_position(anchor.position(),anchor.platform))
		edges.append(cam.unproject_position(point))
		labels.append(label)
	if labels.size() != 2 or labels[0].text != labels[1].text:
		for item in _saved:
			var original: Label3D = item.node.get_ref()
			original.offset = item.offset
			original.pixel_size = item.pixel
		return
	var pixels := area.size.y / cam.size
	var em := clampf(area.size.y * 0.026,18.0,30.0)
	var bounds := Rect2()
	var corners := PackedVector2Array()
	var cube := AABB(-Vector3.ONE * 0.54,Vector3.ONE * 1.08)
	for i in 8:
		var v := cam.unproject_position(p.actor.global_transform * cube.get_endpoint(i))
		corners.append(v)
		bounds = Rect2(v,Vector2.ZERO) if i == 0 else bounds.expand(v)
	var hull := Geometry2D.convex_hull(corners)
	var safe: Rect2 = p._camera_safe_rect(area.size)
	var occupied: Array[Rect2] = [bounds.grow(36.0)]
	# A projected label still depth-tests against nearer islands. Reserve the
	# current world's displayed stone tiles, including their exposed fascia.
	var roads: Array[Rect2] = []
	for asset in p.assets:
		if not asset.node.is_visible_in_tree(): continue
		if not asset.walkable:
			# Preserve normal depth testing. Avoid projected switches and arches.
			var obstacle := Rect2(cam.unproject_position(asset.node.global_position),Vector2.ZERO)
			for mesh in asset.node.find_children("*","MeshInstance3D",true,false):
				if mesh.mesh == null or not mesh.is_visible_in_tree(): continue
				var box: AABB = mesh.get_aabb()
				for c in 8:
					obstacle = obstacle.expand(cam.unproject_position(mesh.global_transform * box.get_endpoint(c)))
			occupied.append(obstacle.grow(4.0))
			continue
		var top: Vector3 = p.to_global(p.displayed_position(asset.cell,asset.platform))
		var tile := AABB(top+Vector3(-0.5,-0.25,-0.5),Vector3(1.0,0.28,1.0))
		var rect := Rect2(cam.unproject_position(top),Vector2.ZERO)
		for index in 8:
			rect = rect.expand(cam.unproject_position(tile.get_endpoint(index)))
		roads.append(rect)
	var center := Vector2.ZERO
	for i in 2:
		var label := labels[i]
		var factor := em / label.font_size
		label.pixel_size = factor / pixels
		var edge := edges[i]
		if not joined or i == 0:
			var width := label.font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.font_size).x * factor
			var half := Vector2(width * 0.5 + 10.0, em * 0.75 + 3.0)
			center = _place(edge,half,occupied,roads,safe)
			occupied.append(Rect2(center-half,half*2.0).grow(6.0))
			var line_start := edge.clamp(center-half,center+half)
			var tip := edge
			for n in range(1,hull.size()):
				var hit: Variant = Geometry2D.segment_intersects_segment(line_start,edge,hull[n-1],hull[n])
				if hit != null and line_start.distance_squared_to(hit) < line_start.distance_squared_to(tip):
					tip = hit
			if tip != edge: tip = tip.move_toward(line_start,7.0)
			if tip.distance_to(line_start) > 7.0:
				_marks.append({"start":line_start,"tip":tip,"side":i,"joined":joined})
		var delta_px := center - cam.unproject_position(label.global_position)
		label.offset = Vector2(delta_px.x,-delta_px.y) / factor

func _place(edge: Vector2, half: Vector2, occupied: Array[Rect2], roads: Array[Rect2], safe: Rect2) -> Vector2:
	var best := edge
	var cost := INF
	for distance in [32.0,60.0,95.0,140.0,200.0,275.0]:
		for direction in [Vector2.UP,Vector2.LEFT,Vector2.RIGHT,Vector2.DOWN,Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
			var at: Vector2 = (edge + direction * (half + Vector2.ONE*distance)).clamp(safe.position+half,safe.end-half)
			var box := Rect2(at-half,half*2.0)
			var score := at.distance_to(edge) + (15.0 if direction != Vector2.DOWN else 0.0)
			if edge.distance_to(edge.clamp(box.position,box.end)) < 26.0: score += 2000.0
			for other in occupied:
				if box.intersects(other): score += 10000.0 + box.intersection(other).get_area()
			for road in roads:
				if box.intersects(road): score += 500.0
			if score < cost:
				cost = score
				best = at
	return best

func _draw() -> void:
	for mark in _marks:
		var tip: Vector2 = mark.tip
		var tint := A if mark.side == 0 else B
		draw_line(mark.start,tip,RIM,3.6,true)
		draw_line(mark.start,tip,tint,1.6,true)
		draw_circle(tip,6.5,RIM,true,-1.0,true)
		for i in 2:
			if not mark.joined and i != mark.side: continue
			var angle := PI*0.5 + PI*i
			draw_arc(tip,4.1,angle+0.12,angle+PI-0.12,16,A if i==0 else B,2.4,true)
