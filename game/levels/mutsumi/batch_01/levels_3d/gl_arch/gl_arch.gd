extends Node
## Classic GL only. Bind after GateLight and PlateDetail.
var _saved: Array[Dictionary] = []

func bind(host: Node) -> void:
	if RenderingServer.get_current_rendering_method() != "gl_compatibility" or not _saved.is_empty():
		return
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
		elif mat is ShaderMaterial and row.slot == "BG_MEC_SURFACE_EXIT_001" and pier:
			# GateLight already compensates the vault. Keep its relief and stream.
			var color = mat.get_shader_parameter("base_color")
			if color is Color:
				var copy: ShaderMaterial = mat.duplicate()
				copy.set_shader_parameter("base_color",color * Color(0.90,0.90,0.90,1.0))
				_saved.append({"row":row,"base":mat,"copy":copy})
				row.original = copy
		elif mat is ShaderMaterial and row.slot == "BG_MEC_SURFACE_GATE_001" and pier:
			# PlateDetail owns this per-instance uniform and continues to drive engaged.
			var tint = mat.get_shader_parameter("stone")
			if tint is Color:
				_saved.append({"mat":mat,"stone":tint})
				mat.set_shader_parameter("stone",tint * Color(0.75,0.75,0.75,1.0))

func _exit_tree() -> void:
	for entry in _saved:
		if entry.has("stone"):
			entry.mat.set_shader_parameter("stone",entry.stone)
		elif entry.row.original == entry.copy:
			entry.row.original = entry.base
	_saved.clear()
