extends "res://tests/beta_sprint/spatial_formal/shell_lifecycle.gd"
## Earn progress through original routes/real Goal callbacks, across three cold processes.
const StateKey = preload("res://foundation/contracts/state_key.gd")
var campaign_stage := ""
var snapshots: Array = []
var goal_records: Array = []
var boot_save_sha := ""
var loaded_progress := {}
var stage_complete := false
var cold_spawn := {}
var boot_store_error := ""
var boot_read_only := false

func run() -> void:
	create_timer(210).timeout.connect(func():printerr("MV30_QUALITY_TIMEOUT");quit(2))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--phase="):phase=arg.trim_prefix("--phase=")
		elif arg.begins_with("--campaign-stage="):campaign_stage=arg.trim_prefix("--campaign-stage=")
		elif arg.begins_with("--shell-save="):save_path=arg.trim_prefix("--shell-save=")
		elif arg.begins_with("--evidence-dir="):evidence=arg.trim_prefix("--evidence-dir=")
	check(DisplayServer.get_name()=="headless" and campaign_stage in ["fresh","continue","cold"],"explicit no-GUI campaign stage")
	check(save_path=="user://beta_sprint/spatial_formal/mv30_quality03.json" and not evidence.is_empty(),"isolated test-only save path")
	check(FileAccess.file_exists(save_path)==(campaign_stage!="fresh"),"actual prior save present only on cold stages")
	if not failures.is_empty():quit(1);return
	boot_save_sha=FileAccess.get_sha256(save_path) if FileAccess.file_exists(save_path) else ""
	for id in Factory.ids():expected.append("spatial_"+str(id))
	shell=load("res://game/shell/game_feel_shell.tscn").instantiate()
	shell.save_path=save_path
	root.add_child(shell)
	boot_store_error=shell.store.last_error
	boot_read_only=shell.store.read_only
	check(boot_store_error.is_empty() and not boot_read_only,"boot uses valid primary save without backup recovery/read-only fallback")
	shell.adapter.completed.connect(observe_completion)
	await process_frame
	loaded_progress=shell.progress.duplicate(true)
	check(shell.catalog.entries.size()==10,"real complete ten-entry catalog")
	if campaign_stage=="fresh":check(shell.progress.completed.is_empty(),"new profile has no completed levels")
	if campaign_stage=="fresh":await fresh_process()
	else:await continue_process()
	await finish()

func observe_completion() -> void:
	super.observe_completion()
	var record: Dictionary=completions[-1].duplicate(true)
	record.adapter=shell.adapter.kind
	record.save_sha256=FileAccess.get_sha256(save_path)
	if shell.adapter.kind=="p01":
		var actual=shell.adapter.level
		record.actual={"cell":str(actual.mover.cell),"world":actual.mover.world,"orientation":actual.mover.orientation.key(),"native_goal":actual.graph.complete}
	else:
		var runtime=shell.adapter.level.host.runtime
		record.actual=runtime.get_state()
		record.statekey=StateKey.build(runtime.get_level(),record.actual).key
	goal_records.append(record)

func checkpoint(index: int,label: String) -> void:
	await process_frame
	var disk: Dictionary=shell.store.load_save()
	check(shell.store.last_error.is_empty() and not shell.store.read_only,label+" primary load has no recovery warning")
	check(shell.progress.completed==expected.slice(0,index+1),label+" complete IDs earned exactly once")
	check(shell.progress.unlocked==expected.slice(0,mini(index+2,10)),label+" only actual next level unlocked")
	# SaveStore's public wire format is JSON: numbers decode as floats. Godot
	# Dictionary equality is stricter than numeric scalar equality. Compare the
	# JSON-normalized memory value, preserving every field and array order.
	var wire_progress: Dictionary=JSON.parse_string(JSON.stringify(shell.progress))
	var envelope: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(save_path))
	var primary_ok: bool=envelope.get("version")==Store.VERSION and envelope.get("payload") is String and envelope.get("checksum")==str(envelope.get("payload","")).sha256_text()
	var primary_progress: Dictionary=JSON.parse_string(envelope.payload) if primary_ok else {}
	check(primary_ok and primary_progress==wire_progress,label+" independent primary envelope/checksum/full payload validation")
	check(disk==wire_progress and not shell.dirty,label+" complete persisted wire value equals live Shell")
	check(shell.state==shell.State.LEVEL_COMPLETE and goal_records[-1].real_goal,label+" actual Goal drives completion screen")
	snapshots.append({"label":label,"level_index":index,"completed":disk.completed.duplicate(),"unlocked":disk.unlocked.duplicate(),"recent":disk.recent,"save_sha256":FileAccess.get_sha256(save_path),"actual_goal_record":goal_records[-1],"persisted_progress":disk,"normalized_live_progress":wire_progress,"primary_integrity":primary_ok,"primary_progress":primary_progress})

