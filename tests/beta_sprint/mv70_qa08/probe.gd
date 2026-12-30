extends "res://tests/beta_sprint/spatial_formal/shell_lifecycle.gd"
## MV66 staging and campaign routes, with native GL frame timing.
const Contact = preload("res://game/levels/mutsumi/batch_01/levels_3d/contact_shadow.gd")
const Plate = preload("res://game/levels/mutsumi/batch_01/levels_3d/plate_detail/plate_detail.gd")
const Stone = preload("res://game/levels/mutsumi/spatial_chapter/visuals/mechanism_accents.gd")
var refs := []
var name_tag := ""
var timing := []
var start_us := 0
var previous := 0
var intervals := []
var rows := []
var hashes := {}
func run() -> void:
	evidence = OS.get_environment("MV70_OUT")
	save_path = "user://mv70_qa08/"+evidence.get_file()+".json"
	if not evidence.begins_with("E:/godot/qa/mv70-qa08-") or FileAccess.file_exists(save_path) \
			or not OS.get_user_data_dir().replace("\\","/").begins_with(evidence.get_base_dir()+"/profile/APPDATA/") \
			or OS.get_cmdline_user_args()!=PackedStringArray(["--shell-save="+save_path]):
		quit(2)
		return
	for id in Factory.ids(): expected.append("spatial_"+str(id))
	change_scene_to_file("res://game/shell/game_feel_shell.tscn")
	await scene_changed
	shell = current_scene
	check(shell.store.path==save_path,"slot")
	shell.adapter.completed.connect(observe_completion)
	root.size = Vector2i(960,720)
	await delay(0.5)
	check(RenderingServer.get_current_rendering_method()=="gl_compatibility","GL")
	RenderingServer.frame_post_draw.connect(tick)
	shell.progress.unlocked = expected.duplicate()
	var recipes = JSON.parse_string(FileAccess.get_file_as_string("res://tests/beta_sprint/shell_batch_02/delivered_routes.json"))
	for index in [0,4,5,6,7,8,9]:
		name_tag = ("L0" if index<5 else "S0")+str(index%5+1)
		shell.start_level(expected[index])
		await delay(0.65)
		game = shell.adapter.level
		var old = weakref(game)
		var before = await sample("start")
		if index==0: await route_l01("normal")
		elif index==4: await delivered_route(recipes.routes[expected[index]])
		else: await spatial_route()
		await delay(0.6)
		check(shell.state==shell.State.LEVEL_COMPLETE and completions.back().real_goal,name_tag+" goal")
		await sample("goal")
		var retired := refs.duplicate()
		game = null
		await action("replay")
		await delay(0.65)
		check(old.get_ref()==shell.adapter.level and shell.state==shell.State.PLAYING,name_tag+" reset in place")
		if index>=5: check(retired.all(func(r): return r.get_ref()==null),name_tag+" rebuilt stone")
		game = shell.adapter.level
		check(before==await sample("replay"),name_tag+" restored")
		if index in [5,7,9]:
			await spatial_route()
			await delay(0.5)
			check(shell.state==shell.State.LEVEL_COMPLETE and completions.back().real_goal,name_tag+" second goal")
			await sample("second_goal")
		retired.append_array(refs)
		game = null
		shell.show_main_menu()
		await delay(0.3)
		check(old.get_ref()==null and retired.all(func(r): return r.get_ref()==null),name_tag+" unloaded")
		print(name_tag," ",checks," ",failures)
	var f := FileAccess.open(evidence.path_join("report.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"frames":hashes,"checks":checks,"failures":failures,"rows":rows,"timing":timing,"gpu":RenderingServer.get_video_adapter_name()},"\t"))
	f.close()
	shell.call_deferred("request_quit")

func tick() -> void:
	if not start_us: return
	var now := Time.get_ticks_usec()
	intervals.append(now-previous)
	previous = now

func begin() -> void:
	intervals = []
	start_us = Time.get_ticks_usec()
	previous = start_us

func finish_sample(before: int) -> void:
	var after: int = game.get_presentation_world()
	if before!=after:
		timing.append({"id":name_tag,"to":after,"elapsed":Time.get_ticks_usec()-start_us,"intervals":intervals})
	start_us = 0

func tap(code: int,count: int=1) -> void:
	var before: int = game.get_presentation_world()
	if code==KEY_SPACE: begin()
	await super.tap(code,count)
	if code==KEY_SPACE:
		finish_sample(before)
		await sample("shift"+str(rows.size()))
	elif shell.state==shell.State.PLAYING and game.graph.door_open:
		await sample("pressed"+str(rows.size()))

func spatial_route() -> void:
	var recipes := Factory.witnesses(game.map_id)
	var route: Array = recipes.get("solution",recipes.get("solution_a",recipes.get("solution_east",[])))
	for step in route:
		var before: int = game.get_presentation_world()
		begin()
		var result = game.host.runtime.request_action(step)
		check(result.status==0,name_tag+" accepted")
		await settle(game.host)
		finish_sample(before)
		if before!=game.get_presentation_world() or shell.state==shell.State.PLAYING and game.host.runtime.get_state().player.location.cube_id==&"target_b":
			await sample("step"+str(rows.size()))
	await process_frame

func sample(label: String) -> Dictionary:
	await process_frame
	await RenderingServer.frame_post_draw
	var tag := name_tag+"_"+label
	var stats := {"layer":game.get_presentation_world(),"contact":0,"piers":0,"stone":0,"pressed":0}
	refs.clear()
	for node in game.find_children("*","Node",true,false):
		if node is Contact:
			for item in node._saved:
				var pose: Transform3D = item.stable.get_shader_parameter("contact_from_world")
				var actor: Transform3D = game.presenter.actor.global_transform
				if stats.contact==0:
					stats.offset = snappedf(pose.affine_inverse().origin.distance_to(actor.origin),0.0001)
					stats.angle = snappedf(rad_to_deg(pose.affine_inverse().basis.get_rotation_quaternion().angle_to(actor.basis.get_rotation_quaternion())),0.01)
				check(item.row.original==item.stable and (pose.is_equal_approx(actor.affine_inverse()) or (label=="goal" and stats.offset<0.03 and stats.angle<3.0)),tag+" live pose")
				refs.append(weakref(item.stable))
				stats.contact += 1
		if node is Plate:
			for item in node._rows:
				var active: bool = item.mat.get_shader_parameter("engaged")
				check(item.row.original==item.mat and active==game.graph.door_open,tag+" plate")
				if active: stats.pressed += 1
				if item.mat.get_shader_parameter("part")==3: stats.piers += 1
				refs.append(weakref(item.mat))
		if node is Stone:
			for entry in node._stone_passes:
				var base = entry[0].get_ref()
				check(base!=null and base.next_pass==entry[1] and entry[1].next_pass==null,tag+" pass")
				stats.stone += 1
				refs.append(weakref(entry[1]))
	check(stats.stone>0 if name_tag.begins_with("S") else stats.contact>0 and stats.piers>0,tag+" bound")
	var image := root.get_texture().get_image()
	var path := evidence.path_join(tag+".png")
	check(image.get_size()==Vector2i(960,720) and image.save_png(path)==OK,tag)
	hashes[tag]=FileAccess.get_sha256(path)
	rows.append([tag,stats])
	return stats
