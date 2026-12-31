extends Node
## Presentation-only decluttering of the existing billboard action labels.
## Keep a readable screen size without moving anchors or changing Runtime state.
const MARGIN := 12.0
const Tokens = preload("res://game/shell/visual_01/tokens.gd")
var enforce_readability := false
const GAP := 8.0
var _host: WeakRef
var _originals: Dictionary = {}
# Screen-space annotation below the HUD. Only the formal wrapper opts in.
class EdgeLeaders extends Node2D:
	var segments: Array[PackedVector2Array] = []

	func _draw() -> void:
		var rim := Color("172e38")
		var core := Color("f4e6b9")
		for line in segments:
			draw_line(line[0], line[1], rim, 3.0, true)
			draw_line(line[0], line[1], core, 1.25, true)
			draw_circle(line[1], 4.5, rim, true, -1.0, true)
			draw_arc(line[1], 2.8, 0, TAU, 24, core, 1.4, true)

var _leaders: EdgeLeaders
var _last_inputs: Array = []

func _invalidate_layout() -> void:
	_last_inputs.clear()

# Compare exact values, never a hash or an approximate camera angle. Include
# the previous outputs so a host reset of a surviving label also forces layout.
func _layout_inputs(camera: Camera3D, actor: Node3D, geometry: Node,
		labels: Array[Label3D], show_edges: bool) -> Array:
	var inputs := [camera.global_transform, camera.get_camera_transform(), camera.get_camera_projection(),
		camera.get_viewport().get_visible_rect(), actor.global_transform,
		enforce_readability, show_edges, is_instance_valid(_leaders)]
	for block in geometry.get_children():
		if block is MeshInstance3D and block.is_visible_in_tree():
			inputs.append([block.global_transform, block.get_aabb()])
	for label in labels:
		var source := label.get_parent() as Node3D
		var font: Font = label.font if label.font != null else ThemeDB.fallback_font
		if not font.changed.is_connected(_invalidate_layout):
			font.changed.connect(_invalidate_layout)
		inputs.append([label.get_instance_id(), label.is_visible_in_tree(),
			label.global_transform, label.text, font.get_instance_id(), label.font_size,
			label.horizontal_alignment, label.vertical_alignment, label.outline_size,
			label.offset, label.pixel_size, source.global_position if source else null,
			label.get_parent().get_meta("face_id",""), label.get_parent().get_meta("kind","")])
	return inputs

func suspend_guides() -> void:
	_invalidate_layout()
	# The Shell disables processing immediately, before the next redraw.
	if is_instance_valid(_leaders):
		_leaders.hide()
		_leaders.segments.clear()

func bind(host: Node) -> void:
	if _host != null and _host.get_ref() == host: return
	_restore()
	_host = weakref(host) if is_instance_valid(host) else null
	process_priority = 100
	set_process(_host != null)
	if _host != null: _process(0.0)
func _exit_tree() -> void:
	_restore()
	_host = null
func _restore() -> void:
	_invalidate_layout()
	if is_instance_valid(_leaders):
		_leaders.hide()
		_leaders.queue_free()
		_leaders = null
	for entry in _originals.values():
		var label = entry.ref.get_ref()
		if is_instance_valid(label):
			_reset_label(label, entry)
	_originals.clear()

func _reset_label(label: Label3D, entry: Dictionary) -> void:
	label.position = entry.position
	label.offset = entry.offset
	label.pixel_size = entry.pixel_size
	label.font = entry.font
	label.outline_size = entry.outline
	label.modulate = entry.ink
	label.outline_modulate = entry.halo

func _process(_delta: float) -> void:
	layout_markers()

