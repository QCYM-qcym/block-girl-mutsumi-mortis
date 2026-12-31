extends Node
## L03 completion-only orthographic framing. Keep the far road on screen.
const GAP := 20.0
var _shell: WeakRef
var _camera: WeakRef
var _level: WeakRef
var _native := Transform3D.IDENTITY
var _applied := Transform3D.IDENTITY
var _native_size := 0.0
var _applied_size := 0.0
var _layout := Vector3.ZERO

func bind(shell: Node) -> void:
	if _shell != null and _shell.get_ref() == shell: return
	_restore()
	_shell = weakref(shell) if is_instance_valid(shell) else null
	process_priority = 90
	set_process(_shell != null)
	if _shell != null: _process(0.0)

func original_basis() -> Basis: return _native.basis
func original_transform() -> Transform3D: return _native
func is_active() -> bool: return _camera != null and is_instance_valid(_camera.get_ref())

func _exit_tree() -> void:
	_restore()

func _restore() -> void:
	var camera = _camera.get_ref() if _camera != null else null
	# Replay/resize may already have installed a newer native camera. Do not
	# overwrite it with the snapshot of the previous completion screen.
	if is_instance_valid(camera) and camera.transform.is_equal_approx(_applied):
		camera.transform = _native
	if is_instance_valid(camera) and is_equal_approx(camera.size, _applied_size):
		camera.size = _native_size
	_layout = Vector3.ZERO
	_sync_backdrop()
	_camera = null
	_level = null

func _process(_delta: float) -> void:
	var shell = _shell.get_ref() if _shell != null else null
	if not is_instance_valid(shell):
		_restore()
		return
	if shell.state != shell.State.LEVEL_COMPLETE or shell.current_id != "mutsumi_l03":
		_restore()
		return
	var level = shell.adapter.level
	if not is_instance_valid(level) or not level.graph.complete: return
	var presenter = level.presenter
	var camera: Camera3D = presenter.camera
	var panel: Control = shell.view.get("_panel")
	if camera.projection != Camera3D.PROJECTION_ORTHOGONAL or camera.keep_aspect != Camera3D.KEEP_HEIGHT or not is_instance_valid(panel) or not panel.is_visible_in_tree():
		_restore()
		return
	if _camera == null or _camera.get_ref() != camera:
		_restore()
		_level = weakref(level)
		_camera = weakref(camera)
		_native = camera.transform
		_native_size = camera.size
	else:
		if not camera.transform.is_equal_approx(_applied):
			_native = camera.transform
			_layout = Vector3.ZERO
		if not is_equal_approx(camera.size, _applied_size):
			_native_size = camera.size
			_layout = Vector3.ZERO
	var viewport := camera.get_viewport().get_visible_rect().size
	var shell_size: Vector2 = shell.view.get_viewport().get_visible_rect().size
	# The supported classic attachment fills the Shell viewport. Fail closed
	# for an unrelated render-size/embedding contract instead of guessing.
	if not viewport.is_equal_approx(shell_size):
		return
	var left := panel.get_global_rect().end.x + GAP
	var layout := Vector3(viewport.x, viewport.y, left)
	if layout.is_equal_approx(_layout): return
	_layout = layout
	camera.transform = _native
	camera.size = _native_size
	_applied_size = camera.size
	var safe := Rect2(left, GAP, viewport.x - left - GAP, viewport.y - GAP * 2.0)
	var rect := _mesh_rect(presenter.actor, camera)
	var exit_node: Node3D = presenter.mechanisms[level.mover.world].get("exit")
	if is_instance_valid(exit_node): rect = rect.merge(_mesh_rect(exit_node, camera))
	if safe.size.x <= 0 or safe.size.y <= 0:
		_applied = camera.transform
		return
	var road := rect
	for asset in presenter.assets:
		if asset.walkable and asset.node.is_visible_in_tree():
			road = road.merge(_mesh_rect(asset.node, camera))
	# The road may pass behind the panel, but the actor and exit must clear it.
	var scale_needed := maxf(1.0, (road.end.x - rect.position.x) / safe.size.x)
	scale_needed = maxf(scale_needed, road.size.x / (viewport.x - GAP * 2))
	scale_needed = maxf(scale_needed, road.size.y / safe.size.y)
	camera.size = _native_size * scale_needed
	_applied_size = camera.size
	var center := viewport * 0.5
	road = Rect2(center + (road.position - center) / scale_needed, road.size / scale_needed)
	rect = Rect2(center + (rect.position - center) / scale_needed, rect.size / scale_needed)
	var shift := Vector2.ZERO
	shift.x = clampf(0.0, maxf(left - rect.position.x, GAP - road.position.x), safe.end.x - road.end.x)
	shift.y = clampf(0.0, GAP - road.position.y, safe.end.y - road.end.y)
	var offset := (camera.basis.x * -shift.x + camera.basis.y * shift.y) * camera.size / maxf(viewport.y, 1.0)
	camera.transform = Transform3D(_native.basis, _native.origin + offset)
	_applied = camera.transform
	_sync_backdrop()

func _sync_backdrop() -> void:
	var level = _level.get_ref() if _level != null else null
	# The outgoing L03 may already be detached while its nodes await queue_free.
	if not is_instance_valid(level) or not level.is_inside_tree(): return
	var camera = _camera.get_ref() if _camera != null else null
	if not is_instance_valid(camera) or not camera.is_inside_tree() or not is_instance_valid(camera.get_viewport()): return
	var scenery = level.get("_scenery")
	# Completion suspends the level, including this procedural background.
	# Reuse its existing camera attachment only: no palette or phase advance.
	if is_instance_valid(scenery) and scenery.has_method("_sync_plane"):
		scenery._sync_plane(level.presenter)

func _mesh_rect(node: Node3D, camera: Camera3D) -> Rect2:
	var rect := Rect2()
	var first := true
	for mesh in node.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or not mesh.is_visible_in_tree(): continue
		for corner in 8:
			var point := camera.unproject_position(mesh.global_transform * mesh.get_aabb().get_endpoint(corner))
			rect = Rect2(point, Vector2.ZERO) if first else rect.expand(point)
			first = false
	return rect
