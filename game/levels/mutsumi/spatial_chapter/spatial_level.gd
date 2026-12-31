extends Node3D
## Formal Shell lifecycle around the existing spatial Host and authoritative Runtime.
const SpatialHost = preload("res://experiments/spatial_puzzle_batch_01/host/spatial_lab.gd")
const Maps = preload("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")
const Hud = preload("res://game/shell/visual_02/play_hud.gd")
const UITokens = preload("res://game/shell/visual_01/tokens.gd")
const RoadFinish = preload("res://game/levels/mutsumi/spatial_chapter/visuals/path_finish.gd")
const LandingEcho = preload("res://game/levels/mutsumi/spatial_chapter/visuals/landing_echo.gd")
const NumberedActor = preload("res://game/levels/mutsumi/spatial_chapter/visuals/numbered_actor.gd")
const MarkerLayout = preload("res://game/levels/mutsumi/spatial_chapter/visuals/marker_layout.gd")
const ChapterFraming = preload("res://game/levels/mutsumi/spatial_chapter/visuals/chapter_framing.gd")
const Atmosphere = preload("res://game/levels/mutsumi/spatial_chapter/visuals/world_atmosphere.gd")
const Accents = preload("res://game/levels/mutsumi/spatial_chapter/visuals/mechanism_accents.gd")
const Orientation = preload("res://foundation/orientation/discrete_orientation.gd")
const Geometry = preload("res://foundation/spatial/surface_geometry.gd")
var _contact_face := 0
var _upper_face := 0
const GUIDE := "res://game/levels/mutsumi/spatial_chapter/guidance/guide_zh.json"
const ContextGuide = preload("res://game/levels/mutsumi/spatial_chapter/guidance/contextual_guide.gd")
const FallPermission = preload("res://foundation/game_feel/fall_permission.gd")
const RuleTypes = preload("res://foundation/rules/rule_types.gd")
var _offer_edge_key := false
var _base_guide: Dictionary = {}
var _guide: Dictionary = {}
signal completed
signal pause_requested
signal presentation_committed
@export var map_id: StringName = &"orientation_loop_lab"
var host: Node3D
var hud: CanvasLayer
var _paused := false
var _resetting := false
var _closed := false
var _completed := false
var _epoch := 0
var _last_commit := 0
var _pending_goal: Dictionary = {}
var _edge_notice_left := 0.0
var _options := {"reduced_motion":false,"hint_strength":1,"contrast":false,"input_hints":true}

func _ready() -> void:
	# Cold Continue must use the same approved backdrop as entry after L05.
	RenderingServer.set_default_clear_color(UITokens.COLORS.water)
	host = SpatialHost.new()
	host.goal_caption = "终点"
	host.contextual_keys = true
	host.lab_id = map_id
	add_child(host)
	# Keep ambient light independent of the previous chapter on Compatibility.
	# Scope the default environment to this camera, never the shared World3D.
	if host.camera.environment == null and get_world_3d().environment == null:
		host.camera.environment = Environment.new()
	# The wrapper owns input routing; the Shell alone handles Escape.
	host.set_process_input(false)
	host.set_process_unhandled_key_input(false)
	host.status.hide()
	host.menu_requested.connect(_on_menu_requested)
	host.runtime.committed.connect(_on_committed)
	host.runtime.game_feel_event.connect(_on_feedback_event)
	_last_commit = host.runtime.get_commit_count()
	for module in [RoadFinish, LandingEcho, NumberedActor, ChapterFraming, MarkerLayout, Atmosphere, Accents]:
		var visual: Node = module.new()
		visual.name = module.resource_path.get_file().get_basename()
		if module == MarkerLayout: visual.enforce_readability = true
		add_child(visual)
		visual.bind(host)
	var book: Variant = JSON.parse_string(FileAccess.get_file_as_string(GUIDE))
	if book is Dictionary: _base_guide = book.get(String(map_id), {})
	_refresh_guidance(host.runtime.get_state())
	hud = Hud.new()
	add_child(hud)
	hud.bind(self)

func _on_feedback_event(event: Dictionary) -> void:
	if event.get("semantic") != "MOVE_REJECTED_EDGE":
		_edge_notice_left = 0.0
		return
	if not _options.reduced_motion or _closed or _paused or _resetting or _completed: return
	# Host consumes the event first. Only its admitted attempt owns a notice.
	var motion: Dictionary = host.presenter.snapshot()
	if motion.phase == "EDGE" and motion.presentation_identity == event.presentation_identity:
		_edge_notice_left = 1.2

