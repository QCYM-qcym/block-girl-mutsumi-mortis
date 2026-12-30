extends Node
## Read-only, surface-bound inlays for the five spatial chapter laboratories.
## Gate and camera notches describe authored identity, never move permission.
## Owns inlays and reversible material passes; Host geometry is untouched.

const STONE = preload("res://game/levels/mutsumi/spatial_chapter/visuals/mechanism_accents.gdshader")
var _stone_passes: Array = []

const Geometry = preload("res://foundation/spatial/surface_geometry.gd")
const GateRules = preload("res://foundation/rules/spatial_puzzle_rules.gd")
const Goal = preload("res://foundation/rules/goal_evaluator.gd")
# The unchanged Host's round action mark ends at +0.0425 above its anchor.
const SURFACE_LIFT := 0.048
const COLORS := {
	"outline": Color("182e40"), "teal": Color("adcec1"),
	"indigo": Color("aeb4ca"), "matched": Color("90ebc0"), "contact": Color("8edfeb"), "ready": Color("ffda99"),
	"goal": Color("cef0d6"), "paper": Color("f5f2dd")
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
var _changing_lock := false
var _standing_cube: StringName = &""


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
	_finish_supports()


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
	var prior_locks: Dictionary = {}
	if scope == _scope:
		for record in _records:
			if record.kind == "FACE_LOCK": prior_locks[record.mechanism_id] = record.display_state
	var resolved: Dictionary = _host.presentation_geometry(state) if _host.has_method("presentation_geometry") else Geometry.snapshot(level, state)
	_clear_root()
	_scope = scope.duplicate(true)
	_last_commit = count
	_last_failure = ""
	if not bool(resolved.get("ok", false)):
		_last_failure = "INVALID_GEOMETRY"
		return
	var goal_result: Dictionary = _host.presentation_goal(state) if _host.has_method("presentation_goal") else Goal.is_goal(level, state)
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
	var location: Dictionary = state.player.location
	_standing_cube = location.cube_id
	var standing := Geometry.face_id(location.cube_id, location.face)
	var goal_face: StringName = level.goal.face_id
	var gate_faces: Dictionary = {}
	var edge_faces: Dictionary = {}
	for connection in level.get("perspective_falls", []):
		edge_faces[connection.source_face_id] = int(connection.source_edge)
	for value in level.get("shift_gates", []):
		var gate: Dictionary = value
		var face: StringName = gate.source_face_id
		gate_faces[face] = true
		if not anchors.has(face): continue
		var record := {"kind": "SHIFT_GATE", "face_id": face, "gate_id": gate.gate_id, "display_state": "AUTHORED"}
		var marker: Node3D = _marker(anchors[face], record)
		# Match the Host's contextual gate cue. Never mark a remote gate
		# from another face or infer eligibility from the current camera.
		var responding := face == standing and GateRules.gate_rejection(level, state) == 0
		var gate_key := "gate_contact" if responding else "gate"
		var ink := "contact" if responding else ("teal" if active_layer == 0 else "indigo")
		if face == goal_face:
			marker.position += marker.basis * Vector3(-0.29, 0.0, 0.22)
			marker.scale = Vector3.ONE * 0.42
		elif edge_faces.has(face):
			# S05 Inner shares a single face. Keep the ring opposite the edge.
			var angle := float(edge_faces[face]) * PI * 0.5
			marker.position -= marker.basis * Vector3(cos(angle), 0.0, -sin(angle)) * 0.30
			marker.scale = Vector3.ONE * 0.42
		else:
			_fascia(anchors[face], record, gate_key, ink)
		_symbol(marker, gate_key, ink)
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
		_changing_lock = prior_locks.has(lock.mechanism_id) and prior_locks[lock.mechanism_id] != record.display_state
		if _changing_lock and _has_property(_host, &"_reduced_motion") and _host.get("_reduced_motion"):
			_changing_lock = false
		_symbol(marker, "lock_matched" if matched else "lock_ready", "matched" if matched else "ready")
		_target_number(marker, target + 1)
		_fascia(anchors[mechanism.face_id], record, "lock_matched" if matched else "lock_ready", "matched" if matched else "ready", target + 1)
	_changing_lock = false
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
		marker.position += marker.basis * Vector3(cos(angle), 0.0, -sin(angle)) * 0.19
		marker.rotate_object_local(Vector3.UP, angle)
		var ink := "indigo" if active_layer == 0 else "teal"
		var key_name := "fork" if split else "forward"
		_symbol(marker, key_name, ink, quadrants, quadrant)
		# Side Y identifies a branching support under the actor. Never point
		# along four false travel directions or advertise a particular landing.
		if split: _fascia(anchors[entry.face_id], record, "branch", ink)
	if anchors.has(goal_face):
		var record := {"kind": "GOAL", "face_id": goal_face, "display_state": "COMPLETED" if completed else "AUTHORED", "completed": completed, "fascia_panel_count": 4}
		var marker: Node3D = _marker(anchors[goal_face], record)
		if gate_faces.has(goal_face):
			marker.position += marker.basis * Vector3(0.215, 0.0, -0.15)
			marker.scale = Vector3.ONE * 0.56
		_symbol(marker, "goal_completed" if completed else "goal", "matched" if completed else "goal")
		_fascia(anchors[goal_face], record, "goal_completed" if completed else "goal", "matched" if completed else "goal")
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


# One prefiltered enamel decal per face. Mipmaps keep the rim and inset
# together at grazing angles without relying on project MSAA or depth bias.
func _symbol(parent: Node3D, key: String, ink: String, quadrants: Array = [], current: int = -1) -> void:
	var cache_key := "%s/%s/%s/%d" % [key, ink, str(quadrants), current]
	if not _materials.has(cache_key):
		var image := Image.new()
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="192" height="192" viewBox="-50 -50 100 100">'
		svg += _artwork(key, "#" + COLORS[ink].to_html(false), quadrants, current) + '</svg>'
		if image.load_svg_from_string(svg) != OK:
			_last_failure = "INVALID_INLAY"
			return
		image.fix_alpha_edges()
		image.generate_mipmaps()
		var material := StandardMaterial3D.new()
		material.albedo_texture = ImageTexture.create_from_image(image)
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		# The road's transparent stone pass and the offset arrow swap depth
		# order on rotation. Draw this inlay after stone, still depth-tested
		# against the actor and opaque geometry, below the label layer.
		material.render_priority = 1 # All inlays must draw after the stone pass.
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_materials[cache_key] = material
	if not _meshes.has("stamp"):
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE
		_meshes["stamp"] = plane
	var stamp := MeshInstance3D.new()
	stamp.name = "Inlay"
	stamp.mesh = _meshes.stamp
	stamp.material_override = _materials[cache_key]
	stamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(stamp)
	if _changing_lock and key.begins_with("lock_"):
		# Settle only the enamel, never the target digit or anchor.
		stamp.scale = Vector3.ONE * 0.94
		stamp.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).tween_property(stamp, "scale", Vector3.ONE, 0.24)


