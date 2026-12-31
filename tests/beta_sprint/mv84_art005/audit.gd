extends SceneTree
var folder := OS.get_environment("MV84_CHECK")
var shell
var view
var camera
var samples := 0
var sizes := [Vector2i(900,900),Vector2i(900,1080),Vector2i(1920,1080),Vector2i(900,1200),Vector2i(1920,800)]

func _initialize():
	call_deferred("run")

func sample(lap:int, size:Vector2i, layer:int, event:String, frame:int):
	var img=view._viewport.get_texture().get_image()
	var tag="%d_%dx%d_%d_%s_%02d"%[lap,size.x,size.y,layer,event,frame]
	assert(img.save_png(folder.path_join(tag+".png"))==OK)
	var edge=camera.project_ray_origin(Vector2(size.x*0.5,size.y-0.5))
	var tr=camera.transform
	var displacement=tr.origin-Vector3(0,3.2,10)
	var mount=[tr.origin.x,tr.origin.y,tr.origin.z,camera.size,camera.h_offset,camera.v_offset,camera.near]
	for basis in [tr.basis.x,tr.basis.y,tr.basis.z]:
		mount.append_array([basis.x,basis.y,basis.z])
	var row={"tag":tag,"width":size.x,"height":size.y,"lap":lap,"event":event,"frame":frame,
		"world":layer,"actual":view._layer,"root_ok":root.size==size,"viewport_ok":view._viewport.size==size,
		"reduced":view._reduced,"eye_ready":view.get_node("MenuIris")._finish!=null,
		"mount":mount,"axis":displacement.dot(tr.basis.z),"lateral":displacement.cross(tr.basis.z).length(),
		"near_y":edge.y,"background":view._environment.background_color.to_html()}
	print("FRAME ",JSON.stringify(row))
	samples+=1

func pair(lap,size,layer,event):
	for n in 12:
		await RenderingServer.frame_post_draw
		if n==0 or n==11:
			sample(lap,size,layer,event,n+1)
		elif size==Vector2i(1920,1080) and OS.get_environment("MV84_MODE")=="native":
			var img=view._viewport.get_texture().get_image()
			var tag="%d_%dx%d_%d_%s_%02d"%[lap,size.x,size.y,layer,event,n+1]
			assert(img.save_png(folder.path_join(tag+".png"))==OK)

func run():
	assert(folder.begins_with("E:/godot/qa/mv84-art005-"))
	assert(OS.get_user_data_dir().replace(String.chr(92),"/").begins_with(folder.get_base_dir()+"/profile/APPDATA/"))
	assert(RenderingServer.get_current_rendering_method()==folder.get_file().get_slice("_"+OS.get_environment("MV84_MODE"),0))
	create_timer(130).timeout.connect(func(): quit(2))
	shell=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path="user://"+folder.get_file()+".json"
	root.add_child(shell)
	view=shell.view.backdrop
	camera=view._camera
	var lights=0
	for node in view._stage.get_children():
		if node is DirectionalLight3D and node.shadow_enabled:
			lights+=1
			if OS.get_environment("MV84_MODE")=="shadow_off": node.shadow_enabled=false
	assert(lights==1)
	var opts=shell.game_feel.options.duplicate()
	opts.reduced_motion=true
	shell.progress.settings.game_feel=opts.duplicate()
	shell.game_feel._route_options(opts)
	for n in 18: await RenderingServer.frame_post_draw
	var layer=0
	assert(view._layer==0)
	for lap in 4:
		for size in sizes:
			root.size=size
			await pair(lap,size,layer,"resize")
			layer=1-layer
			shell.view.world_buttons[layer].pressed.emit()
			await pair(lap,size,layer,"switch")
	assert(samples==80)
	print("AUDIT_DONE ",samples)
	shell.call_deferred("request_quit")
