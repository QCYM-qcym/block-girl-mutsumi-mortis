# Adapted from mv47_quality03 with a settled-frame check.
extends "res://tests/beta_sprint/spatial_formal/shell_lifecycle.gd"

var rows := []
var frames := []
var trial := 0
var cold := false

func run() -> void:
	evidence = OS.get_environment("MV62_QUALITY03")
	cold = OS.get_environment("MV62_COLD") == "yes"
	save_path = "user://mv62_inter001/slot.json"
	if not evidence.begins_with("E:/godot/qa/mv62-inter001-") or not OS.get_user_data_dir().replace("\\","/").begins_with(evidence + "/profile/APPDATA/"):
		quit(2)
		return
	for id in Factory.ids(): expected.append("spatial_" + str(id))
	check(FileAccess.file_exists(save_path) == cold, "isolated profile generation")
	shell = load("res://game/shell/game_feel_shell.tscn").instantiate()
	shell.save_path = save_path
	root.add_child(shell)
	shell.adapter.completed.connect(observe_completion)
	await process_frame
	if cold:
		check(shell.store.last_error.is_empty() and not shell.store.read_only,"primary accepted")
		check(shell.progress.completed == expected and shell.progress.unlocked == expected,"ten unique persisted IDs")
		check(shell.progress.recent == expected[8] and not shell.view.buttons.continue.disabled,"replay recent")
		check(FileAccess.get_sha256(save_path) == OS.get_environment("MV62_HANDOFF"),"same primary before Continue")
		await action("continue")
		check(shell.current_id == expected[8] and shell.state == shell.State.PLAYING,"cold continue S04")
	else:
		await fresh_process()
		check(completions.size() == 11,"all first clears plus S01 replay")
		await action("continue")
		await spatial_route()
		await action("select")
		await action("level:" + expected[8])
		await spatial_route()
		check(completions.size() == 13 and rows.size() == 12,"four failures recovered without duplicate completions")
	var report := {"checks":checks,"failures":failures,"rows":rows,"frames":frames,"goals":completions,
		"pid":OS.get_process_id(),"save":ProjectSettings.globalize_path(save_path),"progress":shell.progress,
		"save_sha256":FileAccess.get_sha256(save_path),"display":DisplayServer.get_name(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"renderer":RenderingServer.get_current_rendering_method()}
	FileAccess.open(evidence.path_join("cold.json" if cold else "report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	game = null
	shell.call_deferred("request_quit")

func action(id: String) -> void:
	print("MV62 action ", shell.current_id, " -> ", id, " frame=", Engine.get_process_frames())
	await super.action(id)
	print("MV62 returned ", shell.current_id, " frame=", Engine.get_process_frames())

func menu_capacity() -> void:
	# Keep final completion state until the inherited route returns to main.
	await process_frame

func barrier(suffix: String) -> void:
	var name := evidence.path_join(str(trial) + suffix)
	FileAccess.open(name,FileAccess.WRITE).store_string(ProjectSettings.globalize_path(save_path))
	var limit := Time.get_ticks_msec() + 10000
	while not FileAccess.file_exists(name + ".ack"):
		if Time.get_ticks_msec() > limit:
			printerr("FAIL: lock handshake timeout")
			quit(2)
			return
		await process_frame

func spatial_route() -> void:
	var index := expected.find(shell.current_id)
	if index < 8:
		await super.spatial_route()
		return
	trial += 1
	var prior: Dictionary = shell.store.load_save()
	var digest := FileAccess.get_sha256(save_path)
	check(prior.completed == expected.slice(0,index if trial < 3 else 10),"earned baseline")
	check(prior.unlocked == expected.slice(0,9 if trial == 1 else 10),"pre-goal unlocks")
	await barrier(".lock")
	await super.spatial_route()
	check(completions.back().real_goal and completions.back().id == expected[index],"native Goal")
	var completed := expected.slice(0,9 if trial == 1 else 10)
	check(shell.progress.completed == completed and shell.progress.unlocked == expected,"memory once")
	await inspect_result("failed",index,prior,digest)
	if index == 8:
		await action("next")
		check(shell.state == shell.State.LEVEL_COMPLETE and shell.current_id == expected[index],"failed save blocks Next entry")
	await retry()
	await inspect_result("blocked",index,prior,digest)
	await barrier(".release")
	await retry()
	await inspect_result("saved",index,prior,digest)

func retry() -> void:
	if not shell.view.buttons.has("retry_save"):
		check(false,"missing retry")
		return
	var button = shell.view.buttons.retry_save
	button.grab_focus()
	await process_frame
	check(button.has_focus() and not button.disabled,"retry keyboard focus")
	await key(KEY_ENTER,true)
	await key(KEY_ENTER,false)

func inspect_result(stage: String,index: int,prior: Dictionary,digest: String) -> void:
	for i in 36: await process_frame
	var view = shell.view
	var saved := stage == "saved"
	var text: String = view._subtitle.text
	var status: String = view.status.text
	var label := str(trial) + "_" + stage
	var disk = Store.new(save_path,expected[0])
	var data: Dictionary = disk.load_save()
	var hash := FileAccess.get_sha256(save_path)
	check(shell.state == shell.State.LEVEL_COMPLETE and view.screen == "complete",label+" settlement")
	check(shell.dirty != saved and view.buttons.has("retry_save") != saved,label+" dirty/retry")
	check(("进度已保存" in text) == saved and ("重试保存" in text) != saved,label+" subtitle")
	check(status.is_empty() if saved else "存档替换失败" in status,label+" status")
	check(("10 / 10" in text) == (trial > 1) and ("首次" not in text),label+" counts")
	check((view.heading.text == "旅程完成") == (index == 9),label+" final heading")
	check(is_instance_valid(view._journey_seal) == (index == 9 and saved),label+" seal only for saved finale")
	check(view.buttons.next.visible == (index == 8) and view.buttons.next.disabled == (index == 9),label+" Next availability")
	if trial == 4: check(view.buttons.next.display_text == "重玩下一关",label+" next replay")
	check(disk.last_error.is_empty() and not disk.read_only,label+" valid primary")
	var live: Dictionary = JSON.parse_string(JSON.stringify(shell.progress))
	check(data == (live if saved else prior),label+" persisted progress")
	check(hash == digest if not saved else not hash.is_empty(),label+" primary digest")
	check(FileAccess.get_sha256(save_path+".bak") == digest,label+" backup matches prior")
	check(live.completed == expected.slice(0,9 if trial == 1 else 10) and live.unlocked == expected,label+" memory IDs")
	if index == 9 and saved:
		check(not view._journey_seal.is_processing() and view._journey_seal._progress == 1.0, label+" stable seal")
	var file := label + ".png"
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(evidence.path_join(file)) == OK,label+" screenshot")
	frames.append({"file":file,"sha256":FileAccess.get_sha256(evidence.path_join(file))})
	rows.append({"trial":trial,"stage":stage,"title":view.heading.text,"subtitle":text,"status":status,
		"dirty":shell.dirty,"retry":view.buttons.has("retry_save"),"next":view.buttons.next.display_text,
		"next_visible":view.buttons.next.visible,"prior":prior,"live":live,"disk":data,"primary":hash,"before":digest})
	print("MV62 ",label," ",text.replace("\n"," / ")," ",status)