func layout_markers() -> void:
	var host = _host.get_ref() if _host != null else null
	if not is_instance_valid(host):
		suspend_guides()
		return
	var camera: Camera3D = host.get("camera")
	var actor: Node3D = host.get("actor")
	var geometry: Node = host.get("geometry_root")
	if not is_instance_valid(camera) or not is_instance_valid(actor) or not is_instance_valid(geometry):
		suspend_guides()
		return
	var show_edges: bool = enforce_readability and host.get("lab_id") in [&"perspective_fork_lab", &"rubik_spatial_puzzle_01"] and not host.get("paused")
	var markers := geometry.get_node_or_null("ActionMarkers")
	var labels: Array[Label3D] = []
	if markers != null:
		for marker in markers.get_children():
			for child in marker.get_children():
				if child is Label3D and child.billboard == BaseMaterial3D.BILLBOARD_ENABLED:
					labels.append(child)
	var inputs := _layout_inputs(camera, actor, geometry, labels, show_edges)
	if inputs == _last_inputs:
		return
	# Only cache a fixed point. A changed offset, size or font must settle
	# before a later external reset can safely be compared with the snapshot.
	_last_inputs = []
	if is_instance_valid(_leaders):
		_leaders.segments.clear()
		_leaders.queue_redraw()
	var alive: Dictionary = {}
	var inner := false
	if enforce_readability and host.runtime != null and host.runtime.is_loaded():
		inner = int(host.runtime.get_state().player.location.layer) == 1
	for label in labels:
		var id := label.get_instance_id()
		alive[id] = true
		if not _originals.has(id):
			_originals[id] = {"ref":weakref(label),"position":label.position,"offset":label.offset,"pixel_size":label.pixel_size,
				"font":label.font,"outline":label.outline_size,
				"ink":label.modulate,"halo":label.outline_modulate}
			if enforce_readability:
				if label.get_parent().get_meta("kind", "") == "SHIFT_GATE":
					label.position.y = 0.45
				label.font = Tokens.font(false, 610)
				# Preserve the authored marker hues. Put the ink on the light
				# face of the sky and the pale lettering on the dusk face.
				var accent := label.modulate
				label.outline_size = 6
				if inner:
					label.modulate = accent.lerp(Color("fffaf4"), 0.32)
					label.outline_modulate = Color("242039")
				else:
					label.modulate = accent.darkened(0.67)
					label.outline_modulate = Color("f4f7ed")
	for id in _originals.keys():
		if not alive.has(id):
			var old = _originals[id].ref.get_ref()
			if is_instance_valid(old):
				_reset_label(old, _originals[id])
			_originals.erase(id)
	labels.sort_custom(func(a,b): return _sort_key(a) < _sort_key(b))
	var occupied: Array[Rect2] = [_actor_bounds(actor,camera).grow(GAP)]
	for block in geometry.get_children():
		if block is MeshInstance3D and block.is_visible_in_tree():
			occupied.append(_mesh_bounds(block,camera).grow(4.0))
	var viewport := camera.get_viewport().get_visible_rect().grow(-MARGIN)
	for label in labels:
		var original: Vector2 = _originals[label.get_instance_id()].offset
		if not label.is_visible_in_tree() or camera.is_position_behind(label.global_position):
			label.offset = original
			continue
		var scale := _pixel_scale(label,camera)
		if scale.x < 0.0001 or scale.y < 0.0001: continue
		# Long camera spans on Fork shrink the original glyphs to ~9px.
		# Derive the floor from the original size to support resizing both ways.
		var minimum := clampf(camera.get_viewport().get_visible_rect().size.y / 40.0,18.0,23.0)
		var native_size: float = _originals[label.get_instance_id()].pixel_size
		var wanted := maxf(native_size, label.pixel_size * minimum / (label.font_size * scale.y))
		if enforce_readability and absf(wanted - label.pixel_size) > 0.000005:
			label.pixel_size = wanted
			scale = _pixel_scale(label,camera)
		var rect := _label_rect(label,camera,original,scale).grow(2.0)
		var displacement := _choose_offset(rect,occupied,viewport)
		label.offset = original + Vector2(displacement.x/scale.x,-displacement.y/scale.y)
		var placed := Rect2(rect.position+displacement,rect.size)
		occupied.append(placed.grow(GAP*0.5))
		var source := label.get_parent() as Node3D
		if show_edges and source != null and source.get_meta("kind","") == "MOVE_EDGE":
			_connect_edge(source, placed, actor, camera)
	if inputs == _layout_inputs(camera, actor, geometry, labels, show_edges):
		_last_inputs = inputs

