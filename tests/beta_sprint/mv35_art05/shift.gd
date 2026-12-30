extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	for path in ["batch_01/l02_between_shores", "batch_02/l04_borrowed_path"]:
		var baseline := []
		for reduced in [false, true]:
			var level = load("res://game/levels/mutsumi/" + path + ".tscn").instantiate()
			root.add_child(level)
			var dims = OS.get_environment("ART_SIZE").split("x")
			var requested := Vector2i(int(dims[0]),int(dims[1]))
			root.size = requested
			var p = level.presenter
			p.set_reduced_motion(reduced)
			for warmup in 4:
				await RenderingServer.frame_post_draw
			var frame := 0
			for target in [1,0]:
				var accepted = level.mover.shift()
				assert(accepted)
				var peak := 0.0
				var sampled := false
				var committed := false
				for tick in 32:
					await RenderingServer.frame_post_draw
					var sample = [level.mover.world, p.actor.transform, p.transition_progress, p.shift_active, p.shift_committed]
					for row in p.assets:
						if row.walkable:
							sample.append(row.node.visible)
							if p.shift_active and not p.shift_committed and row.world == target:
								assert(not row.node.visible)
					if p.shift_active:
						committed = committed or p.shift_committed
						for row in p.materials:
							var mat = row.mesh.get_surface_override_material(row.surface)
							if row.floor:
								sample.append(mat.get_shader_parameter("progress"))
							if row.slot != "character":
								var energy: float = mat.get_shader_parameter("intensity")
								peak = maxf(peak,energy)
								assert(is_equal_approx(energy, 0.0 if reduced else sin(p.transition_progress*PI)))
						if not sampled and p.transition_progress >= 0.45:
							sampled = true
							var img = root.get_texture().get_image()
							assert(img.get_size() == requested)
							var file = "%d_%s_%d_%s.png" % [img.get_width(),path.get_file(),target,"low" if reduced else "normal"]
							var err = img.save_png(OS.get_environment("ART05").path_join(file))
							assert(err == OK)
							p.set_reduced_motion(not reduced)
							p.set_reduced_motion(reduced)
					if reduced:
						assert(sample == baseline[frame])
					else:
						baseline.append(sample)
					frame += 1
				print(path, " target=", target, " reduced=", reduced, " peak=", peak, " frames=", frame)
				assert(sampled and committed and not p.shift_active and level.mover.world == target)
				assert(peak == 0.0 if reduced else peak > 0.98)
			level.queue_free()
			await process_frame
	print("SHIFT_OK")
	quit()
