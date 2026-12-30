extends Node
## Bind once to a classic level after StoneDetail. No actor or geometry writes.
## Only the stable stone variant receives contact; the reconstruction pass
## keeps the original reveal, lighting and discard behaviour.
const INSERT := "ALBEDO=finish_stone(c.rgb);"
const CONTACT := """
uniform mat4 contact_from_world;

float stone_contact() {
	// Distance to the rotating unit cube, evaluated on actual receivers.
	// A face at rest narrows naturally to an edge at mid-roll.
	vec3 d = abs((contact_from_world * vec4(world_pos,1.0)).xyz) - vec3(0.465);
	float gap = length(max(d,vec3(0.0)));
	float receiver = smoothstep(0.55,0.98,facing.y);
	// Compatibility multiplies in display space. Avoid a black rim.
	float strength = OUTPUT_IS_SRGB ? 0.18 : 0.38;
	return 1.0 - strength * receiver * (1.0-smoothstep(0.025,0.17,gap));
}
"""
var _presenter: Node3D
var _saved: Array[Dictionary] = []
var _last := Transform3D.IDENTITY
var _dirty := true

func bind(level: Node) -> void:
	if _presenter == level.presenter and not _saved.is_empty(): return
	_release()
	_presenter = level.presenter
	process_priority = 115
	var variants := {}
	for row in _presenter.materials:
		if not row.floor or not row.original is ShaderMaterial: continue
		var base: ShaderMaterial = row.original
		var shader := base.shader
		if shader == null: continue
		var code := shader.code
		if not code.contains(INSERT) or code.contains("stone_contact("): continue
		if not code.contains("void fragment() {") or not code.contains("varying vec3 facing;") or not code.contains("varying vec3 world_pos;"): continue
		if not variants.has(shader):
			var variant := Shader.new()
			variant.code = code.replace("void fragment() {",CONTACT + "void fragment() {").replace(INSERT,"ALBEDO=finish_stone(c.rgb)*stone_contact();")
			variants[shader] = variant
		var stable: ShaderMaterial = base.duplicate()
		stable.shader = variants[shader]
		_saved.append({"row":row,"base":base,"stable":stable})
		row.original = stable
	_process(0.0)

func _process(_delta: float) -> void:
	if _saved.is_empty() or not is_instance_valid(_presenter): return
	var actor: Node3D = _presenter.actor
	if not is_instance_valid(actor): return
	var pose := actor.global_transform
	if not _dirty and pose == _last: return
	_last = pose
	_dirty = false
	var inverse := pose.affine_inverse()
	for item in _saved:
		item.stable.set_shader_parameter("contact_from_world",inverse)

func _release() -> void:
	for item in _saved:
		var row: Dictionary = item.row
		if row.original == item.stable:
			row.original = item.base
		if is_instance_valid(row.mesh) and row.mesh.get_surface_override_material(row.surface) == item.stable:
			row.mesh.set_surface_override_material(row.surface,item.base)
	_saved.clear()
	_dirty = true
	_presenter = null

func _exit_tree() -> void:
	_release()
