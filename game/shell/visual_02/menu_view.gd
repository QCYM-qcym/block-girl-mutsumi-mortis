extends "res://game/shell/visual_01/approved_shell_view.gd"
## Presentation only. All actions, catalog state and save gating remain in ApprovedView.
signal preview_accepted
signal presentation_world_selected(layer: int)
const Palette = preload("res://game/shell/visual_02/palette.gd")
const MenuRow = preload("res://game/shell/visual_02/menu_row.gd")
const Backdrop = preload("res://game/shell/visual_02/character_backdrop.gd")
const Chapters = preload("res://game/shell/visual_02/chapter_catalog.gd")
const ChapterProgress = preload("res://game/shell/visual_02/chapter_progress.gd")
const JourneySeal = preload("res://game/shell/visual_02/journey_seal.gd")
const WorldGlyphs = preload("res://game/shell/visual_02/lucide/glyphs.gd")
const SETTINGS_RETURN_GUARDS := {"main": ["quit"], "pause": ["main", "select", "reset"]}
const RETRY_INK := Color("ffda98")
var _sheet_bottom := 0.0
var _pause_icons := {}
var _journey_seal: Control
var backdrop
var world_buttons: Array[Button] = []
var _menu_veil: TextureRect
var _toolbar: HBoxContainer
var _preview_caption_line := Label.new()
var _caption_shade := TextureRect.new()
var _showing_write_error := false
var _world_layer := 0
var _contrast := false
var _reduced_motion := false
var _input_hints := true
var _settings_overlay := false
var _press_screen := ""
var _release_point := Vector2.ZERO
var _release_ms := -1000
var _swallow_release := false

func _input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	# The second click belongs to the first page, even if a new button
	# (including destructive confirmation) is now under the pointer.
	if event.pressed:
		var page: String = "settings" if _settings_overlay else screen
		_swallow_release = event.double_click and not _press_screen.is_empty() and _press_screen != page
		# Ordinary repeat clicks can hit Quit or discard the current level's progress.
		if _press_screen == "settings" and page in SETTINGS_RETURN_GUARDS:
			if Time.get_ticks_msec() - _release_ms <= 500 and _release_point.distance_to(event.position) <= 8.0:
				for id in SETTINGS_RETURN_GUARDS[page]:
					if buttons.has(id) and buttons[id].get_global_rect().has_point(event.position):
						_swallow_release = true
						break
		if not _swallow_release:
			_press_screen = page
	elif not _swallow_release and _press_screen == "settings" and _settings_overlay:
		# Apply and Cancel activate on release. Holding either button must
		# not use up the guard before the menu is even visible.
		_release_point = event.position
		_release_ms = Time.get_ticks_msec()
	if _swallow_release:
		get_viewport().set_input_as_handled()
		if not event.pressed:
			_swallow_release = false

func show_screen(name: String, data: Dictionary = {}) -> void:
	if is_instance_valid(_journey_seal):
		_journey_seal.get_parent().remove_child(_journey_seal)
		_journey_seal.queue_free()
		_journey_seal = null
	super.show_screen(name,data)
	if name == "select":
		_add_chapter_progress(data,false)
		for entry in data.get("entries",[]):
			var item = buttons["level:"+str(entry.id)]
			var state := Chapters.row_state(entry,data)
			item.detail = state.detail
			item.completed = state.completed
			item.recent = state.recent
			item.unavailable = state.unavailable
			item.tooltip_text = str(entry.title)+"\n"+str(state.detail)
		_subtitle.text = Chapters.selection_hint(data)
	elif name == "main":
		var recent := Chapters.recent_entry(data)
		if not recent.is_empty() and not buttons.continue.disabled:
			buttons.continue.detail = str(recent.title)+" · 起点"
			buttons.continue.tooltip_text = buttons.continue.text+"\n从「"+str(recent.title)+"」的起点开始"
	elif name == "complete":
		_present_completion(data)
	_layout()

func _add_chapter_progress(data: Dictionary, compact: bool) -> void:
	var index := 0
	for group in Chapters.groups(data):
		var header := ChapterProgress.new()
		header.compact = compact
		header.title = group.title
		header.completed = group.completed
		header.total = group.total
		header.set_meta("chapter_header",true)
		header.set_meta("completed",group.completed)
		header.set_meta("total",group.total)
		body.add_child(header)
		body.move_child(header,index)
		_rows.append({"node":header,"height":header.custom_minimum_size.y})
		index += 1 if compact else group.entries.size()+1

