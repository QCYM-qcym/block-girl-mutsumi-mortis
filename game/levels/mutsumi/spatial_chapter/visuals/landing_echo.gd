extends Node
## Optional contact decoration. 00 binds this after the real spatial Host is ready.
## Observes native events only; never drives actor, Presenter, Runtime or audio.
const VisualState = preload("res://game/feel/animation/fall_landing/fall_visual_state.gd")
const LIFETIME := 0.22
const OWNER_META := &"landing_echo_owner"
var _host: Node
var _runtime: Object
var _scope: Dictionary = {}
var _started: Dictionary = {}
var _last_event := -1
var _ring: MeshInstance3D
var _elapsed := 0.0

func bind(host: Node) -> void:
	if host == _host: return
	_unbind()
	if not is_instance_valid(host) or not host.has_method("project_pose"): return
	var owner: Variant = host.get_meta(OWNER_META) if host.has_meta(OWNER_META) else null
	if owner is WeakRef and is_instance_valid(owner.get_ref()): return
	_host = host
	_runtime = host.get("runtime")
	if not is_instance_valid(_runtime) or not _runtime.has_signal("game_feel_event"):
		_host = null
		_runtime = null
		return
	host.set_meta(OWNER_META, weakref(self))
	_runtime.connect("game_feel_event", _on_event)
	_runtime.connect("committed", _on_committed)
	_host.tree_exiting.connect(_unbind)
	_sync_scope()

func _sync_scope() -> void:
	var current: Dictionary = _runtime.get_presentation_scope() if is_instance_valid(_runtime) and _runtime.is_loaded() else {}
	if current == _scope: return
	_clear_ring()
	_started = {}
	_last_event = -1
	_scope = current.duplicate(true)

func _on_committed(_state: Dictionary) -> void: _sync_scope()

func _on_event(event: Dictionary) -> void:
	_sync_scope()
	if _scope.is_empty() or not is_instance_valid(_host) or _host.get("_closed"): return
	var identity: Variant = event.get("presentation_identity")
	if not VisualState.identity_valid(identity): return
	for field in ["session_id", "level_run_id", "generation"]:
		if identity[field] != _scope.get(field): return
	if not event.get("event_id") is int or event.event_id <= _last_event: return
	_last_event = event.event_id
	if event.get("phase") == "INTERRUPTED":
		_started = {}
		_clear_ring()
		return
	if event.get("phase") == "STARTED":
		_clear_ring()
		_started = event.duplicate(true) if VisualState.event_issues(event, "STARTED").is_empty() else {}
		return
	if not VisualState.event_issues(event, "COMMITTED").is_empty(): return
	var started := _started
	_started = {}
	if started.is_empty() or started.presentation_identity != identity or started.transition_identity != event.transition_identity or started.result != event.result: return
	if started.get("authorized_trajectory") != event.get("authorized_trajectory") or started.contract_version != event.contract_version: return
	if _runtime.get_state() != event.result.next_state or _host.get("_reduced_motion"): return
	var projected: Dictionary = _host.project_pose(event.target_pose)
	if not projected.get("ok", false): return
	var anchor: Variant = projected.get("support_anchor")
	var normal: Variant = projected.get("support_normal")
	if not anchor is Vector3 or not normal is Vector3: return
	if not anchor.is_finite() or not normal.is_finite() or not is_equal_approx(normal.length(), 1.0): return
	_show_ring(anchor, normal, int(event.world_id))

func _show_ring(anchor: Vector3, normal: Vector3, world: int) -> void:
	_clear_ring()
	_ring = MeshInstance3D.new()
	_ring.name = "LandingContactEcho"
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 48:
		var a := TAU * float(i) / 48.0
		var b := TAU * float(i + 1) / 48.0
		var outer_a := Vector3(cos(a), 0, sin(a))
		var outer_b := Vector3(cos(b), 0, sin(b))
		for vertex in [outer_a, outer_b, outer_a * 0.92, outer_b, outer_b * 0.92, outer_a * 0.92]:
			mesh.surface_add_vertex(vertex)
	mesh.surface_end()
	_ring.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color("8eaaa7") if world == 0 else Color("9393af")
	material.albedo_color.a = 0.26
	_ring.material_override = material
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	_ring.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, normal)), anchor + normal * 0.012)
	_ring.scale = Vector3.ONE * 0.23
	_elapsed = 0.0

func _process(delta: float) -> void:
	_sync_scope()
	if not is_instance_valid(_host): return
	if _host.get("_closed") or _host.get("_reduced_motion"):
		_clear_ring()
		_started = {}
		return
	if not is_instance_valid(_ring) or _host.get("paused"): return
	_elapsed += maxf(delta, 0.0) if is_finite(delta) else 0.0
	var progress := clampf(_elapsed / LIFETIME, 0.0, 1.0)
	_ring.scale = Vector3.ONE * lerpf(0.23, 0.58, progress)
	_ring.material_override.albedo_color.a = 0.26 * (1.0 - progress) * (1.0 - progress)
	if progress >= 1.0: _clear_ring()

func _clear_ring() -> void:
	if is_instance_valid(_ring): _ring.free()
	_ring = null
	_elapsed = 0.0

func _unbind() -> void:
	_clear_ring()
	_started = {}
	_scope = {}
	_last_event = -1
	if is_instance_valid(_runtime):
		if _runtime.is_connected("game_feel_event", _on_event): _runtime.disconnect("game_feel_event", _on_event)
		if _runtime.is_connected("committed", _on_committed): _runtime.disconnect("committed", _on_committed)
	if is_instance_valid(_host):
		if _host.tree_exiting.is_connected(_unbind): _host.tree_exiting.disconnect(_unbind)
		var owner: Variant = _host.get_meta(OWNER_META) if _host.has_meta(OWNER_META) else null
		if owner is WeakRef and owner.get_ref() == self: _host.remove_meta(OWNER_META)
	_runtime = null
	_host = null

func snapshot() -> Dictionary:
	return {"active":is_instance_valid(_ring), "elapsed":_elapsed,
		"position":_ring.global_position if is_instance_valid(_ring) else Vector3.ZERO}

func _exit_tree() -> void: _unbind()
