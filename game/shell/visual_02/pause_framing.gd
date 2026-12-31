extends Node
## Temporary orthographic fit for a frozen level behind the pause sheet.
## The Shell restores this before resuming labels, resetting or detaching the level.
const Classic = preload("res://game/levels/mutsumi/batch_01/l01_3d/l01_presented.gd")
const Spatial = preload("res://game/levels/mutsumi/spatial_chapter/spatial_level.gd")
const GAP := 12.0

var _shell
var _camera: Camera3D
var _host: Node3D
var _backdrop: Node
var _native: Transform3D
var _native_size: float
var _applied: Transform3D
var _applied_size: float
var _sheet: Rect2
var _viewport: Vector2
var _active := false

func _ready() -> void:
	_shell = get_parent()
	process_priority = 80
	_shell.state_changed.connect(_state_changed)
	# Registered before any level. Release the old fit before classic layout
	# installs a new native camera, even on a same-frame resize and resume.
	get_viewport().size_changed.connect(restore)
	_state_changed(_shell.state)

func _exit_tree() -> void:
	restore()
	_shell.state_changed.disconnect(_state_changed)
	get_viewport().size_changed.disconnect(restore)
	_shell = null

func _state_changed(state: int) -> void:
	restore()
	set_process(state == _shell.State.PAUSED)

func is_active() -> bool:
	return _active and is_instance_valid(_camera)

func restore() -> void:
	if is_active():
		# Never roll back a newer transform or projection installed by the host.
		if _camera.transform == _applied: _camera.position = _native.origin
		if _applied_size != _native_size and _camera.size == _applied_size: _camera.size = _native_size
		_sync_backdrop()
	_active = false
	_camera = null
	_host = null
	_backdrop = null

func _sync_backdrop() -> void:
	if is_instance_valid(_backdrop) and _backdrop.is_inside_tree() and is_instance_valid(_host) \
			and _host.is_inside_tree() and _camera.is_inside_tree() and _host.get("camera") == _camera:
		_backdrop._sync_plane(_host)

func _process(_delta: float) -> void:
	var level: Node = _shell.adapter.level
	var view = _shell.view
	if _shell.state != _shell.State.PAUSED or _shell.settings_open or view.screen != "pause" \
			or _shell.result_framing.is_active() or not is_instance_valid(level) or not level.is_inside_tree() \
			or level.process_mode != Node.PROCESS_MODE_DISABLED or not view._panel.is_visible_in_tree():
		restore()
		return
	var host: Node3D
	var backdrop: Node
	if level is Classic and level.using_3d:
		host = level.presenter
		backdrop = level._scenery
	elif level is Spatial and is_instance_valid(level.host) and level.host.paused:
		var chapter := level.get_node_or_null("chapter_framing")
		if not is_instance_valid(chapter) or chapter.can_process():
			restore()
			return
		host = level.host
		backdrop = level.get_node_or_null("world_atmosphere")
	else:
		restore()
		return
	if not is_instance_valid(host) or not is_instance_valid(backdrop):
		restore()
		return
	var cam: Camera3D = host.get("camera")
	var area := get_viewport().get_visible_rect().size
	if not is_instance_valid(cam) or not cam.is_inside_tree() or not cam.current \
			or cam.projection != Camera3D.PROJECTION_ORTHOGONAL or cam.keep_aspect != Camera3D.KEEP_HEIGHT \
			or cam.get_viewport().get_visible_rect().size != area or not is_instance_valid(host.get("actor")):
		restore()
		return
	# Match MenuView._draw_runtime_sheet, not its full-height input shield.
	var panel: Rect2 = view._panel.get_global_rect()
	var sheet := Rect2(panel.position + Vector2(10, 14), Vector2(panel.size.x - 20, view._sheet_bottom - 14))
	if _camera == cam and _sheet == sheet and _viewport == area \
			and cam.transform == _applied and cam.size == _applied_size:
		return
	restore()
	_camera = cam
	_host = host
	_backdrop = backdrop
	_viewport = area
	_sheet = sheet
	_native = cam.transform
	_native_size = cam.size
	_fit(panel.end.x, level is Spatial)
	# Cache clear views too. Neither meshes nor camera move during suspension.
	_applied = cam.transform
	_applied_size = cam.size

func _fit(panel_right: float, spatial: bool) -> void:
	var projection = _shell.result_framing
	var actor: Rect2 = projection._mesh_rect(_host.get("actor"), _camera)
	if not actor.has_area() or not _sheet.has_area() or not actor.intersects(_sheet): return
	var safe := Rect2(Vector2(panel_right, 0), _viewport - Vector2(panel_right, 0)).grow(-GAP)
	if not safe.has_area(): return
	var bounds := actor
	if spatial:
		# Only the current layer's platform meshes. The wrapper owns floating labels.
		for block in _host.get("geometry_root").get_children():
			if block is MeshInstance3D and block.mesh != null and block.is_visible_in_tree():
				for corner in 8:
					var point: Vector3 = block.global_transform * block.get_aabb().get_endpoint(corner)
					bounds = bounds.expand(_camera.unproject_position(point))
	else:
		for asset in _host.get("assets"):
			if asset.node.is_visible_in_tree():
				var rect: Rect2 = projection._mesh_rect(asset.node, _camera)
				if rect.has_area(): bounds = bounds.merge(rect)
	# Keep the original scale if translation alone fits. Moving along the
	# camera's local axes preserves every perspective alignment and its basis.
	var factor := maxf(1.0, maxf(bounds.size.x / safe.size.x, bounds.size.y / safe.size.y))
	var center := _viewport * 0.5
	bounds = Rect2(center + (bounds.position - center) / factor, bounds.size / factor)
	var shift := Vector2.ZERO.clamp(safe.position - bounds.position, safe.end - bounds.end)
	if factor > 1.0: _camera.size = _native_size * factor
	var offset := (_native.basis.y * shift.y - _native.basis.x * shift.x) * _camera.size / _viewport.y
	# Assigning the whole transform invalidates Node3D's rotation/scale cache.
	# Keep it intact across repeated resize and look_at calls.
	_camera.position = _native.origin + offset
	_active = true
	_sync_backdrop()