func _connect_edge(source: Node3D, placed: Rect2, actor: Node3D, camera: Camera3D) -> void:
	# World anchor comes from the authored edge marker, never from a possible
	# destination or the label's translated billboard. Keep its original offset.
	if camera.is_position_behind(source.global_position): return
	var anchor := camera.unproject_position(source.global_position)
	if not camera.get_viewport().get_visible_rect().has_point(anchor): return
	var box := placed.grow(-3.0)
	var start := anchor.clamp(box.position, box.end)
	var tip := anchor
	# Stop at the first projected actor contour, including during physical rolls.
	# Never draw a line across the character to a hidden edge.
	var corners := PackedVector2Array()
	for i in 8:
		var point := AABB(Vector3.ONE * -0.54, Vector3.ONE * 1.08).get_endpoint(i)
		corners.append(camera.unproject_position(actor.global_transform * point))
	var hull := Geometry2D.convex_hull(corners)
	for i in range(1, hull.size()):
		var hit: Variant = Geometry2D.segment_intersects_segment(start, anchor, hull[i-1], hull[i])
		if hit != null and start.distance_squared_to(hit) < start.distance_squared_to(tip):
			tip = hit
	if tip != anchor: tip = tip.move_toward(start, 4.0)
	if start.distance_to(tip) < 5.0: return
	if not is_instance_valid(_leaders):
		_leaders = EdgeLeaders.new()
		_leaders.name = "MoveEdgeLeaders"
		add_child(_leaders)
	_leaders.show()
	_leaders.segments.append(PackedVector2Array([start, tip]))
	_leaders.queue_redraw()


func _sort_key(label: Label3D) -> String:
	var marker := label.get_parent()
	return str(marker.get_meta("face_id",""))+"/"+str(marker.get_meta("kind",""))+"/"+label.text
func _pixel_scale(label: Label3D,camera: Camera3D) -> Vector2:
	var p := camera.unproject_position(label.global_position)
	var scale := label.global_basis.get_scale()
	return Vector2(
		p.distance_to(camera.unproject_position(label.global_position+camera.global_basis.x*label.pixel_size*absf(scale.x))),
		p.distance_to(camera.unproject_position(label.global_position+camera.global_basis.y*label.pixel_size*absf(scale.y))))
func _label_rect(label: Label3D,camera: Camera3D,original: Vector2,scale: Vector2) -> Rect2:
	var font: Font = label.font if label.font != null else ThemeDB.fallback_font
	var dimensions := Vector2.ZERO
	for line in label.text.split("\n"):
		dimensions.x = maxf(dimensions.x,font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,label.font_size).x)
		dimensions.y += font.get_height(label.font_size)
	var align := Vector2(0.5,0.5)
	if label.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT: align.x = 0
	elif label.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT: align.x = 1
	if label.vertical_alignment == VERTICAL_ALIGNMENT_TOP: align.y = 0
	elif label.vertical_alignment == VERTICAL_ALIGNMENT_BOTTOM: align.y = 1
	var p := camera.unproject_position(label.global_position)+Vector2(original.x*scale.x,-original.y*scale.y)
	var padding := Vector2.ONE*label.outline_size
	return Rect2(p-(dimensions*align+padding)*scale,(dimensions+padding*2)*scale)
func _actor_bounds(actor: Node3D,camera: Camera3D) -> Rect2:
	# Formal actor is a unit cube; allow extra room for its face markings.
	var bounds := Rect2()
	var first := true
	for x in [-0.58,0.58]:
		for y in [-0.58,0.58]:
			for z in [-0.58,0.58]:
				var p := camera.unproject_position(actor.global_transform*Vector3(x,y,z))
				bounds = Rect2(p,Vector2.ZERO) if first else bounds.expand(p)
				first = false
	return bounds
func _choose_offset(rect: Rect2,occupied: Array[Rect2],viewport: Rect2) -> Vector2:
	var candidates: Array[Vector2] = [Vector2.ZERO]
	for ring in range(1,17):
		var distance := float(ring)*16.0
		for direction in [Vector2.UP,Vector2.RIGHT,Vector2.LEFT,Vector2.DOWN,Vector2(1,-1),Vector2(-1,-1),Vector2(1,1),Vector2(-1,1)]:
			candidates.append(direction*distance)
	var best := Vector2.ZERO
	var best_score := INF
	for candidate in candidates:
		var shifted := Rect2(rect.position+candidate,rect.size)
		var score := candidate.length()*0.001
		if not viewport.encloses(shifted): score += 100000.0
		for obstacle in occupied:
			if shifted.intersects(obstacle): score += shifted.intersection(obstacle).get_area()+1000.0
		if score < best_score:
			best_score = score
			best = candidate
		if score < 1000.0: return candidate
	# Dense future scenes retain their text; bounded best-effort, never hide clues.
	return best

func _mesh_bounds(mesh: MeshInstance3D,camera: Camera3D) -> Rect2:
	var aabb := mesh.get_aabb()
	var bounds := Rect2()
	for index in 8:
		var p := camera.unproject_position(mesh.global_transform*aabb.get_endpoint(index))
		bounds = Rect2(p,Vector2.ZERO) if index == 0 else bounds.expand(p)
	return bounds
