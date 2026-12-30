extends SceneTree
const Backdrop = preload("res://game/shell/visual_02/character_backdrop.gd")
var scene
var folder := OS.get_environment("FACE_STUDY")

func _initialize():
	call_deferred("run")

const Iris = preload("res://game/shell/visual_02/menu_iris.gd")
func shot(label):
	scene._viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	for frame in 5: await RenderingServer.frame_post_draw
	var img=scene._viewport.get_texture().get_image()
	assert(img.get_size()==Vector2i(1920,1080))
	assert(img.save_png(folder.path_join(label+".png"))==OK)

func run():
	assert(folder.begins_with("E:/godot/qa/mv74-art005-"))
	assert(OS.get_user_data_dir().replace("\\","/").begins_with(folder.get_base_dir()+"/profile/APPDATA/"))
	assert(RenderingServer.get_current_rendering_method()==folder.get_file())
	scene=Backdrop.new()
	root.add_child(scene)
	scene.size=Vector2(1920,1080)
	scene.set_reduced_motion(true)
	scene.set_process(false)
	for layer in 2:
		scene.set_world_layer(layer)
		for pose in ["still","turn","lean"]:
			scene.set_reduced_motion(true)
			scene.set_process(false)
			if pose!="still":
				scene.set_reduced_motion(false)
				scene.request_motion(pose)
				for f in 24: scene._process(1.0/60)
				scene.set_process(false)
				assert(scene._character.rotation.y>0.05 if pose=="turn" else scene._character.rotation.z>0.05)
			var transform=scene._character.transform
			var label=str(layer)+"_"+pose+"_"
			await shot(label+"base")
			var iris=Iris.new()
			scene.add_child(iris)
			iris.bind(scene)
			iris.bind(scene)
			var refs=await applied(iris)
			await shot(label+"eyes")
			iris.free()
			await shot(label+"restore")
			assert(scene._character.transform==transform)
			verify_release(refs)
	var live=Iris.new()
	scene.add_child(live)
	live.bind(scene)
	var old=await applied(live)
	for i in 6:
		scene.set_world_layer(i%2)
		await process_frame
		verify_release(old)
		old=await applied(live)
	live.unbind()
	await process_frame
	verify_release(old)
	live.bind(scene)
	for i in 6: scene.set_world_layer(i%2)
	old=await applied(live)
	scene.free()
	await process_frame
	verify_release(old)
	print("AUDIT_DONE")
	quit()

func applied(iris):
	for n in 120:
		await RenderingServer.frame_post_draw
		if iris._finish:
			assert(iris._mesh.get_active_material(iris._surface)==iris._finish)
			assert(iris._finish.albedo_texture!=iris._source.albedo_texture)
			assert(iris._source.resource_name==Iris.FACE[scene._layer])
			print("applied ",scene._layer," frames ",n+1)
			return [weakref(iris._finish),weakref(iris._finish.albedo_texture)]
	assert(false,"no override")
	return []

func verify_release(refs):
	assert(refs.size()==2)
	for ref in refs:
		if ref.get_ref()!=null: print("still held ",ref.get_ref())
		assert(ref.get_ref()==null)
	print("released")
