extends SceneTree
const Catalog = preload("res://game/shell/level_catalog.gd")
const Store = preload("res://game/shell/save_store.gd")
const Maps = preload("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")
var out := OS.get_environment("ART05")

func _initialize():
	call_deferred("run")

func run():
	assert(OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/"))
	assert(RenderingServer.get_current_rendering_method() == out.get_file())
	var catalog = Catalog.new()
	var save = "user://mv70_art005/" + out.get_file() + ".json"
	var store = Store.new(save,catalog.first_id())
	var fixture = store.defaults()
	fixture.unlocked = catalog.entries.map(func(e): return e.id)
	assert(not FileAccess.file_exists(save))
	var saved = store.save(fixture)
	assert(saved)
	var shell = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path = save
	root.add_child(shell)
	await process_frame
	root.size = Vector2i(1280,900)
	for index in [0,5,3,9]:
		var tag = ("L0" if index < 5 else "S0")+str(index%5+1)
		shell.start_level(catalog.entries[index].id)
		var level = shell.adapter.level
		var bg = level._scenery if index<5 else level.get_node("world_atmosphere")
		assert(bg._plane.visible)
		level.apply_accessibility({"reduced_motion":true})
		await sample(level,tag+"_surface",index<5)
		if index in [0,1,3,4]:
			var actions = [[0,0,0],[0,0],[],[0,3],[0,0]][index]
			for direction in actions:
				var key = [KEY_W,KEY_D,KEY_S,KEY_A][direction]
				level.mover.press(key,direction)
				await process_frame
				level.mover.release(key)
				while level.mover.phase!="idle": await process_frame
				await process_frame
			var accepted=level.mover.shift()
			assert(accepted)
			while level.mover.phase!="idle": await process_frame
			await sample(level,tag+"_inner",index<5)
			assert(bg._world==1)
		if index in [5,9]:
			var host=level.host
			var paths=Maps.witnesses(level.map_id)
			var steps=paths.solution if index==5 else paths.solution_east
			for action in steps:
				var result=host.runtime.request_action(action)
				assert(result.status==0)
				var deadline=Time.get_ticks_msec()+5000
				while not host.runtime.is_idle() or host.presenter.snapshot().phase!="IDLE" or not host._camera_motion.is_empty():
					assert(Time.get_ticks_msec()<deadline)
					await process_frame
				assert(host.runtime.get_state()==result.next_state)
				if action.kind==1:
					assert(bg._world==1)
					await sample(level,tag+"_inner",index<5)
					break
		shell.show_main_menu()
		for frame in 5: await process_frame
	print("AUDIT_DONE")
	shell.call_deferred("request_quit")

func shot(tag):
	for i in 3: await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	assert(image.get_size()==root.size)
	var err=image.save_png(out.path_join(tag+".png"))
	assert(err==OK)
	print(tag)

func sample(level,tag,classic):
	for i in 24: await process_frame
	var p=level.presenter if classic else level.host
	var actor=p.actor
	var pose=actor.global_transform
	var center=p.camera.unproject_position(actor.global_position)
	var rows=[]
	if classic:
		assert(not p.shift_active)
		for row in p.materials:
			if row.slot=="character" and row.mesh.is_visible_in_tree():
				assert(row.original is BaseMaterial3D)
				rows.append([row.mesh,row.surface,row.original,row.original,row])
	else:
		for mesh in actor.get_node("NumberedSkin").find_children("*","MeshInstance3D",true,false):
			if not mesh.is_visible_in_tree() or not mesh.mesh: continue
			for i in mesh.mesh.get_surface_count():
				var mat=mesh.get_active_material(i)
				assert(mat is BaseMaterial3D)
				rows.append([mesh,i,mat,mesh.get_surface_override_material(i),{}])
	assert(not rows.is_empty())
	print("CASE ",JSON.stringify([tag,center.x,center.y,str(pose),rows.size()]))
	await shot(tag+"_base")
	var modes=["black","white"]
	if out.ends_with("gl_compatibility"):
		modes.append_array(["spec","g76","g83","g90","soft"])
	for mode in modes:
		for r in rows:
			if mode=="soft" and not classic:
				r[0].set_surface_override_material(r[1],r[3])
				continue
			var mat: BaseMaterial3D=r[2].duplicate()
			if mode in ["black","white"]:
				mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
				mat.albedo_texture=null
				mat.albedo_color=Color.BLACK if mode=="black" else Color.WHITE
				mat.emission_enabled=false
			elif mode=="spec":
				mat.metallic_specular=0.12
			else:
				var c=mat.albedo_color
				if mat.albedo_texture!=null or c.v>0.6:
					var gain=float(mode.substr(1))/100.0
					mat.albedo_color=Color(c.r*gain,c.g*gain,c.b*gain,c.a)
			if mode=="soft":
				r[4].original=study_material(r[2],p.key_light.global_basis.z)
				continue
			if classic: r[4].original=mat
			else: r[0].set_surface_override_material(r[1],mat)
		await shot(tag+"_"+mode)
	for r in rows:
		if classic: r[4].original=r[3]
		else: r[0].set_surface_override_material(r[1],r[3])
	await shot(tag+"_restore")
	assert(actor.global_transform.is_equal_approx(pose))
	for r in rows:
		assert(r[0].get_active_material(r[1])==r[2])

# Study only. Reuse the host's own character reconstruction pass in its
# settled state. No writes to GLB, lights, environment or renderer settings.
var variant: Shader
func study_material(base: BaseMaterial3D, key: Vector3) -> ShaderMaterial:
	if variant==null:
		variant=Shader.new()
		var code=load("res://production/art_3d/world_shift/reconstruction.gdshader").code
		variant.code=code.replace("void fragment() {","uniform vec3 toward_key;\nvoid fragment() {").replace("ALBEDO=c.rgb;", """
		float facing = dot(NORMAL, mat3(VIEW_MATRIX)*toward_key);
		float bright = smoothstep(0.36,0.76,max(c.r,max(c.g,c.b)));
		float rolloff = smoothstep(0.04,0.69,facing);
		ALBEDO=c.rgb*(1.0-bright*rolloff*0.27);
		""")
	var mat=ShaderMaterial.new()
	mat.shader=variant
	mat.set_shader_parameter("base_color",base.albedo_color)
	mat.set_shader_parameter("color_tex",base.albedo_texture)
	mat.set_shader_parameter("use_tex",base.albedo_texture!=null)
	mat.set_shader_parameter("roughness_value",base.roughness)
	mat.set_shader_parameter("metallic_value",base.metallic)
	mat.set_shader_parameter("toward_key",key)
	mat.set_shader_parameter("incoming",1.0)
	mat.set_shader_parameter("progress",1.0)
	mat.set_shader_parameter("character",1.0)
	return mat
