extends Node
## Read-only spatial backdrop. No Environment, camera, lighting or Runtime writes.
## Add this node to the level, then bind its already-ready spatial_lab Host.
const BACKDROP = preload("res://game/levels/mutsumi/spatial_chapter/visuals/world_atmosphere.gdshader")
# Design-space shore profiles: west/east tower centres from their respective
# margins, then heights as fractions of viewport height. Both worlds share one.
const SHORES := {
	"mutsumi_l01": Vector4(0.041,0.058,0.30,0.34),
	"mutsumi_l02": Vector4(0.138,0.058,0.34,0.21),
	"mutsumi_l03": Vector4(0.056,0.128,0.24,0.33),
	"mutsumi_l04": Vector4(0.046,0.085,0.34,0.26),
	"mutsumi_l05": Vector4(0.046,0.141,0.28,0.36),
	"world_shift_gate_lab": Vector4(0.108,0.085,0.37,0.295),
	"orientation_loop_lab": Vector4(0.058,0.115,0.23,0.31),
	"face_lock_lab": Vector4(0.118,0.060,0.32,0.22),
	"perspective_fork_lab": Vector4(0.050,0.059,0.29,0.25),
	"rubik_spatial_puzzle_01": Vector4(0.078,0.056,0.36,0.32),
}
var _host: WeakRef
var _runtime: RefCounted
var _plane: MeshInstance3D
var _material: ShaderMaterial
var _phase := 0.0
var _world := 0
var _dynamic_enabled := true
var _classic := false
var _viewport: Viewport

func _ready() -> void:
	# Read the camera after the Host's existing interpolation; never move it.
	process_priority = 100

func bind(host: Node) -> void:
	_classic = false
	_bind_host(host)

## Reuses the same backdrop with the L01-L05 shared 3D Presenter contract.
## Reads its camera/mover/world-shift presentation only; never calls movement.
func bind_classic(presenter: Node3D) -> void:
	_classic = true
	_bind_host(presenter)

func _bind_host(host: Node) -> void:
	_disconnect_viewport()
	var previous := _get_host()
	if previous != null and previous.ready.is_connected(_host_ready): previous.ready.disconnect(_host_ready)
	_disconnect_runtime()
	if is_instance_valid(_plane): _plane.hide()
	_host = weakref(host) if is_instance_valid(host) else null
	if not is_instance_valid(host):
		if is_instance_valid(_plane): _plane.hide()
		return
	if not host.is_node_ready():
		if not host.ready.is_connected(_host_ready): host.ready.connect(_host_ready, CONNECT_ONE_SHOT)
		return
	_host_ready()

func _host_ready() -> void:
	var host := _get_host()
	if host == null or not host.is_node_ready(): return
	_ensure_plane()
	# The Shell disables the level while paused or showing results. Follow
	# its viewport after layout without advancing effects or simulation.
	_viewport = host.get_viewport()
	_viewport.size_changed.connect(_resize_plane, CONNECT_DEFERRED)
	var key := ""
	if _classic:
		var data = host.get("definition")
		if data != null: key = str(data.level_id)
	else:
		key = str(host.get("lab_id"))
	_material.set_shader_parameter("shore_profile", SHORES.get(key,Vector4(0.08,0.09,0.29,0.25)))
	if _classic:
		_sync_classic(host)
		_sync_plane(host)
		return
	_runtime = host.get("runtime")
	if _runtime == null or not _runtime.has_signal("committed"): return
	if not _runtime.committed.is_connected(_on_committed): _runtime.committed.connect(_on_committed)
	if _runtime.is_loaded(): _on_committed(_runtime.get_state())
	_sync_plane(host)

## Optional independent decoration toggle. Host reduced motion also freezes it.
## The palette still follows committed world changes while motion is disabled.
func set_dynamic_enabled(enabled: bool) -> void:
	_dynamic_enabled = enabled

