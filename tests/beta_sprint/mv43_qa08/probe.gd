extends "res://tests/beta_sprint/mv37_ui07/controls.gd"

const L02 := "mutsumi_l02"
const SIZES := [Vector2i(960,720),Vector2i(1280,720),Vector2i(1920,1080)]
var slot: String

func run() -> void:
	var name := "extra" if stage in ["rapid","audit"] else ("third" if stage in ["triple","reload"] else "main")
	slot = "user://beta_sprint/mv43_qa08/"+name+".json"
	var scene := str(ProjectSettings.get_setting("application/run/main_scene"))
	check(out.begins_with("E:/godot/qa/mv43-qa08-") and stage in ["earn","safe","cold","rapid","audit","triple","reload"],"stage")
	check(OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/"),"profile")
	check(OS.get_cmdline_user_args()==PackedStringArray(["--shell-save="+slot]),"slot")
	check(FileAccess.file_exists(slot)==(stage not in ["earn","rapid","triple"]),"isolated sequence")
	check(scene=="res://game/shell/game_feel_shell.tscn","scene")
	if not failures.is_empty():
		quit(2)
		return
	var before := digest()
	change_scene_to_file(scene)
	await scene_changed
	shell = current_scene
	view = shell.view
	host = shell.game_feel
	ui = host.ui
	view.action_requested.connect(func(action,id): actions.append(action+":"+id))
	shell.adapter.completed.connect(func(): goal_ids.append(shell.current_id))
	root.size = SIZES[0]
	await frames(10)
	var loaded: Dictionary = shell.progress.duplicate(true)
	check(shell.save_path==slot and shell.store.path==slot,"dedicated slot")
	focus("new")
	section = stage
	if stage in ["earn","rapid","triple"]:
		await earn()
	if stage=="safe":
		check(earned(),"cold earned")
		await click(view.buttons.continue)
		check(view.screen=="playing" and shell.current_id==L02,"continue L02")
		await press(KEY_ESCAPE)
		await click(view.buttons.select)
		focus("level:"+L02)
		await shot("select")
		await press(KEY_ESCAPE)
		for size in SIZES:
			if not earned() or view.screen!="main": break
			root.size = size
			await frames(6)
			section = str(size.x)
			check(root.size==size,"size")
			await safeguards()
		if earned() and view.screen=="main":
			section = "deliberate"
			var settings: Dictionary = shell.progress.settings.duplicate(true)
			await press(KEY_ENTER)
			focus("cancel_new")
			await press(KEY_TAB)
			focus("confirm_new")
			await shot("explicit")
			await press(KEY_ENTER)
			check(view.screen=="playing" and shell.current_id==L01 and reset_ok(),"explicit reset")
			check(shell.progress.settings==settings and shell.store.load_save().settings==settings,"settings retained")
			await shot("restarted")
	elif stage in ["rapid","triple"] and earned():
		await double_at_overlap(stage=="triple")
	elif stage=="cold":
		check(reset_ok(),"cold reset persisted")
		await click(view.buttons.select)
		check(view.buttons["level:"+L02].disabled,"locked again")
		await shot("locked")
	elif stage in ["audit","reload"]:
		await shot(stage+"_cold")
		check(earned(),"cold earned progress survives "+stage)
	var report := {"checks":checks,"failures":failures,"shots":shots,"trace":trace,"stage":stage,"actions":actions,
		"loaded":loaded,"progress":shell.progress,"disk":shell.store.load_save(),"goals":goal_ids,"observed":observed,
		"before":before,"after":digest(),"engine":Engine.get_version_info()}
	var file := FileAccess.open(out.path_join("report.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t"))
	file.close()
	game = null
	shell.call_deferred("request_quit")

func digest() -> String:
	return FileAccess.get_sha256(slot) if FileAccess.file_exists(slot) else ""

func earned() -> bool:
	return shell.progress.completed==[L01] and shell.progress.unlocked==[L01,L02] and shell.progress.recent==L02

func reset_ok() -> bool:
	return shell.progress.completed.is_empty() and shell.progress.unlocked==[L01] and shell.progress.recent==L01 and shell.progress.settings.master<1.0

func earn() -> void:
	await click(view.buttons.settings)
	focus("master")
	await press(KEY_LEFT)
	await click(ui.buttons.apply)
	check(shell.progress.settings.master<1.0,"changed volume")
	await click(view.buttons.new)
	game = shell.adapter.level
	await route_l01("normal")
	await frames()
	check(view.screen=="complete" and goal_ids==[L01],"earned Goal")
	await shot("complete")
	game = null
	await click(view.buttons.next)
	await press(KEY_ESCAPE)
	await click(view.buttons.main)
	check(earned(),"L02 recent")
	await shot("earned")

func safeguards() -> void:
	focus("new")
	await press(KEY_DOWN)
	focus("continue")
	await press(KEY_DOWN)
	focus("select")
	await press(KEY_UP)
	await press(KEY_UP)
	focus("new")
	var initial := digest()
	var count := actions.size()
	await key(KEY_ENTER,true)
	await frames(24)
	for i in 30:
		var event := InputEventKey.new()
		event.keycode = KEY_ENTER
		event.physical_keycode = KEY_ENTER
		event.pressed = true
		event.echo = true
		Input.parse_input_event(event)
		await frames(2)
	mark("30 echoes held")
	await key(KEY_ENTER,false)
	await frames(5)
	check(actions.slice(count)==["new:"] and digest()==initial,"hold")
	if view.screen!="confirm_new": return
	focus("cancel_new")
	await shot(section+"_hold")
	await press(KEY_TAB)
	focus("confirm_new")
	await shot(section+"_confirm")
	await press(KEY_ESCAPE)
	focus("new")
	await press(KEY_ENTER)
	await press(KEY_ENTER)
	focus("new")
	await click(view.buttons.new)
	await click(view.buttons.cancel_new)
	focus("new")
	check(earned() and digest()==initial and "confirm_new:" not in actions,"Esc, Enter twice and click cancel")
	await double_at_overlap(true)
	if view.screen=="confirm_new": await press(KEY_ESCAPE)
	check(earned() and digest()==initial and view.screen=="main","back")

func double_at_overlap(flag: bool) -> void:
	var initial := digest()
	var source: Rect2 = view.buttons.new.get_global_rect()
	await press(KEY_ENTER)
	var target: Rect2 = view.buttons.confirm_new.get_global_rect()
	check(not source.intersects(target), "destructive confirmation separated from Start "+section)
	await press(KEY_ESCAPE)
	var point := source.intersection(target).get_center() if source.intersects(target) else source.get_center()
	await motion(point)
	var count := actions.size()
	var start := Time.get_ticks_msec()
	await left(point,true)
	await left(point,false)
	await frames(6)
	var elapsed := Time.get_ticks_msec()-start
	await left(point,true,flag)
	await left(point,false)
	var third := 0
	if stage=="triple":
		await frames(6)
		check(earned() and digest()==initial and view.screen=="confirm_new","double alone protected")
		third = Time.get_ticks_msec()-start
		await left(point,true)
		await left(point,false)
	await frames(5)
	observed[section] = {"source":str(source),"target":str(target),"point":str(point),"elapsed":elapsed,"third_ms":third,
		"double":flag,"actions":actions.slice(count),"before":initial,"after":digest(),"screen":view.screen}
	await shot(section+"_pair")
	check(digest()==initial and earned() and "confirm_new:" not in actions,"same position pair safe "+section)
