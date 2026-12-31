extends SceneTree
const Shell=preload("res://game/shell/game_feel_shell.gd")
const Maps=preload("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")
const Store=preload("res://game/shell/save_store.gd")
var out:=OS.get_environment("MV82_OUTPUT")
var map_id:=OS.get_environment("MV82_MAP")
var variant:=OS.get_environment("MV82_VARIANT")
var checks:=0
var failures:Array=[]
var frames:Array=[]
var lifecycle:Array=[]
var shell
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures.append(label);printerr("FAIL: ",label)
func wait_frames(n:int):
	for i in n:await process_frame
func settle():
	var h=shell.adapter.level.host
	var count:=0
	while not h.runtime.is_idle() or h.presenter.snapshot().phase!="IDLE" or not h._camera_motion.is_empty() or not h._shift_identity.is_empty():
		await process_frame;count+=1
		if count>600:check(false,"native presentation timeout");break
	await wait_frames(30)
func action(a:Dictionary):
	check(shell.adapter.level.host.runtime.request_action(a).status==0,"native action accepted")
	await settle()
func transform_data(t:Transform3D)->Array:
	return [t.basis.x.x,t.basis.x.y,t.basis.x.z,t.basis.y.x,t.basis.y.y,t.basis.y.z,t.basis.z.x,t.basis.z.y,t.basis.z.z,t.origin.x,t.origin.y,t.origin.z]
func freeze_background():
	var a=shell.adapter.level.get_node("world_atmosphere")
	a.set_dynamic_enabled(false);a._material.set_shader_parameter("phase",0.0)
func checkpoint(label:String):
	var level=shell.adapter.level
	var h=level.host
	var world:World3D=h.get_world_3d()
	check(world.environment==null and world.fallback_environment==null,"shared world remains untouched")
	check((h.camera.environment!=null)==(variant=="current"),"camera environment wiring matches copy")
	lifecycle.append({"stage":label,"shell_state":shell.state,"camera_environment":h.camera.environment!=null,"shared_environment":world.environment!=null,"camera_id":h.camera.get_instance_id(),"scope":h.runtime.get_presentation_scope()})
func shot(stage:String,q:int):
	freeze_background();await wait_frames(12)
	var level=shell.adapter.level
	var h=level.host
	var state:Dictionary=h.runtime.get_state().duplicate(true)
	var pose={"state":state,"camera":transform_data(h.camera.global_transform),"camera_size":h.camera.size,"projection":h.camera.projection,"near":h.camera.near,"far":h.camera.far,"actor":transform_data(h.actor.global_transform),"phase":h.presenter.snapshot().phase,"background_phase":0.0,"viewport":[root.size.x,root.size.y]}
	var previous_mode:int=root.process_mode
	root.process_mode=Node.PROCESS_MODE_DISABLED
	await process_frame;await RenderingServer.frame_post_draw
	var file:="%s_w%d_q%d.png"%[stage,state.player.location.layer,q]
	var pic=root.get_texture().get_image()
	check(pic.save_png(out.path_join(file))==OK,"native screenshot")
	root.process_mode=previous_mode
	check(h.runtime.get_state()==state,"capture preserves authority")
	var item={"file":file,"sha256":FileAccess.get_sha256(out.path_join(file)),"stage":stage,"world":state.player.location.layer,"q":q,"pose":pose,"frame":Engine.get_process_frames(),"camera_environment":h.camera.environment!=null,"world_environment":h.get_world_3d().environment!=null}
	if map_id=="face_lock_lab" and state.player.location.layer==0 and q==3:
		var dark:=0
		for y in range(490,512):
			for x in range(475,497):
				var c:Color=pic.get_pixel(x,y)
				if maxf(c.r,maxf(c.g,c.b))<0.02:dark+=1
		item.dark_pixels=dark
		if variant=="current":check(dark<242,"current S03 side receives light")
	frames.append(item)
func four_views(stage:String):
	for q in 4:
		if shell.adapter.level.host.runtime.get_state().camera_quadrant!=q:await action({"kind":9,"camera_quadrant":q})
		await shot(stage,q)
	await action({"kind":9,"camera_quadrant":0})
func capture_case(stage:String):
	await settle();checkpoint(stage)
	await four_views(stage+"_spawn")
	if map_id=="rubik_spatial_puzzle_01":
		for label in Maps.witnesses(map_id):
			if not str(label).begins_with("solution"):continue
			for a in Maps.witnesses(map_id)[label]:
				await action(a)
				if shell.adapter.level.host.runtime.get_state().player.location.layer==1:break
			break
		check(shell.adapter.level.host.runtime.get_state().player.location.layer==1,"native first world shift")
		checkpoint(stage+"_inner");await four_views(stage+"_inner")
func proof_shot(file:String):
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(out.path_join(file))==OK,"lifecycle proof screenshot")
func run():
	check(OS.get_user_data_dir().replace("\\","/").begins_with(out+"/profile/"),"private user profile")
	check(map_id in ["face_lock_lab","rubik_spatial_puzzle_01"],"target map")
	var id:="spatial_"+map_id
	var store=Store.new("user://mv82/progress.json","mutsumi_l01")
	var progress:Dictionary=store.defaults()
	progress.has_progress=true;progress.recent=id
	progress.unlocked=["mutsumi_l01","mutsumi_l05",id]
	check(store.save(progress),"temporary Continue fixture saved")
	shell=Shell.new();shell.save_path="user://mv82/progress.json";root.add_child(shell)
	# Enter before the first rendered menu frame: actual cold Continue route.
	shell.continue_game()
	root.size=Vector2i(960,720);root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED;root.content_scale_size=Vector2i.ZERO
	check(shell.current_id==id and shell.state==shell.State.PLAYING,"cold Continue entered formal map")
	await capture_case("cold")
	var original_camera:Camera3D=shell.adapter.level.host.camera
	shell.pause_game();shell.reset_current()
	check(shell.adapter.level.host.camera==original_camera,"Reset keeps camera instance")
	await capture_case("reset")
	var old_camera=weakref(original_camera)
	shell.show_main_menu();await wait_frames(60)
	check(not is_instance_valid(old_camera.get_ref()),"leaving frees old camera")
	check(shell.adapter.level==null,"Shell unloads level")
	await proof_shot("menu.png")
	shell.start_level(id)
	root.size=Vector2i(960,720)
	await capture_case("reenter")
	shell.start_level("mutsumi_l05")
	root.size=Vector2i(960,720)
	await wait_frames(120)
	check(shell.current_id=="mutsumi_l05" and shell.adapter.level.presenter!=null,"real L05 entered")
	check(shell.adapter.level.visual_viewport.own_world_3d,"L05 uses actual own World3D viewport")
	check(shell.adapter.level.presenter.get_world_3d().environment!=null,"L05 authored environment rendered")
	await proof_shot("L05.png")
	shell.start_level(id)
	root.size=Vector2i(960,720)
	await capture_case("after_l05")
	check(shell.adapter.level.host.host_issues.is_empty(),"host clean")
	shell.show_main_menu();await wait_frames(6)
	shell.queue_free();await wait_frames(6)
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"frames":frames,"lifecycle":lifecycle,"variant":variant,"map":map_id,"base":OS.get_environment("MV82_SOURCE_SHA"),"human_qa":"NOT_RUN"}))
	quit(0 if failures.is_empty() else 1)
