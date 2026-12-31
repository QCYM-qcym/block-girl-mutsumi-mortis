extends Node
## Local audio consumer; all gameplay authority and persistence stay with the host.
signal cue_played(cue: String, identity: Variant)
signal diagnostic(issue: String)
const Policy = preload("res://game/feel/audio/event_policy.gd")
const MUSIC_CUES := ["menu", "surface", "inner", "discovery", "complete"]
const SFX_CUES := ["cube_roll", "cube_contact", "edge_lean", "edge_recoil", "fall_start", "fall_whoosh", "landing_impact", "perspective_connect", "perspective_disconnect", "world_shift", "goal", "ui_select", "ui_back"]
# Leave room for the completion music that starts alongside this one-shot.
const GOAL_SFX_TRIM_DB := -3.0
const SHIFT_SFX := "sfx:world_shift"
const DISCONNECT_SFX := "sfx:perspective_disconnect"
const DUCK_DB := 6.0
const DUCK_HOLD := 0.20
const DUCK_END := DUCK_HOLD + 0.16
var _duck_elapsed := -1.0
const BASE_DB := {"Master": 0.0, "Ambience": -12.0, "SFX": -6.0}
const SETTING_BUSES := {"master": "Master", "music": "Ambience", "sfx": "SFX"}
var manifest_path := "res://production/experimental/game_feel_01/audio/manifest.json"
var _policy = Policy.new()
var _players: Dictionary = {}
var _trims: Dictionary = {}
var _tags: Dictionary = {}
var _issues: Array[String] = []
var _counts: Dictionary = {}
var _ui_seen: Dictionary = {}
var _clock := 0.0
var _paused := false
var _context := "none"
var _world := 0
var _blend := 0.0
# Independent envelopes keep a partial fade-in intact when the destination changes.
const ENTRY_SECONDS := 0.60
const CROSSFADE_SECONDS := 0.60
const SHIFT_SECONDS := 0.65
const RESULT_RELEASE_SECONDS := 0.26
const REPLAY_FADE_SECONDS := 0.45
var _replay_remaining := 0.0
var _bed := 0.0
var _exploration_mix := 0.0
var _epoch := 0
var _queued: Array[Dictionary] = []
var _settings := {"master": 1.0, "music": 1.0, "sfx": 1.0, "muted": false}

func _ready() -> void:
	if not FileAccess.file_exists(manifest_path):
		_note("missing audio manifest: " + manifest_path)
		return
	var manifest = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	if not manifest is Dictionary or manifest.get("schema_version") != 1:
		_note("unsupported audio manifest")
		return
	for category in ["music", "sfx"]:
		var entries = manifest.get(category, {})
		if not entries is Dictionary:
			_note("invalid manifest category: " + category)
			continue
		for cue in MUSIC_CUES if category == "music" else SFX_CUES:
			var key: String = category + ":" + cue
			var player := AudioStreamPlayer.new()
			player.name = category + "_" + cue
			player.max_polyphony = 1
			player.bus = "Ambience" if category == "music" else "SFX"
			add_child(player)
			_players[key] = player
			_trims[key] = 0.0
			var entry = entries.get(cue)
			if not entry is Dictionary:
				_note("missing manifest entry: " + key)
				continue
			var path = entry.get("path", "")
			if not path is String or path.is_empty():
				_note("missing audio resource: " + str(path))
				continue
			# Source projects ship PCM. Exported packs expose only the imported WAV.
			var stream: AudioStreamWAV
			var raw := FileAccess.file_exists(path)
			if raw:
				stream = AudioStreamWAV.load_from_file(path)
			elif ResourceLoader.exists(path):
				stream = ResourceLoader.load(path) as AudioStreamWAV
			else:
				_note("missing audio resource: " + path)
				continue
			if stream == null:
				_note("unreadable WAV: " + path)
				continue
			var frames := roundi(stream.get_length() * stream.mix_rate)
			if frames <= 0 or frames != int(entry.get("frame_count", 0)) or stream.mix_rate != int(manifest.get("sample_rate", 0)):
				_note("WAV frame count or sample rate mismatch: " + path)
				continue
			if entry.get("loop", false):
				var first := int(entry.get("loop_start_frame", 0))
				var end := int(entry.get("loop_end_frame", frames))
				if first < 0 or first >= end or end > frames:
					_note("invalid WAV loop: " + path)
					continue
				if not raw:
					# Keep ResourceLoader's cached stream immutable for other players.
					stream = stream.duplicate() as AudioStreamWAV
				stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
				stream.loop_begin = first
				stream.loop_end = end
			player.stream = stream
			_trims[key] = float(entry.get("gain_db", -6.0))
			if key == "sfx:goal":
				_trims[key] += GOAL_SFX_TRIM_DB
			player.volume_db = _trims[key]
	_update_music()

