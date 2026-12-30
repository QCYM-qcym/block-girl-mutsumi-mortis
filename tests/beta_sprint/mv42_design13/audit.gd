extends SceneTree
## Keyboard-only probes. No direct action requests, completion callbacks or state injection.
const Catalog = preload("res://game/shell/level_catalog.gd")
const Store = preload("res://game/shell/save_store.gd")
const SAVE := "user://mv42_design13/audit.json"
var out := OS.get_environment("MV42_DESIGN13")
var shell
var level
var hud
var rt
var tag := ""
var checks := 0
var failures: Array[String] = []
var rows: Array = []
var frames: Array = []
var levels := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append("%s #%d %s" % [tag, rows.size(), label])
		printerr("FAIL: ", failures.back())

func run() -> void:
	create_timer(450).timeout.connect(func(): printerr("KEY PROBE TIMEOUT"); quit(2))
	var profile := out.path_join("profile/APPDATA")
	if not out.begins_with("E:/godot/qa/mv42-design13-") or not OS.get_user_data_dir().replace("\\","/").begins_with(profile + "/"):
		printerr("Expected private user data directory")
		quit(2)
		return
	var catalog := Catalog.new()
	var store := Store.new(SAVE, catalog.first_id())
	var fixture := store.defaults()
	fixture.unlocked = catalog.entries.map(func(entry): return entry.id)
	if FileAccess.file_exists(SAVE) or FileAccess.file_exists(SAVE + ".bak") or catalog.entries.size() != 10 or not store.save(fixture):
		printerr("Expected clean test-only save for direct level selection")
		quit(2)
		return
	shell = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path = SAVE
	root.add_child(shell)
	await process_frame
	check(shell.progress.unlocked == fixture.unlocked and shell.progress.completed.is_empty(), "selection fixture loaded")
	check(root.size == Vector2i(1280,900), "formal window")
	for i in catalog.entries.size():
		tag = ("L0" if i < 5 else "S0") + str(i % 5 + 1)
		var entry: Dictionary = catalog.entries[i]
		print("PROBE ", tag, " ", entry.id)
		shell.start_level(entry.id)
		level = shell.adapter.level
		rt = level.host.runtime if i >= 5 else null
		hud = level.hud if rt else level.approved_hud
		await settle()
		levels += 1
		check(shell.current_id == entry.id and shell.state == shell.State.PLAYING, "catalog entry")
		await audit(i)
		print("RESULT ", tag, " checks=", checks, " failures=", failures.size(), " rows=", rows.size())
		shell.show_main_menu()
		level = null
		hud = null
		rt = null
		await process_frame
	var report := {"checks":checks,"failures":failures,"levels":levels,"rows":rows,"frames":frames,
		"pid":OS.get_process_id(),"engine":Engine.get_version_info(),"display":DisplayServer.get_name(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"renderer":RenderingServer.get_current_rendering_method(),
		"gpu":RenderingServer.get_video_adapter_name(),"profile":OS.get_user_data_dir(),
		"save":ProjectSettings.globalize_path(SAVE),"save_sha256":FileAccess.get_sha256(SAVE),
		"save_fixture":"test-only unlocked catalog, zero initial completions","human_qa":"NOT_RUN","doubles":[]}
	FileAccess.open(out.path_join("report.json"), FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	shell.call_deferred("request_quit")

func capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	var file := tag + "_" + label + ".png"
	var path := out.path_join(file)
	var image := root.get_texture().get_image()
	check(image != null and image.get_size() == root.size and image.save_png(path) == OK, "viewport " + file)
	frames.append({"file":file, "sha256":FileAccess.get_sha256(path), "row":rows.size()-1 ,
		"draw":Engine.get_frames_drawn()})

func settled() -> bool:
	if rt: return rt.is_idle() and level.host.presenter.snapshot().phase == "IDLE"
	return not level.view.busy and level.mover.phase == "idle" and (level.hints.text == "" or level.hints.alpha >= 0.99)

func settle() -> void:
	var until := Time.get_ticks_msec() + 12000
	await process_frame
	while not settled():
		if Time.get_ticks_msec() > until:
			check(false, "motion/hint completion timed out")
			return
		await process_frame
	await process_frame # allow HUD to consume the committed snapshot

func send_key(code: int) -> void:
	for pressed in [true,false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = pressed
		Input.parse_input_event(key)
		Input.flush_buffered_events()

func tap(code: int) -> void:
	send_key(code)
	await settle()

func configure(strength: int, keys: bool) -> void:
	var options: Dictionary = shell.game_feel.options.duplicate()
	options.hint_strength = strength
	options.input_hints = keys
	shell.game_feel._route_options(options)
	await settle()

func sample(stage: String, expected: bool) -> void:
	var options: Dictionary = shell.game_feel.options
	var strip = hud._strip
	var shown: bool = strip.is_visible_in_tree() and strip.modulate.a > 0 and not strip.text.is_empty()
	var footer: bool = hud.footer.is_visible_in_tree()
	var advertised: bool = footer and hud.footer.text.contains("H：")
	rows.append({"level":tag, "stage":stage, "strength":options.hint_strength,
		"keys":options.input_hints, "footer":footer, "advertised":advertised,
		"latched":level.host._hint_visible if rt else false, "shown":shown,
		"ms":Time.get_ticks_msec(), "cue_hash":strip.text.sha256_text()})
	check(shown == expected, stage + " cue")
	check(footer == options.input_hints, stage + " footer")
	check(advertised == (footer and rt != null and options.hint_strength > 0), stage + " H legend")
	if rt and options.hint_strength == 0:
		check(not level.host._hint_visible, stage + " no latent toggle")
	check(hud.objective_label.is_visible_in_tree() and not hud.objective_label.text.is_empty(), "objective")

func audit(index: int) -> void:
	for strength in 3:
		for keys in [true, false]:
			await configure(strength, keys)
			var automatic: bool = not rt and keys and strength > 0
			sample("before", automatic)
			await tap(KEY_H)
			var visible: bool = automatic or (rt != null and strength > 0)
			sample("press", visible)
			if keys and strength == 0:
				await capture("minimum")
				await configure(1, true)
				sample("raise", rt == null)
				await configure(0, true)
			if keys and strength > 0 and index in [0,5]:
				await create_timer(6.1).timeout
				sample("wait", visible)
				await capture("wait_" + str(strength))
			await tap(KEY_H)
			sample("second", automatic)
	await configure(1, true)