func _process(delta: float) -> void:
	_edge_notice_left = maxf(0.0, _edge_notice_left - delta)
	if not _closed and is_instance_valid(hud): hud.sync()
	if not _pending_goal.is_empty(): _complete_if_current()

func _on_committed(state: Dictionary) -> void:
	if _closed or _resetting or _completed or not host.runtime.is_loaded(): return
	if state != host.runtime.get_state(): return
	var count: int = host.runtime.get_commit_count()
	if count <= _last_commit: return
	_last_commit = count
	# A Tween may rebuild the platform meshes after the normal finish pass.
	get_node("path_finish")._refresh()
	_refresh_guidance(state)
	# Native Tweens can commit after Node processing. Fit the rebuilt board
	# before the atmosphere's committed listener sizes the backdrop.
	hud.sync()
	presentation_committed.emit()
	get_node("chapter_framing").fit_board()
	get_node("marker_layout").layout_markers()
	var scope: Dictionary = host.runtime.get_presentation_scope()
	var result: Dictionary = host.presentation_goal(state)
	if result.ok and result.is_goal:
		# Let native Tween/Presenter completion unwind before Shell suspends us.
		_pending_goal = {"epoch":_epoch,"scope":scope,"count":count,"state":state.duplicate(true)}
		_complete_if_current.call_deferred()

func _complete_if_current() -> void:
	if _closed or not is_inside_tree() or _resetting or _completed or _pending_goal.is_empty(): return
	# Shell accepts completion while PLAYING. Keep the real committed Goal until
	# resume; a reset/unload or changed Runtime scope still retires this callback.
	if _paused: return
	var pending := _pending_goal
	if pending.epoch != _epoch or not host.runtime.is_loaded() or host.runtime.get_presentation_scope() != pending.scope or host.runtime.get_commit_count() != pending.count or host.runtime.get_state() != pending.state:
		_pending_goal = {}
		return
	# Commit may precede decorative landing. Observe the existing native motions;
	# Shell suspension must not freeze a still-active Presenter or Tween.
	if not host.runtime.is_idle() or host.presenter.snapshot().phase != "IDLE": return
	if not host._camera_motion.is_empty() or not host._shift_identity.is_empty(): return
	_pending_goal = {}
	_completed = true
	completed.emit()

func reset_level() -> void:
	if _closed or not is_instance_valid(host): return
	_resetting = true
	_edge_notice_left = 0.0
	_epoch += 1
	_completed = false
	_pending_goal = {}
	host.presenter.release_edge_intent()
	host.reset_lab()
	_refresh_guidance(host.runtime.get_state())
	_last_commit = host.runtime.get_commit_count()
	_resetting = false
	set_level_paused(false)
	if is_instance_valid(hud): hud.sync()

func set_level_paused(value: bool) -> void:
	_paused = value
	if value: _edge_notice_left = 0.0
	# The Shell owns foreground UI while paused or showing level completion.
	if is_instance_valid(hud): hud.set_active(not value)
	if _closed or not is_instance_valid(host): return
	if value: host.presenter.release_edge_intent()
	host.set_lab_paused(value)
	# Keep platform art in the scene, but retire floating help behind the Shell.
	var marks := host.geometry_root.get_node_or_null("ActionMarkers") as Node3D
	if marks != null: marks.visible = not value
	if value: get_node("marker_layout").suspend_guides()
	if not value and not _pending_goal.is_empty(): _complete_if_current.call_deferred()

func _on_menu_requested() -> void:
	if _closed or _resetting or _paused: return
	set_level_paused(true)
	pause_requested.emit()

func _unhandled_key_input(event: InputEvent) -> void:
	if _closed or _resetting or _paused or _completed or not is_instance_valid(host): return
	if not event is InputEventKey or not event.pressed or event.echo: return
	var key: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if key == KEY_ESCAPE: return
	if key == KEY_R:
		reset_level()
		get_viewport().set_input_as_handled()
		return
	if not _pending_goal.is_empty(): return
	if key == KEY_H and not _can_toggle_hint():
		get_viewport().set_input_as_handled()
		return
	host._unhandled_key_input(event)

func _input(event: InputEvent) -> void:
	if _closed or _resetting or _paused or not is_instance_valid(host): return
	host._input(event)

func apply_settings(values: Dictionary) -> void:
	if not _closed and is_instance_valid(host) and is_instance_valid(host.audio_bridge):
		host.audio_bridge.director.apply_settings(values)

