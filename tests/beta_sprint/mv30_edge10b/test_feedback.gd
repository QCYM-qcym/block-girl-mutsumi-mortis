extends SceneTree
## Actual saved maps -> Runtime -> existing Host/Presenter -> 10B. No doubles.
const Host = preload("res://experiments/spatial_puzzle_batch_01/host/spatial_lab.gd")
const Maps = preload("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")
var host: Node3D
var checks := 0
var failures: Array[String] = []
var rows: Array = []
var cues: Array = []
var current := ""
var tail_only := "--tail-only" in OS.get_cmdline_user_args()
func check(value: bool, label: String) -> void:
	checks += 1
	if not value: failures.append(current + ": " + label)
func _initialize() -> void:
	create_timer(800).timeout.connect(func(): printerr("EDGE_AUDIT_TIMEOUT"); quit(2))
	call_deferred("run")
func settle() -> void:
	var deadline := Time.get_ticks_msec()+4000
	while Time.get_ticks_msec()<deadline:
		if host.runtime.is_idle() and host.presenter.snapshot().phase=="IDLE" and host._camera_motion.is_empty() and host._shift_identity.is_empty(): return
		await process_frame
	check(false,"natural motion timeout")
func move(direction: Vector2) -> Dictionary:
	return host.runtime.request_move(direction)
func record(result: Dictionary, before: Dictionary, phase: String) -> void:
	print("CASE ",current," phase=",phase," semantic=",host.events[-1].semantic)
	rows.append({"case":current,"action":result.action,"status":result.status,"code":result.rejection_code,"semantic":host.events[-1].semantic,"category":host.events[-1].reason_category,"phase":phase,"before":before,"after":host.runtime.get_state()})