func _artwork(key: String, ink: String, quadrants: Array, current: int) -> String:
	var rim := '<g fill="#45545b" stroke="%s" stroke-width="3" stroke-linejoin="round" stroke-linecap="round">' % ink
	var enamel := '<g fill="none" stroke="%s" stroke-width="8" stroke-linejoin="round" stroke-linecap="round">' % ink
	match key:
		"gate", "gate_contact":
			var arcs := '<path d="M-30 -13 A33 33 0 0 1 30 -13 M-30 13 A33 33 0 0 0 30 13"/>'
			if key == "gate_contact":
				arcs = '<circle r="33"/><circle r="5" cx="-32" fill="#fff3cf" stroke="none"/><circle r="5" cx="32" fill="#fff3cf" stroke="none"/>'
			return rim + '<circle r="44"/></g>' + enamel + arcs + '<path d="M-15 -11 L-4 0 -15 11 M4 -11 L15 0 4 11"/></g>'
		"lock_ready", "lock_matched":
			# Use side catches and an open shackle so the number stays clear.
			var closed := key == "lock_matched"
			var end := "V-6" if closed else "V-24"
			var body := '<rect x="-34" y="-9" width="68" height="51" rx="9"/>'
			var shackle := '<path fill="none" stroke="#384958" stroke-width="15" d="M-18 -5 V-23 A18 18 0 0 1 18 -23 %s"/>' % end
			shackle += '<path fill="none" stroke-width="7" d="M-18 -5 V-23 A18 18 0 0 1 18 -23 %s"/>' % end
			var catches := "M-40 16 H-29 M29 16 H40" if not closed else "M-31 16 H-20 M20 16 H31"
			var seal := '<path stroke-width="5" d="M-8 -25 L-2 -19 9 -31"/>' if closed else ""
			return rim + shackle + body + '</g>' + enamel + '<path d="%s"/>' % catches + seal + '</g>'
		"goal", "goal_completed":
			var core := '<path fill="%s" d="M0 -13 L13 0 0 13 -13 0Z"/>' % ink if key == "goal_completed" else ""
			var border := "M-39 -39 H39 V39 H-39Z" if key == "goal_completed" else "M-40 -19 V-40 H-19 M19 -40 H40 V-19 M40 19 V40 H19 M-19 40 H-40 V19"
			return rim + '<rect x="-46" y="-46" width="92" height="92" rx="12"/></g>' + enamel + '<path d="M0 -27 L27 0 0 27 -27 0Z"/><path stroke-width="5" d="%s"/></g>' % border + core
		"branch":
			return rim + '<path d="M0 -43 L43 0 0 43 -43 0Z"/></g>' + enamel + '<path stroke-width="10" d="M0 22 V0 L-16 -15 M0 0 L16 -15"/></g>'
		_:
			var mark := "M-12 0 H1 L22 -22 M1 0 L22 22" if key == "fork" else "M-12 -22 L16 0 -12 22"
			var art := rim + '<rect x="-27" y="-43" width="55" height="86" rx="12"/></g>' + enamel + '<path stroke-width="9" d="%s"/></g>' % mark
			# These describe authored quadrants, never action eligibility.
			for q in 4:
				var color := ink if quadrants.has(q) else "#607284"
				art += '<circle cx="-19" cy="%d" r="4" fill="%s" stroke="%s" stroke-width="2"/>' % [q*18-27,color,"#fff3cd" if q == current else color]
			return art


