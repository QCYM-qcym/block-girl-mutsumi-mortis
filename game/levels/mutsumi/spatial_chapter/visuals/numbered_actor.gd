extends Node
## Optional skin for SpatialHost. Its actor remains the only pose writer.
const MODELS := [
	preload("res://production/art_3d/BG_CH_WAKABA_CUBE_001/export/BG_CH_WAKABA_CUBE_001.glb"),
	preload("res://production/art_3d/BG_CH_MORTIS_CUBE_001/export/BG_CH_MORTIS_CUBE_001.glb")
]
const ENAMEL = preload("res://game/levels/mutsumi/spatial_chapter/visuals/numbered_actor_enamel.gdshader")
const FACE_COLORS = ["e6ada6", "a8c9e2", "e3c587", "c4b2da", "f2eee0", "9bcebc"]
var _host: Node
var _skin: Node3D
var _originals: Array[Dictionary] = []

func bind(host: Node) -> void:
	if is_instance_valid(_skin) or not host.runtime.is_loaded():
		return
	var actor: Node3D = host.actor
	var marks := actor.get_node_or_null("LocalFaceMarks")
	if not marks or marks.get_child_count() != 6 or actor.has_node("NumberedSkin"):
		return
	_host = host
	_skin = Node3D.new()
	_skin.name = "NumberedSkin"
	actor.add_child(_skin)
	for scene in MODELS:
		var model := scene.instantiate() as Node3D
		_skin.add_child(model)
		model.scale *= 0.96
		model.position.y -= 0.48
	for child in actor.get_children():
		if child is MeshInstance3D and child.mesh is BoxMesh and (child.name == &"CubeBody" or
				(child.position.is_equal_approx(Vector3(0, 0, 0.51)) and child.mesh.size.is_equal_approx(Vector3(0.3, 0.3, 0.02)))):
			_originals.append({"node":child, "visible":child.visible})
			child.hide()
	for mark in marks.get_children():
		var label: Label3D = mark.get_child(0)
		_originals.append({"node":mark,"transform":mark.transform,"material_override":mark.material_override})
		_originals.append({"node":label,"modulate":label.modulate,"pixel_size":label.pixel_size,"outline_size":label.outline_size,"outline_modulate":label.outline_modulate,"double_sided":label.double_sided})
		var badge := ShaderMaterial.new()
		badge.shader = ENAMEL
		badge.set_shader_parameter("enamel", Color(FACE_COLORS[mark.get_meta("local_face")]))
		mark.material_override = badge
		var front: bool = mark.get_meta("local_face") == 0
		# Keep the front numeral in the temple hair above the eye line.
		# Preserve the host face basis, label text and outward depth.
		var extent := 0.52 if front else 0.81
		mark.scale = Vector3(extent, extent, 1)
		if front:
			mark.position += Vector3(-0.275, 0.337, 0)
		label.pixel_size = 0.009 if front else 0.0082
		label.double_sided = false
		label.modulate = Color("293853")
		label.outline_modulate = label.modulate
		label.outline_size = 1
	host.runtime.committed.connect(_sync)
	_sync(host.runtime.get_state())

func _sync(_state: Dictionary) -> void:
	if not is_instance_valid(_skin) or not _host.runtime.is_loaded():
		return
	var layer: int = _host.runtime.get_state().player.location.layer
	for i in MODELS.size():
		_skin.get_child(i).visible = layer == i

func _exit_tree() -> void:
	if is_instance_valid(_host) and is_instance_valid(_host.runtime) and _host.runtime.committed.is_connected(_sync):
		_host.runtime.committed.disconnect(_sync)
	for record in _originals:
		if is_instance_valid(record.node):
			for key in record:
				if key != "node":
					record.node.set(key, record[key])
	_originals.clear()
	if is_instance_valid(_skin):
		_skin.hide()
		_skin.queue_free()
