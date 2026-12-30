extends Node
## GL only. Preserve the baked grain, with separate values for the interlocking bands.
const TINT := {
	"Low stone pedestal": Color(0.68, 0.68, 0.68),
	"Pedestal collar": Color(0.60, 0.64, 0.65),
	"Twin diamond SwitchA": Color(0.47, 0.57, 0.58),
	"Twin diamond SwitchB": Color(0.68, 0.68, 0.62),
	"Shared center": Color(0.58, 0.64, 0.64),
}
var _saved: Array[Dictionary] = []

func bind(host: Node) -> void:
	if RenderingServer.get_current_rendering_method() != "gl_compatibility" or not _saved.is_empty():
		return
	for row in host.presenter.materials:
		if row.slot != "BG_MEC_SURFACE_WORLD_SWITCH_001" or not row.original is BaseMaterial3D:
			continue
		var label := String(row.mesh.name)
		if not TINT.has(label):
			continue
		var stable: BaseMaterial3D = row.original.duplicate()
		stable.albedo_color *= TINT[label]
		var shift: ShaderMaterial = row.shader.duplicate()
		shift.set_shader_parameter("base_color",stable.albedo_color)
		if label == "Shared center":
			stable.emission_energy_multiplier *= 0.77
			var glow: Color = shift.get_shader_parameter("glow_color")
			shift.set_shader_parameter("glow_color",glow * Color(0.77,0.77,0.77))
		_saved.append({"row":row,"original":row.original,"native":row.shader,"stable":stable,"shift":shift})
		row.original = stable
		row.shader = shift

func _exit_tree() -> void:
	for item in _saved:
		if item.row.original == item.stable:
			item.row.original = item.original
		if item.row.shader == item.shift:
			item.row.shader = item.native
	_saved.clear()
