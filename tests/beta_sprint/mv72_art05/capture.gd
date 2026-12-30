extends SceneTree
const Finish = preload("res://game/levels/mutsumi/batch_01/levels_3d/gl_switch/gl_switch.gd")
var folder
var host

func _initialize():
	call_deferred("run")

func frames(n):
	for i in n:
		await RenderingServer.frame_post_draw

func snap(tag):
	var image = root.get_texture().get_image()
	assert(image.get_size()==Vector2i(960,720))
	assert(image.save_png(folder+tag+".png")==OK)

func run():
	var out = OS.get_environment("ART05")
	var method = OS.get_environment("METHOD")
	assert(OS.get_user_data_dir().replace("\\","/").begins_with(out+"/profile/APPDATA/"))
	assert(RenderingServer.get_current_rendering_method()==method)
	var levels = ["batch_01/l01_another_world","batch_01/l02_between_shores","batch_01/l03_lines_meet","batch_02/l04_borrowed_path","batch_02/l05_gate_home"]
	for i in levels.size():
		folder = out.path_join(method).path_join("L0%d_"%(i+1))
		host = load("res://game/levels/mutsumi/"+levels[i]+".tscn").instantiate()
		root.add_child(host)
		await process_frame
		root.size = Vector2i(960,720)
		host.layout()
		var rows = host.presenter.materials
		var initial = rows.map(func(r):return [r.original,r.shader,r.mesh.mesh])
		for angle in (4 if i==0 else 1):
			await frames(4)
			assert(host.view.current==angle and not host.view.busy)
			snap(str(angle)+"_before")
			var fx = Finish.new()
			host.add_child(fx)
			fx.bind(host)
			fx.bind(host)
			print(i+1," view ",angle," overrides ",fx._saved.size())
			assert(fx._saved.size()==(5 if method=="gl_compatibility" else 0))
			await frames(4)
			snap(str(angle)+"_after")
			if angle==0:
				var pose = host.mover.orientation.key()
				var cell = host.mover.cell
				for target in [1,0]:
					assert(host.mover.shift())
					await frames(9)
					assert(host.presenter.shift_active)
					snap("to"+str(target))
					await frames(24)
					assert(host.mover.world==target and not host.presenter.shift_active)
					assert(host.mover.cell==cell and host.mover.orientation.key()==pose)
					snap("stable"+str(target))
			fx.free()
			for j in rows.size():
				var r = rows[j]
				assert([r.original,r.shader,r.mesh.mesh]==initial[j])
			if i==0 and angle<3:
				host.view.request_rotate_right()
				await frames(32)
		host.queue_free()
		await process_frame
	print("SWITCH_OK")
	quit()
