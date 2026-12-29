extends Node
## Read-only, surface-bound inlays for the five spatial chapter laboratories.
## Gate and camera notches describe authored identity, never move permission.
## All children and resources are owned here; the Host's rebuilt geometry is untouched.

const Geometry = preload("res://foundation/spatial/surface_geometry.gd")
const Goal = preload("res://foundation/rules/goal_evaluator.gd")
# The unchanged Host's round action mark ends at +0.0425 above its anchor.
const SURFACE_LIFT := 0.048
const OUTLINE_WIDTH := 0.052
const INK_WIDTH := 0.025
const COLORS := {
	"outline": Color("192a39"), "teal": Color("81b8b7"),
	"indigo": Color("a4abc9"), "matched": Color("a2d0ba"),
	"goal": Color("b7cfc5"), "quiet": Color("596a7b"),
	"paper": Color("dae4df")
}

var _host: Node
var _runtime: Object
var _root: Node3D
var _scope: Dictionary = {}
var _last_commit := -1
var _records: Array[Dictionary] = []
var _materials: Dictionary = {}
var _meshes: Dictionary = {}
var _render_revision := 0
var _last_failure := ""
var _bound := false
var _host_has_runtime := false


func _init() -> void:
	# This observer can retire its own visuals even if the SceneTree is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS


func bind(host: Node) -> void:
	var candidate: Object = _read_runtime(host)
	if host == _host and candidate == _runtime and _bound:
		_sync_current()
		return
	_release_binding()
	if not is_instance_valid(host): return
	_host = host
	_host_has_runtime = _has_property(host, &"runtime")
	_host.tree_exiting.connect(_on_host_exiting)
	_runtime = candidate
	_bound = host is Node3D and _supported_runtime(candidate)
	if not _bound: return
	_runtime.connect(&"committed", _on_committed)
	_sync_current(true)


func close() -> void:
	_release_binding()


func snapshot() -> Dictionary:
	return {
		"bound": _bound and is_instance_valid(_host) and is_instance_valid(_runtime),
		"marker_count": _records.size(), "records": _records.duplicate(true),
		"scope": _scope.duplicate(true), "visible": is_instance_valid(_root) and _root.visible,
		"render_revision": _render_revision, "last_failure": _last_failure,
		"mesh_cache_count": _meshes.size(), "material_cache_count": _materials.size()
	}


func _process(_delta: float) -> void:
	if not is_instance_valid(_host):
		if _bound or is_instance_valid(_root): _release_binding()
		return
	var candidate: Object = _host.get(&"runtime") if _host_has_runtime else null
	if candidate != _runtime:
		bind(_host)
		return
	_sync_current()


func _on_committed(state: Dictionary) -> void:
	if not _binding_is_current() or not bool(_runtime.call(&"is_loaded")): return
	# Ignore obsolete payloads. Only a fresh authoritative snapshot can render.
	var actual: Dictionary = _runtime.call(&"get_state")
	if actual != state: return
	_sync_current()


func _sync_current(force: bool = false) -> void:
	if not _binding_is_current():
		_clear_root()
		_scope = {}
		_last_commit = -1
		return
	if not bool(_runtime.call(&"is_loaded")):
		_clear_root()
		_scope = {}
		_last_commit = -1
		_last_failure = ""
		return
	var scope: Dictionary = _runtime.call(&"get_presentation_scope")
	var count: int = int(_runtime.call(&"get_commit_count"))
	if bool(_runtime.call(&"is_paused")):
		if scope != _scope: _clear_root()
		if is_instance_valid(_root): _root.hide()
		return
	if not force and scope == _scope and count == _last_commit:
		if is_instance_valid(_root):
			_root.show()
			return
		if not _last_failure.is_empty(): return
	var level: Dictionary = _runtime.call(&"get_level")
	var state: Dictionary = _runtime.call(&"get_state")
	# A synchronous lifecycle observer may have replaced the level while queried.
	if not bool(_runtime.call(&"is_loaded")) or scope != _runtime.call(&"get_presentation_scope") or count != int(_runtime.call(&"get_commit_count")):
		_clear_root()
		return
	_rebuild(level, state, scope, count)


