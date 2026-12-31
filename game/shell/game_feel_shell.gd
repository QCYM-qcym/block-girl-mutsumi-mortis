extends "res://game/shell/game_shell.gd"
## 00 wiring only; approved Shell remains the lifecycle/progress owner.
const FeelHost = preload("res://game/shell/game_feel_host.gd")
const SpatialLevel = preload("res://game/levels/mutsumi/spatial_chapter/spatial_level.gd")
const ResultFraming = preload("res://game/levels/mutsumi/batch_01/levels_3d/result_framing.gd")
var result_framing := ResultFraming.new()
var pause_framing := preload("res://game/shell/visual_02/pause_framing.gd").new()
var game_feel
var _closing_settings_for_quit := false
var _quit_requested := false
var _classic_replay := false
var _next_result := false
var _final_menu := false
func _ready() -> void:
	super._ready()
	game_feel=FeelHost.new();add_child(game_feel);game_feel.bind_shell(self)
	add_child(result_framing)
	result_framing.bind(self)
	add_child(pause_framing)

func resume_game() -> void:
	if state == State.PAUSED and not settings_open: pause_framing.restore()
	super.resume_game()

func start_next_level() -> void:
	# A failed save returns without entering PLAYING or touching the result.
	_next_result = state == State.LEVEL_COMPLETE
	super.start_next_level()
	_next_result = false

func show_main_menu() -> void:
	_final_menu = state == State.LEVEL_COMPLETE and catalog.next_id(current_id) == ""
	super.show_main_menu()
	_final_menu = false

func start_level(id: String) -> void:
	# Legacy standalone levels resize their Window in _ready; shared Host owns its viewport.
	pause_framing.restore()
	var window:=get_window()
	var previous_size:=window.size
	var previous_min:=window.min_size
	super.start_level(id)
	window.min_size=previous_min
	if window.mode==Window.MODE_WINDOWED: window.size=previous_size
func open_settings() -> void:
	if game_feel: game_feel.open_settings()
	else: super.open_settings()
func save_settings() -> void:
	if game_feel: game_feel.ui.buttons.apply.pressed.emit()
	else: super.save_settings()
func cancel_settings() -> void:
	if game_feel: game_feel.ui.cancel_settings()
	else: super.cancel_settings()
func reset_current() -> void:
	if state not in [State.PAUSED,State.LEVEL_COMPLETE]: return
	pause_framing.restore()
	# Spatial replay rebuilds its own music director. Retire the cue in _set_state.
	_classic_replay = state == State.LEVEL_COMPLETE and adapter.kind == "p01"
	if game_feel: game_feel.prepare_reset(_classic_replay or (state == State.LEVEL_COMPLETE and adapter.level is SpatialLevel))
	super.reset_current()
	_classic_replay = false
func request_quit() -> void:
	if _quit_requested: return
	if settings_open:
		_closing_settings_for_quit=true
		cancel_settings()
		_closing_settings_for_quit=false
	if dirty and not _save_progress(): return
	_quit_requested=true
	# Run the same scene-unload boundary before quitting, including native interruption/audio cleanup.
	_leave_level()
	# Let queued scene destruction and the audio mixer retire their WAV playbacks
	# before the engine tears down ObjectDB. No SaveStore semantics change.
	await get_tree().process_frame
	await get_tree().create_timer(0.12).timeout
	get_tree().quit()
func _on_setting_preview(key: String,value: Variant) -> void:
	if game_feel and game_feel.ui.settings_open:
		if game_feel.ui.sliders.has(key): game_feel.ui.sliders[key].value=float(value)*100.0
		elif game_feel.ui.buttons.has(key): game_feel.ui.buttons[key].button_pressed=value
	else: super._on_setting_preview(key,value)
func _leave_level() -> void:
	pause_framing.restore()
	# Menu navigation shares the same music and selection cue. Actual level
	# unload, lab entry and application shutdown still retire all voices.
	if game_feel:
		var menu_only := not _quit_requested and adapter.level == null and state in [State.MAIN_MENU, State.LEVEL_SELECT]
		game_feel.leave_level(menu_only or (_final_menu and not _quit_requested))
	super._leave_level()
func _set_state(value: State) -> void:
	# Consume the intent only on a successful route. Spatial replay keeps
	# its own paused pair and still retires the Shell cue immediately.
	var handoff := state == State.LEVEL_COMPLETE and not _quit_requested and (
		(_next_result and value == State.PLAYING) or (_final_menu and value == State.MAIN_MENU))
	if game_feel:
		if handoff: game_feel.audio.clear_for_result_handoff()
		elif state == State.LEVEL_COMPLETE and value == State.PLAYING:
			if _classic_replay: game_feel.audio.clear_for_classic_replay()
			else: game_feel.audio.clear()
	super._set_state(value)
	if game_feel: game_feel.shell_state_changed(handoff)
func _render_state() -> void:
	if game_feel and game_feel.lab_active:
		if state==State.PAUSED: view.show_screen("pause",{"title":"错视实验"})
		else: view.show_screen("playing")
	else: super._render_state()
func _on_action(action: String,id: String) -> void:
	if game_feel and settings_open:
		if action=="quit": request_quit()
		return
	if game_feel and game_feel.lab_active and action=="reset":
		reset_current();game_feel.shell_state_changed()
	else: super._on_action(action,id)
