extends Node
## Classic GL only. Bind after GateLight and PlateDetail.
var _saved: Array[Dictionary] = []

func bind(host: Node) -> void:
	if RenderingServer.get_current_rendering_method() != "gl_compatibility" or not _saved.is_empty():
		return
	var vault_shader: Shader
	for row in host.presenter.materials:
		if row.slot not in ["BG_MEC_SURFACE_GATE_001","BG_MEC_SURFACE_EXIT_001"]:
			continue
		var label := String(row.mesh.name)
		var vault := label.begins_with("Frame vault ")
		var pier := label.begins_with("Frame pier ") or label.begins_with("Dressed frame foot ")
		var cap := label.begins_with("Frame impost ") or label == "Quiet keystone"
		if not (vault or pier or cap):
			continue
		var mat: Material = row.original
		if mat is BaseMaterial3D:
			var copy: BaseMaterial3D = mat.duplicate()
			var amount := 0.65 if vault else 0.71 if pier else 0.77
			copy.albedo_color = mat.albedo_color * Color(amount,amount,amount,1.0)
			_saved.append({"row":row,"base":mat,"copy":copy})
			row.original = copy
			# Like GateLight, draw inward-wound vaults from the exterior only.
			# Avoid self-shadow stripes during the reconstruction pass.
			if vault and row.slot == "BG_MEC_SURFACE_GATE_001":
				if not vault_shader:
					vault_shader = Shader.new()
					vault_shader.code = row.shader.shader.code.replace("cull_disabled","cull_front, shadows_disabled")
				var transition: ShaderMaterial = row.shader.duplicate()
				transition.shader = vault_shader
				_saved.append({"row":row,"native":row.shader,"vault":transition})
				row.shader = transition
			_tint_shift(row.shader, amount)
		elif mat is ShaderMaterial and row.slot == "BG_MEC_SURFACE_EXIT_001" and pier:
			# GateLight already compensates the vault. Keep its relief and stream.
			var color = mat.get_shader_parameter("base_color")
			if color is Color:
				var copy: ShaderMaterial = mat.duplicate()
				copy.set_shader_parameter("base_color",color * Color(0.90,0.90,0.90,1.0))
				_saved.append({"row":row,"base":mat,"copy":copy})
				row.original = copy
				_tint_shift(row.shader, 0.90)
		elif mat is ShaderMaterial and row.slot == "BG_MEC_SURFACE_GATE_001" and pier:
			# PlateDetail owns this per-instance uniform and continues to drive engaged.
			var tint = mat.get_shader_parameter("stone")
			if tint is Color:
				_saved.append({"mat":mat,"stone":tint})
				mat.set_shader_parameter("stone",tint * Color(0.75,0.75,0.75,1.0))
				_tint_shift(row.shader, 0.71 if label.begins_with("Frame pier ") else 0.75)

# The presenter owns a separate reconstruction material per surface.
# Keep the original shader, pattern, reveal parameters and occluder fade.
func _tint_shift(shift: ShaderMaterial, amount: float) -> void:
	var base = shift.get_shader_parameter("base_color")
	if base is Color:
		_saved.append({"shift":shift,"color":base})
		shift.set_shader_parameter("base_color",base * Color(amount,amount,amount,1.0))

func _exit_tree() -> void:
	for entry in _saved:
		if entry.has("vault"):
			if entry.row.shader == entry.vault:
				entry.row.shader = entry.native
		elif entry.has("shift"):
			entry.shift.set_shader_parameter("base_color",entry.color)
		elif entry.has("stone"):
			entry.mat.set_shader_parameter("stone",entry.stone)
		elif entry.row.original == entry.copy:
			entry.row.original = entry.base
	_saved.clear()