func _present_completion(data: Dictionary) -> void:
	# Keep the inherited ID and has_next gate. A disabled successor has no
	# visible row, hit target or focus stop.
	buttons.next.visible = not buttons.next.disabled
	var next := Chapters.next_entry(data)
	if buttons.next.visible and not next.is_empty():
		if next.id in data.get("completed",[]):
			buttons.next.display_text = "重玩下一关"
		buttons.next.detail = ("第二章 · " if Chapters.chapter_key(next) == "spatial_01" else "第一章 · ")+str(next.title)
		buttons.next.tooltip_text = buttons.next.display_text+"\n"+buttons.next.detail
		buttons.next.compact_detail = str(next.title)
	var progress := Chapters.completion_status(data)
	if progress.is_empty(): return
	# The controller supplies post-Goal progress, never a first-clear event.
	var saved := "进度已保存" if data.get("saved",false) else "进度尚未保存，请重试保存"
	_subtitle.text = str(data.get("title",""))+"\n"+progress+"\n"+saved
	if Chapters.is_final(data) and buttons.next.disabled:
		heading.text = "旅程完成"
		if data.get("saved",false):
			_journey_seal = JourneySeal.new()
			heading.add_child(_journey_seal)
			_journey_seal.position = Vector2(138,0)
		_add_chapter_progress(data,true)
		buttons.select.display_text = "回看关卡进度"
		buttons.select.detail = "选择任意关卡重玩"
		buttons.select.tooltip_text = "返回关卡选择，查看进度或重玩"
		buttons.replay.display_text = "重玩本关"
		buttons.replay.tooltip_text = "重玩本关  [R]"

func _focus_initial(preferred: String) -> void:
	# At boot the Host adds the floating shortcut after the first menu build.
	if screen == "main": _connect_focus()
	if screen == "select" and preferred.is_empty():
		var recent := Chapters.recent_entry(_data)
		var id := "level:"+str(recent.get("id",""))
		if buttons.has(id) and not buttons[id].disabled:
			var item: Control = buttons[id]
			item.grab_focus()
			_reveal_level(item)
			return
	super._focus_initial(preferred)

func set_status(message: String) -> void:
	_showing_write_error = false
	super.set_status(message)

func show_write_error(message: String) -> void:
	_showing_write_error = true
	super.set_status(message)

func clear_write_error() -> void:
	if _showing_write_error: set_status("")

func _keep_review_focus() -> void:
	if screen != "select" or _settings_overlay: return
	var item := get_viewport().gui_get_focus_owner()
	if item is MenuRow and item.get_parent() == body:
		_reveal_level(item)

func _reveal_level(item: Control) -> void:
	# Wait for the VBox rows and ScrollContainer to finish sorting.
	await get_tree().process_frame
	if screen != "select" or _settings_overlay or not is_instance_valid(item) or not item.has_focus() or item.get_parent() != body: return
	if item.get_index() > 0:
		var previous := body.get_child(item.get_index()-1)
		if previous is ChapterProgress:
			_select_scroll.ensure_control_visible(previous)
	_select_scroll.ensure_control_visible(item)

