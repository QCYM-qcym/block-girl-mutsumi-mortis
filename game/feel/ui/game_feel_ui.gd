extends CanvasLayer
## Independent experimental UI. The 00 host owns persistence, Audio and Presenter routing.
signal settings_preview(values: Dictionary)
signal settings_apply(values: Dictionary)
signal settings_cancel()
signal accessibility_changed(options: Dictionary)

const Tokens = preload("res://game/shell/visual_01/tokens.gd")
const Row = preload("res://game/shell/visual_02/menu_row.gd")
const Palette = preload("res://game/shell/visual_02/palette.gd")
const StoneSlider = preload("res://game/shell/visual_01/stone_slider.gd")
const Check = preload("res://game/shell/visual_01/stone_check.gd")
const SETTINGS_KEYS := ["master", "music", "sfx", "fullscreen", "muted"]
const HINT_LEVELS := ["最少", "情境", "加强"]
const DEFAULTS := {"master":1.0,"music":1.0,"sfx":1.0,"fullscreen":false,"muted":false}
var sliders: Dictionary = {}
var buttons: Dictionary = {}
var focus_order: Array[Control] = []
var settings_open := false
var error_label: Label
var feedback_panel: PanelContainer
var status_label: Label
var detail_label: Label
var input_label: Label
var settings_panel: PanelContainer
var settings_scroll: ScrollContainer
var _slider_rows: Dictionary = {}
var _slider_list: VBoxContainer
var _scroll_hint: Label
var _heading: Label
var _help: Label
var _grips: Dictionary = {}
var _switch_icons: Dictionary = {}
var _sound_status: Label
var _restored_sound: Label
var _scroll_pressed := false
var _presentation_world := 0
var _presentation_contrast := false
var _root: Control
var _draft: Dictionary = DEFAULTS.duplicate()
var _saved: Dictionary = DEFAULTS.duplicate()
var _options := {"reduced_motion":false,"hint_strength":1}
var _saved_options: Dictionary
var _updating := false
var _applying := false
var _return_focus: Control
var _session := ""
var _run := ""
var _last_event := -1
var _active_identity: Dictionary = {}
var _active_contract_version := ""
var _hint := ""
var _key_hint := ""
var _mechanism_hint := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 40
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = Tokens.theme()
	add_child(_root)
	feedback_panel = PanelContainer.new()
	feedback_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feedback_panel.add_theme_stylebox_override("panel", Tokens.flat(Tokens.COLORS.face, true))
	_root.add_child(feedback_panel)
	var feedback := VBoxContainer.new()
	feedback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feedback_panel.add_child(feedback)
	status_label = Tokens.label("",22)
	detail_label = Tokens.label("",18)
	input_label = Tokens.label("",18)
	for label in [status_label, detail_label, input_label]: feedback.add_child(label)
	feedback_panel.hide()
	_build_settings()
	settings_panel.minimum_size_changed.connect(_layout,CONNECT_DEFERRED)
	get_viewport().size_changed.connect(_layout)
	_layout()
	set_presentation(_presentation_world,_presentation_contrast)

