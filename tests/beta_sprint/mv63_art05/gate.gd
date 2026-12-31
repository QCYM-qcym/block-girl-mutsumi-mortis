extends SceneTree
const Detail = preload("res://game/levels/mutsumi/batch_01/levels_3d/gate_light/gate_light.gd")
var out = OS.get_environment("ART05")
var method = OS.get_environment("METHOD")

func _initialize():
	call_deferred("run")

func shot(tag):
	for frame in 5:
		await RenderingServer.frame_post_draw
	var img = root.get_texture().get_image()
	assert(img.get_size() == Vector2i(1280,900))
	var err = img.save_png(out.path_join(method).path_join(tag+".png"))
	assert(err == OK)

func run():
	assert(OS.get_user_data_dir().replace("\\","/").begins_with(out+"/profile/APPDATA/"))
	assert(RenderingServer.get_current_rendering_method() == method)
	var paths = ["batch_01/l01_another_world","batch_01/l02_between_shores","batch_01/l03_lines_meet","batch_02/l04_borrowed_path","batch_02/l05_gate_home"]
	for i in paths.size():
		var host = load("res://game/levels/mutsumi/"+paths[i]+".tscn").instantiate()
		root.add_child(host)
		var tag = "L0%d"%(i+1)
		var p = host.presenter
		await shot(tag+"_before")
		var originals = []
		for row in p.materials:
			originals.append([row.original,row.shader,row.mesh.mesh])
		var detail = Detail.new()
		host.add_child(detail)
		detail.bind(host)
		detail.bind(host)
		await shot(tag+"_after")
		var count = 0
		for j in p.materials.size():
			var row = p.materials[j]
			if row.original != originals[j][0]:
				assert(not row.floor and "_EXIT_" in row.slot)
				count += 1
			else:
				assert(row.shader == originals[j][1])
			assert(row.mesh.mesh == originals[j][2])
		var exits = 1 + int(p.mechanisms[1].has("exit"))
		assert(count == 21 * exits and detail._veils.size() == exits)
		assert(detail._veils[0].node.visible)
		for target in [1,0]:
			var accepted = host.mover.shift()
			assert(accepted)
			var pre = false
			var post = false
			for tick in 32:
				await RenderingServer.frame_post_draw
				if p.shift_active:
					for veil in detail._veils:
						assert(not veil.node.visible)
					if not p.shift_committed:
						pre = true
						for row in p.assets:
							if row.walkable and row.world == target:
								assert(not row.node.visible)
					else:
						post = true
			assert(pre and post and not p.shift_active and host.mover.world == target)
			if target == 1:
				await shot(tag+"_inner")
				for veil in detail._veils:
					assert(not veil.node.visible)
		detail.free()
		await shot(tag+"_restored")
		for j in p.materials.size():
			assert(p.materials[j].original == originals[j][0] and p.materials[j].shader == originals[j][1])
		print(tag, " exit surfaces ",count," shifts and restore OK")
		host.queue_free()
		await process_frame
	print("GATE_OK")
	quit()