func _ready() -> void:
	super._ready()
	_panel.draw.connect(_draw_runtime_sheet)
	get_viewport().size_changed.connect(_keep_review_focus)
	# Keep the approved pause action/hit target contract, but carry light ink
	# on a local dark glass surface without modifying the frozen legacy Row.
	var original_pause := pause_button
	root.remove_child(original_pause)
	original_pause.queue_free()
	pause_button = MenuRow.new()
	pause_button.pause_chip = true
	pause_button.text = "暂停  [Esc]"
	pause_button.display_text = "暂停  Esc"
	pause_button.glyph = Tokens.icon("pause")
	pause_button.pressed.connect(func(): action_requested.emit("pause",""))
	root.add_child(pause_button)
	backdrop = Backdrop.new()
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(backdrop)
	overlay.move_child(backdrop, 0)
	var iris := preload("res://game/shell/visual_02/menu_iris.gd").new()
	iris.name = "MenuIris"
	backdrop.add_child(iris)
	if backdrop.is_node_ready(): iris.bind(backdrop)
	else: backdrop.ready.connect(iris.bind.bind(backdrop), CONNECT_ONE_SHOT)
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.28, 0.62, 1.0])
	gradient.colors = PackedColorArray([Color(0.025, 0.055, 0.075, 0.86), Color(0.025, 0.055, 0.075, 0.64), Color(0.025, 0.055, 0.075, 0.08), Color(0.025, 0.055, 0.075, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2.ZERO
	texture.fill_to = Vector2.RIGHT
	_menu_veil = TextureRect.new()
	_menu_veil.texture = texture
	_menu_veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_menu_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(_menu_veil)
	overlay.move_child(_menu_veil, 1)
	_toolbar = HBoxContainer.new()
	_toolbar.add_theme_constant_override("separation", 12)
	root.add_child(_toolbar)
	root.theme = Palette.theme(_world_layer, _contrast)
	for item in [["表", 0], ["里", 1]]:
		var button := Button.new()
		button.text = item[0]
		button.toggle_mode = true
		button.tooltip_text = "展示表世界" if item[1] == 0 else "展示里世界"
		button.custom_minimum_size = Vector2(48, 48)
		button.pressed.connect(func():
			var changed := _world_layer != int(item[1])
			set_world_layer(item[1])
			presentation_world_selected.emit(item[1])
			if changed: preview_accepted.emit())
		_toolbar.add_child(button)
		world_buttons.append(button)
	for item in [["转", "turn"], ["倾", "lean"]]:
		var button := Button.new()
		button.text = item[0]
		button.tooltip_text = "轻轻转身" if item[1] == "turn" else "轻轻侧倾"
		button.custom_minimum_size = Vector2(48, 48)
		button.pressed.connect(func():
			if backdrop.request_motion(item[1]): preview_accepted.emit())
		_toolbar.add_child(button)
	var wash := GradientTexture1D.new()
	wash.gradient = Gradient.new()
	wash.gradient.offsets = PackedFloat32Array([0.0,0.54,1.0])
	wash.gradient.colors = PackedColorArray([Color("10293755"),Color("10293791"),Color("10293700")])
	_caption_shade.texture = wash
	_caption_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_caption_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_caption_shade)
	root.move_child(_caption_shade,_toolbar.get_index())
	_preview_caption_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_caption_line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_preview_caption_line.add_theme_font_size_override("font_size",16)
	_preview_caption_line.add_theme_constant_override("outline_size",4)
	_preview_caption_line.add_theme_color_override("font_outline_color",Color("121d28b0"))
	root.add_child(_preview_caption_line)
	for control in _toolbar.get_children():
		control.focus_entered.connect(_describe_preview)
		control.focus_exited.connect(_describe_preview)
		control.mouse_entered.connect(_describe_preview)
		control.mouse_exited.connect(_describe_preview)
	_layout()

func _describe_preview() -> void:
	if not _preview_caption_line.is_inside_tree(): return
	var choice := -1
	for button in _toolbar.get_children():
		if button.is_hovered():
			choice = button.get_index()
			break
		if button.has_focus(): choice = button.get_index()
	var caption := "表世界" if _world_layer == 0 else "里世界"
	if choice in [0,1] and choice != _world_layer:
		caption = "切换到表世界" if choice == 0 else "切换到里世界"
	elif choice >= 2:
		caption = "轻转身" if choice == 2 else "侧倾回正"
		if _reduced_motion: caption = "已减少动态效果"
	_preview_caption_line.text = caption

func _button(id: String, text: String, action: String, disabled: bool = false,
		level_id: String = "", icon_name: String = "arrow", detail: String = "", parent: Node = null):
	var button := PauseRow.new() if screen == "pause" else MenuRow.new()
	button.text = text
	button.display_text = text.replace("  [Esc]", "").replace("  [R]", "")
	button.detail = detail
	button.glyph = Tokens.icon(icon_name)
	button.disabled = disabled
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.tooltip_text = text + ("\n" + detail if not detail.is_empty() else "")
	button.set_palette(Palette.colors(_world_layer, _contrast))
	button.pressed.connect(func(): action_requested.emit(action, level_id))
	(parent if parent != null else body).add_child(button)
	button.set_reduced_motion(_reduced_motion)
	buttons[id] = button
	_rows.append({"node":button,"height":64.0})
	if not disabled: focus_order.append(button)
	return button

func set_world_layer(value: int) -> void:
	_world_layer = clampi(value, 0, 1)
	if root: root.theme = Palette.theme(_world_layer, _contrast)
	if backdrop: backdrop.set_world_layer(_world_layer)
	_layout()

func set_accessibility(value: Dictionary) -> void:
	_contrast = bool(value.get("contrast", false))
	_reduced_motion = bool(value.get("reduced_motion", false))
	_input_hints = bool(value.get("input_hints", true))
	if root: root.theme = Palette.theme(_world_layer, _contrast)
	if backdrop: backdrop.set_reduced_motion(_reduced_motion)
	pause_button.set_reduced_motion(_reduced_motion)
	for row in _rows:
		if row.node.has_method("set_reduced_motion"): row.node.set_reduced_motion(_reduced_motion)
	_layout()

func set_settings_overlay(value: bool) -> void:
	if _settings_overlay == value: return
	_settings_overlay = value
	_layout()
	# Host rebuilds the underlying screen before dismissing its settings overlay.
	_connect_focus()

func _update_preview(entry: Dictionary, _unlocked: bool) -> void:
	_preview_id = str(entry.id)
	_preview_caption.visible = false
	_background.visible = false

func _process(_delta: float) -> void:
	pass

func _connect_focus() -> void:
	# Persistent toolbar controls join each fresh page loop without accumulating
	# closures pointing at controls freed by the previous page.
	if is_instance_valid(_toolbar):
		for control in _toolbar.get_children():
			focus_order.erase(control)
			if _toolbar.visible and not control.disabled: focus_order.append(control)
		# Directional navigation cannot discover the shortcut in another CanvasLayer.
		var last: Control = _toolbar.get_child(-1)
		last.focus_neighbor_right = NodePath()
		for row in get_tree().get_nodes_in_group(MenuRow.FLOATING_SHORTCUT):
			if not get_parent().is_ancestor_of(row): continue
			focus_order.erase(row)
			if screen == "main" and _toolbar.visible and row.is_visible_in_tree() and not row.disabled:
				last.focus_neighbor_right = last.get_path_to(row)
				row.focus_neighbor_left = row.get_path_to(last)
				focus_order.append(row)
	for index in focus_order.size():
		var control := focus_order[index]
		var previous := focus_order[posmod(index - 1, focus_order.size())]
		var next := focus_order[(index + 1) % focus_order.size()]
		control.focus_neighbor_top = control.get_path_to(previous)
		control.focus_neighbor_bottom = control.get_path_to(next)
		control.focus_previous = control.get_path_to(previous)
		control.focus_next = control.get_path_to(next)

func _layout() -> void:
	if root == null: return
	var area := get_viewport().get_visible_rect().size
	var width := clampf(area.x * 0.30, 330.0, 440.0)
	var colors := Palette.colors(_world_layer, _contrast)
	var unit := clampf(area.y / 720.0, 0.8, 1.3)
	if screen == "select" and buttons.has("main") and buttons.has("settings"):
		var navigation: Node = buttons.main.get_parent()
		if navigation is HBoxContainer:
			# The inherited wide-screen footer becomes two legible full-width rows.
			buttons.main.reparent(body, false)
			buttons.settings.reparent(body, false)
			navigation.get_parent().remove_child(navigation)
			navigation.queue_free()
	panel_rect = Rect2(0, 0, width, area.y)
	var runtime_sheet := screen in ["pause", "complete"]
	context_is_runtime = runtime_sheet or (_current_level() != null and (screen == "settings" or _settings_overlay))
	var show_character := not context_is_runtime and (screen in ["main", "select", "confirm_new", "settings"] or _settings_overlay)
	_background.visible = false
	_world_field.visible = false
	_identity.visible = screen == "main"
	if screen == "main":
		_identity.text = "方块少女"
		heading.text = "若叶睦"
		_subtitle.text = Chapters.summary(_data)
		if not _data.get("writable",true):
			_subtitle.text += ("\n" if not _subtitle.text.is_empty() else "")+"存档只读，暂不能开始新游戏"
	_identity.position = Vector2(28, 76)
	_identity.size = Vector2(width - 56, 30)
	_identity.add_theme_font_size_override("font_size", 18)
	_identity.add_theme_color_override("font_color", colors.secondary)
	_identity_icon.visible = false
	_world_label.visible = false
	_preview_caption.visible = false
	_footnote.visible = false
	_shade.visible = context_is_runtime and screen != "playing"
	_panel.position = Vector2.ZERO
	_panel.size = Vector2(width, area.y)
	_panel.color = Color.TRANSPARENT if runtime_sheet else colors.face
	_panel.visible = screen != "main"
	if _menu_veil: _menu_veil.visible = show_character
	_content.visible = not _settings_overlay
	heading.position = Vector2(28, 118 if screen == "main" else 48)
	heading.size = Vector2(width - 56, 58)
	heading.add_theme_font_size_override("font_size", 44 if screen == "main" else 28)
	_subtitle.position = Vector2(28, 180 if screen == "main" else 110)
	_subtitle.size = Vector2(width - 56, 80)
	_subtitle.add_theme_font_size_override("font_size", 16)
	if not runtime_sheet and _subtitle.has_theme_constant_override("line_spacing"):
		heading.add_theme_font_override("font", Tokens.font(true))
		_subtitle.add_theme_font_override("font", Tokens.font())
		_subtitle.remove_theme_constant_override("line_spacing")
	# A short logical viewport still needs 320 px of actions and a 16 px gap
	# above the toolbar anchored 72 px from the bottom.
	# Repeated clicks at Start must land on Keep Progress or empty space.
	# The OS may report a triple click as a double followed by a single.
	var body_top := clampf(area.y - 408.0, 236.0, 250.0) if screen in ["main","confirm_new"] else 196.0
	if screen == "main" and not _subtitle.text.is_empty():
		body_top = maxf(body_top,_subtitle.position.y+_text_height(_subtitle,width-56)+16)
	var available := Rect2(24, body_top, width - 48, maxf(80, area.y - body_top - 112))
	var scroll := screen in ["select", "complete", "settings"]
	_select_scroll.visible = scroll
	var parent: Node = _select_scroll if scroll else _content
	if body.get_parent() != parent: body.reparent(parent, false)
	if scroll:
		_select_scroll.position = available.position
		_select_scroll.size = available.size
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		body.position = available.position
		body.size = available.size
	body.add_theme_constant_override("separation", 6 if screen == "main" else 10)
	# With the final level focused, keep its entire five-row chapter in the
	# smallest review viewport. Retain the normal scale whenever it fits.
	var level_height := 78.0*maxf(1.0,unit)
	if screen == "select" and not Chapters.completion_status(_data).is_empty():
		var count: int = Chapters.CHAPTER_SIZES.spatial_01
		var gaps := (count-1)*body.get_theme_constant("separation")
		level_height = clampf(floorf((available.size.y-gaps)/count),70.0,level_height)
	for row in _rows:
		var node: Control = row.node
		if node.has_method("configure"): node.configure(unit)
		if node.has_method("set_palette"): node.set_palette(colors)
		if node is ChapterProgress: continue
		if node is MenuRow and node.catalog_row:
			node.custom_minimum_size.y = level_height
			continue
		var row_height := 72 if node is MenuRow and not node.detail.is_empty() else 56 if screen == "main" else 64
		node.custom_minimum_size.y = row_height*maxf(1.0,unit)
	for item in _sliders_rows:
		item.row.custom_minimum_size.y = 80
		item.label.position = Vector2(8, 0)
		item.label.size = Vector2(available.size.x * 0.65, 32)
		item.label.add_theme_font_size_override("font_size", 18)
		item.amount.position = Vector2(available.size.x * 0.65, 0)
		item.amount.size = Vector2(available.size.x * 0.35 - 8, 32)
		item.amount.add_theme_font_size_override("font_size", 16)
		item.slider.position = Vector2(8, 40)
		item.slider.size = Vector2(available.size.x - 16, 28)
		for label in [item.label, item.amount]: label.add_theme_color_override("font_color", colors.ink)
	if _note:
		_note.add_theme_font_size_override("font_size", 16)
		_note.custom_minimum_size.y = 36
		_note.add_theme_color_override("font_color", colors.secondary)
	for label in [heading, _subtitle, status]:
		label.add_theme_color_override("font_color", colors.ink)
	if is_instance_valid(_journey_seal):
		_journey_seal.configure(colors,_reduced_motion)
	status.add_theme_font_size_override("font_size", 16)
	status.size = Vector2(width - 48, 0)
	# Wrap first. The preview controls occupy the bottom 72 px, including
	# an outer keyboard focus ring. Reserve the full warning above them.
	status.size.y = status.get_combined_minimum_size().y
	status.position = Vector2(24,area.y - (84 if show_character else 24) - status.size.y)
	status.visible = not status.text.is_empty() and not _settings_overlay
	if runtime_sheet:
		_layout_runtime_sheet(available,colors)
	pause_button.position = Vector2(area.x - 164, 20)
	pause_button.size = Vector2(144, 44)
	pause_button.configure(0.7)
	if pause_button.has_method("set_palette"): pause_button.set_palette(colors)
	_pause_surface.color = Color.TRANSPARENT
	_pause_surface.position = pause_button.position
	_pause_surface.size = pause_button.size
	if backdrop:
		backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		backdrop.visible = show_character
		backdrop.set_active(show_character)
	if _toolbar:
		_toolbar.position = Vector2(28, area.y - 72)
		_toolbar.visible = show_character and not _settings_overlay and screen != "settings"
		_style_toolbar(colors)
		_preview_caption_line.visible = _toolbar.visible
		_preview_caption_line.position = _toolbar.position + Vector2(248,0)
		_preview_caption_line.size = Vector2(144,48)
		_caption_shade.visible = _toolbar.visible and _world_layer == 0
		_caption_shade.position = Vector2(0,area.y-79)
		_caption_shade.size = Vector2(640,79)
		_caption_shade.modulate.a = 1.0 - smoothstep(1.2,1.72,area.x/maxf(area.y,1.0))
		_preview_caption_line.add_theme_color_override("font_color",colors.ink)
		_describe_preview()

func _layout_runtime_sheet(available: Rect2, colors: Dictionary) -> void:
	# Keep the input shield and original row coordinates. Only the painted
	# surface ends after the last visible action and optional store message.
	heading.add_theme_font_override("font",Tokens.font(true,650))
	heading.add_theme_font_size_override("font_size",32)
	heading.position = Vector2(86,32)
	heading.size = Vector2(available.size.x-62,54)
	_subtitle.add_theme_font_override("font",Tokens.font(false,520))
	_subtitle.add_theme_constant_override("line_spacing",7)
	var three_lines := _subtitle.text.count("\n")==2
	_subtitle.position = Vector2(58,104 if three_lines else 114)
	_subtitle.size = Vector2(available.size.x-42,80 if three_lines else 58)
	if screen=="pause":
		heading.size.x = 90
		_world_label.visible = not _settings_overlay
		_world_label.text = "表世界" if _world_layer == 0 else "里世界"
		_world_label.position = Vector2(_panel.size.x-83,41)
		_world_label.size = Vector2(60,30)
		_world_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_world_label.add_theme_font_override("font",Tokens.font(false,520))
		_world_label.add_theme_font_size_override("font_size",16)
		_world_label.add_theme_color_override("font_color",colors.ink if _contrast else colors.accent)
		_subtitle.add_theme_font_size_override("font_size",19)
		_subtitle.size.y = 30
		_subtitle.position.y = 108 if _input_hints else 130
		_footnote.visible = _input_hints
		_footnote.text = "↑ ↓  选择　Enter  确认　Esc  继续"
		_footnote.position = Vector2(24,147)
		_footnote.size = Vector2(available.size.x,32)
		_footnote.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_footnote.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_footnote.add_theme_font_size_override("font_size",16)
		_footnote.add_theme_color_override("font_color",colors.ink)
	var gap := body.get_theme_constant("separation")
	var end := available.position.y-gap
	for row in body.get_children():
		if row.visible: end += ceilf(row.custom_minimum_size.y)+gap
	end = minf(end,available.end.y)
	if status.visible:
		status.position.y = minf(status.position.y,end+18)
		if screen=="complete" and not _data.get("saved",false):
			status.add_theme_color_override("font_color",colors.ink if _contrast else RETRY_INK)
		end = status.position.y+status.size.y
	_sheet_bottom = minf(_panel.size.y-10,end+18)
	_panel.queue_redraw()

func _draw_runtime_sheet() -> void:
	if screen not in ["pause","complete"]: return
	var colors := Palette.colors(_world_layer,_contrast)
	var width := _panel.size.x
	var sheet := Tokens.flat(colors.face)
	sheet.set_corner_radius_all(16)
	sheet.set_border_width_all(1)
	sheet.border_color = Color(colors.seam,0.42)
	sheet.shadow_color = Color(colors.face.darkened(0.75),0.32)
	sheet.shadow_size = 9
	if screen == "pause" and not _contrast:
		sheet.bg_color = Color(colors.face,0.86)
	_panel.draw_style_box(sheet,Rect2(10,14,width-20,_sheet_bottom-14))
	if screen == "pause": _draw_pause_header(colors,width)
	# The crest identifies the page. Only the existing JourneySeal awards
	# the saved finale, and it retains its own playback and motion settings.
	var at := Vector2(49,56)
	_panel.draw_circle(at,21,Color(colors.accent,0.10),true,-1,true)
	_panel.draw_arc(at,22,0.15*PI,1.8*PI,60,colors.accent,1.5,true)
	_panel.draw_arc(at,18,1.48*PI,2.45*PI,36,colors.seam,1.0,true)
	_panel.draw_circle(at+Vector2(21,-6),2.4,colors.leaf,true,-1,true)
	var icon := "pause" if screen=="pause" else "arch"
	_panel.draw_texture_rect(Palette.white_icon(Tokens.icon(icon)),Rect2(at-Vector2.ONE*14,Vector2.ONE*28),false,colors.ink)
	var mid := Vector2(width*0.5,91)
	_panel.draw_line(Vector2(28,91),mid-Vector2(8,0),colors.seam,1,true)
	_panel.draw_line(mid+Vector2(8,0),Vector2(width-28,91),colors.seam,1,true)
	_panel.draw_colored_polygon(PackedVector2Array([mid+Vector2.LEFT*4,mid+Vector2.UP*3,
		mid+Vector2.RIGHT*4,mid+Vector2.DOWN*3]),colors.accent)
	# Use the inherited multiline label so the complete announcement and
	# screen-reader order are unchanged. The last line is the save result.
	var line := _subtitle.get_line_height()
	var y := _subtitle.position.y+line*0.5
	_panel.draw_texture_rect(Palette.white_icon(Tokens.icon("steps")),Rect2(29,y-10,20,20),false,colors.accent)
	if screen!="complete": return
	var saved: bool = _data.get("saved",false)
	var tint: Color = colors.accent if saved else RETRY_INK
	if _contrast: tint = colors.ink
	y += (_subtitle.get_line_count()-1)*(line+_subtitle.get_theme_constant("line_spacing"))
	var band := Tokens.flat(Color(tint,0.10 if saved else 0.16))
	band.set_corner_radius_all(7)
	_panel.draw_style_box(band,Rect2(24,y-15,width-48,30))
	var sign := Palette.white_icon(Tokens.icon("check" if saved else "reset"))
	_panel.draw_texture_rect(sign,Rect2(28,y-11,22,22),false,tint)

func _draw_pause_header(colors: Dictionary, width: float) -> void:
	# Mirror the HUD's world symbol, using the same bundled Lucide artwork.
	var key := "sun" if _world_layer == 0 else "moon"
	if not _pause_icons.has(key):
		var image := Image.new()
		if image.load_svg_from_string(WorldGlyphs.SVG[key].replace("currentColor","#ffffff"),3.0) == OK:
			_pause_icons[key] = ImageTexture.create_from_image(image)
	if _pause_icons.has(key):
		_panel.draw_texture_rect(_pause_icons[key],Rect2(width-112,46,20,20),false,colors.accent)
	if _input_hints:
		var band := Tokens.flat(Color(colors.accent,0.10))
		band.set_corner_radius_all(7)
		_panel.draw_style_box(band,_footnote.get_rect())
	if not _contrast:
		var clear := Color(colors.accent,0)
		_panel.draw_polyline_colors(PackedVector2Array([Vector2(27,15),Vector2(74,15),Vector2(width-27,15)]),
			PackedColorArray([clear,Color(colors.accent,0.55),clear]),1.2,true)

# Only pause rows use this finish. Native Button input, focus neighbours,
# press displacement and cancellation of both tweens stay with MenuRow.
class PauseRow extends MenuRow:
	func _animate_press(value: float, seconds: float) -> void:
		super._animate_press(value,seconds)
		_canvas.queue_redraw()

	func _draw_row() -> void:
		var colors := presentation_colors
		var unit := clampf(scale_unit,0.8,1.3)
		var focused := has_focus() and not disabled
		var hovered := is_hovered() and not disabled
		var held := get_draw_mode() in [Button.DRAW_PRESSED,Button.DRAW_HOVER_PRESSED]
		var focus := maxf(_focus_amount,0.4 if focused else 0.0)
		var centre := Vector2(31*unit,size.y*0.5+_press_amount)
		var accent: Color = colors.accent
		if focused or hovered or held:
			# Reserve the outline and the solid icon for the action Enter
			# will activate, even when the pointer rests on a different row.
			var fill := 0.08*focus if focused else 0.07
			if held: fill = 0.15
			var band := Tokens.flat(Color(accent,fill))
			band.set_corner_radius_all(10)
			if focused:
				band.set_border_width_all(2 if held else 1)
				band.border_color = colors.ink if held else accent
			_canvas.draw_style_box(band,Rect2(Vector2.ZERO,size).grow(-1))
		if focus > 0.001:
			_draw_wash(unit,0.62*focus)
			_draw_orbit(centre,unit,accent,focus)
		var ink: Color = colors.ink if hovered else colors.secondary
		var rim: Color = accent if focused or hovered else colors.seam
		var radius := 19.0*unit
		_canvas.draw_circle(centre,radius,accent if focused else colors.edge,true,-1,true)
		_canvas.draw_arc(centre,radius,0,TAU,48,rim,1.25*unit,true)
		_canvas.draw_arc(centre,radius-3*unit,3.5,5.3,22,Color(colors.ink,0.46),unit,true)
		if focused:
			ink = Color(colors.face,1.0)
			_draw_glint(Vector2(size.x-20*unit,centre.y),unit*focus,accent)
		if glyph:
			var extent := Vector2.ONE*25*unit
			_canvas.draw_texture_rect(Palette.white_icon(glyph),Rect2(centre-extent*0.5,extent),false,ink)

# A passive overlay keeps native button text, press handlers and focus geometry.
class PreviewMark extends Control:
	var button: Button
	var role: int
	var palette: Dictionary
	var reduced := false
	var amount := 0.0
	var motion: Tween

	func _init(owner_button: Button, index: int) -> void:
		button = owner_button
		role = index
		name = "PreviewMark"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_NONE
		for event in [button.mouse_entered, button.mouse_exited, button.focus_entered,
				button.focus_exited, button.visibility_changed, button.button_down, button.button_up]:
			event.connect(_refresh)

	func configure(colors: Dictionary, quiet: bool) -> void:
		palette = colors
		reduced = quiet
		_refresh()

	func _refresh() -> void:
		if not is_inside_tree(): return
		var active := button.is_visible_in_tree() and (button.is_hovered() or button.has_focus())
		var target := 1.0 if active else 0.0
		if motion and motion.is_valid(): motion.kill()
		if reduced or not button.is_visible_in_tree() or is_equal_approx(amount,target):
			_set_amount(target)
		else:
			motion = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			motion.tween_method(_set_amount, amount, target, 0.16)

	func _set_amount(value: float) -> void:
		amount = value
		queue_redraw()

	func _draw() -> void:
		if palette.is_empty(): return
		var tint: Color = palette.accent
		if role == 4:
			# Leave the Host's steps icon, text and focus border intact.
			var end := Vector2(size.x - 23 + 5 * amount, size.y * 0.5)
			draw_line(end-Vector2(27 + 5 * amount,0), end, tint, 1.4, true)
			draw_polyline(PackedVector2Array([end-Vector2(6,6),end,end-Vector2(6,-6)]),tint,1.6,true)
			draw_circle(end-Vector2(33 + 5 * amount,0),2.0,palette.leaf,true,-1,true)
			return
		if button.get_draw_mode() in [Button.DRAW_PRESSED, Button.DRAW_HOVER_PRESSED]: tint = Color(palette.face,1.0)
		var center := Vector2(24,12)
		draw_set_transform(center, (amount * 0.22 if role == 0 else 0.0), Vector2.ONE * (1.0 + 0.09 * amount))
		match role:
			0:
				draw_circle(Vector2.ZERO,3.15,tint,false,1.35,true)
				for i in 8:
					var ray := Vector2.from_angle(i*PI/4)
					draw_line(ray*4.7,ray*6.5,tint,1.25,true)
			1:
				draw_arc(Vector2.ZERO,5.0,-1.48,-6.36,24,tint,1.4,true)
				draw_arc(Vector2(2.6,-2.6),4.7,1.2,3.52,20,tint,1.6,true)
				draw_circle(Vector2(3.5,-3.5),1.25,tint,true,-1,true)
			2:
				draw_arc(Vector2.ZERO,5.4,-0.3,4.78,24,tint,1.6,true)
				draw_polyline(PackedVector2Array([Vector2(-1,-7),Vector2(3,-5),Vector2(-1,-2)]),tint,1.5,true)
			3:
				draw_set_transform(center, -0.35 - 0.14 * amount)
				draw_rect(Rect2(-4.5,-4.5,9,9),tint,false,1.5,true)
				draw_set_transform(center)
				draw_line(Vector2(-7,7),Vector2(7,7),tint,1,true)

func _mark(button: Button, role: int, colors: Dictionary) -> void:
	var mark := button.get_node_or_null("PreviewMark") as PreviewMark
	if not mark:
		mark = PreviewMark.new(button,role)
		button.add_child(mark)
		mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mark.configure(colors,_reduced_motion)

func _style_toolbar(colors: Dictionary) -> void:
	for row in get_tree().get_nodes_in_group(MenuRow.FLOATING_SHORTCUT):
		if get_parent().is_ancestor_of(row): _mark(row,4,colors)
	# Keep selection inside the circle and keyboard focus outside it. A pointer
	# over a selected world must not fall back to the theme's rectangular hover.
	var normal := _disc(colors.face,colors.seam)
	var hover := _disc(colors.face.blend(colors.hover),colors.accent)
	var pressed := _disc(colors.accent,colors.accent)
	var hovered_selection := _disc(colors.accent.blend(colors.hover),colors.ink)
	var focus := _disc(Color.TRANSPARENT,colors.ink)
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(4)
	focus.set_corner_radius_all(28)
	for button in _toolbar.get_children():
		button.disabled = not _toolbar.visible
		button.add_theme_font_override("font",Tokens.font(false,550))
		button.add_theme_font_size_override("font_size",19)
		_mark(button,button.get_index(),colors)
		if not button.toggle_mode:
			button.tooltip_text = "已减少动态效果" if _reduced_motion else ("轻轻转身" if button.get_index() == 2 else "轻轻侧倾")
			button.modulate.a = 0.84 if _reduced_motion and not _contrast else 1.0
		if button.toggle_mode:
			button.set_pressed_no_signal(button == world_buttons[_world_layer])
		button.add_theme_stylebox_override("normal",normal)
		button.add_theme_stylebox_override("hover",hover)
		button.add_theme_stylebox_override("pressed",pressed)
		button.add_theme_stylebox_override("hover_pressed",hovered_selection)
		button.add_theme_stylebox_override("focus",focus)
		button.add_theme_color_override("font_pressed_color",Color(colors.face,1.0))
		button.add_theme_color_override("font_hover_pressed_color",Color(colors.face,1.0))

func _disc(fill: Color, rim: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.content_margin_top = 15.0
	style.bg_color = fill
	style.border_color = rim
	style.set_border_width_all(1)
	style.set_corner_radius_all(24)
	return style

func _animate_page(_name: String) -> void:
	if _page_tween and _page_tween.is_valid(): _page_tween.kill()
	_content.position = Vector2.ZERO
	_content.modulate.a = 1.0

func debug_snapshot() -> Dictionary:
	var value := super.debug_snapshot()
	value["world_layer"] = _world_layer
	value["settings_overlay"] = _settings_overlay
	return value
