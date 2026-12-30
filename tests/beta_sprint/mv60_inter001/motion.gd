extends SceneTree

var out := OS.get_environment("MV60_INTER001")
var shell
var view
var checks := 0
var failures := []
var cases := []
var frames := []

func _initialize():
	call_deferred("run")

func check(ok, label):
	checks += 1
	if not ok and not failures.has(label): failures.append(label)

func run():
	if not OS.get_user_data_dir().replace("\\","/").begins_with(out+"/profile/APPDATA/"):
		quit(2)
		return
	shell = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path = "user://gesture_test.json"
	root.add_child(shell)
	await process_frame
	view = shell.view.backdrop
	for size in [Vector2i(960,720), Vector2i(1280,720), Vector2i(1920,1080)]:
		root.size = size
		for layer in 2:
			shell.view.world_buttons[layer].pressed.emit()
			for i in 5: await RenderingServer.frame_post_draw
			await audit(size, layer)
	shell.store.save(shell.progress)
	var save := ProjectSettings.globalize_path(shell.save_path)
	var result := {"checks":checks,"failures":failures,"cases":cases,"frames":frames,"doubles":[],
		"pid":OS.get_process_id(),"display":DisplayServer.get_name(),"driver":RenderingServer.get_current_rendering_driver_name(),
		"renderer":RenderingServer.get_current_rendering_method(),"save":save,"save_sha256":FileAccess.get_sha256(save)}
	FileAccess.open(out+"/report.json",FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	shell.call_deferred("request_quit")

func audit(size, layer):
	var tag := "%d_%d" % [size.x,layer]
	var character: Node3D = view._character
	check(view._layer == layer and character.get_child_count()==1 and view.is_processing(),tag+" live")
	check(view._viewport.size == size,tag+" viewport "+str(view._viewport.size))
	var meshes := character.find_children("*","MeshInstance3D",true,false)
	var last := character.rotation
	var peak := Vector2.ZERO
	var step := 0.0
	var gap := 0.0
	var margin := INF
	var events := {0:2,105:3,205:2,220:2,227:3,239:2,245:3}
	var hair := 0
	for mesh in meshes:
		for surface in mesh.mesh.get_surface_count():
			var mat = mesh.get_surface_override_material(surface)
			if mat:
				var label = mesh.mesh.surface_get_material(surface).resource_name
				check(label.begins_with("Hair |") or label.contains("Hair underform"),tag+" hair only")
				hair += 1
	check(hair >= 20, tag+" hair")
	var idle_range := Vector2(INF,-INF)
	for i in range(-480 if size.x==960 else 0,350):
		if i == 0:
			var file := tag+"_idle.png"
			root.get_texture().get_image().save_png(out+"/"+file)
			frames.append({"file":file,"sha256":FileAccess.get_sha256(out+"/"+file)})
		if events.has(i):
			shell.view._toolbar.get_child(events[i]).pressed.emit()
		await RenderingServer.frame_post_draw
		var rot := character.rotation
		if i < 0:
			idle_range.x = minf(idle_range.x,rot.y)
			idle_range.y = maxf(idle_range.y,rot.y)
		step = maxf(step,rad_to_deg(rot.distance_to(last)))
		last = rot
		peak.x = maxf(peak.x,absf(rad_to_deg(rot.y+0.1)))
		peak.y = maxf(peak.y,absf(rad_to_deg(rot.z)))
		if i in [104,204,349]: check(view._angles.length()<0.001,tag+" settle "+str(i))
		for mesh in meshes:
			var box: AABB = mesh.get_aabb()
			for j in 8:
				var xy: Vector2 = view._camera.unproject_position(mesh.global_transform * box.get_endpoint(j))
				margin = minf(margin,minf(minf(xy.x,xy.y),minf(size.x-xy.x,size.y-xy.y)))
		if i in [-479,-240,0,33,131,238,349]:
			var lowest := INF
			for mesh in meshes:
				var t: Transform3D = mesh.global_transform
				for surface in mesh.mesh.get_surface_count():
					var points: PackedVector3Array = mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
					for point in points: lowest = minf(lowest,(t * point).y)
			gap = maxf(gap,absf(lowest))
			var file := tag+"_"+str(i)+".png"
			root.get_texture().get_image().save_png(out+"/"+file)
			frames.append({"file":file,"sha256":FileAccess.get_sha256(out+"/"+file)})
	check(margin>0 and gap<0.0001,tag+" frame and floor")
	check(peak.x>14 and peak.y>7 and step<1.6,tag+" strength and continuity")
	if size.x == 960:
		check(idle_range.y-idle_range.x > 0.045, tag+" idle")
	view.set_reduced_motion(true)
	var frozen := character.transform
	view.request_motion("turn")
	for i in 6: await RenderingServer.frame_post_draw
	check(not view.is_processing() and frozen==character.transform,tag+" reduced")
	view.set_reduced_motion(false)
	cases.append({"hair":hair,"idle_span":rad_to_deg(idle_range.y-idle_range.x) if size.x==960 else null,"tag":tag,"degrees":peak,"max_step":step,"gap":gap,"margin":margin})
