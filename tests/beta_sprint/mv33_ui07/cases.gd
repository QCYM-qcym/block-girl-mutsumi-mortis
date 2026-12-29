extends "res://tests/beta_sprint/mv30_ui07/test_menu.gd"
## Presentation-only boundary cases. Never modifies a save or simulates a Goal.

func run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(900,700)
	var catalog = Catalog.new()
	for entry in catalog.entries:
		var row: Dictionary = entry.duplicate(true)
		row.available = catalog.is_available(row.id)
		entries.append(row)
	var ids := entries.map(func(e): return e.id)
	view = View.new()
	root.add_child(view)
	view.action_requested.connect(func(action: String,id: String): events.append({"action":action,"id":id}))
	await settle()
	var last := {"entries":entries,"current_id":ids.back(),"title":entries.back().title,
		"unlocked":ids,"completed":ids,"has_next":false,"saved":true,"recent":ids.back()}
	for incomplete in [[],[ids.back()],ids.slice(1)+[ids.back(),"retired"]]:
		var data := last.duplicate(true)
		data.completed = incomplete
		await incomplete_case(data)
	var subset := last.duplicate(true)
	subset.entries = [entries.back()]
	await incomplete_case(subset)
	subset = last.duplicate(true)
	subset.entries[0] = subset.entries[1]
	await incomplete_case(subset)
	await incomplete_case({"is_final_level":true,"saved":true,"has_next":false})
	var blocked := last.duplicate(true)
	blocked.current_id = ids[3]
	blocked.completed = ids.slice(0,4)
	await incomplete_case(blocked)
	var final := last.duplicate(true)
	final.completed.append("retired")
	final.completed.append(ids[0])
	final.saved = false
	view.show_screen("complete",final)
	await settle()
	check(view.heading.text == "旅程完成" and "10 / 10" in view._subtitle.text,"ten real IDs only")
	var chapters := 0
	for row in view.body.get_children():
		if row.get_meta("chapter_header",false):
			chapters += 1
			check(row.completed == 5 and row.total == 5,"chapter has five actual completions")
			check(not row._title.get_global_rect().intersects(row._count.get_global_rect()),"title and count have separate space")
	check(chapters == 2,"two chapter summaries on the final screen")
	check("未" in view._subtitle.text and view.buttons.has("retry_save"),"unsaved warning and retry retained")
	check(not view.buttons.next.visible and view.buttons.next.disabled,"no terminal placeholder")
	check(view.buttons.select.has_focus(),"catalog is the primary action")
	check(view.focus_order.size() == 4,"four actual choices including retry")
	for row in view.focus_order:
		check(view._select_scroll.get_global_rect().grow(1).encloses(row.get_global_rect()),"all actions fit at minimum size")
	await key(KEY_UP)
	check(view.buttons.retry_save.has_focus(),"first Up reaches save retry")
	await key(KEY_ENTER)
	check(events == [{"action":"retry_save","id":""}],"Enter requests real retry action")
	view.show_screen("complete",last)
	await settle()
	check(view.focus_order.size() == 3 and not view.buttons.has("retry_save"),"retry removed after saved refresh")
	check(not "首次" in view.heading.text+view._subtitle.text,"refresh does not announce first clear")
	await key(KEY_DOWN)
	await key(KEY_ENTER)
	check(events.back() == {"action":"reset","id":""},"keyboard replay retains reset action")
	var replay := last.duplicate(true)
	replay.current_id = ids[1]
	replay.title = entries[1].title
	replay.has_next = true
	view.show_screen("complete",replay)
	await settle()
	check(view.heading.text == "关卡完成" and "10 / 10" in view._subtitle.text,"older replay keeps completion status without finale")
	check(view.buttons.next.visible and view.buttons.next.has_focus() and entries[2].title in view.buttons.next.detail,
		"registered successor remains available on replay")
	check("重玩" in view.buttons.next.display_text,"already completed successor is described as replay")
	replay.completed = ids.slice(0,2)
	view.show_screen("complete",replay)
	await settle()
	check(not "重玩" in view.buttons.next.display_text and not "10 / 10" in view._subtitle.text,
		"unplayed successor keeps normal next action")
	view.show_screen("select",last)
	await settle()
	check("全部章节" in view._subtitle.text and "重玩" in view._subtitle.text,"completed catalog invites replay")
	for size in [Vector2i(900,700),Vector2i(960,720),Vector2i(1280,720),Vector2i(1920,1080)]:
		root.size = size
		await settle()
		view.show_screen("select",last)
		await settle()
		var clip: Rect2 = view._select_scroll.get_global_rect()
		for row in view.body.get_children():
			if not row is Button: continue
			var title: Rect2 = row._title.get_global_rect()
			check(not title.intersects(clip) or clip.grow(1).encloses(title),"complete title %s in %s at %s" % [title,clip,size])
		check(view.buttons["level:"+ids.back()].has_focus() and clip.grow(1).encloses(view.buttons["level:"+ids.back()].get_global_rect()),
			"last level remains focused and fully visible")
	for size in [Vector2i(900,700),Vector2i(960,720),Vector2i(1920,1080)]:
		root.size = size
		await settle()
		check(view._select_scroll.get_global_rect().grow(1).encloses(view.buttons["level:"+ids.back()].get_global_rect()),
			"live resize keeps the focused review row readable at %s" % size)
	view.show_screen("select",blocked)
	await settle()
	check(not "全部章节" in view._subtitle.text,"partial catalog has no stale completion banner")
	view.queue_free()
	await settle()
	FileAccess.open(evidence.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({
		"checks":checks,"failures":failures,"scope":"presentation fixtures only","pid":OS.get_process_id()},"\t"))
	quit(0 if failures.is_empty() else 1)

func incomplete_case(data: Dictionary) -> void:
	view.show_screen("complete",data)
	await settle()
	check(view.heading.text == "关卡完成" and not "全部章节" in view._subtitle.text,"missing or partial catalog never awards all chapters")
	check(not view.buttons.next.visible and not view.buttons.next in view.focus_order,"missing next stays offscreen and out of focus")
	check(view.buttons.select.has_focus(),"catalog focus without successor")
