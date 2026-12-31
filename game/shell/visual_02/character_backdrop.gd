extends SubViewportContainer
## Presentation only: approved meshes in a private world, never gameplay nodes.
const MODELS := [
 "res://production/art_3d/BG_CH_WAKABA_CUBE_001/export/BG_CH_WAKABA_CUBE_001.glb",
 "res://production/art_3d/BG_CH_MORTIS_CUBE_001/export/BG_CH_MORTIS_CUBE_001.glb"
]
var _viewport: SubViewport
var _stage: Node3D
var _character: Node3D
var _camera: Camera3D
var _camera_home: Vector3
var _environment: Environment
var _floor_material: ShaderMaterial
var _layer := 0
var _active := true
var _reduced := false
var _focused := true
var _phase := 0.0
var _angles := Vector2.ZERO
var _velocity := Vector2.ZERO
var _target := Vector2.ZERO
var _hold := 0.0
var _prepare := 0.0
var _outlines := [PackedVector2Array(), PackedVector2Array()]
var _bounds := AABB()

# Model-space strands stay attached to the locks even across baked UV islands.
# Preserve the exported paint. Only the menu instances receive this shader.
const HAIR_SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D paint : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform vec3 base;
uniform vec3 shade;
uniform bool fringe;
uniform mat4 model_space;
varying vec3 p;
void vertex() { p = (model_space * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
 vec3 original = texture(paint, UV).rgb * base;
 float h = p.y;
 float across = fringe ? p.x : p.z;
 float flow = across + (fringe ? p.x * 0.24 : -0.105) * (h - 0.64)
              + 0.011 * sin(h * 8.0 + across * 13.0);
 float lock = sin(flow * 67.0 + sin(flow * 41.0));
 float strand = flow * 715.0 + 5.0 * lock + 1.55 * sin(flow * 201.0);
 float detail = 1.0 - smoothstep(1.1, 3.1, fwidth(strand));
 float fibers = (sin(strand) + 0.65 * sin(strand * 0.57)) * detail;
 fibers *= 0.55 + 0.45 * sin(flow * 88.0 + h * 6.0);
 float band = h - 0.765 + 0.32 * p.x * p.x + 0.009 * lock;
 float sheen = 1.0 - smoothstep(0.0, 0.058, abs(band));
 float fade = smoothstep(0.22, 0.91, h);
 vec3 dye = mix(shade, vec3(0.86,0.91,0.85), fade);
 ALBEDO = original * dye * (0.94 + (1.0 - smoothstep(0.83, 0.96, h)) *
     (0.054 * lock + 0.042 * fibers + sheen * (0.16 + 0.10 * fibers)));
 // Balance the cool ends and shadow strands in Compatibility's sRGB lighting.
 if (OUTPUT_IS_SRGB) {
     ALBEDO = mix(12.92 * ALBEDO, 1.055 * pow(ALBEDO, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), ALBEDO));
     ALBEDO *= mix(1.17, 0.96, smoothstep(0.23, 0.96, h));
     ALBEDO *= mix(1.19, 1.0, step(0.8, base.r));
 }
 ROUGHNESS = 0.83;
 SPECULAR = 0.14;
}
"""
var _hair_shader: Shader

func _dress_hair(model: Node3D) -> void:
 if not _hair_shader:
  _hair_shader = Shader.new()
  _hair_shader.code = HAIR_SHADER
 for mesh in model.find_children("*", "MeshInstance3D", true, false):
  for surface in mesh.mesh.get_surface_count():
   var source := mesh.get_active_material(surface) as StandardMaterial3D
   if not source: continue
   var label := source.resource_name
   var fringe := label.begins_with("Hair |")
   if not fringe and not label.contains("Hair underform"): continue
   var finish := ShaderMaterial.new()
   finish.shader = _hair_shader
   var color := source.albedo_color.srgb_to_linear()
   finish.set_shader_parameter("base", Vector3(color.r, color.g, color.b))
   if source.albedo_texture: finish.set_shader_parameter("paint", source.albedo_texture)
   finish.set_shader_parameter("model_space", model.global_transform.affine_inverse() * mesh.global_transform)
   finish.set_shader_parameter("fringe", fringe or mesh.name.begins_with("Clip_attached"))
   finish.set_shader_parameter("shade", Vector3(0.39,0.59,0.53) if _layer == 0 else Vector3(0.45,0.46,0.65))
   mesh.set_surface_override_material(surface, finish)

# Mortis menu only. Local cloth coordinates follow turns and leans. Keep the
# original paint, shared mesh resources and the rest of the scene untouched.
const CLOTH_SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform vec3 dye;
uniform vec3 origin;
uniform vec3 extent;
uniform int cut;
varying vec3 cloth;
void vertex() {
 cloth = (VERTEX - origin) / max(extent, vec3(0.0001));
}
void fragment() {
 float u = cloth.x;
 float v = cloth.y;
 float rim = 1.0 - clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0);
 float edge_width = fwidth(v);
 float value = 1.0;
 float trim = 0.0;
 if (cut == 0) {
  // Broad, soft highlight across the crown, with a darker roll at the brim.
  value = 0.65 + 0.57 * smoothstep(0.0, 0.85, v) + 0.17 * rim * rim;
 } else if (cut == 1) {
  value = 0.66 + 0.34 * sin(3.14159 * v);
  trim = 1.0 - smoothstep(0.0, 0.045 + edge_width, abs(v - 0.20));
 } else if (cut == 2) {
  // Satin gathers: a shaded fold between two softly lit edges.
  float fold = v - 0.44 - 0.07 * sin(3.14159 * u);
  value = 0.74 + 0.48 * smoothstep(0.0, 0.29, abs(fold)) + 0.18 * rim;
 } else if (cut == 3) {
  value = 0.72 + 0.43 * smoothstep(0.0, 0.9, v);
 } else {
  value = mix(0.70, 1.16, smoothstep(0.0, 0.78, u)) * (1.0 - 0.30 * v);
 }
 ALBEDO = dye * value + vec3(0.066,0.078,0.105) * trim;
 // Cloth dyes are linear. Compatibility lights its materials in sRGB.
 if (OUTPUT_IS_SRGB) {
  ALBEDO = mix(12.92 * ALBEDO, 1.055 * pow(ALBEDO, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), ALBEDO));
 }
 SPECULAR = cut == 2 ? 0.29 : 0.13;
 ROUGHNESS = cut == 2 ? 0.62 : 0.84;
}
"""
var _cloth_shader: Shader