func run() -> void:
	print("STAGE load saved Gate")
	host=Host.new()
	host.lab_id=&"world_shift_gate_lab"
	root.add_child(host)
	await process_frame
	print("STAGE Gate loaded")
	check(host.runtime.is_loaded(),"actual saved map loaded")
	if not host.runtime.is_loaded(): finish(); return
	host.presenter._edge.cue.connect(func(name,id): cues.append({"name":name,"identity":id}))
	# Gate witness reaches real Surface and Inner; each input uses formal mapping.
	for prefix in ([] if tail_only else [0,1,2,3]):
		for quadrant in 4:
			for direction in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
				current="gate/p%d/q%d/%s"%[prefix,quadrant,direction]
				host.reset_lab()
				for action in Maps.witnesses(&"world_shift_gate_lab").solution.slice(0,prefix):
					check(host.runtime.request_action(action).status==0,"native witness action accepted")
					await settle()
				check(host.runtime.request_action({"kind":9,"camera_quadrant":quadrant}).status==0,"native camera accepted")
				await settle()
				var before: Dictionary=host.runtime.get_state()
				var commits: int=host.runtime.get_commit_count()
				var result: Dictionary=move(direction)
				var phase: String=host.presenter.snapshot().phase
				record(result,before,phase)
				if host.events[-1].semantic=="MOVE_REJECTED_EDGE":
					check(phase=="EDGE","official edge is presented")
					var count:=cues.size()
					for retry in 32: move(direction)
					check(cues.size()==count,"held retries do not restart cues")
					var deadline:=Time.get_ticks_msec()+500
					while host.presenter.snapshot().elapsed<0.135 and Time.get_ticks_msec()<deadline: await process_frame
					check(not host.actor.basis.is_equal_approx(host.project_pose(before.player).transform.basis),"edge visibly leans before rest")
					await settle()
					check(host.runtime.get_state()==before and host.runtime.get_commit_count()==commits,"edge preserves full state and commit count")
					check(host.actor.transform.is_equal_approx(host.project_pose(before.player).transform),"exact authoritative visual rest")
					move(direction)
					check(cues.size()==count+2,"held after completion has one Blocked and End only")
				else:
					await settle()
				host.presenter.release_edge_intent()
	# Every formal map, including mechanism-gated layouts, retains distinct rejection.
	for id in ([] if tail_only else Maps.ids()):
		print("STAGE load ",id)
		host.load_map(str(id))
		await settle()
		current=str(id)+"/invalid-shift"
		var before: Dictionary=host.runtime.get_state()
		var count:=cues.size()
		var result: Dictionary=host.runtime.request_action({"kind":1})
		record(result,before,host.presenter.snapshot().phase)
		if result.status==1:
			check(host.events[-1].reason_category!="EDGE" and cues.size()==count,"mechanism/world-shift rejection never edge")
		await settle()
		if id in [&"face_lock_lab",&"rubik_spatial_puzzle_01"]:
			host.reset_lab()
			for action in Maps.witnesses(id).wrong_face:
				check(host.runtime.request_action(action).status==0,"wrong-face route is real")
				await settle()
			current=str(id)+"/wrong-face-shift"
			count=cues.size()
			before=host.runtime.get_state()
			result=host.runtime.request_action({"kind":1})
			record(result,before,host.presenter.snapshot().phase)
			check(result.status==1 and host.events[-1].reason_category!="EDGE" and cues.size()==count,"locked mechanism refuses without edge")
			await settle()
	# Real accepted Roll, camera, reset, pause and Fall must preempt decoration.
	host.load_map("world_shift_gate_lab")
	for interruption in ["roll","camera","world","reset","pause"]:
		current="interrupt/"+interruption
		host.reset_lab()
		move(Vector2.UP) # Determine an actual denied road from native results.
		await settle()
		host.reset_lab()
		if interruption=="world":
			check(host.runtime.request_action({"kind":0,"face_axis":0}).status==0,"reach real world gate")
			await settle()
		for direction in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
			var r: Dictionary=move(direction)
			if r.status==1 and host.events[-1].semantic=="MOVE_REJECTED_EDGE": break
			await settle()
		check(host.presenter.snapshot().phase=="EDGE","actual edge before preemption")
		if interruption=="roll":
			check(host.runtime.request_action({"kind":0,"face_axis":0}).status==0,"legal Roll accepted during edge")
			check(host.presenter.snapshot().phase=="ROLL","Roll immediately owns pose")
			var count:=cues.size()
			check(host.runtime.request_action({"kind":0,"face_axis":1}).status==1 and cues.size()==count,"Busy during Roll never edge")
		elif interruption=="camera":
			var quadrant: int=host.runtime.get_state().camera_quadrant
			var noop: Dictionary=host.runtime.request_action({"kind":9,"camera_quadrant":quadrant})
			check(noop.status==0 and not noop.changed and host.presenter.snapshot().phase=="EDGE","same-view no-op retains edge")
			var changed: Dictionary=host.runtime.request_action({"kind":9,"camera_quadrant":(quadrant+1)%4})
			check(changed.status==0 and changed.changed,"camera truly changes during edge")
			check(host.presenter.snapshot().phase!="EDGE","camera cancels edge")
		elif interruption=="world":
			var layer: int=host.runtime.get_state().player.location.layer
			check(host.runtime.request_action({"kind":1}).status==0,"real world shift accepted during edge")
			check(host.presenter.snapshot().phase!="EDGE","world transition cancels edge")
			await settle()
			check(host.runtime.get_state().player.location.layer!=layer,"real world transition committed")
		elif interruption=="reset":
			host.reset_lab()
			check(host.presenter.snapshot().phase=="IDLE","reset restores idle synchronously")
		else:
			host.set_lab_paused(true)
			var clock: float=host.presenter.snapshot().elapsed
			for frame in 10: await process_frame
			check(host.presenter.snapshot().elapsed==clock,"pause freezes edge clock")
			var count:=cues.size()
			host.runtime.request_action({"kind":0,"face_axis":0})
			check(cues.size()==count,"paused refusal does not start edge")
			host.set_lab_paused(false)
		await settle()
	current="interrupt/fall"
	host.load_map("perspective_fork_lab")
	await settle()
	check(host.runtime.request_action({"kind":9,"camera_quadrant":1}).status==0,"legal Fall view")
	await settle()
	check(host.runtime.request_action({"kind":0,"face_axis":1}).status==1,"real edge next to Fall")
	check(host.presenter.snapshot().phase=="EDGE","edge before Fall")
	var fall: Dictionary=host.runtime.request_action({"kind":0,"face_axis":2})
	check(fall.status==0 and host.presenter.snapshot().phase=="FALL","accepted Fall immediately owns pose")
	await settle()
	check(host.host_issues.is_empty(),"no official Host issues")
	host.queue_free()
	await process_frame
	# AudioServer retires the real Host's WAV playbacks on its own mixer clock.
	# Do not exit the process while those asynchronously freed objects are live.
	await create_timer(0.3).timeout
	finish()
func finish() -> void:
	var report:={"checks":checks,"failures":failures,"rows":rows,"cues":cues,"engine":Engine.get_version_info(),"doubles":[],"mode":"HEADLESS_REAL_HOST","tail_only":tail_only,"graphical":"NOT_RUN","human_qa":"NOT_RUN","user_data_dir":OS.get_user_data_dir()}
	FileAccess.open(OS.get_environment("EDGE_EVIDENCE").path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("MV30_EDGE checks=",checks," failures=",failures)
	quit(0 if failures.is_empty() else 1)
