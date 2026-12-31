extends "res://tests/beta_sprint/mv67_quality03/sample.gd"

func change(cancel):
	shell.pause_game()
	await wait_draw(5)
	var ui = shell.game_feel.ui
	var old = shell.game_feel.options.reduced_motion
	var hash_before = FileAccess.get_sha256(shell.save_path)
	shell.view.buttons.settings.pressed.emit()
	await wait_draw(8)
	assert(shell.settings_open and ui.settings_open)
	ui.buttons.reduced_motion.button_pressed = not old
	await wait_draw(5)
	assert(snap().reduced!=old and FileAccess.get_sha256(shell.save_path)==hash_before)
	if cancel: await send(KEY_ESCAPE)
	else: ui.buttons.apply.pressed.emit()
	await wait_draw(8)
	assert(not shell.settings_open and shell.state==shell.State.PAUSED)
	var expected = old if cancel else not old
	assert(snap().reduced==expected and shell.store.load_save().settings.game_feel.reduced_motion==expected)
	if cancel: assert(FileAccess.get_sha256(shell.save_path)==hash_before)
	shell.resume_game()
	await wait_draw(8)
	assert(shell.state==shell.State.PLAYING)
	var start = snap().sky
	await wait_draw(18)
	assert((snap().sky==start)==expected)
	print(tag," cancel=",cancel," reduced=",expected)

func run():
	assert(out.begins_with("E:/godot/qa/mv67-quality03-"))
	assert(OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/"))
	var catalog = Catalog.new()
	var save = "user://mv67_quality03/settings.json"
	var store = Store.new(save,catalog.first_id())
	var fixture = store.defaults()
	fixture.unlocked = catalog.entries.map(func(e): return e.id)
	fixture.settings.game_feel = {"version":1,"reduced_motion":reduced,"hint_strength":1,"contrast":false,"input_hints":true}
	var saved = store.save(fixture)
	assert(saved)
	shell = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path = save
	root.add_child(shell)
	await wait_draw(5)
	root.size = Vector2i(960,720)
	await wait_draw(10)
	for index in [3,9,7]:
		shell.start_level(catalog.entries[index].id)
		await wait_draw(70)
		level = shell.adapter.level
		spatial = index>=5
		tag = ("S" if spatial else "L")+"%02d"%(index%5+1)
		if index!=7:
			await change(true)
			await change(false)
			await change(false)
			await probe("restored")
			shell.show_main_menu()
			await wait_draw(8)
		else:
			var actions = Maps.witnesses(level.map_id).solution
			for i in 4:
				var result = level.host.runtime.request_action(actions[i])
				assert(result.status==0)
				await wait_draw(40)
			await probe("shift",actions[4],true)
			assert(shell.state==shell.State.LEVEL_COMPLETE)
	print("AUDIT_DONE")
	shell.call_deferred("request_quit")