enum Fabric { CROWN, BAND, RIBBON, COLLAR, PLEAT }

func _dress_mortis(model: Node3D) -> void:
 if not _cloth_shader:
  _cloth_shader = Shader.new()
  _cloth_shader.code = CLOTH_SHADER
 for mesh in model.find_children("*", "MeshInstance3D", true, false):
  if mesh.mesh.get_surface_count() != 1: continue
  var source := mesh.get_active_material(0) as StandardMaterial3D
  if not source or source.albedo_texture: continue
  var cut := Fabric.CROWN
  var dye: Vector3
  match source.resource_name:
   "Mortis | soft ink bonnet":
    if mesh.name.begins_with("Mortis_bonnet_crown"):
     dye = Vector3(0.030,0.034,0.054)
    else:
     cut = Fabric.BAND
     dye = Vector3(0.027,0.028,0.050)
   "Mortis | folded graphite ribbon":
    if mesh.name.contains("round_collar"):
     cut = Fabric.COLLAR
     dye = Vector3(0.082,0.092,0.137)
    else:
     cut = Fabric.RIBBON
     dye = Vector3(0.134,0.131,0.199)
   "Mortis | Uniform | woven blue", "Mortis | Uniform | folded cloth":
    cut = Fabric.PLEAT
    dye = Vector3(0.039,0.049,0.078)
   "Mortis | muted teal enamel":
    cut = Fabric.COLLAR
    dye = Vector3(0.115,0.36,0.34)
   _:
    continue
  var fabric := ShaderMaterial.new()
  fabric.shader = _cloth_shader
  fabric.set_shader_parameter("cut",cut)
  fabric.set_shader_parameter("dye",dye)
  fabric.set_shader_parameter("origin",mesh.get_aabb().position)
  fabric.set_shader_parameter("extent",mesh.get_aabb().size)
  mesh.material_override = fabric

