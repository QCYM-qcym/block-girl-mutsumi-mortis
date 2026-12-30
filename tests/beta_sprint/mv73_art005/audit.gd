extends SceneTree
const Backdrop = preload("res://game/shell/visual_02/character_backdrop.gd")
var scene
var folder := OS.get_environment("FACE_STUDY")

func _initialize():
	call_deferred("run")

# Painted-pixel coordinates in the two inspected 1024-square face maps.
# Preserve original glint count and placement; no extra specular term.
func iris(source: StandardMaterial3D) -> StandardMaterial3D:
	var img := source.albedo_texture.get_image()
	assert(img.get_size()==Vector2i(1024,1024))
	if img.is_compressed(): assert(img.decompress()==OK)
	img.convert(Image.FORMAT_RGBA8)
	var changed := 0
	for center in [268,755]:
		for y in range(632,775):
			for x in range(center-68,center+69):
				var p := Vector2(x-center,y-690)
				var weight := 1.0-smoothstep(0.16,1.0,(p/Vector2(68,85)).length())
				var c := img.get_pixel(x,y)
				var pupil := 1.0-smoothstep(0.74,1.05,(p/Vector2(22,50)).length())
				var sparkle := 1.0-smoothstep(0.5,1.0,((p+Vector2(22,47))/Vector2(7,9)).length())
				var gain := weight*(0.065*sin(p.y/43.0)-0.155*pupil)
				var finish := (c*(1.0+gain)).lerp(Color(1,0.985,0.89),sparkle*0.25)
				finish.a=c.a
				img.set_pixel(x,y,finish)
				if img.get_pixel(x,y)!=c: changed+=1
	img.generate_mipmaps()
	print("iris pixels ",changed)
	assert(changed>0)
	var copy := source.duplicate() as StandardMaterial3D
	copy.albedo_texture=ImageTexture.create_from_image(img)
	return copy

func shot(label):
	scene._viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	for frame in 5: await RenderingServer.frame_post_draw
	var img=scene._viewport.get_texture().get_image()
	assert(img.get_size()==Vector2i(1920,1080))
	assert(img.save_png(folder.path_join(label+".png"))==OK)

func run():
	assert(folder.begins_with("E:/godot/qa/mv73-art005-"))
	assert(OS.get_user_data_dir().replace("\\","/").begins_with(folder.get_base_dir()+"/profile/APPDATA/"))
	assert(RenderingServer.get_current_rendering_method()==folder.get_file())
	scene=Backdrop.new()
	root.add_child(scene)
	scene.size=Vector2(1920,1080)
	scene.set_reduced_motion(true)
	scene.set_process(false)
	var hair:=Shader.new()
	hair.code=Backdrop.HAIR_SHADER.replace("0.054 * lock + 0.042 * fibers + sheen * (0.16 + 0.10 * fibers)","0.069 * lock + 0.062 * fibers + sheen * (0.115 + 0.095 * fibers)").replace("0.058, abs(band)","0.083, abs(band)")
	assert(hair.code!=Backdrop.HAIR_SHADER)
	for layer in 2:
		scene.set_world_layer(layer)
		scene.set_process(false)
		var rows=[]
		var eyes:=0
		for mesh in scene._character.find_children("*","MeshInstance3D",true,false):
			for i in mesh.mesh.get_surface_count():
				var src=mesh.get_active_material(i)
				var study
				if src is StandardMaterial3D and src.resource_name.ends_with("Face | original painted eyes"):
					study=iris(src)
					eyes+=1
				elif src is ShaderMaterial and src.shader==scene._hair_shader:
					study=src.duplicate()
					study.shader=hair
				else: continue
				rows.append([mesh,i,mesh.get_surface_override_material(i),study,src])
		print(layer," faces ",eyes," hair ",rows.size()-eyes)
		assert(eyes>0 and rows.size()>eyes)
		for pose in ["still","turn"]:
			if pose=="turn":
				scene.set_reduced_motion(false)
				scene.request_motion("turn")
				for f in 24: scene._process(1.0/60)
				scene.set_process(false)
				assert(scene._character.rotation.y>0.05)
			var transform=scene._character.transform
			for mode in ["base","eyes","hair","both","restore"]:
				for r in rows:
					var apply=mode=="both" or mode==("eyes" if r[3] is StandardMaterial3D else "hair")
					r[0].set_surface_override_material(r[1],r[3] if apply else r[2])
				await shot(str(layer)+"_"+pose+"_"+mode)
				assert(scene._character.transform==transform)
			for r in rows: assert(r[0].get_active_material(r[1])==r[4])
		scene.set_reduced_motion(true)
	scene.free()
	print("AUDIT_DONE")
	quit()
