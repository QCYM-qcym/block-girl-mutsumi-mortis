extends Node
## Runtime-only stone finish. Bind after the level has created its presenter.
const STONE := ["BG_ENV_SURFACE_FLOOR_001", "BG_ENV_INNER_FLOOR_001",
	"BG_ENV_SURFACE_BRIDGE_001", "BG_ENV_INNER_BRIDGE_001"]
const DETAIL := """
varying vec3 slab;
varying vec3 facing;
uniform vec3 dimensions;
uniform float seed;
uniform float slate;

float groove(float distance_to_line, float width, float aa) {
	return 1.0 - smoothstep(width, width + aa, abs(distance_to_line));
}

vec3 finish_stone(vec3 baked) {
	vec2 p = slab.xz;
	float depth = slab.y;
	float aa = clamp(max(fwidth(p.x), fwidth(p.y)), 0.004, 0.043);
	float edge = min(dimensions.x - abs(p.x), dimensions.z - abs(p.y));
	float joint = min(edge, dimensions.x > 0.75 ? abs(p.x) : 1.0);
	float along = abs(facing.x) > 0.65 ? p.y : p.x;
	float seam = groove(joint, 0.004, aa);
	float lip = groove(joint - 0.028, 0.003, aa * 0.7);
	float wash = sin(11.0*p.x + seed + sin(p.y*7.0)) * sin(p.y*13.0 + seed);
	float tone = 0.94 + 0.044*sin(seed) + 0.019*wash;
	vec3 top = baked * mix(vec3(1.0,0.983,0.952),vec3(1.0),slate);
	top *= tone * (1.0 - 0.46*seam + 0.085*lip);
	float v = clamp(fwidth(depth), 0.006, 0.045);
	float course = groove(depth-0.068, 0.004, v);
	float arris = groove(depth-0.041, 0.003, v);
	float split = groove(abs(fract(along + 0.5)-0.5)-0.493, 0.003, aa);
	float foot = smoothstep(0.15,0.235,depth);
	vec3 side = baked * mix(vec3(0.89,0.94,0.98),vec3(1.0),slate);
	side *= (0.99 + 0.035*wash - 0.29*course + 0.12*arris - 0.25*split - 0.21*foot);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Preserve ivory joints under the chapter's bright GL key light.
	top *= mix(vec3(0.80,0.81,0.84), vec3(1.0), slate);
	side *= mix(0.87, 1.0, slate);
#endif
	return mix(side, top, smoothstep(0.52,0.95,facing.y));
}
"""
var _bound := false
var _saved: Array[Dictionary] = []

func bind(host: Node) -> void:
	if _bound:
		return
	_bound = true
	var variant: Shader
	for row in host.presenter.materials:
		if not row.floor or row.slot not in STONE or not row.original is BaseMaterial3D:
			continue
		if row.original.metallic > 0.0 or not row.original.albedo_texture:
			continue
		if variant == null:
			# Retain native reveal/discard and motion. Only decorate albedo.
			var source: String = row.shader.shader.code
			if not source.contains("void vertex() {") or not source.contains("ALBEDO=c.rgb;"):
				push_warning("Stone detail skipped: unknown reconstruction shader")
				return
			variant = Shader.new()
			variant.code = source.replace("void vertex() {", DETAIL + """
void vertex() {
	slab = vec3(VERTEX.x, dimensions.y - VERTEX.y, VERTEX.z);
	facing = NORMAL;
""").replace("ALBEDO=c.rgb;", "ALBEDO=finish_stone(c.rgb);")
		var bounds: AABB = row.mesh.get_aabb()
		var shift: ShaderMaterial = row.shader.duplicate()
		shift.shader = variant
		shift.set_shader_parameter("dimensions", Vector3(bounds.size.x * 0.5, bounds.end.y, bounds.size.z * 0.5))
		shift.set_shader_parameter("slate", float(row.world))
		shift.set_shader_parameter("seed", float(_saved.size()) * 2.4)
		var stable: ShaderMaterial = shift.duplicate()
		stable.set_shader_parameter("progress", 1.0)
		stable.set_shader_parameter("incoming", 1.0)
		stable.set_shader_parameter("intensity", 0.0)
		_saved.append({"row":row,"base":row.original,"native":row.shader,"stable":stable,"shift":shift})
		row.original = stable
		row.shader = shift

func _exit_tree() -> void:
	for item in _saved:
		var row: Dictionary = item.row
		if row.original == item.stable:
			row.original = item.base
		if row.shader == item.shift:
			row.shader = item.native
	_saved.clear()
	_bound = false