func _ready() -> void:
 mouse_filter = Control.MOUSE_FILTER_IGNORE
 stretch = true
 _viewport = SubViewport.new()
 _viewport.name = "Viewport"
 _viewport.own_world_3d = true
 _viewport.transparent_bg = false
 _viewport.handle_input_locally = false
 _viewport.gui_disable_input = true
 add_child(_viewport)
 _stage = Node3D.new()
 _stage.name = "Stage"
 _viewport.add_child(_stage)
 _environment = Environment.new()
 _environment.background_mode = Environment.BG_COLOR
 _environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
 _environment.ambient_light_color = Color("e1e4d9")
 _environment.ambient_light_energy = 0.65
 _environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
 var world := WorldEnvironment.new()
 world.environment = _environment
 _stage.add_child(world)
 var light := DirectionalLight3D.new()
 light.rotation_degrees = Vector3(-48, -32, 0)
 light.light_energy = 0.72
 light.light_specular = 0.35
 light.shadow_enabled = true
 light.light_angular_distance = 5.0
 light.directional_shadow_max_distance = 30.0
 _stage.add_child(light)
 var fill := DirectionalLight3D.new()
 fill.rotation_degrees = Vector3(-20, 145, 0)
 fill.light_energy = 0.29
 fill.light_color = Color("c6dce9")
 fill.light_specular = 0.0
 _stage.add_child(fill)
 # Compatibility shades this non-HDR viewport in sRGB. Keep the bright
 # face within range while retaining ambient detail in the dark uniform.
 if RenderingServer.get_current_rendering_method() == "gl_compatibility":
  _environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
  _environment.ambient_light_energy = 0.40
  light.light_energy = 0.22
  fill.light_energy = 0.10
 var ground := MeshInstance3D.new()
 var plane := PlaneMesh.new()
 plane.size = Vector2(200, 200)
 ground.mesh = plane
 _floor_material = ShaderMaterial.new()
 _floor_material.shader = preload("res://game/shell/visual_02/showcase_ground.gdshader")
 ground.material_override = _floor_material
 _stage.add_child(ground)
 _character = Node3D.new()
 _character.name = "Character"
 _stage.add_child(_character)
 _camera = Camera3D.new()
 _camera.projection = Camera3D.PROJECTION_ORTHOGONAL
 _camera.size = 4.8
 _camera.position = Vector3(0, 3.2, 10)
 _stage.add_child(_camera)
 _camera.look_at(Vector3(0, 1.9, 0))
 # Move along the optical axis so the ground at the bottom of a square
 # orthographic frame stays beyond the near plane. Projection is unchanged.
 _camera.translate_object_local(Vector3(0, 0, 7))
 _camera_home = _camera.position
 _camera.current = true
 resized.connect(_resize)
 visibility_changed.connect(_sync_activity)
 _load_model()
 _resize()
 _sync_activity()

func set_world_layer(layer: int) -> void:
 var next := 1 if layer == 1 else 0
 if _layer == next: return
 _layer = next
 if is_instance_valid(_character): _load_model()

func set_reduced_motion(value: bool) -> void:
 _reduced = value
 if value and is_instance_valid(_character):
  _reset_motion()
  _pose()
 _sync_activity()

func set_active(value: bool) -> void:
 _active = value
 _sync_activity()

func request_motion(kind: String) -> bool:
 if _reduced or not _can_render(): return false
 # Retarget without resetting the current angles or angular velocity.
 if kind == "turn":
  _target = Vector2(deg_to_rad(16.5), 0)
  _hold = 0.60
 elif kind == "lean":
  _target = Vector2(0, deg_to_rad(8.0))
  _hold = 0.46
 else:
  return false
 # A second tap redirects the current gesture without rewinding its wind-up.
 if _prepare == 0.0 and _angles.is_zero_approx() and _velocity.is_zero_approx():
  _prepare = 0.08
 elif _angles.length() >= 0.001:
  _prepare = 0.0
 return true

func _reset_motion() -> void:
 _angles = Vector2.ZERO
 _velocity = Vector2.ZERO
 _release_motion()

func _release_motion() -> void:
 _target = Vector2.ZERO
 _hold = 0.0
 _prepare = 0.0