func _build_settings() -> void:
	settings_panel = PanelContainer.new()
	settings_panel.add_theme_stylebox_override("panel", Tokens.flat(Tokens.COLORS.face,true))
	_root.add_child(settings_panel)
	var margin := MarginContainer.new()
	for side in ["left","top","right","bottom"]: margin.add_theme_constant_override("margin_"+side,20)
	settings_panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",12)
	margin.add_child(column)
	_heading = Tokens.label("设置",22)
	_heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	column.add_child(_heading)
	_heading.draw.connect(_draw_heading)
	_sound_status = Tokens.label("",16)
	_restored_sound = Tokens.label("",16)
	for badge in [_sound_status,_restored_sound]:
		badge.autowrap_mode = TextServer.AUTOWRAP_OFF
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_heading.add_child(badge)
		badge.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		badge.offset_right = -44
		badge.offset_top = -13
		badge.offset_bottom = 13
		badge.draw.connect(_draw_speaker.bind(badge))
		badge.hide()
	settings_scroll = ScrollContainer.new()
	settings_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	settings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	settings_scroll.follow_focus = true
	column.add_child(settings_scroll)
	var fields := VBoxContainer.new()
	fields.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fields.add_theme_constant_override("separation",14)
	fields.child_entered_tree.connect(_bind_check)
	settings_scroll.add_child(fields)
	_slider_list = VBoxContainer.new()
	_slider_list.add_theme_constant_override("separation",10)
	fields.add_child(_slider_list)
	settings_scroll.resized.connect(_fit_fields)
	settings_scroll.get_v_scroll_bar().gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_scroll_pressed = event.pressed)
	get_window().focus_exited.connect(func(): _scroll_pressed = false)
	for pair in [["master","总音量"],["music","音乐音量"],["sfx","音效音量"],["hint_strength","提示强度"]]:
		_add_slider(_slider_list,pair[0],pair[1])
	for pair in [["muted","静音"],["fullscreen","全屏"],["reduced_motion","减少动态效果"]]:
		var control := Check.new()
		control.text = pair[1]
		control.custom_minimum_size = Vector2(0,44)
		fields.add_child(control)
		buttons[pair[0]] = control
		focus_order.append(control)
		control.toggled.connect(_controls_changed)
	var error_scroll := ScrollContainer.new()
	error_scroll.custom_minimum_size.y = 56
	error_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(error_scroll)
	error_label = Tokens.label("",16)
	error_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	error_scroll.add_child(error_label)
	# Keep the save/error slot reserved. It can offer a scroll cue while idle.
	_scroll_hint = Tokens.label("",16)
	_scroll_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_scroll_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_scroll_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_hint.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll_hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	error_scroll.add_child(_scroll_hint)
	_scroll_hint.draw.connect(_draw_scroll_rule)
	error_label.visibility_changed.connect(_update_scroll_hint)
	var bar := settings_scroll.get_v_scroll_bar()
	bar.value_changed.connect(_update_scroll_hint.unbind(1))
	bar.changed.connect(_update_scroll_hint)
	_help = Tokens.label("Tab 切换　← → 调整或拖动滑块\n空格切换开关　Esc 取消\n选中「应用」后按 Enter 保存。",16)
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_help)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation",12)
	column.add_child(footer)
	for pair in [["apply","应用"],["cancel","取消"]]:
		var row := SettingsAction.new()
		row.primary = pair[0]=="apply"
		row.display_text = pair[1]
		row.glyph = Tokens.icon("check" if pair[0] == "apply" else "return")
		row.custom_minimum_size = Vector2(0,44)
		row.configure(0.7)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		footer.add_child(row)
		buttons[pair[0]] = row
		focus_order.append(row)
	buttons.apply.pressed.connect(_request_apply)
	buttons.cancel.pressed.connect(cancel_settings)
	for index in focus_order.size():
		var control := focus_order[index]
		var next := focus_order[(index+1)%focus_order.size()].get_path()
		var previous := focus_order[posmod(index-1,focus_order.size())].get_path()
		control.focus_next = next
		control.focus_previous = previous
		control.focus_neighbor_bottom = next
		control.focus_neighbor_top = previous
	settings_panel.hide()

func _draw_heading() -> void:
	var colors := Palette.colors(_presentation_world,_presentation_contrast)
	var at := Vector2(_heading.size.x-14,_heading.size.y*0.5)
	var start := Vector2(60,at.y)
	var end := at.x-18
	for badge in [_sound_status,_restored_sound]:
		if badge.visible: end = badge.position.x-35
	_heading.draw_line(start,Vector2(end,at.y),colors.seam,1.0,true)
	_heading.draw_circle(start,2.0,colors.accent,true,-1,true)
	_heading.draw_arc(at,11,0.12*PI,1.72*PI,36,colors.accent,1.2,true)
	_heading.draw_arc(at,8,1.42*PI,2.46*PI,24,colors.seam,1.2,true)
	_heading.draw_circle(at+Vector2(9,-6),2.0,colors.leaf,true,-1,true)
	_heading.draw_texture_rect(Palette.white_icon(Tokens.icon("settings")),Rect2(at-Vector2(8,8),Vector2(16,16)),false,colors.ink)

func _refresh_sound_status(preview_active: bool) -> void:
	# The host restores the saved mix on failure. Keep that indication separate
	# from the editable draft until the next full preview, even across theme changes.
	_sound_status.hide()
	_restored_sound.hide()
	var mix := _draft if preview_active else _saved
	if not _applying and (mix.muted or mix.master==0):
		var badge := _sound_status if preview_active else _restored_sound
		if preview_active:
			badge.text = "已静音" if mix.muted else "总音量 0%"
		else:
			badge.text = "已恢复静音" if mix.muted else "总音量已恢复为 0%"
		badge.offset_left = badge.offset_right-ceilf(badge.get_minimum_size().x)-8
		badge.show()
	_heading.queue_redraw()