func _process(delta: float) -> void:
	if _paused: return
	_clock += delta
	if _duck_elapsed >= 0.0:
		_update_shift_duck(delta)
	if _replay_remaining > 0.0:
		var result: AudioStreamPlayer = _players["music:complete"]
		if delta >= _replay_remaining or not result.playing:
			_stop("music:complete")
		else:
			_replay_remaining -= delta
			_gain("music:complete", smoothstep(0.0, REPLAY_FADE_SECONDS, _replay_remaining))
	# A loading stall should not consume an entire transition in one gain update.
	var step := minf(delta, 0.05)
	if _context == "none":
		# Hold the outgoing chord and world while the result cue takes over.
		_bed = move_toward(_bed, 0.0, step / RESULT_RELEASE_SECONDS)
	else:
		_bed = move_toward(_bed, 1.0, step / ENTRY_SECONDS)
		_exploration_mix = move_toward(_exploration_mix, float(_context == "exploration"), step / CROSSFADE_SECONDS)
		if _context == "exploration":
			_blend = move_toward(_blend, float(_world), step / SHIFT_SECONDS)
	_update_music()
	if _bed == 0.0 or _exploration_mix == 1.0:
		_stop("music:menu")
	if _bed == 0.0 or _exploration_mix == 0.0:
		_stop("music:surface")
		_stop("music:inner")

func consume_event(event: Dictionary) -> void:
	if _paused and not event.get("phase") in ["COMMITTED", "INTERRUPTED"]: return
	var action: Dictionary = _policy.consume(event, _clock)
	for issue in action.issues: _note(issue)
	if action.stop_identity is Dictionary and _has_live_identity(action.stop_identity): _epoch += 1
	if action.stop_identity is Dictionary: _stop_identity(action.stop_identity)
	if not action.accepted: return
	if event.get("phase") == "INTERRUPTED":
		_drop_queued(event.presentation_identity)
		return
	if _paused:
		if not action.cues.is_empty(): _queued.append({"action": action, "event": event.duplicate(true)})
		return
	_deliver(action, event)

func _deliver(action: Dictionary, event: Dictionary) -> void:
	if action.cues.is_empty(): return
	_epoch += 1
	if action.world_id is int: set_music("exploration", action.world_id)
	var epoch := _epoch
	for cue in action.cues:
		# A synchronous observer may clear/cancel/start something new during emit.
		if epoch != _epoch: break
		_play("sfx:" + cue, event.presentation_identity)

func play_ui(cue: String, cue_identity: Variant) -> void:
	if _paused: return
	if not ((cue_identity is String and not cue_identity.is_empty()) or (cue_identity is Dictionary and not cue_identity.is_empty())):
		_note("UI cue requires a stable identity")
		return
	if cue_identity is Dictionary and not _policy.allows_external_identity(cue_identity): return
	var alias: String = {"select": "ui_select", "back": "ui_back", "complete": "goal"}.get(cue, cue)
	if not alias in SFX_CUES and alias != "discovery":
		_note("unknown UI/presentation cue: " + cue)
		return
	var key := _ui_key(alias, cue_identity)
	if _ui_seen.has(key): return
	_ui_seen[key] = true
	if _ui_seen.size() > 4096: _ui_seen.erase(_ui_seen.keys()[0])
	_epoch += 1
	var epoch := _epoch
	if alias == "goal":
		set_music("none")
		_play("sfx:goal", cue_identity)
		if epoch == _epoch: _play("music:complete", cue_identity)
	elif alias == "discovery":
		_play("music:discovery", cue_identity)
	else:
		_play("sfx:" + alias, cue_identity)

