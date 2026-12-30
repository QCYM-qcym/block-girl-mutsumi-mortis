extends Node
## Classic GL only. The presenter still owns both worlds and the reveal front.
const Classic = preload("res://game/levels/mutsumi/batch_01/l01_3d/presenter.gd")
const Reconstruction = preload("res://production/art_3d/world_shift/reconstruction.gdshader")
const RESPONSE := """
	float facing = dot(NORMAL, mat3(VIEW_MATRIX) * toward_key);
	float bright = smoothstep(0.36, 0.76, max(c.r, max(c.g, c.b)));
	float rolloff = smoothstep(0.04, 0.69, facing);
	ALBEDO = c.rgb * (1.0 - bright * rolloff * 0.27);
"""
var _saved: Array[Dictionary] = []

func bind(level: Node) -> void:
	if not _saved.is_empty() or RenderingServer.get_current_rendering_method() != &"gl_compatibility":
		return
	var presenter = level.get("presenter")
	if not presenter is Classic or not is_instance_valid(presenter.key_light):
		return
	# Fail closed if the upstream shader's injection points change.
	var source: String = Reconstruction.code
	if source.count("void fragment() {") != 1 or source.count("ALBEDO=c.rgb;") != 1:
		return
	var variant := Shader.new()
	variant.code = source.replace("void fragment() {", "uniform vec3 toward_key;\nvoid fragment() {").replace("ALBEDO=c.rgb;", RESPONSE)
	var toward_key: Vector3 = presenter.key_light.global_basis.z.normalized()
	for row in presenter.materials:
		if row.slot != "character" or not row.original is BaseMaterial3D or row.shader.shader != Reconstruction:
			continue
		var reveal: ShaderMaterial = row.shader.duplicate()
		reveal.shader = variant
		reveal.set_shader_parameter("toward_key", toward_key)
		var stable: ShaderMaterial = reveal.duplicate()
		stable.set_shader_parameter("progress", 1.0)
		stable.set_shader_parameter("incoming", 1.0)
		stable.set_shader_parameter("intensity", 0.0)
		stable.set_shader_parameter("conceal", 0.0)
		_saved.append({"row": row, "base": row.original, "shift": row.shader,
			"stable": stable, "reveal": reveal})
		var active = row.mesh.get_surface_override_material(row.surface)
		if active == row.original or active == row.shader:
			row.mesh.set_surface_override_material(row.surface, stable if active == row.original else reveal)
		row.original = stable
		row.shader = reveal

func _exit_tree() -> void:
	for item in _saved:
		var row: Dictionary = item.row
		if row.original == item.stable:
			row.original = item.base
		if row.shader == item.reveal:
			for key in ["progress", "incoming", "intensity", "conceal"]:
				item.shift.set_shader_parameter(key, item.reveal.get_shader_parameter(key))
			row.shader = item.shift
		if is_instance_valid(row.mesh):
			var active = row.mesh.get_surface_override_material(row.surface)
			if active == item.stable or active == item.reveal:
				row.mesh.set_surface_override_material(row.surface, row.original if active == item.stable else row.shader)
	_saved.clear()