func _fascia(anchor: Dictionary, record: Dictionary, key: String, ink: String, number: int = -1) -> void:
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
		panel.transform = Transform3D(Basis(Vector3.UP.cross(outward), outward, Vector3.DOWN), outward * 0.504 + Vector3.DOWN * 0.50)
		panel.scale = Vector3.ONE * 0.89
		holder.add_child(panel)
		_symbol(panel, key, ink)
		if number > 0: _target_number(panel, number)


func _target_number(parent: Node3D, number: int) -> void:
	var label := Label3D.new()
	label.name = "TargetNumber"
	label.text = str(number)
	label.font_size = 72
	label.pixel_size = 0.0056
	label.rotation.x = -PI * 0.5
	label.position = Vector3(0.0, 0.009, 0.15)
	label.modulate = COLORS.paper
	label.outline_modulate = COLORS.outline
	label.outline_size = 5
	label.render_priority = 2
	label.shaded = false
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	parent.add_child(label)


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


func _finish_supports() -> void:
	if not _binding_is_current() or not _runtime.is_loaded(): return
	var geometry = _host.get("geometry_root")
	if not is_instance_valid(geometry): return
	var level: Dictionary = _runtime.get_level()
	var special: Dictionary = {}
	for gate in level.get("shift_gates", []):
		special[gate.source_face_id] = true
		special[gate.target_face_id] = true
	for mechanism in level.get("mechanisms", []): special[mechanism.face_id] = true
	for block in geometry.get_children():
		if not block is MeshInstance3D: continue
		var role: String = block.get_meta("presentation_role", "")
		if role == "NON_WALKABLE_OCCLUDER": continue
		var eligible := role in ["FALL_TARGET_SUPPORT", "EXIT_GOAL"]
		for face in level.faces:
			if face.cube_id == block.get_meta("cube_id", &"") and face.walkable and special.has(face.face_id): eligible = true
		if not eligible or not block.material_override is StandardMaterial3D: continue
		var base: StandardMaterial3D = block.material_override
		if base.next_pass != null: continue
		var finish := ShaderMaterial.new()
		finish.shader = STONE
		finish.set_shader_parameter("stone_color", Color("c1b582") if role == "FALL_TARGET_SUPPORT" else (Color("9cbfae") if role == "EXIT_GOAL" else Color("8994a8")))
		# The yellow support role also occurs under a fork. Only depict
		# actual occupancy, never a predicted destination or allowed move.
		if role == "FALL_TARGET_SUPPORT":
			finish.set_shader_parameter("landing", true)
			finish.set_shader_parameter("occupied", block.get_meta("cube_id") == _standing_cube)
		base.next_pass = finish
		_stone_passes.append([weakref(base), finish])


func _clear_root(detach: bool = true) -> void:
	for entry in _stone_passes:
		var base = entry[0].get_ref()
		if is_instance_valid(base) and base.next_pass == entry[1]: base.next_pass = null
	_stone_passes.clear()
	_standing_cube = &""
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