func set_reduced_motion(value: bool) -> void:
	_options.reduced_motion = value
	if not value: _edge_notice_left = 0.0
	if not _closed and is_instance_valid(host): host.set_reduced_motion(value)

func apply_accessibility(options: Dictionary) -> void:
	for key in _options:
		if options.has(key): _options[key] = options[key]
	set_reduced_motion(_options.reduced_motion)
	if is_instance_valid(hud): hud.sync()

func _refresh_guidance(state: Dictionary) -> void:
	var level: Dictionary = host.runtime.get_level()
	_guide = ContextGuide.describe(map_id,level,state,host.presentation_goal(state))
	if _guide.is_empty(): _guide = _base_guide
	# Ask the existing rule once per committed snapshot. The marker names
	# the edge, while the footer suggests only actions available from here.
	_offer_edge_key = false
	if host.show_edge_key:
		var result := FallPermission.evaluate(level,state,{"kind":0,"face_axis":2})
		_offer_edge_key = result.status == RuleTypes.TransitionStatus.APPLIED
		if not _offer_edge_key:
			_guide = _guide.duplicate()
			_guide.hint = "按 Q/E 转动视角，观察岔路与远处平台的位置。"
	# Use the committed pose and formal support normal. Never infer a lock
	# state from a number, or sample the moving mesh during a roll.
	_contact_face = 0
	_upper_face = 0
	if map_id not in [&"orientation_loop_lab",&"face_lock_lab",&"rubik_spatial_puzzle_01"]: return
	var pose: Dictionary = host.project_pose(state.player)
	if not pose.ok: return
	for number in 6:
		var normal: Vector3i = Geometry.face_frame(number).normal
		var direction := Orientation.apply(state.player.orientation, normal)
		if direction == -Vector3i(pose.support_normal):
			_contact_face = number + 1
		elif direction == Vector3i(pose.support_normal):
			_upper_face = number + 1

func get_world_label() -> String:
	if not is_instance_valid(host) or not host.runtime.is_loaded(): return ""
	return "表世界" if host.runtime.get_state().player.location.layer == 0 else "里世界"

func _can_toggle_hint() -> bool:
	return _options.hint_strength > 0 and not _guide.get("hint","").is_empty()

func get_hint_presentation() -> Dictionary:
	var controls := "WASD / 方向键：翻滚"
	if _offer_edge_key: controls += "   F：尝试前进"
	controls += "   Q/E：视角"
	if is_instance_valid(host) and host.show_shift_key: controls += "   Space：转换"
	controls += "   R：重置   Esc：暂停"
	if _can_toggle_hint(): controls += "   H：提示"
	var description: Dictionary = Maps.describe(map_id)
	var state: Dictionary = host.runtime.get_state() if is_instance_valid(host) and host.runtime.is_loaded() else {}
	var lines: PackedStringArray = host.status.text.split("\n") if is_instance_valid(host) else PackedStringArray()
	var feedback := lines[3] if lines.size() > 3 else ""
	if feedback.is_empty() and _edge_notice_left > 0.0:
		feedback = "前方无路。"
	return {"title":description.get("title", ""),"objective":_guide.get("objective",description.get("objective", "")),
		"hint":_guide.get("hint",description.get("hint", "")),"hint_visible":is_instance_valid(host) and host._hint_visible and _can_toggle_hint(),
		"camera_quadrant":state.get("camera_quadrant", 0),"contact_face":_contact_face,
		"upper_face":_upper_face,
		"feedback":feedback,
		"controls":controls,
		"hint_strength":_options.hint_strength,"input_hints":_options.input_hints,"contrast":_options.contrast}

func _exit_tree() -> void:
	_closed = true
	_epoch += 1
	_pending_goal = {}
	if is_instance_valid(host):
		host.set_process_input(false)
		host.set_process_unhandled_key_input(false)
		if host.runtime.committed.is_connected(_on_committed): host.runtime.committed.disconnect(_on_committed)
		if host.runtime.game_feel_event.is_connected(_on_feedback_event): host.runtime.game_feel_event.disconnect(_on_feedback_event)
		host._close("UNLOAD")

# Read-only UI facade, separate from the game-feel Runtime/Presenter contract.
func get_presentation_world() -> int:
	if _closed or not is_instance_valid(host) or not host.runtime.is_loaded(): return -1
	return int(host.runtime.get_state().player.location.layer)
