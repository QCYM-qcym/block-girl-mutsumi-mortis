extends Node
## Optional spatial-chapter framing. Camera basis and all logical geometry stay native.
const Geometry = preload("res://foundation/spatial/surface_geometry.gd")
const View = preload("res://foundation/game_feel/view_contract.gd")
const MAPS := [&"world_shift_gate_lab", &"orientation_loop_lab", &"face_lock_lab", &"perspective_fork_lab", &"rubik_spatial_puzzle_01"]
const GAP := 12.0
var _host: WeakRef
var _camera: WeakRef
var _native_size := 0.0
var _applied_size := -1.0
var _layers: Dictionary = {}
var _shifting := false
var _shift_source: Array = []
var _release: Array = []
var _release_age := 0.0
var _shift_camera: Transform3D
var _shift_size := 0.0
var _shift_viewport := Vector2.ZERO
var _valid := false
var _commit := -1
var _scope: Dictionary = {}
var _viewport := Vector2.ZERO
var _top := 0.0
var _bottom := 0.0
var _enhanced := false

func bind(host: Node) -> void:
	if _host != null and _host.get_ref() == host: return
	_restore()
	_host = weakref(host) if is_instance_valid(host) else null
	_commit = -1
	_scope = {}
	_valid = false
	_shifting = false
	_release = []
	_viewport = Vector2.ZERO
	process_priority = 50 # After native motion/HUD, before marker layout (100).
	set_process(_host != null)
	if _host != null: _process(0.0)

func _exit_tree() -> void:
	_restore()

func _restore() -> void:
	var camera = _camera.get_ref() if _camera != null else null
	var host = _host.get_ref() if _host != null else null
	if is_instance_valid(camera) and is_instance_valid(host):
		camera.size = _native_size
		camera.position = host.get("_camera_center") + camera.basis.z * 25.0
	_camera = null
	_host = null
	_applied_size = -1.0

func _process(delta: float) -> void:
	fit_board(delta)

func fit_board(delta: float = 0.0) -> void:
	var host = _host.get_ref() if _host != null else null
	if not is_instance_valid(host) or host.get("lab_id") not in MAPS: return
	var camera: Camera3D = host.get("camera")
	var runtime = host.get("runtime")
	if not is_instance_valid(camera) or runtime == null or not runtime.is_loaded(): return
	# Do not reinterpret a different camera contract or incomplete attachment.
	if camera.projection != Camera3D.PROJECTION_ORTHOGONAL or camera.keep_aspect != Camera3D.KEEP_HEIGHT: return
	var wrapper: Node = host.get_parent()
	if wrapper == null or not wrapper.has_method("get_hint_presentation"): return
	var hud = wrapper.get("hud")
	if not is_instance_valid(hud) or not hud.is_node_ready(): return
	if _camera == null or _camera.get_ref() != camera:
		_camera = weakref(camera)
		_native_size = camera.size
	elif not is_equal_approx(camera.size, _applied_size):
		_native_size = camera.size # Native rebuild/reset may replace the default.
	var scope: Dictionary = runtime.get_presentation_scope()
	if not _scope.is_empty() and _scope != scope:
		_shifting = false
		_release = []
	if _commit != runtime.get_commit_count() or _scope != scope:
		_commit = runtime.get_commit_count()
		_scope = scope.duplicate(true)
		_measure(host)
	if not _valid:
		_fallback(host, camera)
		return
	var viewport := camera.get_viewport().get_visible_rect().size
	var safe := _safe_rect(hud, viewport)
	if safe.size.x < 320.0 or safe.size.y < 220.0:
		_fallback(host, camera)
		return
	var state: Dictionary = runtime.get_state()
	var world: int = state.player.location.layer
	if not _layers.has(world) or _layers[world].is_empty(): return
	var points: Array = _layers[world].duplicate()
	var center := _point_center(points)
	var actor: Node3D = host.get("actor")
	if not host.get("_shift_identity").is_empty():
		if not _shifting:
			_shifting = true
			_shift_source = points.duplicate()
		# Aligned gates can have zero actor displacement. Follow the actual
		# tween, keeping reduced motion on the current board until commit.
		var progress: float = 0.0 if host.get("_reduced_motion") else host.get("shift_progress")
		# The destination is still hidden by the native Host. Expand toward it
		# continuously, retaining every currently visible support and the actor.
		for point in _layers.get(1 - world, []): points.append(center.lerp(point, progress))
		_add_envelope(points, actor.global_position)
	elif _shifting:
		_shifting = false
		# The Shell suspends a terminal shift before the next process tick.
		# Keep the last displayed pose instead of starting a release that cannot
		# advance, or snapping reduced motion to a tighter fit on the goal frame.
		if host.get("_goal_announced") == true and viewport == _shift_viewport:
			_release = []
			_shift_source = []
			camera.transform = _shift_camera
			camera.size = _shift_size
			_applied_size = camera.size
			return
		_release = [] if host.get("_reduced_motion") else _shift_source
		_release_age = 0.0
	if not _release.is_empty():
		_release_age += delta
		var fraction := smoothstep(0.0, 0.35, _release_age)
		# The destination stays fully framed while old-world bounds retire.
		for point in _release: points.append(Vector3(point).lerp(center, fraction))
		if fraction >= 1.0: _release = []
	var projected := _project_bounds(points, camera.global_basis)
	var wanted := _fit_height(projected, viewport, safe)
	# Opposite diagonals of the fork foreshorten halfway through a turn.
	# Clamp both directions to the closer endpoint, retaining wider live fits.
	if host.lab_id in [&"perspective_fork_lab", &"rubik_spatial_puzzle_01"]:
		var motion: Dictionary = host.get("_camera_motion")
		if not motion.is_empty() and motion.target.is_equal_approx(View.basis(3 - int(state.camera_quadrant))):
			var parent_basis := camera.get_parent_node_3d().global_basis
			var start := _project_bounds(points, parent_basis * motion.source)
			var finish := _project_bounds(points, parent_basis * motion.target)
			wanted = maxf(wanted, minf(_fit_height(start, viewport, safe), _fit_height(finish, viewport, safe)))
	if not is_finite(wanted) or wanted <= 0.0: return
	camera.size = wanted
	_applied_size = wanted
	var middle := projected.get_center()
	var offset := safe.get_center() - viewport * 0.5
	middle += Vector2(-offset.x, offset.y) * wanted / viewport.y
	var position := camera.global_basis.x * middle.x + camera.global_basis.y * middle.y + camera.global_basis.z * (center.dot(camera.global_basis.z) + 25.0)
	# Preserve native local basis exactly; only the transform origin changes.
	camera.transform = Transform3D(camera.basis, camera.get_parent_node_3d().to_local(position))
	if _shifting:
		_shift_camera = camera.transform
		_shift_size = camera.size
		_shift_viewport = viewport