func _draw_speaker(badge: Label) -> void:
	var ink := badge.get_theme_color("font_color")
	var at := Vector2(-13,badge.size.y*0.5)
	var cone := PackedVector2Array([Vector2(-8,-3),Vector2(-5,-3),Vector2(0,-7),Vector2(0,7),
		Vector2(-5,3),Vector2(-8,3),Vector2(-8,-3)])
	for i in cone.size(): cone[i] += at
	badge.draw_polyline(cone,ink,1.5,true)
	for sign_x in [-1,1]:
		badge.draw_line(at+Vector2(6-3*sign_x,-3),at+Vector2(6+3*sign_x,3),ink,1.6,true)

func _update_scroll_hint() -> void:
	var bar := settings_scroll.get_v_scroll_bar()
	_scroll_hint.visible = not error_label.visible
	if bar.max_value <= bar.page:
		_scroll_hint.text = ""
	elif bar.value < 1:
		_scroll_hint.text = "向下滚动查看开关"
	elif bar.value+bar.page >= bar.max_value-1:
		_scroll_hint.text = "向上滚动查看滑块"
	else:
		_scroll_hint.text = "滚动查看更多设置"

func _draw_scroll_rule() -> void:
	var colors := Palette.colors(_presentation_world,_presentation_contrast)
	var mid := _scroll_hint.size*0.5
	var span := 78.0 if not _scroll_hint.text.is_empty() else 8.0
	for side in [-1,1]:
		var dx := Vector2(side,0)
		_scroll_hint.draw_line(mid+dx*span,mid+dx*(mid.x-6),colors.seam,1,true)
		_scroll_hint.draw_circle(mid+dx*span,1.8,colors.accent,true,-1,true)

# Same native row, focus and reduced-motion lifecycle as the pause menu.
class SettingsAction extends Row:
	var primary := false

	func _animate_press(value: float, seconds: float) -> void:
		super._animate_press(value,seconds)
		_canvas.queue_redraw()

	func _draw_row() -> void:
		var colors := presentation_colors
		var accent: Color = colors.accent
		var focused := has_focus() and not disabled
		var hovered := is_hovered() and not disabled
		var held := get_draw_mode() in [Button.DRAW_PRESSED,Button.DRAW_HOVER_PRESSED]
		var focus := maxf(_focus_amount,0.4 if focused else 0.0)
		var center := Vector2(25,size.y*0.5+_press_amount)
		var opacity := 0.10 if primary else 0.03
		if hovered: opacity += 0.07
		var band := Tokens.flat(Color(accent,0.26 if held else opacity+focus*0.05))
		band.set_corner_radius_all(10)
		band.set_border_width_all(2 if focused or held else 1)
		band.border_color = accent if focused else colors.seam
		if held or (focused and colors.ink==Color.WHITE): band.border_color = colors.ink
		_canvas.draw_style_box(band,Rect2(Vector2.ZERO,size))
		if focus > 0.001:
			_draw_wash(0.8,0.55*focus)
			_draw_orbit(center,0.78,accent,focus)
		var solid := focused or held
		var fill: Color = accent if solid else colors.edge
		if held: fill = colors.ink
		_canvas.draw_circle(center,14.5,fill,true,-1,true)
		_canvas.draw_arc(center,14.5,0,TAU,40,accent if focused or hovered else colors.seam,1.1,true)
		var ink: Color = Color(colors.face,1) if solid else colors.ink
		_canvas.draw_texture_rect(Palette.white_icon(glyph),Rect2(center-Vector2(11,11),Vector2(22,22)),false,ink)
		if focused: _draw_glint(Vector2(size.x-17,size.y*0.5),0.8*focus,accent)

