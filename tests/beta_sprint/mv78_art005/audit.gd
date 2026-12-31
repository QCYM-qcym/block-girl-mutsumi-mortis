extends SceneTree

var folder := OS.get_environment("HAIR_STUDY")
var shell
var v
var variants := {}
var gl := RenderingServer.get_current_rendering_method()==&"gl_compatibility"
const DECODE := """
 vec3 pigment = texture(paint, UV).rgb;
 if (OUTPUT_IS_SRGB) {
  pigment = mix(pigment / 12.92, pow((pigment + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), pigment));
 }
 vec3 original = pigment * base;
"""
const ENCODE := """
 if (OUTPUT_IS_SRGB) {
  ALBEDO = mix(12.92 * ALBEDO, 1.055 * pow(ALBEDO, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), ALBEDO));
 }
"""

func _initialize():
	call_deferred("run")

func make_variants():
	var code=v.HAIR_SHADER
	var a=code.replace(" ROUGHNESS = 0.83;",ENCODE+" ROUGHNESS = 0.83;")
	var b=a.replace(" vec3 original = texture(paint, UV).rgb * base;",DECODE)
	assert(code!=a and a!=b)
	var mask="shader_type spatial; render_mode cull_disabled, unshaded; void fragment(){ ALBEDO=vec3(1.0,0.0,1.0); }"
	var c=a.replace(" ROUGHNESS = 0.83;", " ALBEDO *= mix(1.17,0.96,smoothstep(0.23,0.96,h));\n ROUGHNESS = 0.83;")
	var d=c.replace(" ROUGHNESS = 0.83;", " ALBEDO *= mix(1.19, 1.0, step(0.8, base.r));\n ROUGHNESS = 0.83;")
	for pair in [["D",d],["A",a],["B",b],["C",c],["mask",mask]]:
		var shader=Shader.new()
		shader.code=pair[1]
		variants[pair[0]]=shader

func compare(label):
	v.set_process(false)
	var pose=v._character.transform
	var rows=[]
	for m in v._character.find_children("*","MeshInstance3D",true,false):
		for i in m.mesh.get_surface_count():
			var mat=m.get_surface_override_material(i)
			if mat is ShaderMaterial and mat.shader==v._hair_shader:
				rows.append([m,i,mat])
	assert(rows.size()==22)
	var iris=v.get_node("MenuIris")
	assert(iris._finish)
	for mode in ["base","A","B","C","D","mask","restore"]:
		for row in rows:
			var mat=row[2]
			if mode=="mask" or (gl and variants.has(mode)):
				var src=mat
				mat=ShaderMaterial.new()
				mat.shader=variants[mode]
				if mode!="mask":
					for param in ["base","model_space","shade","fringe","paint"]:
						var value=src.get_shader_parameter(param)
						if value!=null: mat.set_shader_parameter(param,value)
			row[0].set_surface_override_material(row[1],mat)
		for f in 3: await RenderingServer.frame_post_draw
		assert(pose==v._character.transform)
		var img=v._viewport.get_texture().get_image()
		assert(img.get_size()==root.size)
		assert(img.save_png(folder.path_join(label+"_"+mode+".png"))==OK)
		if mode=="D": assert(root.get_texture().get_image().save_png(folder.path_join(label+"_menu.png"))==OK)
	print("POSE ",label," ",pose)
	v.set_process(true)

func run():
	assert(folder.begins_with("E:/godot/qa/mv78-art005-"))
	assert(OS.get_user_data_dir().replace(String.chr(92),"/").begins_with(folder.get_base_dir()+"/profile/APPDATA/"))
	assert(RenderingServer.get_current_rendering_method()==folder.get_file())
	shell=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path="user://"+folder.get_file()+".json"
	root.add_child(shell)
	v=shell.view.backdrop
	make_variants()
	for size in [Vector2i(960,720),Vector2i(900,900),Vector2i(1920,1080)]:
		root.size=size
		for layer in [0,1]:
			shell.view.world_buttons[layer].pressed.emit()
			v._reset_motion()
			v._phase=0.0
			for f in 22: await RenderingServer.frame_post_draw
			assert(root.size==size and v._layer==layer)
			var tag=str(size.x)+"_"+str(layer)+"_"
			await compare(tag+"idle")
			shell.view._toolbar.get_child(3).pressed.emit()
			for f in 28: await RenderingServer.frame_post_draw
			assert(rad_to_deg(v._character.rotation.z)>7.6)
			await compare(tag+"lean")
			if size.x==960:
				v._reset_motion()
				shell.view._toolbar.get_child(2).pressed.emit()
				for f in 36: await RenderingServer.frame_post_draw
				await compare(tag+"turn")
	print("AUDIT_DONE")
	shell.call_deferred("request_quit")
