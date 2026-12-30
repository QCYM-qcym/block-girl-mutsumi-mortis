extends SceneTree

# Isolated study only. Use sRGB encoding on cloned low-value cloth materials.
func cloth():
	var candidate:=Shader.new()
	candidate.code=v.CLOTH_SHADER.replace(" SPECULAR = cut", " ALBEDO = mix(12.92*ALBEDO, 1.055*pow(ALBEDO,vec3(1.0/2.4))-0.055, step(vec3(0.0031308),ALBEDO));\n SPECULAR = cut")
	for m in v._character.find_children("*","MeshInstance3D",true,false):
		if m.material_override is ShaderMaterial and m.material_override.shader==v._cloth_shader:
			var mat=m.material_override.duplicate()
			mat.shader=candidate
			m.material_override=mat

var folder := OS.get_environment("MENU_TILT")
var shell
var v
var iris

func _initialize():
	call_deferred("run")

func shot(tag):
	assert(v._viewport.size==root.size)
	var layer=v._layer
	var meshes=v._character.find_children("*","MeshInstance3D",true,false)
	var hats=0
	var face=0
	var minp=Vector2.INF
	var maxp=-Vector2.INF
	var edge=""
	for m in meshes:
		if m.name.begins_with("Mortis_bonnet"): hats+=1
		for i in m.mesh.get_surface_count():
			var source=m.mesh.surface_get_material(i)
			if source and source.resource_name==iris.FACE[layer]:
				face+=1
				assert(m.get_active_material(i)==(iris._finish if iris._finish else source))
			for p in m.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				var q=v._camera.unproject_position(m.global_transform*p)
				if q.x>maxp.x: edge=m.name
				minp=minp.min(q)
				maxp=maxp.max(q)
	assert(face==1 and (hats>0)==(layer==1))
	var a=root.get_texture().get_image()
	assert(a.save_png(folder.path_join(tag+".png"))==OK)
	print("SHOT ",JSON.stringify([tag,layer,rad_to_deg(v._character.rotation.z),minp.x,minp.y,root.size.x-maxp.x,root.size.y-maxp.y,edge,hats,iris._finish!=null,v._environment.background_color.to_html()]))

func run():
	assert(folder.begins_with("E:/godot/qa/mv77-art005-"))
	assert(OS.get_user_data_dir().replace(String.chr(92),"/").begins_with(folder.get_base_dir()+"/profile/APPDATA/"))
	assert(RenderingServer.get_current_rendering_method()==folder.get_file())
	shell=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path="user://"+folder.get_file()+".json"
	root.add_child(shell)
	v=shell.view.backdrop
	iris=v.get_node("MenuIris")
	root.size=Vector2i(960,720)
	for f in 12: await RenderingServer.frame_post_draw
	shell.view.world_buttons[1].pressed.emit()
	for f in 15: await RenderingServer.frame_post_draw
	for pose in ["idle","lean"]:
		if pose=="lean":
			shell.view._toolbar.get_child(3).pressed.emit()
			for f in 28: await RenderingServer.frame_post_draw
		v.set_process(false)
		var before=v._character.transform
		shot(pose+"_current")
		cloth()
		for f in 4: await RenderingServer.frame_post_draw
		assert(before==v._character.transform)
		shot(pose+"_candidate")
		shell.view.world_buttons[0].pressed.emit()
		shell.view.world_buttons[1].pressed.emit()
		v.set_process(true)
		for f in 15: await RenderingServer.frame_post_draw
	print("AUDIT_DONE")
	shell.call_deferred("request_quit")