func _add_slider(fields: VBoxContainer, key: String, title: String) -> void:
	var inset := MarginContainer.new()
	inset.add_theme_constant_override("margin_right",6)
	fields.add_child(inset)
	var panel := PanelContainer.new()
	inset.add_child(panel)
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation",0)
	# Keep the legacy slider's out-of-bounds corner marks inside this frame.
	group.clip_contents = true
	panel.add_child(group)
	var header := HBoxContainer.new()
	group.add_child(header)
	var caption := Tokens.label(title,18)
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(caption)
	var amount := Tokens.label("",16)
	amount.name = "CurrentValue"
	amount.autowrap_mode = TextServer.AUTOWRAP_OFF
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	amount.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	amount.custom_minimum_size = Vector2(62,24)
	header.add_child(amount)
	var slider := StoneSlider.new()
	# Wheel events belong to the list even as a track passes under the pointer.
	slider.scrollable = false
	slider.min_value = 0
	slider.max_value = 2 if key=="hint_strength" else 100
	slider.step = 1
	slider.custom_minimum_size = Vector2(0,32)
	if key=="hint_strength": slider.tooltip_text = " / ".join(HINT_LEVELS)
	group.add_child(slider)
	sliders[key] = slider
	_slider_rows[key] = {"panel":panel,"amount":amount,"caption":caption}
	focus_order.append(slider)
	slider.focus_entered.connect(settings_scroll.ensure_control_visible.bind(panel))
	slider.focus_entered.connect(_style_slider.bind(key))
	slider.focus_exited.connect(_style_slider.bind(key))
	slider.value_changed.connect(_show_slider_value.bind(key))
	slider.value_changed.connect(_controls_changed)
	_show_slider_value(slider.value,key)

func _show_slider_value(value: float, key: String) -> void:
	_slider_rows[key].amount.text = HINT_LEVELS[roundi(value)] if key=="hint_strength" else "%d%%" % roundi(value)

func _style_slider(key: String) -> void:
	var colors := Palette.colors(_presentation_world,_presentation_contrast)
	var focused: bool = sliders[key].has_focus()
	var highlight: Color = colors.ink if _presentation_contrast else colors.accent
	var frame := Tokens.flat(Color(highlight,0.11) if focused else Color(colors.ink,0.035))
	frame.border_color = highlight
	frame.set_border_width_all(2 if focused else 0)
	frame.set_corner_radius_all(9)
	# Identical padding in both states prevents focus from moving the thumb.
	frame.content_margin_left = 12
	frame.content_margin_right = 12
	frame.content_margin_top = 6
	frame.content_margin_bottom = 4
	_slider_rows[key].panel.add_theme_stylebox_override("panel",frame)
	var amount: Label = _slider_rows[key].amount
	var chip := Tokens.flat(highlight if focused else Color(colors.accent,0.10))
	chip.set_corner_radius_all(12)
	amount.add_theme_stylebox_override("normal",chip)
	amount.add_theme_color_override("font_color",Color(colors.face,1.0) if focused else colors.ink)
	amount.add_theme_font_override("font",Tokens.font(false,550))
	_slider_rows[key].caption.add_theme_color_override("font_color",highlight if focused else colors.ink)
	var rail := Tokens.rail(highlight if focused else colors.secondary)
	rail.content_margin_top = 2
	rail.content_margin_bottom = 2
	rail.set_corner_radius_all(2)
	for role in ["grabber_area","grabber_area_highlight"]:
		sliders[key].add_theme_stylebox_override(role,rail)
	sliders[key].add_theme_icon_override("grabber",_grip(highlight if focused else colors.ink,colors.face))
	sliders[key].add_theme_icon_override("grabber_highlight",_grip(highlight,colors.face))

func _grip(tint: Color, face: Color) -> Texture2D:
	# Preserve the approved 16 x 20 thumb bounds and the native HSlider range.
	var key := tint.to_html(false)+face.to_html(false)
	if not _grips.has(key):
		var image := Image.create(16,20,false,Image.FORMAT_RGBA8)
		for y in 20:
			for x in 16:
				var r := Vector2(x-7.5,y-9.5).length()
				var ring := tint.lerp(Color(face,1.0),smoothstep(4.6,5.4,r)*(1.0-smoothstep(5.8,6.6,r)))
				ring.a = 1.0-smoothstep(7.0,8.0,r)
				image.set_pixel(x,y,ring)
		_grips[key] = ImageTexture.create_from_image(image)
	return _grips[key]

func _bind_check(control: Node) -> void:
	# The host adds the remaining switches to this list after _ready.
	if not control is CheckButton: return
	control.clip_contents = true
	control.focus_entered.connect(_style_check.bind(control))
	control.focus_exited.connect(_style_check.bind(control))
	control.button_down.connect(_style_check.bind(control,true))
	control.button_up.connect(_style_check.bind(control))
	control.mouse_exited.connect(_style_check.bind(control))