func _rebuild(level: Dictionary, state: Dictionary, scope: Dictionary, count: int) -> void:
	# Resolve once for this render identity, using the real committed world frames.
	var resolved: Dictionary = Geometry.snapshot(level, state)
	_clear_root()
	_scope = scope.duplicate(true)
	_last_commit = count
	_last_failure = ""
	if not bool(resolved.get("ok", false)):
		_last_failure = "INVALID_GEOMETRY"
		return
	var goal_result: Dictionary = Goal.is_goal(level, state)
	var completed := bool(goal_result.get("ok", false)) and bool(goal_result.get("is_goal", false))
	var active_layer: int = int(state.player.location.layer)
	var anchors: Dictionary = {}
	for value in resolved.value.anchors:
		var anchor: Dictionary = value
		if int(anchor.layer) == active_layer: anchors[anchor.face_id] = anchor
	_root = Node3D.new()
	_root.name = "MechanismAccents"
	_root.set_meta(&"mv30_mechanism_accents", true)
	_root.set_meta(&"kind", "MECHANISM_ACCENTS")
	_host.add_child(_root)
	var goal_face: StringName = level.goal.face_id
	var gate_faces: Dictionary = {}
	for value in level.get("shift_gates", []):
		var gate: Dictionary = value
		var face: StringName = gate.source_face_id
		gate_faces[face] = true
		if not anchors.has(face): continue
		var record := {"kind": "SHIFT_GATE", "face_id": face, "gate_id": gate.gate_id, "display_state": "AUTHORED"}
		var marker: Node3D = _marker(anchors[face], record)
		if face == goal_face:
			marker.position += marker.basis * Vector3(-0.255, 0.0, 0.255)
			marker.scale = Vector3.ONE * 0.53
		_symbol(marker, "gate", _gate_paths(), "teal" if active_layer == 0 else "indigo")
	var mechanisms: Dictionary = {}
	for value in level.get("mechanisms", []):
		var mechanism: Dictionary = value
		mechanisms[mechanism.mechanism_id] = mechanism
	for value in level.get("face_locks", []):
		var lock: Dictionary = value
		if not mechanisms.has(lock.mechanism_id): continue
		var mechanism: Dictionary = mechanisms[lock.mechanism_id]
		if not anchors.has(mechanism.face_id): continue
		var matched: bool = state.mechanism_states.get(lock.mechanism_id) == lock.latched_state
		var target: int = int(lock.required_local_face)
		var record := {"kind": "FACE_LOCK", "face_id": mechanism.face_id, "mechanism_id": lock.mechanism_id,
			"target_local_face": target, "target_number": target + 1, "display_state": "MATCHED" if matched else "READY", "fascia_panel_count": 4}
		var marker: Node3D = _marker(anchors[mechanism.face_id], record)
		_symbol(marker, "lock_matched" if matched else "lock_ready", _lock_paths(matched), "matched" if matched else "indigo")
		_target_number(marker, target + 1)
		_fascia(anchors[mechanism.face_id], record, "lock_matched" if matched else "lock_ready", _lock_paths(matched), "matched" if matched else "indigo", target + 1)
	var edges: Dictionary = {}
	for value in level.get("perspective_falls", []):
		var connection: Dictionary = value
		var face: StringName = connection.source_face_id
		if not anchors.has(face): continue
		var edge: int = int(connection.source_edge)
		var key := "%s:%d" % [face, edge]
		if not edges.has(key): edges[key] = {"face_id": face, "source_edge": edge, "quadrants": [], "connection_count": 0, "targets": []}
		edges[key].connection_count += 1
		if not edges[key].targets.has(connection.target_face_id): edges[key].targets.append(connection.target_face_id)
		for quadrant in connection.allowed_camera_quadrants:
			if not edges[key].quadrants.has(quadrant): edges[key].quadrants.append(quadrant)
	for key in edges:
		var entry: Dictionary = edges[key]
		var quadrants: Array = entry.quadrants
		quadrants.sort()
		var quadrant: int = int(state.camera_quadrant)
		var ticks: Array[Dictionary] = []
		for index in 4:
			var authored: bool = quadrants.has(index)
			var current: bool = index == quadrant
			ticks.append({"quadrant": index, "authored": authored, "current": current,
				"display_state": "CURRENT_VIEW_AUTHORED_NOT_PERMISSION" if authored and current else ("AUTHORED" if authored else "VIEW_IDENTITY")})
		var split: bool = entry.targets.size() > 1
		var record := {"kind": "MOVE_EDGE", "face_id": entry.face_id, "source_edge": entry.source_edge,
			"display_state": "AUTHORED", "authored_camera_quadrants": quadrants.duplicate(), "camera_quadrant": quadrant,
			"quadrant_ticks": ticks, "current_view_authored": quadrants.has(quadrant), "authored_connection_count": int(entry.connection_count),
			"target_count": entry.targets.size(), "branching": split}
		var marker: Node3D = _marker(anchors[entry.face_id], record)
		var angle: float = float(entry.source_edge) * PI * 0.5
		marker.position += marker.basis * Vector3(cos(angle) * 0.285, 0.0, -sin(angle) * 0.285)
		marker.rotate_object_local(Vector3.UP, angle)
		_symbol(marker, "fork" if split else "forward_edge", _fork_paths() if split else _forward_paths(), "indigo" if active_layer == 0 else "teal")
		_quadrant_notches(marker, quadrants, quadrant)
	if anchors.has(goal_face):
		var record := {"kind": "GOAL", "face_id": goal_face, "display_state": "COMPLETED" if completed else "AUTHORED", "completed": completed, "fascia_panel_count": 4}
		var marker: Node3D = _marker(anchors[goal_face], record)
		if gate_faces.has(goal_face):
			marker.position += marker.basis * Vector3(0.13, 0.0, -0.13)
			marker.scale = Vector3.ONE * 0.73
		_symbol(marker, "goal_completed" if completed else "goal", _goal_paths(completed), "matched" if completed else "goal")
		_fascia(anchors[goal_face], record, "goal_completed" if completed else "goal", _goal_paths(completed), "matched" if completed else "goal")
	_render_revision += 1


