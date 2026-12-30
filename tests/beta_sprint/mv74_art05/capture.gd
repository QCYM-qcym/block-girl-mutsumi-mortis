extends SceneTree
const Finish = preload("res://game/levels/mutsumi/batch_01/levels_3d/gl_arch/gl_arch.gd")
func _initialize():
	call_deferred("run")

func run():
	var out = OS.get_environment("ART05")
	var method = OS.get_environment("METHOD")
	assert(OS.get_user_data_dir().replace("\\","/").begins_with(out+"/profile/APPDATA/"))
	assert(RenderingServer.get_current_rendering_method()==method)
	var levels = ["batch_01/l01_another_world","batch_01/l02_between_shores","batch_01/l03_lines_meet","batch_02/l04_borrowed_path","batch_02/l05_gate_home"]
	for i in levels.size():
		var folder = out.path_join(method).path_join("L0%d_"%(i+1))
		var host = load("res://game/levels/mutsumi/"+levels[i]+".tscn").instantiate()
		root.add_child(host)
		await process_frame
		root.size = Vector2i(960,720)
		host.layout()
		var count = -1
		for child in host.get_children():
			if child is Finish:
				count = child._saved.size()
		assert(count>0 if method=="gl_compatibility" else count==0)
		for tick in 8:
			await RenderingServer.frame_post_draw
		var pose = host.mover.orientation.key()
		var cell = host.mover.cell
		var rect = Rect2i(570,220,390,440)
		var p = host.presenter
		var fades = p.materials.map(func(row):return row.fade)
		for target in [1,0]:
			var active = 0
			var log = FileAccess.open(folder+str(target)+".csv",FileAccess.WRITE)
			log.store_line("frame,active,committed,world")
			for frame in 34:
				if frame==1:
					var ok = host.mover.shift()
					assert(ok)
				await RenderingServer.frame_post_draw
				assert(host.mover.cell==cell and host.mover.orientation.key()==pose)
				for n in p.materials.size():
					var row = p.materials[n]
					assert(row.fade == fades[n])
					if row.slot == "BG_MEC_SURFACE_GATE_001":
						assert(p.mechanisms[0].gate.state_id=="closed")
						assert(row.mesh.get_surface_override_material(row.surface)==(row.shader if p.shift_active else row.original))
				if host.presenter.shift_active:
					active += 1
				var img = root.get_texture().get_image()
				assert(img.get_size()==Vector2i(960,720))
				var file = folder+"%d_%02d"%[target,frame]
				if frame in [0,1,6,12,16,24,26,33]:
					assert(img.save_png(file+"_full.png")==OK)
				assert(img.get_region(rect).save_png(file+".png")==OK)
				log.store_line("%d,%d,%d,%d"%[frame,int(host.presenter.shift_active),int(host.presenter.shift_committed),host.mover.world])
			log.close()
			print(i+1," target ",target," active frames ",active," overrides ",count)
			assert(active==25 and host.mover.world==target and not host.presenter.shift_active)
		host.queue_free()
		await process_frame
	print("ARCH_OK")
	quit()