func _style_check(control: CheckButton, held := false) -> void:
	# Native focus decoration may be suppressed after a mouse click or mode change.
	var colors := Palette.colors(_presentation_world,_presentation_contrast)
	var focused := control.has_focus() and not control.disabled
	for state in ["normal","pressed","hover","hover_pressed","disabled"]:
		var active: bool = state.ends_with("pressed")
		var fill := 0.09 if active else 0.035
		if state.begins_with("hover"): fill += 0.045
		if focused: fill += 0.055
		var box := Tokens.flat(Color(colors.accent,0.25 if held else fill))
		box.content_margin_left = 12
		box.content_margin_right = 10
		box.set_corner_radius_all(9)
		if focused and state!="disabled":
			box.border_color = colors.ink if held or _presentation_contrast else colors.accent
			box.set_border_width_all(2)
		control.add_theme_stylebox_override(state,box)

func _switch_icon(colors: Dictionary, enabled: bool) -> Texture2D:
	# A fixed track and a checked thumb convey state without relying on hue.
	var tint: Color = colors.accent if enabled else colors.secondary
	if _presentation_contrast: tint = colors.ink
	var face := Color(colors.face,1.0)
	var key := tint.to_html(false)+face.to_html(false)+str(enabled)
	if not _switch_icons.has(key):
		var svg := """<svg xmlns="http://www.w3.org/2000/svg" width="46" height="32" viewBox="0 0 46 32">
			<rect x="1" y="4" width="44" height="24" rx="12" stroke="#%s" stroke-width="1.5" fill="#%s"/>
			<circle cx="%d" cy="16" r="9" fill="#%s"/>
			<path d="%s" stroke="#%s" fill="none" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
		</svg>""" % [tint.to_html(false),face.lerp(tint,0.24 if enabled else 0.0).to_html(false),
			33 if enabled else 13,tint.to_html(false),"M29 16l3 3 5-6" if enabled else "M10 16h6",face.to_html(false)]
		var image := Image.new()
		if image.load_svg_from_string(svg)!=OK:
			return Tokens.icon("checked" if enabled else "unchecked")
		_switch_icons[key] = ImageTexture.create_from_image(image)
	return _switch_icons[key]

func _fit_fields() -> void:
	# Tighten the gaps on short windows without shrinking any hit target.
	var gaps := _slider_list.get_child_count()-1
	if gaps < 1: return
	var available := settings_scroll.size.y
	for inset in _slider_list.get_children():
		available -= inset.get_combined_minimum_size().y
	_slider_list.add_theme_constant_override("separation",clampi(floori(available/gaps),4,10))
	# ScrollContainer recalculates its page after the resized signal. Only
	# follow the same focus through this resize, never subsequent wheel input.
	if not settings_open or _scroll_pressed: return
	var item := get_viewport().gui_get_focus_owner()
	if not item or not settings_scroll.is_ancestor_of(item): return
	await get_tree().process_frame
	if is_inside_tree() and not _scroll_pressed and is_instance_valid(item) and item.has_focus():
		_align_settings_focus()

func _align_settings_focus() -> void:
	if not settings_open: return
	var item := get_viewport().gui_get_focus_owner()
	if not item or not settings_scroll.is_ancestor_of(item): return
	var bar := settings_scroll.get_v_scroll_bar()
	var fields := _slider_list.get_parent() as VBoxContainer
	var switches_top := _slider_list.size.y + fields.get_theme_constant("separation")
	# Each group fits in a short viewport. Page between groups on keyboard
	# navigation only; dragging the scrollbar and wheel scrolling stay free.
	if item is HSlider and _slider_list.size.y <= bar.page:
		settings_scroll.scroll_vertical = 0
	elif item is CheckButton and bar.max_value-switches_top <= bar.page:
		settings_scroll.scroll_vertical = roundi(bar.max_value-bar.page)
	else:
		_reveal_settings_focus()

