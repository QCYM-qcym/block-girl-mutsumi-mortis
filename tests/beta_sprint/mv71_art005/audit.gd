extends "res://tests/beta_sprint/mv33_rt01/keys.gd"
const MODULE = "res://game/levels/mutsumi/batch_01/levels_3d/actor_highlights.gd"
var grade
func run() -> void:
	create_timer(220).timeout.connect(func(): printerr("KEY PROBE TIMEOUT"); quit(2))
	var profile := out.get_base_dir().path_join("profile/APPDATA")
	if not out.begins_with("E:/godot/qa/mv71-art005-") or not OS.get_user_data_dir().replace("\\","/").begins_with(profile + "/"):
		printerr("Expected private user data directory")
		quit(2)
		return
	var catalog := Catalog.new()
	var path = SAVE+out.get_file()
	var store := Store.new(path, catalog.first_id())
	var fixture := store.defaults()
	fixture.unlocked = catalog.entries.map(func(entry): return entry.id)
	if FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak") or catalog.entries.size() != 10 or not store.save(fixture):
		printerr("Expected clean test-only save for direct level selection")
		quit(2)
		return
	shell = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path = path
	root.add_child(shell)
	await process_frame
	check(shell.progress.unlocked == fixture.unlocked and shell.progress.completed.is_empty(), "selection fixture loaded")
	check(root.size == Vector2i(1280,900), "formal window")
	for i in range(5):
		tag = ("L0" if i < 5 else "S0") + str(i % 5 + 1)
		var entry: Dictionary = catalog.entries[i]
		print("PROBE ", tag, " ", entry.id)
		shell.start_level(entry.id)
		level = shell.adapter.level
		hud = level.approved_hud
		await settle()
		initial = state()
		var p = level.presenter
		var original := []
		for row in p.materials: original.append([row.original,row.shader,row.fade])
		if ResourceLoader.exists(MODULE):
			grade = load(MODULE).new()
			level.add_child(grade)
			grade.bind(level)
			grade.bind(level)
			var gl := RenderingServer.get_current_rendering_method()=="gl_compatibility"
			check(grade._saved.is_empty()!=gl,"renderer scope")
			for n in p.materials.size():
				var row = p.materials[n]
				var changed: bool = gl and row.slot=="character"
				check((row.shader!=original[n][1])==changed and row.fade==original[n][2],"shift scope")
				check((row.original!=original[n][0])==changed,"stable scope")
		check(p.key_light.shadow_enabled,"existing light")
		root.size=Vector2i(960,720)
		for f in 5: await process_frame
		await snap("start")
		if i==0:
			root.size=Vector2i(1920,1080)
			for f in 4: await process_frame
			await snap("large")
			root.size=Vector2i(1280,900)
			for f in 4: await process_frame
			for q in 4:
				await snap("angle"+str(q))
				await tap(KEY_E)
		var prefix: Array = [[KEY_W,KEY_W,KEY_W],[KEY_W,KEY_W],[KEY_D,KEY_D,KEY_D],[KEY_W,KEY_A],[KEY_W,KEY_W]][i]
		for n in prefix.size():
			if n==0:
				send_key(prefix[n])
				await process_frame
				var sampled := false
				for f in 40:
					await process_frame
					if level.mover.moving and level.mover.fraction>=0.38:
						await snap("roll")
						sampled=true
						break
				check(sampled,"mid roll")
				await settle()
				await snap("land")
			else:
				await classic(prefix[n])
		await snap("cue")
		if i!=2:
			send_key(KEY_SPACE)
			for f in 7:
				await process_frame
				if i==0 and f==1: await snap("early")
			check(p.shift_active,"shift")
			await snap("shift")
			for f in 50:
				await process_frame
				if i==0 and f in [5,10,16]: await snap("transition"+str(f))
				if not p.shift_active and level.mover.phase=="idle": break
			check(level.mover.world==1,"inner")
			await snap("inner")
			if i==0:
				for key in [KEY_W,KEY_W,KEY_D,KEY_D,KEY_D,KEY_E,KEY_W,KEY_W,KEY_W,KEY_SPACE,KEY_W]:
					await tap(key)
				send_key(KEY_W)
				for f in 90: await process_frame
				check(shell.state==shell.State.LEVEL_COMPLETE,"finished")
				shell.reset_current()
				for f in 40: await process_frame
				check(state()==initial and shell.state==shell.State.PLAYING,"replayed")
				await snap("replay")
		else:
			await tap(KEY_E)
			check(state().link,"connected")
			await tap(KEY_W)
			await snap("cross")
		await tap(KEY_R)
		check(state()==initial,"reset")
		await snap("reset")
		if is_instance_valid(grade): grade.free()
		await process_frame
		for n in p.materials.size():
			var row = p.materials[n]
			check([row.original,row.shader,row.fade]==original[n],"restore")
		shell.show_main_menu()
		root.size=Vector2i(1280,900)
		for f in 5: await process_frame
	for index in [5,9]:
		shell.start_level(catalog.entries[index].id)
		level=shell.adapter.level
		if ResourceLoader.exists(MODULE):
			grade=load(MODULE).new()
			level.add_child(grade)
			grade.bind(level)
			check(grade._saved.is_empty(),"spatial unchanged")
		for f in 15: await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(out.path_join("S0"+str(index-4)+".png"))==OK,"control")
		shell.show_main_menu()
		for f in 5: await process_frame
	print("AUDIT_DONE ",checks," ",failures)
	quit(0 if failures.is_empty() else 1)

func snap(label):
	await RenderingServer.frame_post_draw
	var p=level.presenter
	var name=tag+"_"+label
	var image=root.get_texture().get_image()
	var foot=p.camera.unproject_position(p.actor.global_position-Vector3.UP*0.5)
	check(image.save_png(out.path_join(name+".png"))==OK,"shot")
	print("POSE ",JSON.stringify([name,state(),str(p.actor.transform),[foot.x,foot.y],p.shift_active,p.transition_progress]))
