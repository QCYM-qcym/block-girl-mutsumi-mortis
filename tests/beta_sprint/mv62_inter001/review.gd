# Extends the mv47_art05 visual and reduced-motion checks.
extends SceneTree
const Seal = preload("res://game/shell/visual_02/journey_seal.gd")
const Palette = preload("res://game/shell/visual_02/palette.gd")
const View = preload("res://game/shell/visual_02/menu_view.gd")
const Catalog = preload("res://game/shell/level_catalog.gd")

func _initialize():
	call_deferred("run")

func run():
	var out := OS.get_environment("ART05")
	assert(OS.get_user_data_dir().replace("\\","/").begins_with(out + "/profile/APPDATA/"))
	var dims := OS.get_environment("ART_SIZE").split("x")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(int(dims[0]),int(dims[1]))
	var view = View.new()
	root.add_child(view)
	await process_frame
	var entries = Catalog.new().entries
	var ids = entries.map(func(entry): return entry.id)
	var data = {"entries":entries,"current_id":ids.back(),"title":entries.back().title,
		"unlocked":ids,"completed":ids,"has_next":false,"saved":true,"recent":ids.back()}
	data.saved = false
	view.show_screen("complete", data)
	assert(not is_instance_valid(view._journey_seal))
	data.saved = true
	for layer in [1,0]:
		view.set_world_layer(layer)
		view.show_screen("complete",data)
		for frame in 4:
			await RenderingServer.frame_post_draw
		assert(view.heading.text == "旅程完成")
		var focus = root.gui_get_focus_owner()
		var settled
		for reduced in [false,true]:
			view.set_accessibility({"reduced_motion":reduced})
			view.show_screen("complete",data)
			await process_frame
			var seal = view._journey_seal
			assert(seal is Seal and seal.get_parent() == view.heading)
			focus = root.gui_get_focus_owner()
			var colors = Palette.colors(layer)
			await RenderingServer.frame_post_draw
			assert(seal.is_visible_in_tree() and seal.size == Vector2(48,48))
			assert(seal.mouse_filter == Control.MOUSE_FILTER_IGNORE and seal.focus_mode == Control.FOCUS_NONE)
			assert(root.gui_get_focus_owner() == focus)
			var rect := Rect2i(seal.get_global_rect())
			assert(not seal.get_global_rect().intersects(view._subtitle.get_global_rect()))
			var initial = root.get_texture().get_image().get_region(rect).get_data()
			if reduced:
				assert(not seal.is_processing() and initial == settled)
			else:
				assert(seal.is_processing())
				var previous := 0.0
				for frame in 32:
					await RenderingServer.frame_post_draw
					assert(seal._progress >= previous and seal._progress <= 1.0)
					previous = seal._progress
					if frame in [0,6,12,18,24,31]:
						var tile = root.get_texture().get_image().get_region(rect)
						assert(tile.save_png(out.path_join("%d_%d_%02d.png" % [root.size.x,layer,frame])) == OK)
				var image = root.get_texture().get_image()
				assert(image.get_size() == root.size)
				settled = image.get_region(rect).get_data()
				assert(initial != settled and not seal.is_processing())
				var err = image.save_png(out.path_join("%d_%d.png" % [root.size.x,layer]))
				assert(err == OK)
			seal.configure(colors,false)
			for frame in 5:
				await RenderingServer.frame_post_draw
			assert(not seal.is_processing() and root.get_texture().get_image().get_region(rect).get_data() == settled)
			view.show_screen("main",{})
			await process_frame
			assert(not is_instance_valid(view._journey_seal) and not is_instance_valid(seal))
			print(root.size, " layer=", layer, " reduced=", reduced, " rect=", rect)
	print("SEAL_OK")
	quit()
