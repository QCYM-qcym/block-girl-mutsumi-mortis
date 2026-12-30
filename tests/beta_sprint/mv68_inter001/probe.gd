extends "res://tests/beta_sprint/spatial_formal/shell_lifecycle.gd"

var frames := {}
var notes := {}
var width := int(OS.get_environment("MV37_STAGE"))
var slot := "user://mv68_inter001/%d.json" % width

func run():
	evidence = OS.get_environment("MV37_OUT")
	if not evidence.begins_with("E:/godot/qa/mv68-inter001-") or not OS.get_user_data_dir().replace("\\","/").begins_with(evidence.get_base_dir()+"/profile/APPDATA/") or FileAccess.file_exists(slot):
		quit(2)
		return
	for id in Factory.ids(): expected.append("spatial_"+str(id))
	shell = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path = slot
	root.add_child(shell)
	shell.adapter.completed.connect(observe_completion)
	root.size = Vector2i(width,700 if width==900 else 720)
	await process_frame
	await fresh_process()
	await super.action("select")
	await capture("finished",9)
	await super.action("level:"+expected[0])
	shell.show_main_menu()
	await super.action("select")
	await capture("revisit",0)
	var data := {"checks":checks,"failures":failures,"goals":completions,"notes":notes,"frames":frames}
	FileAccess.open(evidence.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(data,"\t"))
	game = null
	shell.call_deferred("request_quit")

func action(id: String) -> void:
	var count: int = shell.progress.completed.size()
	if id=="next" and count in [1,5]:
		await super.action("select")
		await capture("first" if count==1 else "cross",count-1)
		if count==5:
			await key(KEY_DOWN,true)
			await key(KEY_DOWN,false)
			await capture("second",5)
		await super.action("level:"+expected[count])
		return
	await super.action(id)
	if id=="select": await capture("fresh",0)

func shot(_label: String) -> void:
	await RenderingServer.frame_post_draw

func capture(label: String,index: int):
	root.size = Vector2i(width,700 if width==900 else 720)
	for i in 8: await RenderingServer.frame_post_draw
	var view = shell.view
	var sub: Label = view._subtitle
	var item = view.buttons["level:"+expected[index]]
	check(item.has_focus() and not item.disabled,label+" focus")
	check(sub.get_line_count()==2 and sub.get_visible_line_count()==2,label+" two lines")
	var info: Dictionary = view._data.duplicate(true)
	var presenter = preload("res://game/shell/visual_02/chapter_catalog.gd")
	var hint: String = sub.text
	match label:
		"fresh":
			check("L-01" in hint and "继续" not in hint,"first start")
		"first":
			check("L-02" in hint and "最近关卡起点" in hint,"next and continue")
		"cross","second":
			check("第二章入口" in hint and "S-01" in hint and "最近关卡起点" in hint,"chapter boundary")
			info.recent = expected[0]
			check("S-01" in presenter.selection_hint(info),"older replay")
			info.recent = expected[5]
			check("当前关卡" in presenter.selection_hint(info),"unfinished recent")
			info.entries[5].available = false
			check("继续" not in presenter.selection_hint(info) and "S-01" not in presenter.selection_hint(info),"missing scene")
			info.entries[5].available = true
			info.unlocked = []
			check("继续" not in presenter.selection_hint(info) and "S-01" not in presenter.selection_hint(info),"locked")
		"finished","revisit":
			check("10 / 10" in hint and "重玩" in hint and "下一关" not in hint,"finished")
	var details := []
	for id in expected:
		var row = view.buttons["level:"+id]
		check(row.disabled==(id not in shell.progress.unlocked),label+" permissions "+id)
		details.append(row.detail)
	var path := evidence.path_join(label+".png")
	check(root.get_texture().get_image().save_png(path)==OK,label+" png")
	frames[label]=FileAccess.get_sha256(path)
	notes[label]={"hint":sub.text,"rows":details,"recent":shell.progress.recent,"focus":expected[index]}
	print(label, " ",sub.text)