func _marker(anchor: Dictionary, record: Dictionary) -> Node3D:
	var marker := Node3D.new()
	marker.name = "%s_%d" % [record.kind, _records.size()]
	var normal := Vector3(anchor.frame.normal)
	marker.transform = Transform3D(Basis(Vector3(anchor.frame.u), normal, -Vector3(anchor.frame.v)), Vector3(anchor.position2) * 0.5 + normal * SURFACE_LIFT)
	for key in record:
		marker.set_meta(key, record[key].duplicate(true) if record[key] is Array or record[key] is Dictionary else record[key])
	marker.set_meta(&"state", record.display_state)
	_root.add_child(marker)
	_records.append(record.duplicate(true))
	return marker


func _symbol(parent: Node3D, key: String, paths: Array, ink: String) -> void:
	_strokes(parent, "Recess", key + "_outline", paths, OUTLINE_WIDTH, "outline", 0.0)
	_strokes(parent, "Inlay", key + "_ink", paths, INK_WIDTH, ink, 0.003)


func _fascia(anchor: Dictionary, record: Dictionary, key: String, paths: Array, ink: String, number: int = -1) -> void:
	# Independent full-size anchor, deliberately outside the top stamp's layout.
	# These are thin side engravings of the existing unit support, not new blocks.
	var holder := Node3D.new()
	holder.name = "%sFascia" % record.kind
	holder.transform = Transform3D(Basis(Vector3(anchor.frame.u), Vector3(anchor.frame.normal), -Vector3(anchor.frame.v)), Vector3(anchor.position2) * 0.5)
	holder.set_meta(&"kind", "%s_FASCIA" % record.kind)
	holder.set_meta(&"face_id", record.face_id)
	holder.set_meta(&"state", record.display_state)
	if record.has("target_local_face"): holder.set_meta(&"target_local_face", record.target_local_face)
	_root.add_child(holder)
	var outward_normals: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]
	for index in 4:
		var outward: Vector3 = outward_normals[index]
		var panel := Node3D.new()
		panel.name = "Fascia%d" % index
		panel.transform = Transform3D(Basis(Vector3.UP.cross(outward), outward, Vector3.DOWN), outward * 0.504 + Vector3.DOWN * 0.26)
		panel.scale = Vector3.ONE * 0.6
		holder.add_child(panel)
		_symbol(panel, key, paths, ink)
		if number > 0: _target_number(panel, number)