func _ensure_plane() -> void:
	if is_instance_valid(_plane): return
	_plane = MeshInstance3D.new()
	_plane.name = "WorldAtmosphereBackdrop"
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE
	_plane.mesh = mesh
	_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_plane.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_material = ShaderMaterial.new()
	_material.shader = BACKDROP
	_plane.material_override = _material
	add_child(_plane)
	_plane.top_level = true

func _on_committed(state: Dictionary) -> void:
	_world = clampi(int(state.get("player", {}).get("location", {}).get("layer", 0)), 0, 1)
	if _material != null: _material.set_shader_parameter("inner_world", float(_world))
	var host := _get_host()
	if host != null and is_instance_valid(_plane): _sync_plane(host)

func _process(delta: float) -> void:
	var host := _get_host()
	if host == null or (not _classic and bool(host.get("_closed"))):
		if is_instance_valid(_plane): _plane.hide()
		_disconnect_runtime()
		return
	if not is_instance_valid(_plane): return
	_sync_plane(host)
	if _classic: _sync_classic(host)
	var frozen := not _dynamic_enabled
	if not _classic: frozen = frozen or bool(host.get("_reduced_motion")) or bool(host.get("paused"))
	if not frozen:
		# No TIME shader built-in: frozen mode is genuinely time independent.
		_phase += maxf(delta, 0.0)
		_material.set_shader_parameter("phase", _phase)

func _sync_classic(presenter: Node) -> void:
	var movement: Variant = presenter.get("mover")
	if movement == null: return
	_world = clampi(int(movement.world), 0, 1)
	var palette := float(_world)
	if _dynamic_enabled and bool(presenter.get("shift_active")):
		var source := clampf(float(presenter.get("source_world")), 0.0, 1.0)
		var target := clampf(float(presenter.get("target_world")), 0.0, 1.0)
		var progress := clampf(float(presenter.get("transition_progress")), 0.0, 1.0)
		palette = lerpf(source, target, smoothstep(0.16, 0.95, progress))
	_material.set_shader_parameter("inner_world", palette)

func _sync_plane(host: Node) -> void:
	var camera: Camera3D = host.get("camera")
	if not is_instance_valid(camera) or camera.projection != Camera3D.PROJECTION_ORTHOGONAL:
		_plane.hide()
		return
	var size := camera.get_viewport().get_visible_rect().size
	if size.y <= 0.0: return
	var aspect := size.x / size.y
	var width := camera.size * aspect if camera.keep_aspect == Camera3D.KEEP_HEIGHT else camera.size
	var height := camera.size if camera.keep_aspect == Camera3D.KEEP_HEIGHT else camera.size / aspect
	# All spatial platforms are near the camera's target (distance 25). Keep
	# this opaque, depth-tested quad far behind them, inside the far clip.
	var distance := minf(300.0, camera.far * 0.8)
	_plane.global_transform = camera.global_transform.translated_local(Vector3(0, 0, -distance))
	_plane.scale = Vector3(width * 1.02, height * 1.02, 1.0)
	_material.set_shader_parameter("aspect_ratio", aspect)
	_plane.show()

func _resize_plane() -> void:
	var host := _get_host()
	if is_inside_tree() and is_instance_valid(_plane) and host != null and host.is_inside_tree():
		_sync_plane(host)

func _disconnect_viewport() -> void:
	if is_instance_valid(_viewport) and _viewport.size_changed.is_connected(_resize_plane):
		_viewport.size_changed.disconnect(_resize_plane)
	_viewport = null

func _get_host() -> Node:
	return _host.get_ref() as Node if _host != null else null

func _disconnect_runtime() -> void:
	if _runtime != null and _runtime.has_signal("committed") and _runtime.committed.is_connected(_on_committed):
		_runtime.committed.disconnect(_on_committed)
	_runtime = null

func _exit_tree() -> void:
	_disconnect_viewport()
	var host := _get_host()
	if host != null and host.ready.is_connected(_host_ready): host.ready.disconnect(_host_ready)
	_disconnect_runtime()
	_host = null
