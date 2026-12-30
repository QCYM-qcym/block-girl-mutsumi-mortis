extends "res://tests/beta_sprint/mv45_ui07/layout.gd"
## Run unchanged navigation, layout, loss-of-focus and fullscreen scenarios on this host.
func run() -> void:
	var sandbox := out.get_base_dir().path_join("profile/APPDATA")
	var scene := str(ProjectSettings.get_setting("application/run/main_scene"))
	check(OS.get_environment("MV62_PRIVATE")=="1" and stage=="lower"
		and out.begins_with("E:/godot/qa/mv62-ui07-") and OS.get_environment("APPDATA").replace("\\","/")==sandbox
		and OS.get_user_data_dir().replace("\\","/").begins_with(sandbox+"/"),"isolated profile")
	check(OS.get_cmdline_user_args()==PackedStringArray(["--shell-save="+SLOT]),"test slot")
	check(scene=="res://game/shell/game_feel_shell.tscn" and DisplayServer.get_name()=="Windows"
		and RenderingServer.get_current_rendering_method()=="forward_plus","formal graphical scene")
	if not failures.is_empty() or FileAccess.file_exists(SLOT):
		quit(2)
		return
	display = monitor()
	change_scene_to_file(scene)
	await scene_changed
	shell = current_scene
	view = shell.view
	host = shell.game_feel
	ui = host.ui
	check(shell.store.path==SLOT and not shell.store.read_only and shell.store.last_error.is_empty(),"fresh save")
	ui.settings_apply.connect(func(_values): applied+=1)
	ui.settings_cancel.connect(func(): cancelled+=1)
	await frames(9)
	var finished := await audit_layout()
	if finished: finished = await scenarios() # Inherited MV43 keyboard, mouse, wheel and fullscreen checks.
	check(monitor()==display,"screen metrics unchanged")
	check(findings.is_empty(),"unexpected MV42 issues "+str(findings))
	var report := {"stage":stage,"finished":finished,"checks":checks,"failures":failures,"pid":OS.get_process_id(),
		"engine":Engine.get_version_info(),"gpu":RenderingServer.get_video_adapter_name(),"screen":display,
		"measurements":measurements,"hits":hit_log,"shots":shots,"trace":trace,"samples":samples,"findings":findings,"observed":observed,"apply":applied,"cancel":cancelled,
		"save":ProjectSettings.globalize_path(SLOT),"end_sha":slot_sha(),"progress":shell.progress}
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("MV62 finished=",finished," checks=",checks," failures=",failures.size())
	shell.call_deferred("request_quit")
