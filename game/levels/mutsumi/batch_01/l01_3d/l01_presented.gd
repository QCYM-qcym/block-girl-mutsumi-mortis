extends "res://game/levels/mutsumi/batch_01/content_level.gd"
## L01-only presentation attachment. The inherited level owns every action.
const Presenter3D = preload("res://game/levels/mutsumi/batch_01/l01_3d/presenter.gd")
const ApprovedHUD = preload("res://game/shell/visual_02/play_hud.gd")
const UITokens = preload("res://game/shell/visual_01/tokens.gd")
const Atmosphere = preload("res://game/levels/mutsumi/spatial_chapter/visuals/world_atmosphere.gd")
const StoneDetail = preload("res://game/levels/mutsumi/batch_01/levels_3d/stone_detail/stone_detail.gd")
const GateLight = preload("res://game/levels/mutsumi/batch_01/levels_3d/gate_light/gate_light.gd")
var _scenery: Node
var presenter: Node3D
var approved_hud: CanvasLayer
var legacy_hud: CanvasLayer
var visual_container: SubViewportContainer
var visual_viewport: SubViewport
var using_3d := true
var _showing_rejection := false

func _create_presenter() -> Node3D:
	return Presenter3D.new()

func _ready() -> void:
	super._ready()
	for child in get_children():
		if child is CanvasLayer:
			legacy_hud = child
			break
	visual_container = SubViewportContainer.new()
	visual_container.name = "L01Presentation3D"
	visual_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visual_container.z_index = -5
	visual_container.stretch = true
	add_child(visual_container)
	visual_viewport = SubViewport.new()
	visual_viewport.name = "PresentationViewport"
	visual_viewport.own_world_3d = true
	visual_viewport.handle_input_locally = false
	visual_viewport.msaa_3d = Viewport.MSAA_4X
	visual_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	visual_container.add_child(visual_viewport)
	presenter = _create_presenter()
	presenter.name = "L01Presenter3D"
	visual_viewport.add_child(presenter)
	presenter.bind(graph, mover, view, content)
	var highlights := preload("res://game/levels/mutsumi/batch_01/levels_3d/actor_highlights.gd").new()
	add_child(highlights)
	highlights.bind(self)
	var stone_detail := StoneDetail.new()
	add_child(stone_detail)
	stone_detail.bind(self)
	var contact := preload("res://game/levels/mutsumi/batch_01/levels_3d/contact_shadow.gd").new()
	add_child(contact)
	contact.bind(self)
	var gate_light := GateLight.new()
	add_child(gate_light)
	gate_light.bind(self)
	if content.gate_enabled:
		var plate_detail := preload("res://game/levels/mutsumi/batch_01/levels_3d/plate_detail/plate_detail.gd").new()
		add_child(plate_detail)
		plate_detail.bind(self)
	var gl_arch := preload("res://game/levels/mutsumi/batch_01/levels_3d/gl_arch/gl_arch.gd").new()
	add_child(gl_arch)
	gl_arch.bind(self)
	var gl_switch := preload("res://game/levels/mutsumi/batch_01/levels_3d/gl_switch/gl_switch.gd").new()
	add_child(gl_switch)
	gl_switch.bind(self)
	_scenery = Atmosphere.new()
	presenter.add_child(_scenery)
	_scenery.bind_classic(presenter)
	approved_hud = ApprovedHUD.new()
	approved_hud.name = "ApprovedL01HUD"
	add_child(approved_hud)
	approved_hud.bind(self)
	mover.move_blocked.connect(_show_blocked)
	# Both notices describe a refused action at this pose. The inherited
	# Shift handler owns its own wording and duration.
	controls.shift_rejected.connect(func(): _showing_rejection = true)
	layout()
	display_3d(true)

func display_3d(enabled: bool) -> void:
	using_3d = enabled
	board.visible = not enabled
	RenderingServer.set_default_clear_color(UITokens.COLORS.water if enabled else Color("172327"))
	if legacy_hud:
		legacy_hud.visible = not enabled
	if approved_hud:
		approved_hud.set_active(enabled)
		approved_hud.sync()
	if visual_container:
		visual_container.visible = enabled

func layout() -> void:
	# A replacement level can resize the Window before this detached view is freed.
	if not is_inside_tree():
		return
	super.layout()
	if visual_container:
		var area := get_viewport_rect().size
		visual_container.position = Vector2.ZERO
		visual_container.size = area
		presenter.sync(0.0)

func set_level_paused(value: bool) -> void:
	if value: _clear_rejection()
	if presenter and presenter.has_method("set_annotations_enabled"):
		presenter.set_annotations_enabled(not value)
	if approved_hud: approved_hud.set_active(using_3d and not value)
	if legacy_hud: legacy_hud.visible = not using_3d and not value

func apply_accessibility(options: Dictionary) -> void:
	if presenter: presenter.set_reduced_motion(bool(options.get("reduced_motion",false)))
	if approved_hud: approved_hud.apply_accessibility(options)
	if _scenery: _scenery.set_dynamic_enabled(not options.get("reduced_motion",false))

func _show_blocked(_direction: Vector2i) -> void:
	if using_3d and is_inside_tree() and approved_hud.visible:
		_showing_rejection = true
		feedback.text = "此处无法通过。"
		feedback_left = 1.15

func _clear_rejection() -> void:
	if _showing_rejection:
		_showing_rejection = false
		feedback_left = 0.0
		feedback.hide()

func _process(delta: float) -> void:
	super._process(delta)
	if mover.phase != "idle" or view.busy or feedback_left <= 0:
		_clear_rejection()
	if presenter:
		presenter.sync(delta)
	if approved_hud:
		approved_hud.sync()

func reset_level() -> void:
	_clear_rejection()
	super.reset_level()
	if presenter:
		presenter.reset_visuals()
	if approved_hud:
		approved_hud.sync()
