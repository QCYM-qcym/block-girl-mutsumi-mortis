extends Node
## Optional Shell child: L03 completion-only camera translation, no gameplay writes.
const GAP := 20.0
var _shell: WeakRef
var _camera: WeakRef
var _level: WeakRef
var _native := Transform3D.IDENTITY
var _applied := Transform3D.IDENTITY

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
	elif not camera.transform.is_equal_approx(_applied):
		_native = camera.transform # Native layout refreshed after a resize.
	camera.transform = _native
	var viewport := camera.get_viewport().get_visible_rect().size
	var shell_size: Vector2 = shell.view.get_viewport().get_visible_rect().size
	# The supported classic attachment fills the Shell viewport. Fail closed
	# for an unrelated render-size/embedding contract instead of guessing.
	if not viewport.is_equal_approx(shell_size):
		_applied = camera.transform
		return
	var left := panel.get_global_rect().end.x + GAP
	var safe := Rect2(left, GAP, viewport.x - left - GAP, viewport.y - GAP * 2.0)
	var rect := _mesh_rect(presenter.actor, camera)
	var exit_node: Node3D = presenter.mechanisms[level.mover.world].get("exit")
	if is_instance_valid(exit_node): rect = rect.merge(_mesh_rect(exit_node, camera))
	if rect.size.x > safe.size.x or rect.size.y > safe.size.y:
		_applied = camera.transform # No zoom or crop workaround for tiny windows.
		return
	var shift := Vector2.ZERO
	if rect.position.x < safe.position.x: shift.x = safe.position.x - rect.position.x
	elif rect.end.x > safe.end.x: shift.x = safe.end.x - rect.end.x
	if rect.position.y < safe.position.y: shift.y = safe.position.y - rect.position.y
	elif rect.end.y > safe.end.y: shift.y = safe.end.y - rect.end.y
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