func _reveal_settings_focus() -> bool:
	if not settings_open: return false
	var item := get_viewport().gui_get_focus_owner()
	if not item or not settings_scroll.is_ancestor_of(item): return false
	if item is HSlider:
		var key: Variant = sliders.find_key(item)
		if key!=null: item = _slider_rows[key].panel
	if settings_scroll.get_global_rect().encloses(item.get_global_rect()): return false
	settings_scroll.ensure_control_visible(item)
	return true

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_scroll_pressed = false
	# Let pointer scrolling stand. The first edit key only reveals a hidden field.
	if not settings_open or not event is InputEventKey or not event.pressed: return
	var key: int = event.keycode if event.keycode!=KEY_NONE else event.physical_keycode
	if key in [KEY_TAB,KEY_UP,KEY_DOWN]:
		_align_settings_focus.call_deferred()
	elif key in [KEY_LEFT,KEY_RIGHT,KEY_HOME,KEY_END,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]:
		if _reveal_settings_focus(): get_viewport().set_input_as_handled()

func _layout() -> void:
	var area := get_viewport().get_visible_rect().size
	var width := clampf(area.x * 0.30,330,440)
	settings_panel.position = Vector2(24,24)
	settings_panel.size = Vector2(width,area.y-88)
	feedback_panel.position = Vector2(24,24)
	feedback_panel.size = Vector2(minf(440,area.x-48),0)

func set_presentation(world_layer: int, contrast: bool = false) -> void:
	_presentation_world = world_layer
	_presentation_contrast = contrast
	if not is_instance_valid(settings_panel): return
	var colors: Dictionary = Palette.colors(world_layer,contrast)
	var drawer := Palette.panel(colors)
	drawer.set_corner_radius_all(14)
	drawer.border_width_right = 0
	drawer.content_margin_right = 1
	drawer.shadow_color = Color(colors.face.darkened(0.7),0.3)
	drawer.shadow_size = 8
	settings_panel.add_theme_stylebox_override("panel",drawer)
	_style_settings(settings_panel,colors)
	_heading.add_theme_font_override("font",Tokens.font(false,550))
	_heading.queue_redraw()
	_help.add_theme_color_override("font_color",colors.secondary)
	_scroll_hint.add_theme_color_override("font_color",colors.accent if not contrast else colors.ink)
	_scroll_hint.queue_redraw()
	_update_scroll_hint()
	var bar := settings_scroll.get_v_scroll_bar()
	for state in ["grabber","grabber_highlight","grabber_pressed"]:
		var thumb := Tokens.flat(colors.accent if state!="grabber" else Color(colors.secondary,0.72))
		thumb.set_corner_radius_all(4)
		thumb.content_margin_left = 4
		thumb.content_margin_right = 4
		bar.add_theme_stylebox_override(state,thumb)
	var chip := Tokens.flat(Color(colors.accent,0.14))
	# Give the speaker its own strip outside the centered text bounds.
	chip.expand_margin_left = 27
	chip.expand_margin_right = 8
	chip.set_corner_radius_all(13)
	for badge in [_sound_status,_restored_sound]:
		badge.add_theme_stylebox_override("normal",chip)
		badge.add_theme_color_override("font_color",colors.ink if contrast else colors.accent)
		badge.queue_redraw()
	for key in _slider_rows: _style_slider(key)

func _style_settings(node: Node, colors: Dictionary) -> void:
	if node is Control:
		node.add_theme_font_override("font",Tokens.font())
		for role in ["font_color","font_hover_color","font_focus_color","font_pressed_color"]:
			node.add_theme_color_override(role,colors.ink)
		node.add_theme_color_override("font_disabled_color",colors.disabled)
		if node is Label: node.add_theme_font_size_override("font_size",clampi(node.get_theme_font_size("font_size"),16,22))
		if node is Check:
			# The frozen check's bottom rule would cut across the rounded frame.
			var local := colors.duplicate()
			local.seam = Color.TRANSPARENT
			node.set_palette(local)
		elif node.has_method("set_palette"): node.set_palette(colors)
		if node is CheckButton:
			node.add_theme_font_size_override("font_size",20)
			node.add_theme_color_override("font_hover_pressed_color",colors.ink)
			for role in ["checked","unchecked"]:
				var icon := _switch_icon(colors,role=="checked")
				node.add_theme_icon_override(role,icon)
				node.add_theme_icon_override(role+"_disabled",icon)
			_style_check(node)
	for child in node.get_children(): _style_settings(child,colors)