func _load_model() -> void:
 for child in _character.get_children():
  _character.remove_child(child)
  child.free()
 var scene: PackedScene = load(MODELS[_layer])
 var model := scene.instantiate() as Node3D
 model.name = "Model"
 _character.add_child(model)
 _visual_only(model)
 _dress_hair(model)
 if _layer == 1: _dress_mortis(model)
 _bounds = _mesh_bounds(model, model)
 var height := maxf(_bounds.size.y, 0.01)
 var factor := 3.6 / height
 model.scale *= factor
 model.position = -_bounds.get_center() * factor
 model.position.y = -_bounds.position.y * factor
 # Keep the pose and spring velocity across costumes. The new outline
 # determines contact in _pose(), and the existing spring settles from here.
 if _reduced or not _active: _reset_motion()
 else: _release_motion()
 # Yaw follows roll (YXZ), so the XY silhouette contains every floor contact.
 if _outlines[_layer].is_empty():
  var points := PackedVector2Array()
  for mesh in model.find_children("*", "MeshInstance3D", true, false):
   var local: Transform3D = _character.global_transform.affine_inverse() * mesh.global_transform
   for surface in mesh.mesh.get_surface_count():
    var vertices: PackedVector3Array = mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
    for vertex in vertices:
     var point := local * vertex
     points.append(Vector2(point.x, point.y))
  _outlines[_layer] = Geometry2D.convex_hull(points)
 _environment.background_color = Color("d9e0d3") if _layer == 0 else Color("191d27")
 _floor_material.set_shader_parameter("ground_color", Color("bfcab6") if _layer == 0 else Color("30323e"))
 _floor_material.set_shader_parameter("haze_color", Color("d9e0d3") if _layer == 0 else Color("191d27"))
 _pose()

func _visual_only(node: Node) -> void:
 node.set_script(null)
 node.process_mode = Node.PROCESS_MODE_DISABLED
 for child in node.get_children():
  if child is CollisionObject3D or child is CollisionShape3D or child is AnimationPlayer:
   node.remove_child(child)
   child.free()
  else:
   _visual_only(child)

func _mesh_bounds(node: Node, origin: Node3D) -> AABB:
 var result := AABB()
 if node is MeshInstance3D:
  result = (origin.global_transform.affine_inverse() * node.global_transform) * node.get_aabb()
 for child in node.get_children():
  var next := _mesh_bounds(child, origin)
  if next.size.length_squared() > 0:
   result = next if result.size.length_squared() == 0 else result.merge(next)
 return result

func _resize() -> void:
 if not is_instance_valid(_viewport): return
 # Keep the plinth clear of the bottom shortcut on near-square windows.
 var narrow := 1.0 - smoothstep(1.34, 1.65, size.x / maxf(size.y, 1.0))
 # Leave room for the outer veil during a tilt on square windows.
 var square := 1.0 - smoothstep(1.0, 1.28, size.x / maxf(size.y, 1.0))
 _camera.size = 4.8 + 0.46 * narrow + 1.72 * square
 # Project the combined turn/lean silhouette into the space beside the catalog.
 # Same frame on both pages, including when the catalog is closed.
 var panel := clampf(size.x * 0.30, 330.0, 440.0)
 var inset := 11.0
 var left_extent := 2.34
 var right_extent := 2.06
 var available := maxf(size.x - panel - 2.0 * inset, 1.0)
 _camera.size = maxf(_camera.size, (left_extent + right_extent) * size.y / available)
 var scale_px := maxf(size.y / _camera.size, 0.001)
 var center := 0.64 * size.x + 0.32 * square * scale_px
 var shift := clampf(center, panel + inset + left_extent * scale_px, size.x - inset - right_extent * scale_px) - center
 _camera.h_offset = -0.32 * square - shift / scale_px
 _camera.v_offset = -0.24 * narrow
 # Keep the lower near-plane edge above the ground even on tall windows.
 # Compute from home each time so repeated resizes cannot accumulate drift.
 var axis := _camera.basis.z
 var bottom := _camera_home.y + (_camera.v_offset - _camera.size * 0.5) * _camera.basis.y.y - _camera.near * axis.y
 _camera.position = _camera_home + axis * maxf(0.0,(0.1-bottom)/axis.y)
 _pose()

func _can_render() -> bool:
 return _active and _focused and is_inside_tree() and is_visible_in_tree()

