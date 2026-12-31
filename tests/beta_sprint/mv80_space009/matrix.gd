extends "res://tests/beta_sprint/mv79_space009/check.gd"
## Test-only explicit default Environment; existing clear color supplies ambient.
func cold_environment(world:World3D):
	var zero:=Environment.new()
	zero.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	zero.ambient_light_color=Color.WHITE
	zero.ambient_light_energy=0.0
	world.environment=zero
	for i in 3:await process_frame
	world.environment=null
	for i in 3:await process_frame
func capture(level,stage):
	var h=level.host
	var before:Dictionary=h.runtime.get_state().duplicate(true)
	var baked:Dictionary=h.runtime.get_level().duplicate(true)
	var world:World3D=h.get_world_3d()
	check(world.environment==null and world.fallback_environment==null,"no authored environment replaced")
	var atmosphere=level.get_node("world_atmosphere")
	atmosphere.set_dynamic_enabled(false);atmosphere._material.set_shader_parameter("phase",0.0)
	for q in 4:
		if h.runtime.get_state().camera_quadrant!=q:await action(h,{"kind":9,"camera_quadrant":q})
		await settle(h)
		await cold_environment(world)
		var state:Dictionary=h.runtime.get_state().duplicate(true)
		var camera_pose:Transform3D=h.camera.transform
		var camera_size:float=h.camera.size
		var blocks:Array=[]
		for b in h.geometry_root.get_children():
			if b is MeshInstance3D:blocks.append([b,b.transform,b.mesh,b.material_override])
		for variant in ["before","after"]:
			if variant=="after":world.environment=Environment.new()
			for i in 12:await process_frame
			await RenderingServer.frame_post_draw
			var file:="%s_%s_w%d_q%d_%s.png"%[level.map_id,stage,state.player.location.layer,q,variant]
			var pic=root.get_texture().get_image()
			check(pic.save_png(out.path_join(file))==OK,"paired screenshot")
			check(h.runtime.get_state()==state and h.runtime.get_level()==baked,"authority unchanged")
			check(h.camera.transform.is_equal_approx(camera_pose) and is_equal_approx(h.camera.size,camera_size),"projection unchanged")
			for row in blocks:check(row[0].transform==row[1] and row[0].mesh==row[2] and row[0].material_override==row[3],"geometry and art references unchanged")
			var item={"file":file,"sha256":FileAccess.get_sha256(out.path_join(file)),"map":str(level.map_id),"stage":stage,"world":state.player.location.layer,"q":q,"variant":variant}
			if level.map_id=="face_lock_lab" and stage=="spawn" and q==3:
				var dark:=0
				for y in range(490,512):
					for x in range(475,497):
						var c:Color=pic.get_pixel(x,y)
						if maxf(c.r,maxf(c.g,c.b))<0.02:dark+=1
				item.dark_pixels=dark
				if variant=="after":check(dark<242,"stone side not black with explicit environment")
			frames.append(item)
		await cold_environment(world)
	if h.runtime.get_state().camera_quadrant!=before.camera_quadrant:await action(h,{"kind":9,"camera_quadrant":before.camera_quadrant})
	check(h.runtime.get_state()==before,"restore view")
