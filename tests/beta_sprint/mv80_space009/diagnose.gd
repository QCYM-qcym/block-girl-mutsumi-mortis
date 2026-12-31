extends "res://tests/beta_sprint/mv79_space009/check.gd"
var lighting:Array=[]
func shot(name:String):
	for i in 12:await process_frame
	await RenderingServer.frame_post_draw
	var pic=root.get_texture().get_image()
	var file:=name+".png"
	check(pic.save_png(out.path_join(file))==OK,"screenshot")
	var dark:=0
	var total:=Color(0,0,0,0)
	for y in range(490,512):
		for x in range(475,497):
			var c:Color=pic.get_pixel(x,y);total+=c
			if maxf(c.r,maxf(c.g,c.b))<0.02:dark+=1
	frames.append({"file":file,"sha256":FileAccess.get_sha256(out.path_join(file)),"dark_pixels":dark,"roi_pixels":484,"mean":str(total/484.0),"healthy":dark<242})
func run():
	check(OS.get_user_data_dir().replace("\\","/").begins_with(out+"/profile/"),"private profile")
	root.size=Vector2i(960,720);root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED;root.content_scale_size=Vector2i.ZERO
	var level=Level.new();level.map_id="face_lock_lab";root.add_child(level)
	await process_frame;await settle(level.host)
	await action(level.host,{"kind":9,"camera_quadrant":3})
	var atmosphere=level.get_node("world_atmosphere")
	atmosphere.set_dynamic_enabled(false);atmosphere._material.set_shader_parameter("phase",0.0)
	var h=level.host
	var state:Dictionary=h.runtime.get_state().duplicate(true)
	var level_data:Dictionary=h.runtime.get_level().duplicate(true)
	var world:World3D=h.get_world_3d()
	var env_original:Environment=world.environment
	lighting.append({"environment_null":env_original==null,"fallback_null":world.fallback_environment==null})
	var lights:Array=[]
	for n in h.get_children():
		if n is Light3D:
			lights.append([n,n.rotation,n.shadow_enabled])
			lighting.append({"class":n.get_class(),"energy":n.light_energy,"rotation_degrees":str(n.rotation_degrees),"shadows":n.shadow_enabled})
	await shot("baseline")
	# White albedo on the real plain stone block: color conversion cannot
	# recover light that does not reach a face. Keep mesh and transforms.
	var changed:Array=[]
	for b in h.geometry_root.get_children():
		if b is MeshInstance3D and b.get_meta("cube_id","")=="east":
			changed.append([b,b.material_override])
			var white:=StandardMaterial3D.new();white.albedo_color=Color.WHITE;white.roughness=1.0
			b.material_override=white
	check(changed.size()==1,"plain block identified")
	await shot("white_material")
	for row in changed:row[0].material_override=row[1]
	for row in lights:row[0].shadow_enabled=false
	await shot("shadows_off")
	for row in lights:row[0].shadow_enabled=row[2]
	for row in lights:row[0].rotation.y+=PI
	await shot("key_reversed")
	for row in lights:row[0].rotation=row[1]
	for energy in [0.0,0.15,0.25,0.4]:
		var env:=Environment.new()
		env.background_mode=Environment.BG_CLEAR_COLOR
		env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color=Color.WHITE
		env.ambient_light_energy=energy
		world.environment=env
		await shot("ambient_%03d"%int(energy*100))
		world.environment=env_original
	var water:=Environment.new()
	water.background_mode=Environment.BG_CLEAR_COLOR
	water.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	water.ambient_light_color=Color("93bcbe")
	water.ambient_light_energy=1.0
	world.environment=water
	await shot("ambient_water")
	var defaults:=Environment.new()
	world.environment=defaults
	await shot("explicit_defaults")
	world.environment=env_original
	await shot("cleared_without_zero")
	check(world.environment==env_original,"environment reference restored")
	var zero:=Environment.new()
	zero.background_mode=Environment.BG_CLEAR_COLOR
	zero.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	zero.ambient_light_color=Color.WHITE
	zero.ambient_light_energy=0.0
	world.environment=zero
	for i in 3:await process_frame
	world.environment=env_original
	await shot("restored_after_zero")
	check(h.runtime.get_state()==state and h.runtime.get_level()==level_data,"authority unchanged")
	check(frames[0].sha256==frames[-1].sha256,"baseline restored exactly")
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"frames":frames,"lighting":lighting,"human_qa":"NOT_RUN"}))
	quit(0 if failures.is_empty() else 1)
