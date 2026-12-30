extends Node
## Stable frame enamel. Existing presenter owns motion, fade and state changes.
const ENAMEL := """
shader_type spatial;
render_mode diffuse_burley, specular_disabled;
uniform vec3 ink : source_color;
uniform vec3 rim : source_color;
uniform vec3 pearl : source_color;
uniform vec2 center;
uniform float lock_height;
uniform int part;
uniform bool engaged;
varying vec3 pos;
void vertex() {
	pos = VERTEX;
}
float fill(float d) {
	return 1.0 - smoothstep(-0.013,0.013,d);
}
void fragment() {
	vec2 p = pos.xy + center;
	float trim = 0.0;
	float badge = 0.0;
	float mark = 0.0;
	if (part == 0) {
		// One escutcheon split across both moving leaves.
		vec2 q = vec2(p.x,p.y-lock_height);
		float d = abs(q.x)+abs(q.y)*0.78;
		trim = fill(abs(abs(p.x)-0.54)-0.014);
		if (!engaged) {
			badge = fill(d-0.292);
			trim = max(trim, fill(abs(d-0.273)-0.018));
			float bow = length(vec2(q.x, max(q.y-0.063,0.0)));
			float shackle = max(abs(bow-0.078)-0.019,0.024-q.y);
			float lock = max(abs(q.x)-0.115,abs(q.y+0.046)-0.081);
			mark = fill(min(lock,shackle));
		} else {
			trim = max(trim,fill(abs(abs(p.x)-0.12)-0.027));
		}
	} else if (part == 1) {
		vec2 q = abs(pos.xz);
		float d = q.x+q.y;
		trim = fill(abs(max(q.x,q.y)-0.31)-0.016);
		mark = fill(abs(d-0.222)-0.032);
		badge = fill(d-0.123);
	} else {
		// A front-edge inlay remains visible while the actor covers the pad.
		trim = fill(abs(pos.y)-0.016);
	}
	vec3 enamel = mix(ink,rim,engaged ? 0.51 : 0.14);
	vec3 base = mix(enamel, ink*0.59, badge);
	ALBEDO = mix(mix(base,rim,trim),pearl,mark);
	EMISSION = pearl*(0.27*mark + trim*(engaged ? 0.21 : 0.05));
	ROUGHNESS = 0.86;
}
"""
var _rows: Array[Dictionary] = []

func bind(host: Node) -> void:
	if not _rows.is_empty():
		return
	var shader := Shader.new()
	shader.code = ENAMEL
	for row in host.presenter.materials:
		var gate: bool = row.slot in ["BG_MEC_SURFACE_GATE_001","BG_MEC_INNER_GATE_001"]
		if not gate and row.slot not in ["BG_MEC_SURFACE_PRESSURE_PLATE_001","BG_MEC_INNER_PRESSURE_PLATE_001"]:
			continue
		var label := String(row.mesh.name)
		var part := -1
		if gate and label.begins_with("Moving leaf segment"):
			part = 0
		elif not gate and label == "Inset pressure pad":
			part = 1
		elif not gate and label == "Dressed upper slab":
			part = 2
		if part < 0:
			continue
		var mechanism: Node = host.presenter.mechanisms[row.world]["gate" if gate else "plate"]
		var mat := ShaderMaterial.new()
		mat.shader = shader
		var surface: bool = row.world == 0
		mat.set_shader_parameter("ink",Color("466769") if surface else Color("30314e"))
		mat.set_shader_parameter("rim",Color("88a99f") if surface else Color("807ead"))
		mat.set_shader_parameter("pearl",Color("ffefbc") if surface else Color("dedbff"))
		mat.set_shader_parameter("center",Vector2(row.mesh.position.x,row.mesh.position.y))
		mat.set_shader_parameter("part",part)
		# The Inner plate remains locked with a cube directly in front.
		mat.set_shader_parameter("lock_height",0.91 if surface else 1.30)
		_rows.append({"row":row,"base":row.original,"mat":mat,"node":mechanism,"last":""})
		row.original = mat
	_process(0.0)
	set_process(not _rows.is_empty())

func _process(_delta: float) -> void:
	for item in _rows:
		if is_instance_valid(item.node) and item.last != item.node.state_id:
			item.last = item.node.state_id
			item.mat.set_shader_parameter("engaged",item.last in ["open","pressed"])

func _exit_tree() -> void:
	for item in _rows:
		if item.row.original == item.mat:
			item.row.original = item.base
	_rows.clear()