func _sync_activity() -> void:
 if not is_instance_valid(_viewport): return
 # Leaving the menu cancels the gesture. Losing window focus just pauses it.
 if (not _active or not is_visible_in_tree()) and is_instance_valid(_character):
  _reset_motion()
  _pose()
 var rendering := _can_render()
 _viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if rendering else SubViewport.UPDATE_DISABLED
 set_process(rendering and not _reduced)

func _notification(what: int) -> void:
 if what == MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT or what == MainLoop.NOTIFICATION_APPLICATION_PAUSED:
  _focused = false
  _sync_activity()
 elif what == MainLoop.NOTIFICATION_APPLICATION_FOCUS_IN or what == MainLoop.NOTIFICATION_APPLICATION_RESUMED:
  _focused = true
  _sync_activity()

func _process(delta: float) -> void:
 var dt := minf(delta, 0.05)
 _phase += dt
 if _hold > 0.0:
  # Split at phase boundaries so a slow frame cannot skip anticipation.
  var active := minf(dt, _hold)
  var lead := minf(active, _prepare)
  if lead > 0.0:
   _approach(-0.14 * _target, 20.0, lead)
   _prepare -= lead
  _approach(_target, 14.0 if _target.y != 0.0 else 10.0, active - lead)
  _hold -= active
  dt -= active
  if _hold == 0.0: _target = Vector2.ZERO
 if dt > 0.0 and (_angles != Vector2.ZERO or _velocity != Vector2.ZERO):
  _settle(dt)
 _pose()

func _approach(goal: Vector2, rate: float, dt: float) -> void:
 var offset := _angles - goal
 var slope := _velocity + rate * offset
 var decay := exp(-rate * dt)
 _angles = goal + (offset + dt * slope) * decay
 _velocity = (_velocity - rate * dt * slope) * decay

func _settle(dt: float) -> void:
 # Analytic damped spring. One small follow-through, then rest.
 const DRAG := 8.0
 const FREQUENCY := 6.7
 var decay := exp(-DRAG * dt)
 var c := cos(FREQUENCY * dt) * decay
 var s := sin(FREQUENCY * dt) * decay / FREQUENCY
 var acceleration := (DRAG * DRAG + FREQUENCY * FREQUENCY) * _angles + DRAG * _velocity
 _angles = c * _angles + s * (_velocity + DRAG * _angles)
 _velocity = c * _velocity - s * acceleration
 if _angles.length() < 0.0001 and _velocity.length() < 0.001:
  _reset_motion()

func _pose() -> void:
 if not is_instance_valid(_character): return
 # A short glance and delayed tilt between longer rests. No vertical bob.
 var glance := pow(0.5 - 0.5 * cos(_phase * 0.79), 4.0)
 var tilt := pow(0.5 - 0.5 * cos((_phase - 0.28) * 0.79), 5.0)
 var idle := 1.0 - smoothstep(0.0, 0.08, _angles.length())
 var yaw := (sin(_phase * 0.53) * 0.005 + glance * 0.056) * idle + _angles.x
 var lean := (sin(_phase * 1.28) * 0.003 - tilt * 0.009) * idle + _angles.y
 _character.rotation = Vector3(0, -0.10 + yaw, lean)
 var aspect := size.x / maxf(size.y, 1.0)
 # Reserve space for the outer corner on narrow menus.
 var anchor := lerpf(0.14, 0.17, smoothstep(4.0 / 3.0, 16.0 / 9.0, aspect))
 _character.position = Vector3(_camera.size * aspect * anchor, 0, 0)
 var up := Vector2(sin(lean), cos(lean))
 var lowest := INF
 for point in _outlines[_layer]: lowest = minf(lowest, up.dot(point))
 if is_finite(lowest): _character.position.y = -lowest
 _floor_material.set_shader_parameter("contact_center", Vector2(_character.position.x, _character.position.z))

func debug_state() -> Dictionary:
 return {"world_layer":_layer, "model_path":MODELS[_layer], "active":_active, "reduced_motion":_reduced, "rendering":_can_render(), "pose":_character.transform if is_instance_valid(_character) else Transform3D.IDENTITY}

func _exit_tree() -> void:
 set_process(false)
 if is_instance_valid(_viewport): _viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