func apply_settings(values: Dictionary) -> void:
	# Same keys and base gains as game/shell/settings.gd; no Save/Window writes.
	for key in SETTING_BUSES:
		if not values.has(key): continue
		var value = values[key]
		if not (value is int or value is float) or not is_finite(float(value)):
			_note("invalid volume: " + key)
			continue
		_settings[key] = clampf(float(value), 0.0, 1.0)
	if values.get("muted") is bool: _settings.muted = values.muted
	for key in SETTING_BUSES:
		var bus: String = SETTING_BUSES[key]
		var index := AudioServer.get_bus_index(bus)
		if index < 0:
			_note("missing existing audio bus: " + bus)
			continue
		var amount: float = _settings[key]
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(amount, 0.0001)) + BASE_DB[bus])
		AudioServer.set_bus_mute(index, amount <= 0 or (key == "master" and _settings.muted))

func set_paused(value: bool) -> void:
	if value == _paused: return
	_paused = value
	for player: AudioStreamPlayer in _players.values(): player.stream_paused = value
	if not value:
		var pending := _queued.duplicate(true)
		_queued.clear()
		for item in pending:
			if _policy.allows_external_identity(item.event.presentation_identity): _deliver(item.action, item.event)

func cancel(identity: Dictionary) -> void:
	if _policy.is_active(identity) or _has_live_identity(identity): _epoch += 1
	_policy.cancel(identity)
	_stop_identity(identity)
	_drop_queued(identity)

# Only for an explicit classic result -> replay, immediately before the
# host routes exploration. Never restart an expired cue or extend a fade.
func clear_for_classic_replay() -> void:
	clear_for_result_handoff()

# Preserve only the original, still-playing one-shot. All run identities
# and queued sounds are retired even when the music crosses this boundary.
func clear_for_result_handoff() -> void:
	var result: AudioStreamPlayer = _players.get("music:complete")
	var keep := not _paused and result != null and result.playing
	if keep and _replay_remaining == 0.0:
		_replay_remaining = REPLAY_FADE_SECONDS
	_clear_players(keep)

func clear() -> void:
	_clear_players(false)

func _clear_players(keep_result: bool) -> void:
	_epoch += 1
	_policy.clear()
	# A pause and a level unload can arrive in one frame. Serialize the stop
	# batch with the mixer so a pending pause cannot race playback retirement.
	# Never resume a paused voice or dispatch any cues while holding the lock.
	var paused_teardown := _paused and is_inside_tree()
	if paused_teardown: AudioServer.lock()
	for key in _players:
		if keep_result and key == "music:complete": continue
		_stop(key)
	if paused_teardown: AudioServer.unlock()
	_tags.clear()
	_queued.clear()
	_context = "none"
	_bed = 0.0
	_exploration_mix = 0.0
	_update_music()

func _exit_tree() -> void:
	clear()

func set_music(context: String, world_id: int = 0, carry_result: bool = false) -> void:
	if not context in ["none", "menu", "exploration"] or not world_id in [0, 1]:
		_note("invalid music context/world")
		return
	if not carry_result and context != "exploration" and _replay_remaining > 0.0:
		_stop("music:complete")
	if _context == context:
		_world = world_id
		return
	_context = context
	_world = world_id
	if _bed == 0.0:
		_exploration_mix = float(context == "exploration")
	if context == "menu":
		_start_loop("music:menu")
	elif context == "exploration":
		if _bed == 0.0 or _exploration_mix == 0.0:
			_blend = float(world_id)
		# One main-thread batch reaches the same audio mix tick; neither restarts on Shift.
		_start_loop("music:surface")
		_start_loop("music:inner")
	_update_music()

# A reset commits the spawn while both exploration players are paused.
# Keep the playheads and scene envelope intact. Normal shifts still crossfade.
func sync_paused_spawn(world_id: int) -> void:
	if not _paused or _context != "exploration" or world_id not in [0, 1]: return
	_world = world_id
	_blend = float(world_id)
	_update_music()

func _start_loop(key: String) -> void:
	var player: AudioStreamPlayer = _players.get(key)
	if player != null and player.stream != null and not player.playing:
		player.volume_db = -80.0
		player.play()
		player.stream_paused = _paused

func _update_music() -> void:
	# Complementary equal-power pairs. Ease the angle, not the two channels
	# separately, so reversals preserve the current level and total gain power.
	var level := smoothstep(0.0, 1.0, _bed)
	var scene_angle := smoothstep(0.0, 1.0, _exploration_mix) * PI * 0.5
	var world_angle := smoothstep(0.0, 1.0, _blend) * PI * 0.5
	var exploration := level * sin(scene_angle)
	_gain("music:menu", level * cos(scene_angle))
	_gain("music:surface", exploration * cos(world_angle))
	_gain("music:inner", exploration * sin(world_angle))