func _project_bounds(points: Array, basis: Basis) -> Rect2:
	var inverse := basis.inverse()
	var projected := Rect2()
	var first := true
	for point in points:
		var local: Vector3 = inverse * Vector3(point)
		var pixel := Vector2(local.x, local.y)
		projected = Rect2(pixel, Vector2.ZERO) if first else projected.expand(pixel)
		first = false
	return projected

func _fit_height(bounds: Rect2, viewport: Vector2, safe: Rect2) -> float:
	return maxf(bounds.size.x * viewport.y / safe.size.x, bounds.size.y * viewport.y / safe.size.y)

func _fallback(host: Node, camera: Camera3D) -> void:
	camera.size = _native_size
	_applied_size = _native_size
	camera.transform = Transform3D(camera.basis, host.get("_camera_center") + camera.basis.z * 25.0)

func _measure(host: Node) -> void:
	_valid = false
	_layers = {}
	var geometry: Node = host.get("geometry_root")
	if not is_instance_valid(geometry): return
	var runtime = host.get("runtime")
	var level: Dictionary = runtime.get_level()
	var cube_layers: Dictionary = {}
	for cube in level.cubes:
		cube_layers[cube.cube_id] = cube.layer
		if not _layers.has(cube.layer): _layers[cube.layer] = []
	for block in geometry.get_children():
		if not block is MeshInstance3D or block.mesh == null: continue
		var id = block.get_meta("cube_id", &"")
		if not cube_layers.has(id): continue
		for corner in 8:
			_layers[cube_layers[id]].append(block.global_transform * block.get_aabb().get_endpoint(corner))
	var resolved: Dictionary = host.presentation_geometry(runtime.get_state()) if host.has_method("presentation_geometry") else Geometry.snapshot(level, runtime.get_state())
	if not resolved.ok: return
	var walkable: Dictionary = {}
	for face in level.faces:
		if face.walkable: walkable[face.face_id] = true
	# Stable bounds include every support and alternative landing in each world.
	# Moving the actor along a route never changes the fit.
	for anchor in resolved.value.anchors:
		if not walkable.has(anchor.face_id): continue
		_add_envelope(_layers[anchor.layer], Vector3(anchor.position2 + anchor.frame.normal) * 0.5)
	_valid = true

func _add_envelope(points: Array, center: Vector3) -> void:
	var envelope := AABB(center - Vector3.ONE * 0.9, Vector3.ONE * 1.8)
	for corner in 8: points.append(envelope.get_endpoint(corner))

func _point_center(points: Array) -> Vector3:
	var bounds := AABB(Vector3(points[0]), Vector3.ZERO)
	for point in points: bounds = bounds.expand(point)
	return bounds.get_center()

func _two_line_height(label: Label) -> float:
	var font := label.get_theme_font("font")
	return maxf(label.size.y, font.get_height(label.get_theme_font_size("font_size")) * 2.0 + label.get_theme_stylebox("normal").get_minimum_size().y)

func _safe_rect(hud: CanvasLayer, viewport: Vector2) -> Rect2:
	var header: Rect2 = hud.get("_header")
	var footer: Control = hud.get("footer")
	var cue: Label = hud.get("_strip")
	var feedback: Label = hud.get("feedback_label")
	var top := header.end.y + GAP
	# Reserve two feedback lines before rejection. Fading/clearing feedback must
	# not pull the goal into the HUD or make the camera pump on every action.
	# Budget both lines at the settings transition, before H reveals a clue.
	var enhanced: bool = hud.get("enhanced_hints") == true
	var cue_height := cue.size.y
	if enhanced:
		cue_height = maxf(cue_height, cue.get_line_height() * 2 + cue.get_theme_constant("line_spacing") + cue.get_theme_stylebox("normal").get_minimum_size().y)
	var bottom := footer.get_global_rect().position.y - _two_line_height(feedback) - cue_height - 12.0 - GAP
	if _viewport != viewport or _enhanced != enhanced:
		_enhanced = enhanced
		_viewport = viewport
		_top = top
		_bottom = bottom
	else:
		_top = maxf(_top, top)
		_bottom = minf(_bottom, bottom)
	return Rect2(GAP, _top, viewport.x - GAP * 2.0, _bottom - _top)
