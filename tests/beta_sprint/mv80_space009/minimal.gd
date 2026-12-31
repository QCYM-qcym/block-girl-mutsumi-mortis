extends SceneTree
## No game assets, shaders, Runtime, textures or normals authored by this project.
var out:=OS.get_environment("MV79_SPACE009")
var checks:=0
var failures:Array=[]
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures.append(label)
func _initialize():call_deferred("run")
func run():
	root.size=Vector2i(960,720)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size=Vector2i.ZERO
	check(OS.get_user_data_dir().replace("\\","/").begins_with(out+"/profile/"),"private profile")
	RenderingServer.set_default_clear_color(Color("93bcbe"))
	var scene:=Node3D.new();root.add_child(scene)
	var camera:=Camera3D.new();scene.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=3.5
	camera.position=Vector3(4,3,-4);camera.look_at(Vector3.ZERO);camera.current=true
	var cube:=MeshInstance3D.new();cube.mesh=BoxMesh.new()
	var material:=StandardMaterial3D.new();material.albedo_color=Color(0.6,0.6,0.6);material.roughness=1.0
	cube.material_override=material;scene.add_child(cube)
	var light:=DirectionalLight3D.new();light.rotation_degrees=Vector3(-45,-30,0);light.light_energy=1.5;scene.add_child(light)
	var frames:Array=[]
	for variant in ["before","after"]:
		if variant=="after":
			var node:=WorldEnvironment.new();node.environment=Environment.new();scene.add_child(node)
		for i in 12:await process_frame
		await RenderingServer.frame_post_draw
		var pic=root.get_texture().get_image()
		var samples:Array=[]
		for pos in [Vector3(0.5,0,0),Vector3(0,0,-0.5),Vector3(0,0.5,0)]:
			var p:Vector2=camera.unproject_position(pos)
			var c:Color=pic.get_pixel(int(p.x),int(p.y))
			samples.append({"pixel":str(p),"rgb":str(c),"black":maxf(c.r,maxf(c.g,c.b))<0.02})
		var file:String=variant+".png"
		check(pic.save_png(out.path_join(file))==OK,"screenshot")
		frames.append({"file":file,"sha256":FileAccess.get_sha256(out.path_join(file)),"samples":samples})
	check(not frames[1].samples[0].black and not frames[1].samples[1].black,"minimal sides receive ambient")
	check(not frames[0].samples[2].black and not frames[1].samples[2].black,"top receives direct light")
	if RenderingServer.get_current_rendering_method()=="gl_compatibility":
		check(frames[0].samples[0].black and frames[0].samples[1].black,"minimal GL cold black sides reproduced")
	else:check(frames[0].sha256==frames[1].sha256,"minimal FP unchanged")
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"frames":frames,"human_qa":"NOT_RUN"}))
	quit(0 if failures.is_empty() else 1)