func _values(values: Dictionary) -> Dictionary:
	var result: Dictionary = DEFAULTS.duplicate()
	for key in SETTINGS_KEYS:
		if values.has(key): result[key] = values[key]
	for key in ["master","music","sfx"]: result[key] = clampf(float(result[key]),0,1)
	return result

func open_settings(values: Dictionary) -> void:
	if settings_open: return
	_return_focus = get_viewport().gui_get_focus_owner()
	_saved = _values(values)
	_draft = _saved.duplicate(true)
	_saved_options = _options.duplicate(true)
	settings_open = true
	_applying = false
	error_label.text = ""
	error_label.hide()
	_sync_controls()
	_refresh_sound_status(true)
	settings_panel.show()
	sliders.master.grab_focus()
	settings_scroll.scroll_vertical = 0

func _sync_controls() -> void:
	_updating = true
	for key in ["master","music","sfx"]: sliders[key].value = _draft[key]*100
	for key in ["muted","fullscreen"]: buttons[key].button_pressed = _draft[key]
	buttons.reduced_motion.button_pressed = _options.reduced_motion
	sliders.hint_strength.value = _options.hint_strength
	_updating = false
	_update_motion()

func _controls_changed(_unused: Variant) -> void:
	if _updating or not settings_open or _applying: return
	for key in ["master","music","sfx"]: _draft[key] = sliders[key].value/100.0
	for key in ["muted","fullscreen"]: _draft[key] = buttons[key].button_pressed
	set_accessibility({"reduced_motion":buttons.reduced_motion.button_pressed,"hint_strength":int(sliders.hint_strength.value)})
	_refresh_sound_status(true)
	settings_preview.emit(_draft.duplicate(true))

func _request_apply() -> void:
	if not settings_open or _applying: return
	_applying = true
	_set_editable(false)
	_refresh_sound_status(false)
	error_label.text = "正在保存…"
	error_label.show()
	settings_apply.emit(_draft.duplicate(true))

func settings_applied(values: Dictionary) -> void:
	if not settings_open or not _applying: return
	_saved = _values(values)
	_saved_options = _options.duplicate(true)
	_close_settings()

func settings_failed(message: String) -> void:
	if not settings_open: return
	_applying = false
	_sync_controls()
	_set_editable(true)
	_refresh_sound_status(false)
	error_label.text = message
	# The cancel target stays the same when the user edits and previews again.
	if _saved.muted:
		error_label.text += "\n选「应用」重试，取消将保留静音。"
	elif _saved.master==0:
		error_label.text += "\n原总音量为 0%，选「应用」重试。"
	error_label.show()
	buttons.apply.grab_focus()

func _set_editable(enabled: bool) -> void:
	for slider in sliders.values(): slider.editable = enabled
	for button in buttons.values():
		button.disabled = not enabled
		# MenuRow assigns the title tint during layout, including while saving.
		if button is SettingsAction: button._layout()

func cancel_settings() -> void:
	if not settings_open or _applying: return
	_draft = _saved.duplicate(true)
	set_accessibility(_saved_options)
	settings_preview.emit(_saved.duplicate(true))
	settings_cancel.emit()
	_close_settings()

func _close_settings() -> void:
	settings_open = false
	_scroll_pressed = false
	_applying = false
	_set_editable(true)
	settings_panel.hide()
	if is_instance_valid(_return_focus) and _return_focus.is_visible_in_tree(): _return_focus.grab_focus()
	else:
		var focused := get_viewport().gui_get_focus_owner()
		if focused: focused.release_focus()

func _unhandled_key_input(event: InputEvent) -> void:
	if settings_open and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		cancel_settings()
		get_viewport().set_input_as_handled()

func set_accessibility(options: Dictionary) -> void:
	_options = {"reduced_motion":bool(options.get("reduced_motion",false)),"hint_strength":clampi(int(options.get("hint_strength",1)),0,2)}
	_update_motion()
	_update_details()
	accessibility_changed.emit(_options.duplicate(true))

func _update_motion() -> void:
	for key in ["apply","cancel"]:
		if buttons.has(key): buttons[key].set_reduced_motion(_options.reduced_motion)

func set_authored_hint(key_hint: String, optional_hint: String) -> void:
	_key_hint = key_hint
	_hint = optional_hint
	_update_details()

