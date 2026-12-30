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
	var title := Tokens.label("设置",22)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	column.add_child(title)
	settings_scroll = ScrollContainer.new()
	settings_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	settings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	settings_scroll.follow_focus = true
	settings_scroll.resized.connect(_reveal_settings_focus,CONNECT_DEFERRED)
	column.add_child(settings_scroll)
	var fields := VBoxContainer.new()
	fields.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fields.add_theme_constant_override("separation",14)
	fields.child_entered_tree.connect(_bind_check)
	settings_scroll.add_child(fields)
	var slider_list := VBoxContainer.new()
	slider_list.add_theme_constant_override("separation",10)
	fields.add_child(slider_list)
	for pair in [["master","总音量"],["music","音乐音量"],["sfx","音效音量"],["hint_strength","提示强度"]]:
		_add_slider(slider_list,pair[0],pair[1])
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
	var input_help := Tokens.label("Tab 切换　← → 调整或拖动滑块\n空格切换开关　Esc 取消\n选中「应用」后按 Enter 保存。",16)
	input_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(input_help)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation",12)
	column.add_child(footer)
	for pair in [["apply","应用"],["cancel","取消"]]:
		var row := Row.new()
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
	_slider_rows[key] = {"panel":panel,"amount":amount}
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
	var frame := Tokens.flat(colors.hover if focused else Color.TRANSPARENT)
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
	var chip := Tokens.flat(highlight if focused else colors.edge)
	chip.set_corner_radius_all(6)
	amount.add_theme_stylebox_override("normal",chip)
	amount.add_theme_color_override("font_color",Color(colors.face,1.0) if focused else colors.ink)

func _bind_check(control: Node) -> void:
	# The host adds the remaining switches to this list after _ready.
	if not control is CheckButton: return
	control.clip_contents = true
	control.focus_entered.connect(_style_check.bind(control))
	control.focus_exited.connect(_style_check.bind(control))

func _style_check(control: CheckButton) -> void:
	# Native focus decoration may be suppressed after a mouse click or mode change.
	var colors := Palette.colors(_presentation_world,_presentation_contrast)
	var focused := control.has_focus() and not control.disabled
	var plain := Tokens.flat(Color.TRANSPARENT)
	var active := Tokens.flat(colors.hover)
	for box in [plain,active]:
		box.content_margin_left = 12
		box.content_margin_right = 10
		box.set_corner_radius_all(9)
	if focused:
		active.border_color = colors.ink if _presentation_contrast else colors.accent
		active.set_border_width_all(2)
	for state in ["normal","pressed","hover","hover_pressed"]:
		control.add_theme_stylebox_override(state,active if focused or state.begins_with("hover") else plain)
	control.add_theme_stylebox_override("disabled",plain)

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
	# Let pointer scrolling stand. The first edit key only reveals a hidden field.
	if not settings_open or not event is InputEventKey or not event.pressed: return
	var key: int = event.keycode if event.keycode!=KEY_NONE else event.physical_keycode
	if key in [KEY_LEFT,KEY_RIGHT,KEY_HOME,KEY_END,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]:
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
	settings_panel.add_theme_stylebox_override("panel",Palette.panel(colors))
	_style_settings(settings_panel,colors)
	for key in _slider_rows: _style_slider(key)

func _style_settings(node: Node, colors: Dictionary) -> void:
	if node is Control:
		node.add_theme_font_override("font",Tokens.font())
		for role in ["font_color","font_hover_color","font_focus_color","font_pressed_color"]:
			node.add_theme_color_override(role,colors.ink)
		node.add_theme_color_override("font_disabled_color",colors.disabled)
		if node is Label: node.add_theme_font_size_override("font_size",clampi(node.get_theme_font_size("font_size"),16,22))
		if node.has_method("set_palette"): node.set_palette(colors)
		if node is CheckButton: _style_check(node)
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
	settings_preview.emit(_draft.duplicate(true))

func _request_apply() -> void:
	if not settings_open or _applying: return
	_applying = true
	_set_editable(false)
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
	error_label.text = message
	error_label.show()
	buttons.apply.grab_focus()

func _set_editable(enabled: bool) -> void:
	for slider in sliders.values(): slider.editable = enabled
	for button in buttons.values(): button.disabled = not enabled

func cancel_settings() -> void:
	if not settings_open or _applying: return
	_draft = _saved.duplicate(true)
	set_accessibility(_saved_options)
	settings_preview.emit(_saved.duplicate(true))
	settings_cancel.emit()
	_close_settings()

func _close_settings() -> void:
	settings_open = false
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