func fresh_process() -> void:
	check(shell.state==shell.State.MAIN_MENU and shell.view.buttons.continue.disabled,"new profile disables Continue")
	check(shell.progress.unlocked==[expected[0]] and shell.progress.completed.is_empty(),"fresh profile unlocks only first level")
	await action("select")
	for index in expected.size():check(shell.view.buttons["level:"+expected[index]].disabled==(index>0),"initial selection lock "+expected[index])
	shell.start_level(expected[5])
	check(shell.adapter.level==null,"locked spatial chapter cannot be entered")
	await action("main")
	await action("new")
	var recipes: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://tests/beta_sprint/shell_batch_02/delivered_routes.json"))
	for index in range(6):
		check(shell.current_id==expected[index],"sequential actual level "+str(index+1))
		if index<5:
			game=shell.adapter.level
			if index==0:await route_l01("normal")
			elif index==1:await route_l02("normal")
			elif index==2:await route_l03("alternate_views")
			else:await delivered_route(recipes.routes[expected[index]])
		else:
			check(shell.adapter.kind=="signal","natural L05 Next enters spatial adapter")
			await spatial_pause_reset()
			await spatial_route()
		await checkpoint(index,"earned_"+expected[index])
		if index<5:await action("next")
	check(goal_records.size()==6,"first process has exactly six real completions")
	shell.show_main_menu()
	check(shell._can_continue() and shell.progress.recent==expected[5],"midcampaign quit retains exact recent spatial level")
	stage_complete=failures.is_empty()

func continue_process() -> void:
	if campaign_stage=="cold":
		await super.continue_process()
		await checkpoint(9,"all_complete_cold_continue")
		stage_complete=failures.is_empty()
		return
	check(shell._can_continue() and shell.progress.completed==expected.slice(0,6) and shell.progress.unlocked==expected.slice(0,7),"independent cold boot restores earned six/next unlock")
	await action("continue")
	check(shell.current_id==expected[5] and shell.state==shell.State.PLAYING,"midcampaign Continue enters exact recent S01")
	var runtime=shell.adapter.level.host.runtime
	cold_spawn={"state":runtime.get_state(),"key":StateKey.build(runtime.get_level(),runtime.get_state()).key}
	check(not Goal.is_goal(runtime.get_level(),runtime.get_state()).is_goal,"cold Continue starts actual non-Goal spawn")
	for index in range(5,10):
		check(shell.current_id==expected[index],"cold sequence level "+expected[index])
		await spatial_route()
		await checkpoint(index,"cold_earned_"+expected[index])
		if index<9:await action("next")
	check(shell.view.buttons.next.disabled and goal_records.size()==5,"last level ends ten-level sequence with five actual cold-process completions")
	shell.show_main_menu()
	stage_complete=failures.is_empty()

func finish() -> void:
	var report={"phase":phase,"campaign_stage":campaign_stage,"stage_complete":stage_complete,"pid":OS.get_process_id(),"checks":checks,"failures":failures,"goal_records":goal_records,"snapshots":snapshots,"loaded_progress":loaded_progress,"progress":shell.progress,"boot_save_sha256":boot_save_sha,"final_save_sha256":FileAccess.get_sha256(save_path),"absolute_save_path":ProjectSettings.globalize_path(save_path),"user_data_dir":OS.get_user_data_dir(),"display":DisplayServer.get_name(),"engine":Engine.get_version_info(),"cold_spawn":cold_spawn,"boot_store_error":boot_store_error,"boot_read_only":boot_read_only,"doubles":[],"evidence_type":"HEADLESS_REAL_ROUTES_NATURAL_HOST_INTERNAL_INPUT_NO_OS_INPUT","human_acceptance":"NOT_RUN","save_fixture":"NONE_ACTUAL_EARNED_GOALS"}
	FileAccess.open(evidence.path_join("shell_"+phase+"_report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("MV30_QUALITY ",campaign_stage," checks=",checks," failures=",failures)
	game=null
	if failures.is_empty():shell.call_deferred("request_quit")
	else:
		shell.queue_free()
		await process_frame
		await delay(0.15)
		quit(1)
