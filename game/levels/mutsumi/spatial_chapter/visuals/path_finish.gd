extends Node
## Road-only finish. Host remains the owner of geometry, color and gameplay.
const FINISH = preload("res://game/levels/mutsumi/spatial_chapter/visuals/path_finish.gdshader")
var _host: WeakRef

func bind(host: Node) -> void:
	_host = weakref(host)
	_refresh()

func _process(_delta: float) -> void:
	_refresh()

func _refresh() -> void:
	if _host == null: return
	var host = _host.get_ref()
	if not is_instance_valid(host): return
	var runtime = host.get("runtime")
	var geometry = host.get("geometry_root")
	if runtime == null or not runtime.is_loaded() or not is_instance_valid(geometry): return
	var level: Dictionary = runtime.get_level()
	var excluded: Dictionary = {}
	for gate in level.get("shift_gates", []):
		excluded[gate.source_face_id] = true
		excluded[gate.target_face_id] = true
	for mechanism in level.get("mechanisms", []): excluded[mechanism.face_id] = true
	for block in geometry.get_children():
		if not block is MeshInstance3D or block.has_meta("road_finish_09"): continue
		var id = block.get_meta("cube_id", &"")
		var walkable := false
		var special := false
		for face in level.faces:
			if face.cube_id != id: continue
			walkable = walkable or face.walkable
			special = special or excluded.has(face.face_id)
		if not walkable or special: continue
		if block.get_meta("presentation_role", "") in ["FALL_TARGET_SUPPORT", "EXIT_GOAL"]: continue
		if not block.material_override is StandardMaterial3D: continue
		var material: StandardMaterial3D = block.material_override
		if material.next_pass != null: continue # Respect another owner's finish.
		var layer := 0
		for cube in level.cubes:
			if cube.cube_id == id: layer = cube.layer
		var pass_material := ShaderMaterial.new()
		pass_material.shader = FINISH
		pass_material.set_shader_parameter("inner_world", layer == 1)
		# Preserve the original base material and live status color.
		material.next_pass = pass_material
		block.set_meta("road_finish_09", true)