func _update_details() -> void:
	if not is_instance_valid(detail_label): return
	detail_label.text = _hint
	detail_label.visible = _options.hint_strength == 2 and not _hint.is_empty()
	input_label.text = _key_hint
	input_label.visible = _options.hint_strength > 0 and not _key_hint.is_empty()
	if _mechanism_hint and (_options.hint_strength < 2 or _hint.is_empty()): _clear_feedback()

func bind_context(session_id: String, level_run_id: String) -> void:
	if _session == session_id and _run == level_run_id: return
	_session = session_id
	_run = level_run_id
	_last_event = -1
	_clear_feedback()
	set_authored_hint("", "")

func _clear_feedback() -> void:
	_active_identity = {}
	_active_contract_version = ""
	_mechanism_hint = false
	feedback_panel.hide()
	status_label.text = ""

func consume_event(event: Dictionary) -> void:
	# Only the versioned authoritative event port can start feedback. No geometry or key inference.
	if not _supported_event(event): return
	if _session.is_empty() or event.get("session_id") != _session or event.get("level_run_id") != _run: return
	if not event.get("event_id") is int or event.event_id <= _last_event: return
	_last_event = event.event_id
	var identity: Variant = event.get("presentation_identity")
	var semantic: String = event.get("semantic","")
	var phase: String = event.get("phase","")
	if semantic == "MOVE_APPLIED_NORMAL" and phase == "STARTED" and _mechanism_hint:
		_clear_feedback()
		return
	if phase in ["COMMITTED","INTERRUPTED"]:
		if identity is Dictionary and not _active_identity.is_empty() and identity == _active_identity and event.contract_version == _active_contract_version: _clear_feedback()
		return
	if semantic == "PERSPECTIVE_FALL_APPLIED" and phase == "STARTED" and event.get("reason_category") == "NONE":
		if not identity is Dictionary or not _valid_identity(identity): return
		var result: Variant = event.get("result")
		if not result is Dictionary or result.get("status") != 0 or not _has_safe_verdict(event.get("safety_verdict")) or not event.get("target_pose") is Dictionary: return
		_active_identity = identity.duplicate(true)
		_active_contract_version = event.contract_version
		_mechanism_hint = false
		status_label.text = "错视坠落中 · 操作暂锁"
		_update_details()
		feedback_panel.show()
	elif semantic == "ACTION_FEEDBACK" and phase == "FEEDBACK" and event.get("reason_category") == "MECHANISM_LOCKED" and _active_identity.is_empty():
		if _options.hint_strength == 2 and not _hint.is_empty():
			_mechanism_hint = true
			status_label.text = "机制尚未开放"
			_update_details()
			feedback_panel.show()
	# Typed EDGE, Busy, invalid/safety/unknown rejections never become blocked-road popups.

func _supported_event(event: Dictionary) -> bool:
	var schema: Variant = event.get("schema_version")
	var contract: Variant = event.get("contract_version")
	if not schema is int or not contract is String: return false
	if schema == 1 and contract == "game_feel.event.v1": return true
	if schema != 2 or contract != "game_feel.event.v2": return false
	var semantic: Variant = event.get("semantic")
	var phase: Variant = event.get("phase")
	if not semantic is String or not phase is String: return false
	if semantic == "ANIMATION_INTERRUPTED": return phase == "INTERRUPTED"
	if semantic != "PERSPECTIVE_FALL_APPLIED" or phase not in ["STARTED","COMMITTED"]: return false
	if phase == "COMMITTED": return true
	# Read only the known trajectory envelope;01 owns its geometry, validity and Safety proof.
	var trajectory: Variant = event.get("authorized_trajectory")
	if not trajectory is Dictionary: return false
	var version: Variant = trajectory.get("trajectory_version")
	return version is String and version == "pfall.departure_cubic.v1"

func _valid_identity(identity: Dictionary) -> bool:
	return identity.size() == 4 and identity.get("session_id") == _session and identity.get("level_run_id") == _run and identity.get("generation") is int and identity.get("attempt_id") is int

func _has_safe_verdict(verdict: Variant) -> bool:
	#01 owns Safety truth; the UI only reads its structured status and opaque evidence reference.
	if not verdict is Dictionary: return false
	var status: Variant = verdict.get("status")
	if not status is String or status != "SAFE": return false
	var issues: Variant = verdict.get("issues")
	var evidence_ref: Variant = verdict.get("evidence_ref")
	return issues is Array and issues.is_empty() and evidence_ref is Dictionary and not evidence_ref.is_empty()
