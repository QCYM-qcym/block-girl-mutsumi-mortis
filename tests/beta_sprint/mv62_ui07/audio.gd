extends "res://tests/beta_sprint/mv41_ui07/focus.gd"
## Exercise the same production controls with MV62's private output and bus checks.
func run() -> void:
	var scene := str(ProjectSettings.get_setting("application/run/main_scene"))
	check(out.begins_with("E:/godot/qa/mv62-ui07-") and stage in ["focus","cold"],"private run")
	check(OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/"),"isolated profile")
	if not failures.is_empty():
		quit(2)
		return
	check(OS.get_cmdline_user_args()==PackedStringArray(["--shell-save="+SLOT]) and FileAccess.file_exists(SLOT)==(stage=="cold"),"private slot")
	check(scene=="res://game/shell/game_feel_shell.tscn" and DisplayServer.get_name()=="Windows"
		and RenderingServer.get_current_rendering_method()=="forward_plus","formal graphical scene")
	if not failures.is_empty():
		quit(2)
		return
	var boot := FileAccess.get_sha256(SLOT) if stage=="cold" else ""
	change_scene_to_file(scene)
	await scene_changed
	shell = current_scene
	view = shell.view
	host = shell.game_feel
	ui = host.ui
	var loaded: Dictionary = shell.progress.duplicate(true)
	check(shell.store.path==SLOT and not shell.store.read_only and shell.store.last_error.is_empty(),"primary settings")
	await frames(8)
	var finished := await inspect() if stage=="focus" else await cold()
	verify_buses(shell.progress.settings,"durable values")
	var info := {"stage":stage,"checks":checks,"failures":failures,"finished":finished,"pid":OS.get_process_id(),
		"shots":shots,"trace":trace,"measurements":measurements,"save":ProjectSettings.globalize_path(SLOT),
		"boot_sha":boot,"end_sha":FileAccess.get_sha256(SLOT) if FileAccess.file_exists(SLOT) else "",
		"loaded":loaded,"progress":shell.progress,"engine":Engine.get_version_info(),"gpu":RenderingServer.get_video_adapter_name()}
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(info,"\t"))
	print("MV62 ",stage," checks=",checks," failures=",failures.size()," finished=",finished)
	shell.call_deferred("request_quit")


func verify_buses(values: Dictionary, label: String) -> void:
	var audio = host.audio
	for key in audio.SETTING_BUSES:
		var bus: String = audio.SETTING_BUSES[key]
		var index := AudioServer.get_bus_index(bus)
		var v: float = values[key]
		check(index>=0 and is_equal_approx(AudioServer.get_bus_volume_db(index),
			linear_to_db(maxf(v,0.0001))+audio.BASE_DB[bus]),label+" gain "+bus)
		check(AudioServer.is_bus_mute(index)==(v<=0 or (key=="master" and values.muted)),label+" mute "+bus)

func inspect_field(key: String, label: String) -> void:
	await super.inspect_field(key,label)
	verify_buses(shell.preview_settings,label)
