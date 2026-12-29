extends SceneTree
const Host=preload("res://experiments/spatial_puzzle_batch_01/host/spatial_lab.gd")
const Finish=preload("res://game/levels/mutsumi/spatial_chapter/visuals/path_finish.gd")
var checks:=0
func _initialize(): call_deferred("run")
func run():
	var host=Host.new()
	root.add_child(host)
	await process_frame
	for id in [&"world_shift_gate_lab",&"orientation_loop_lab",&"face_lock_lab",&"perspective_fork_lab",&"rubik_spatial_puzzle_01"]:
		host.load_map(id)
		await create_timer(0.15).timeout
		var level=host.runtime.get_level().duplicate(true)
		var state=host.runtime.get_state().duplicate(true)
		var originals={}
		for block in host.geometry_root.get_children():
			if block is MeshInstance3D: originals[block.get_instance_id()]=[block.transform,block.mesh,block.material_override.albedo_color]
		var finish=Finish.new()
		host.add_child(finish)
		if "--baseline" not in OS.get_cmdline_user_args(): finish.bind(host)
		if "--baseline" not in OS.get_cmdline_user_args(): finish.bind(host)
		var decorated=0
		for block in host.geometry_root.get_children():
			if not block is MeshInstance3D: continue
			var old=originals[block.get_instance_id()]
			assert(block.transform==old[0] and block.mesh==old[1] and block.material_override.albedo_color==old[2]);checks+=1
			if block.has_meta("road_finish_09"): decorated+=1
			if block.name=="roof" or block.get_meta("presentation_role", "") in ["FALL_TARGET_SUPPORT", "EXIT_GOAL"]: assert(block.material_override.next_pass==null);checks+=1
		assert(decorated>0 or "--baseline" in OS.get_cmdline_user_args());checks+=1
		assert(host.runtime.get_level()==level and host.runtime.get_state()==state);checks+=1
		finish.free()
	host.queue_free()
	await create_timer(0.3).timeout
	print("ROAD_FINISH checks=",checks," PASS; five real Host maps, state/geometry/base color preserved")
	quit()