func _target_number(parent: Node3D, number: int) -> void:
	var label := Label3D.new()
	label.name = "TargetNumber"
	label.text = str(number)
	label.font_size = 72
	label.pixel_size = 0.0038
	label.rotation.x = -PI * 0.5
	label.position = Vector3(0.0, 0.009, 0.075)
	label.modulate = COLORS.paper
	label.outline_modulate = COLORS.outline
	label.outline_size = 5
	label.shaded = false
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	parent.add_child(label)


func _quadrant_notches(parent: Node3D, quadrants: Array, current: int) -> void:
	# Four fixed slots are camera identities. The dot follows the current camera
	# even when its slot has no authored connection; no color means "can move".
	for quadrant in 4:
		var y: float = (float(quadrant) - 1.5) * 0.102
		var path: Array = [PackedVector2Array([Vector2(-0.205, y), Vector2(-0.155, y)])]
		_strokes(parent, "ViewNotch%d" % quadrant, "notch_%d" % quadrant, path, 0.021, "indigo" if quadrants.has(quadrant) else "quiet", 0.004)
	if current in range(4):
		var y: float = (float(current) - 1.5) * 0.102
		var path: Array = [PackedVector2Array([Vector2(-0.248, y - 0.019), Vector2(-0.229, y), Vector2(-0.248, y + 0.019)])]
		_strokes(parent, "CurrentView", "current_view_%d" % current, path, 0.012, "paper", 0.006)


func _gate_paths() -> Array:
	return [_arc(0.335, 0.24, PI - 0.24, 24), _arc(0.335, PI + 0.24, TAU - 0.24, 24),
		PackedVector2Array([Vector2(-0.155, 0.105), Vector2(-0.04, 0.0), Vector2(-0.155, -0.105)]),
		PackedVector2Array([Vector2(0.005, 0.105), Vector2(0.12, 0.0), Vector2(0.005, -0.105)])]


func _lock_paths(matched: bool) -> Array:
	var shackle := PackedVector2Array([Vector2(-0.14, 0.10), Vector2(-0.14, 0.235)])
	var arch: PackedVector2Array = _arc(0.14, PI, 0.0, 16)
	for point in arch: shackle.append(point + Vector2(0.0, 0.235))
	if matched: shackle.append(Vector2(0.14, 0.10))
	return [_rounded_rect(Vector2(-0.245, -0.27), Vector2(0.245, 0.115), 0.045), shackle]


func _fork_paths() -> Array:
	return [PackedVector2Array([Vector2(-0.125, 0.0), Vector2(-0.035, 0.0), Vector2(0.085, 0.105)]),
		PackedVector2Array([Vector2(-0.035, 0.0), Vector2(0.085, -0.105)]),
		PackedVector2Array([Vector2(0.038, 0.105), Vector2(0.085, 0.105), Vector2(0.085, 0.058)]),
		PackedVector2Array([Vector2(0.038, -0.105), Vector2(0.085, -0.105), Vector2(0.085, -0.058)])]


func _forward_paths() -> Array:
	return [PackedVector2Array([Vector2(-0.125, 0.0), Vector2(0.085, 0.0)]),
		PackedVector2Array([Vector2(0.015, 0.075), Vector2(0.09, 0.0), Vector2(0.015, -0.075)])]


func _goal_paths(completed: bool) -> Array:
	var paths: Array = [_diamond(0.265), _diamond(0.14)]
	for x in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			var corner := PackedVector2Array([Vector2(x * 0.22, y * 0.355), Vector2(x * 0.355, y * 0.355), Vector2(x * 0.355, y * 0.22)])
			if completed: corner.append(Vector2(x * 0.22, y * 0.355))
			paths.append(corner)
	if completed: paths.append(_diamond(0.044))
	return paths


func _diamond(radius: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(0.0, radius), Vector2(radius, 0.0), Vector2(0.0, -radius), Vector2(-radius, 0.0), Vector2(0.0, radius)])


