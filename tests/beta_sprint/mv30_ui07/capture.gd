extends SceneTree
const View = preload("res://game/shell/visual_02/menu_view.gd")
const Catalog = preload("res://game/shell/level_catalog.gd")
var evidence := ""
var view
var checks := 0
var failures: Array[String] = []
var captures: Array[Dictionary] = []
var data: Dictionary

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--evidence="): evidence = arg.trim_prefix("--evidence=")
	call_deferred("run")

func isolate_window() -> void:
	# Engine startup applies Window flags after SceneTree._initialize().
	# Launch minimized, then set isolation on the actual initialized Window.
	root.unfocusable = true
	root.gui_disable_input = true
	root.position = Vector2i(30000,30000)
	root.mode = Window.MODE_WINDOWED
	root.position = Vector2i(30000,30000)

func isolation_checks() -> void:
	check(root.unfocusable,"owned Window remains nonfocusable")
	check(root.gui_disable_input,"external GUI input remains disabled")
	check(root.position.x >= 29000 and root.position.y >= 29000,"owned Window remains offscreen")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ",message)

func settle() -> void:
	for frame in 10: await process_frame

func save_capture(name: String) -> void:
	isolation_checks()
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	check(not picture.is_empty(),"actual rendered viewport: "+name)
	var path := evidence.path_join(name+".png")
	check(picture.save_png(path) == OK,"PNG written: "+name)
	captures.append({"path":name+".png","sha256":FileAccess.get_sha256(path),"area":root.size,"screen":view.screen,"world":view._world_layer,"position":root.position,"unfocusable":root.unfocusable,"gui_input_disabled":root.gui_disable_input})

func geometry_checks(label: String) -> void:
	var viewport := Rect2(Vector2.ZERO,Vector2(root.size))
	if view._select_scroll.visible:
		check(viewport.encloses(view._select_scroll.get_global_rect()),"scroll viewport inside Window: "+label)
		check(view._select_scroll.get_global_rect().end.y <= view._toolbar.position.y,"scroll and persistent toolbar do not overlap: "+label)
	else:
		check(view.body.get_global_rect().position.y >= view._subtitle.position.y+view._text_height(view._subtitle,view._subtitle.size.x),"main text and actions do not overlap: "+label)
	for row in view._rows:
		var item: Control = row.node
		check(item.size.x <= view.panel_rect.size.x-47,"row fits panel width: "+label)
		if item is Button:
			var font: Font = item._detail.get_theme_font("font")
			var size: int = item._detail.get_theme_font_size("font_size")
			if not item.detail.is_empty():
				check(font.get_string_size(item.detail,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x <= item._detail.size.x+1,"detail text fits: "+label+" / "+item.detail)
				check(font.get_height(size) <= item._detail.size.y+1,"detail line height fits: "+label)
			check(item._title.get_theme_font("font").get_string_size(item.display_text,HORIZONTAL_ALIGNMENT_LEFT,-1,item._title.get_theme_font_size("font_size")).x <= item._title.size.x+1,"title fits: "+label+" / "+item.display_text)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(evidence)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	isolate_window()
	isolation_checks()
	if not failures.is_empty(): quit(1); return
	check(DisplayServer.get_name() != "headless","actual renderer, not dummy headless capture")
	var entries: Array = []; var unlocked: Array = []; var completed: Array = []
	var catalog = Catalog.new()
	for entry in catalog.entries:
		var copy: Dictionary = entry.duplicate(true); copy.available = catalog.is_available(entry.id); entries.append(copy)
	for index in 7: unlocked.append(entries[index].id)
	for index in 6: completed.append(entries[index].id)
	data = {"entries":entries,"unlocked":unlocked,"completed":completed,"recent":entries[6].id,"can_continue":true,"writable":true}
	view = View.new(); root.add_child(view); await settle()
	view.set_accessibility({"reduced_motion":true})
	for area in [Vector2i(1920,1080),Vector2i(1280,720),Vector2i(960,720)]:
		root.size = area; isolate_window(); await settle()
		for world in [0,1]:
			view.set_world_layer(world)
			var prefix := "%dx%d_w%d_" % [area.x,area.y,world]
			view.show_screen("main",data); await settle()
			geometry_checks(prefix+"main")
			await save_capture(prefix+"main")
			view.show_screen("select",data); await settle()
			geometry_checks(prefix+"select_recent")
			await save_capture(prefix+"select_recent")
			view._select_scroll.scroll_vertical = 0; await settle()
			await save_capture(prefix+"select_top")
			var final: Dictionary = data.duplicate(true)
			final.current_id = entries[9].id; final.has_next = false; final.saved = false; final.title = entries[9].title
			view.show_screen("complete",final); await settle()
			geometry_checks(prefix+"complete_unsaved")
			await save_capture(prefix+"complete_unsaved")
			var transition: Dictionary = data.duplicate(true)
			transition.current_id = entries[4].id; transition.has_next = true; transition.saved = true; transition.title = entries[4].title
			view.show_screen("complete",transition); await settle()
			geometry_checks(prefix+"chapter_transition")
			await save_capture(prefix+"chapter_transition")
			view.show_screen("playing"); await settle()
			check(view.pause_button._title.get_theme_color("font_color").get_luminance() > 0.6,"pause light text at each size/world")
			await save_capture(prefix+"pause")
	# Reproduce the00-owned floating shortcut location over the character's dark
	# clothing. This opt-in style fixture documents the single Host wiring call.
	root.size = Vector2i(960,720); isolate_window(); view.set_world_layer(0)
	view.show_screen("main",data); await settle()
	var floating = load("res://game/shell/visual_02/menu_row.gd").new()
	floating.display_text = "错视实验"
	var row_colors: Dictionary = view.Palette.colors(0)
	row_colors.ink = view.Tokens.COLORS.ink
	row_colors.secondary = view.Tokens.COLORS.secondary
	floating.set_palette(row_colors)
	view.root.add_child(floating)
	floating.position = Vector2(716,640); floating.size = Vector2(220,56); floating.configure(0.5)
	await settle(); await save_capture("960x720_floating_before")
	floating.set_floating_surface(true)
	await settle(); await save_capture("960x720_floating_after")
	check(floating._title.get_theme_color("font_color").get_luminance() > 0.6,"floating shortcut light label survives Host surface palette")
	floating.queue_free()
	view.queue_free(); await settle()
	isolation_checks()
	var report := {"engine":Engine.get_version_info(),"display":DisplayServer.get_name(),"renderer":RenderingServer.get_rendering_device().get_device_name() if RenderingServer.get_rendering_device() else "OpenGL","checks":checks,"failures":failures,"captures":captures,"pid":OS.get_process_id(),"external_input":"DISABLED" if root.gui_disable_input else "ISOLATION_FAILED","position":root.position,"unfocusable":root.unfocusable,"human_qa":"NOT_RUN"}
	var file := FileAccess.open(evidence.path_join("report.json"),FileAccess.WRITE); file.store_string(JSON.stringify(report,"\t")); file.close()
	print("MV30_UI07_RENDER checks=",checks," failures=",failures.size())
	quit(0 if failures.is_empty() else 1)
