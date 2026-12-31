# Adapted from mv60_inter001.
extends SceneTree

var out := OS.get_environment("MV67_INTER001")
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
	await interruptions()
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
	var samples := []
	var events := {0:2,105:3,205:2,206:2,207:2,212:3,214:2,220:2,227:3,239:2,245:3}
	var hair := 0
	var eyes := 0
	var iris = view.get_node("MenuIris")
	for i in 120:
		if iris._finish: break
		await RenderingServer.frame_post_draw
	last = character.rotation
	for mesh in meshes:
		for surface in mesh.mesh.get_surface_count():
			var mat = mesh.get_surface_override_material(surface)
			if mat:
				var label = mesh.mesh.surface_get_material(surface).resource_name
				if label == iris.FACE[layer]:
					eyes += 1
					check(mat == iris._finish and mat.albedo_texture != iris._source.albedo_texture,tag+" private eyes")
					continue
				check(label.begins_with("Hair |") or label.contains("Hair underform"),tag+" hair only")
				hair += 1
	check(hair >= 20, tag+" hair")
	check(eyes == 1, tag+" one eye material")
	var costumes := []
	for mesh in meshes:
		if mesh.material_override:
			costumes.append(mesh.name)
			check(layer == 1 and mesh.mesh.get_surface_count() == 1,tag+" private cloth")
	for i in range(0,350):
		if i == 0:
			var file := tag+"_idle.png"
			root.get_texture().get_image().save_png(out+"/"+file)
			frames.append({"file":file,"sha256":FileAccess.get_sha256(out+"/"+file)})
		if events.has(i):
			shell.view._toolbar.get_child(events[i]).pressed.emit()
		await RenderingServer.frame_post_draw
		samples.append([rad_to_deg(view._angles.x),rad_to_deg(view._angles.y)])
		var rot := character.rotation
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
		if i in [4,12,33,61,109,131,157,238,349]:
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
	check(samples[4][0] < -0.5 and samples[109][1] < -0.25,tag+" anticipation")
	check(samples[12][0]>3 and samples[117][1]>2.5,tag+" response")
	check(samples[63][0] < -0.12 and samples[159][1] < -0.05,tag+" follow-through")
	check(samples[216][0]>1,tag+" repeated taps do not stall")
	check(margin>0 and gap<0.0001,tag+" frame and floor")
	check(peak.x>14 and peak.y>7 and step<1.6,tag+" strength and continuity")

	view.set_reduced_motion(true)
	var frozen := character.transform
	view.request_motion("turn")
	for i in 6: await RenderingServer.frame_post_draw
	check(not view.is_processing() and frozen==character.transform,tag+" reduced")
	view.set_reduced_motion(false)
	cases.append({"samples":samples,"hair":hair,"costumes":costumes,"tag":tag,"degrees":peak,"max_step":step,"gap":gap,"margin":margin})


func interruptions():
	for layer in [0,1,0]:
		view.request_motion("turn")
		for i in 15: await RenderingServer.frame_post_draw
		check(view._angles.x>0.05,"active turn")
		var pose_before: Vector3 = view._character.rotation
		var velocity_before: Vector2 = view._velocity
		shell.view.world_buttons[layer].pressed.emit()
		check(view._character.rotation.is_equal_approx(pose_before) and view._velocity==velocity_before,"switch continuity")
		check(view._target==Vector2.ZERO and view._hold==0 and view._prepare==0,"switch releases")
		var lowest := INF
		for mesh in view._character.find_children("*","MeshInstance3D",true,false):
			for surface in mesh.mesh.get_surface_count():
				var points: PackedVector3Array = mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
				for point in points: lowest = minf(lowest,(mesh.global_transform * point).y)
		check(absf(lowest)<0.0001,"switch contact")
		await RenderingServer.frame_post_draw
		check(view._layer==layer and view._character.get_child_count()==1,"one model after switch")
		check(view._angles.x>0.04 and view._character.rotation.distance_to(pose_before)<deg_to_rad(1.6),"first frame")
	for i in 100: await RenderingServer.frame_post_draw
	check(view._angles==Vector2.ZERO and view._velocity==Vector2.ZERO,"switch settles")
	view.request_motion("lean")
	for i in 4: await RenderingServer.frame_post_draw
	view.set_reduced_motion(true)
	var pose = view._character.transform
	view.request_motion("turn")
	for i in 12: await RenderingServer.frame_post_draw
	check(view._character.transform==pose and view._prepare==0 and view._angles==Vector2.ZERO,"quiet during preparation")
	view.set_reduced_motion(false)
	view.request_motion("lean")
	for i in 18: await RenderingServer.frame_post_draw
	check(view._angles.y>0.05,"active lean")
	view.hide()
	view.request_motion("turn")
	for i in 8: await RenderingServer.frame_post_draw
	check(not view.is_processing() and view._viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED,"hidden")
	view.show()
	await RenderingServer.frame_post_draw
	check(view._angles==Vector2.ZERO and view._hold==0 and view._velocity==Vector2.ZERO,"reentry idle")