func _gain(key: String, amount: float) -> void:
	var player: AudioStreamPlayer = _players.get(key)
	if player != null: player.volume_db = linear_to_db(maxf(0.0001, amount)) + _trims[key]

# Only the Shift already sounding when Disconnect starts yields space.
# Player trims are independent of user bus settings and the music envelopes.
func _restore_shift() -> void:
	if _duck_elapsed < 0.0: return
	_players[SHIFT_SFX].volume_db = _trims[SHIFT_SFX]
	_duck_elapsed = -1.0

func _update_shift_duck(delta: float) -> void:
	_duck_elapsed += delta
	if _duck_elapsed >= DUCK_END or not _players[SHIFT_SFX].playing or not _players[DISCONNECT_SFX].playing:
		_restore_shift()
		return
	var release := smoothstep(DUCK_HOLD, DUCK_END, _duck_elapsed)
	_players[SHIFT_SFX].volume_db = _trims[SHIFT_SFX] - DUCK_DB * (1.0 - release)

func _play(key: String, identity: Variant) -> void:
	var player: AudioStreamPlayer = _players.get(key)
	if player == null or player.stream == null:
		_note("unavailable cue: " + key)
		return
	if key == "music:complete" and _replay_remaining > 0.0:
		_stop(key)
	if key == SHIFT_SFX:
		_restore_shift()
	elif key == DISCONNECT_SFX and _players.has(SHIFT_SFX) and _players[SHIFT_SFX].playing:
		_duck_elapsed = 0.0
		_players[SHIFT_SFX].volume_db = _trims[SHIFT_SFX] - DUCK_DB
	_tags[key] = identity.duplicate(true) if identity is Dictionary else identity
	player.play()
	player.stream_paused = _paused
	var cue := key if key.begins_with("music:") else key.trim_prefix("sfx:")
	_counts[cue] = int(_counts.get(cue, 0)) + 1
	cue_played.emit(cue, identity.duplicate(true) if identity is Dictionary else identity)

func _stop(key: String) -> void:
	var player: AudioStreamPlayer = _players.get(key)
	if key == SHIFT_SFX or key == DISCONNECT_SFX: _restore_shift()
	if player != null: player.stop()
	if key == "music:complete" and _replay_remaining > 0.0:
		_replay_remaining = 0.0
		player.volume_db = _trims[key]
	_tags.erase(key)

func _stop_identity(identity: Dictionary) -> void:
	for key in _tags.keys():
		if _tags[key] is Dictionary and _tags[key] == identity: _stop(key)

func _has_live_identity(identity: Dictionary) -> bool:
	for key in _tags:
		if _tags[key] is Dictionary and _tags[key] == identity and _players[key].playing: return true
	return false

func _drop_queued(identity: Dictionary) -> void:
	for i in range(_queued.size() - 1, -1, -1):
		if _queued[i].event.presentation_identity == identity: _queued.remove_at(i)

func _ui_key(cue: String, id: Variant) -> String:
	var normalized: String = Policy.identity_key(id) if id is Dictionary and id.has("session_id") and id.has("level_run_id") and id.has("attempt_id") and id.has("generation") else JSON.stringify(id)
	return cue + ":" + normalized

func _note(issue: String) -> void:
	if _issues.has(issue): return
	if _issues.size() < 128: _issues.append(issue)
	diagnostic.emit(issue)

func snapshot() -> Dictionary:
	var playing: Array[String] = []
	var positions := {}
	for key in _players:
		var player: AudioStreamPlayer = _players[key]
		if player.playing: playing.append(key)
		if key.begins_with("music:"): positions[key.trim_prefix("music:")] = player.get_playback_position()
	var gains := {}
	for bus in BASE_DB:
		var index := AudioServer.get_bus_index(bus)
		if index >= 0: gains[bus] = AudioServer.get_bus_volume_db(index)
	return {"voice_count": _players.size(), "playing": playing, "paused": _paused, "context": _context, "world_blend": _blend, "target_world": _world, "positions": positions, "cue_counts": _counts.duplicate(true), "issues": _issues.duplicate(), "bus_gains": gains, "master_muted": AudioServer.is_bus_mute(0)}
