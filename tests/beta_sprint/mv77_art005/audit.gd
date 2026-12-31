extends SceneTree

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
	for size in [Vector2i(900,900),Vector2i(960,900),Vector2i(900,700),Vector2i(960,720),Vector2i(1920,1080)]:
		root.size=size
		for f in 12: await RenderingServer.frame_post_draw
		assert(root.size==size)
		var aspect=float(size.x)/size.y
		var params=[v._camera.size,v._camera.h_offset]
		var modes=["base","fit"] if aspect<1.28 else ["base"]
		for mode in modes:
			var blend=1.0-smoothstep(1.0,1.28,aspect) if mode=="fit" else 0.0
			v._camera.size=params[0]+1.72*blend
			v._camera.h_offset=params[1]-0.32*blend
			v._phase=0.0
			v._pose()
			for f in 8: await RenderingServer.frame_post_draw
			await pair(size,mode)
		v._camera.size=params[0]
		v._camera.h_offset=params[1]
	print("AUDIT_DONE")
	shell.call_deferred("request_quit")

func pair(size,mode):
	for layer in [0,1]:
		var tag=mode+"_%dx%d_%d_"%[size.x,size.y,layer]
		assert(v._layer==layer)
		shot(tag+"idle")
		if mode=="fit" or size.y==900:
			shell.view._toolbar.get_child(2).pressed.emit()
			for f in 36: await RenderingServer.frame_post_draw
			shot(tag+"turn")
			for f in 100: await RenderingServer.frame_post_draw
		shell.view._toolbar.get_child(3).pressed.emit()
		for f in 28: await RenderingServer.frame_post_draw
		var tilt=v._character.rotation.z
		assert(rad_to_deg(tilt)>7.6)
		shot(tag+"peak")
		shell.view.world_buttons[1-layer].pressed.emit()
		assert(v._layer==1-layer and is_equal_approx(tilt,v._character.rotation.z))
		var last=tilt
		var max_step=0.0
		for f in 95:
			await RenderingServer.frame_post_draw
			var angle=v._character.rotation.z
			max_step=maxf(max_step,absf(angle-last))
			last=angle
			if f in [0,1,8]: shot(tag+"after"+str(f))
		assert(iris._finish and v._angles.length()<0.001)
		print("STEP ",tag," ",rad_to_deg(max_step))
