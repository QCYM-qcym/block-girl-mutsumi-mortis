extends Node
## Decorative exit treatment only. Attach after the chapter presenter is ready.
const FRAME := """
varying vec3 local;
uniform float inner;
uniform int part;
uniform bool middle;
float stripe(float d) {
	return 1.0-smoothstep(0.005,0.011+max(0.002,fwidth(d)),abs(d));
}
vec3 relief(vec3 stone) {
	vec3 p=local;
	float x=abs(p.x);
	float z=abs(p.z);
	float cut=0.0;
	float glint=0.0;
	float inset=0.0;
	if(part==0){
		// The vault blocks share the same arch centre in the production GLB.
		float radius=length(vec2(p.x,p.y-1.43));
		cut=stripe(radius-0.813);
		glint=stripe(radius-0.84);
		inset=1.0-smoothstep(0.76,0.814,radius);
	} else if(part==1){
		float u=z>0.20 ? x : z;
		float panel=abs(u)+0.045*smoothstep(0.095,0.18,abs(p.y));
		cut=stripe(panel-0.078);
		glint=stripe(panel-0.051);
		inset=1.0-smoothstep(0.049,0.084,panel);
		float jewel=u+abs(p.y)*0.51;
		if(middle) cut=max(cut,stripe(jewel-0.045));
	} else {
		cut=stripe(p.y+0.022);
		glint=stripe(p.y-0.012);
	}
	vec3 ink=mix(vec3(0.48,0.68,0.66),vec3(0.54,0.55,0.72),inner);
	vec3 tone=stone*mix(vec3(0.97,0.965,0.94),vec3(1.04,1.03,1.09),inner);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	tone*=mix(part==0 ? 0.715 : 0.79,part==0 ? 0.93 : 1.0,inner);
#else
	cut*=1.28;
#endif
	return tone*mix(vec3(1.0),ink,0.22*inset+0.44*cut)+glint*mix(0.08,0.046,inner);
}
"""
const VEIL := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 tide : source_color;
uniform vec3 thread : source_color;
void fragment(){
	vec2 p=vec2((UV.x-0.5)*1.52,(1.0-UV.y)*2.2);
	float radius=length(vec2(p.x,max(0.0,p.y-1.43)));
	float edge=0.755-radius;
	float soft=smoothstep(0.0,0.042,edge)*smoothstep(0.0,0.47,p.y);
	float border=1.0-smoothstep(0.007,0.032,abs(edge-0.072));
	float warp=sin(p.y*4.1+0.7)*0.026;
	float bend=abs(p.x+warp)-0.38+0.083*sin(p.y*2.9);
	float silk=exp(-abs(bend)*10.0);
	float ray=1.0-smoothstep(0.0,0.024,abs(bend+0.063));
	float drop=abs(p.x)+0.55*abs(p.y-1.57);
	float gem=1.0-smoothstep(0.006,0.034,abs(drop-0.133));
	float bezel=1.0-smoothstep(0.037,0.063,abs(drop-0.133));
	float crest=max(max(border,gem),ray*0.55);
	ALBEDO=mix(mix(tide,tide*0.53,bezel),thread,crest);
	ALPHA=soft*(0.19+0.16*silk+0.16*smoothstep(0.0,1.85,p.y)+0.41*max(crest,0.87*bezel));
}
"""
var _presenter: Node
var _saved: Array[Dictionary] = []
var _veils: Array[Dictionary] = []

func bind(host: Node) -> void:
	if is_instance_valid(_presenter):
		return
	_presenter = host.presenter
	var relief: Shader
	var vault: Shader
	for row in _presenter.materials:
		if row.slot not in ["BG_MEC_SURFACE_EXIT_001","BG_MEC_INNER_EXIT_001"]:
			continue
		var label := String(row.mesh.name)
		var part := -1
		if label.begins_with("Frame vault"):
			part = 0
		elif label.begins_with("Frame pier"):
			part = 1
		elif label.begins_with("Dressed frame foot") or label.begins_with("Frame impost"):
			part = 2
		if part < 0:
			continue
		if not relief:
			var source: String = row.shader.shader.code
			if not source.contains("void vertex() {") or not source.contains("ALBEDO=c.rgb;"):
				push_warning("Exit relief skipped for unknown reconstruction shader")
				return
			relief = Shader.new()
			relief.code = source.replace("cull_disabled","cull_back").replace("void vertex() {",FRAME+"\nvoid vertex() {\n local=VERTEX;").replace("ALBEDO=c.rgb;","ALBEDO=relief(c.rgb);")
			# Both production vaults wind inward. Shade their outward side.
			vault = Shader.new()
			vault.code = relief.code.replace("cull_back","cull_front, shadows_disabled")
		var shift: ShaderMaterial = row.shader.duplicate()
		shift.shader = vault if part == 0 else relief
		shift.set_shader_parameter("inner",float(row.world))
		shift.set_shader_parameter("part",part)
		shift.set_shader_parameter("middle",label.ends_with(" 1"))
		var stable: ShaderMaterial = shift.duplicate()
		stable.set_shader_parameter("incoming",1.0)
		stable.set_shader_parameter("progress",1.0)
		stable.set_shader_parameter("intensity",0.0)
		_saved.append({"row":row,"base":row.original,"native":row.shader,"stable":stable,"shift":shift})
		row.shader = shift
		row.original = stable

	var silk := Shader.new()
	silk.code = VEIL
	for world in _presenter.mechanisms.size():
		var pair: Dictionary = _presenter.mechanisms[world]
		if not pair.has("exit"):
			continue
		var mat := ShaderMaterial.new()
		mat.shader = silk
		mat.set_shader_parameter("tide", Color("538c90") if world == 0 else Color("666797"))
		mat.set_shader_parameter("thread", Color("edfff8") if world == 0 else Color("dfdeff"))
		var veil := MeshInstance3D.new()
		veil.mesh = QuadMesh.new()
		veil.mesh.size = Vector2(1.52,2.2)
		veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		veil.material_override = mat
		# Keep this outside asset bounds used by camera fitting and occlusion.
		_presenter.add_child(veil)
		_veils.append({"node":veil,"gate":pair.exit,"world":world,"key":"%s:exit"%world})
	_process(0.0)

func _process(_delta: float) -> void:
	if not is_instance_valid(_presenter):
		return
	for item in _veils:
		var gate: Node3D = item.gate
		var veil: MeshInstance3D = item.node
		veil.visible = not _presenter.shift_active and gate.is_visible_in_tree() and gate.state_id in ["available","complete"] and not _presenter.occlusion.get(item.key,false)
		if veil.visible:
			veil.global_transform = gate.global_transform.translated_local(Vector3(0,1.1,0))

func _exit_tree() -> void:
	for item in _saved:
		if item.row.original == item.stable:
			item.row.original = item.base
		if item.row.shader == item.shift:
			item.row.shader = item.native
	for item in _veils:
		if is_instance_valid(item.node):
			item.node.queue_free()
	_saved.clear()
	_veils.clear()
	_presenter = null
