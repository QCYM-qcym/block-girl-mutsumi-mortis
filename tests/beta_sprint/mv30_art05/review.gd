extends SceneTree
func _initialize():
 call_deferred("run")
func run():
 var backdrop = load("res://game/shell/visual_02/character_backdrop.gd").new()
 root.add_child(backdrop)
 for dimensions in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(1024,768)]:
  root.size = dimensions
  backdrop.size = dimensions
  for layer in [0,1]:
   backdrop.set_world_layer(layer)
   backdrop.set_reduced_motion(true)
   await process_frame
   assert(backdrop.debug_state().world_layer == layer)
   var pose = backdrop.debug_state().pose
   await create_timer(0.15).timeout
   assert(backdrop.debug_state().pose == pose)
   backdrop.set_active(false)
   assert(backdrop._viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED)
   backdrop.set_active(true)
   await process_frame
   if DisplayServer.get_name() != "headless":
    await RenderingServer.frame_post_draw
    backdrop._viewport.get_texture().get_image().save_png("res://view_%s_%s.png" % [dimensions.x,layer])
   print("PASS size=",dimensions," layer=",layer," reduced_motion/activation/API")
 backdrop.queue_free()
 await process_frame
 quit()