func _arc(radius: float, start: float, finish: float, steps: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in steps + 1:
		var angle: float = lerpf(start, finish, float(index) / float(steps))
		points.append(Vector2(cos(angle), sin(angle)) * radius)
	return points


func _rounded_rect(low: Vector2, high: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var centers: Array[Vector2] = [Vector2(high.x - radius, high.y - radius), Vector2(low.x + radius, high.y - radius), Vector2(low.x + radius, low.y + radius), Vector2(high.x - radius, low.y + radius)]
	for corner in 4:
		var arc: PackedVector2Array = _arc(radius, float(corner) * PI * 0.5, float(corner + 1) * PI * 0.5, 5)
		for point in arc: points.append(point + centers[corner])
	points.append(points[0])
	return points


func _strokes(parent: Node3D, node_name: String, key: String, paths: Array, width: float, color: String, height: float) -> void:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	if not _meshes.has(key): _meshes[key] = _make_stroke_mesh(paths, width)
	instance.mesh = _meshes[key]
	instance.material_override = _material(color)
	instance.position.y = height
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)


func _material(key: String) -> StandardMaterial3D:
	if _materials.has(key): return _materials[key]
	var material := StandardMaterial3D.new()
	material.albedo_color = COLORS[key]
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 1.0
	_materials[key] = material
	return material


func _make_stroke_mesh(paths: Array, width: float) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var radius: float = width * 0.5
	for path in paths:
		for index in path.size() - 1:
			var first: Vector2 = path[index]
			var second: Vector2 = path[index + 1]
			var delta: Vector2 = second - first
			if delta.length_squared() < 0.0000001: continue
			var side := Vector2(-delta.y, delta.x).normalized() * radius
			_triangle(vertices, normals, first + side, first - side, second + side)
			_triangle(vertices, normals, second + side, first - side, second - side)
		# Round joins and ends are actual triangles, independent of renderer line width.
		for point in path:
			for step in 8:
				var a: float = float(step) * TAU / 8.0
				var b: float = float(step + 1) * TAU / 8.0
				_triangle(vertices, normals, point, point + Vector2(cos(a), sin(a)) * radius, point + Vector2(cos(b), sin(b)) * radius)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	if not vertices.is_empty(): mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _triangle(vertices: PackedVector3Array, normals: PackedVector3Array, a: Vector2, b: Vector2, c: Vector2) -> void:
	for point in [a, b, c]:
		vertices.append(Vector3(point.x, 0.0, -point.y))
		normals.append(Vector3.UP)


func _binding_is_current() -> bool:
	if not _bound or not is_instance_valid(_host) or not is_instance_valid(_runtime): return false
	if _host.is_queued_for_deletion(): return false
	if _has_property(_host, &"_closed") and bool(_host.get(&"_closed")): return false
	return _host_has_runtime and _host.get(&"runtime") == _runtime


func _supported_runtime(candidate: Object) -> bool:
	if not is_instance_valid(candidate) or not candidate.has_signal(&"committed"): return false
	for method in [&"is_loaded", &"is_paused", &"get_level", &"get_state", &"get_presentation_scope", &"get_commit_count"]:
		if not candidate.has_method(method): return false
	return true


func _read_runtime(host: Node) -> Object:
	if not is_instance_valid(host) or not _has_property(host, &"runtime"): return null
	var value: Variant = host.get(&"runtime")
	return value if value is Object else null


func _has_property(object: Object, property: StringName) -> bool:
	for entry in object.get_property_list():
		if entry.name == property: return true
	return false


func _clear_root(detach: bool = true) -> void:
	_records.clear()
	if not is_instance_valid(_root):
		_root = null
		return
	_root.hide()
	if detach and is_instance_valid(_root.get_parent()): _root.get_parent().remove_child(_root)
	_root.queue_free()
	_root = null


func _release_binding(detach: bool = true) -> void:
	if is_instance_valid(_runtime) and _runtime.has_signal(&"committed") and _runtime.is_connected(&"committed", _on_committed):
		_runtime.disconnect(&"committed", _on_committed)
	if is_instance_valid(_host) and _host.tree_exiting.is_connected(_on_host_exiting):
		_host.tree_exiting.disconnect(_on_host_exiting)
	_clear_root(detach)
	_host = null
	_runtime = null
	_host_has_runtime = false
	_bound = false
	_scope = {}
	_last_commit = -1
	_last_failure = ""


func _on_host_exiting() -> void:
	_release_binding(false)


func _exit_tree() -> void:
	_release_binding(false)
