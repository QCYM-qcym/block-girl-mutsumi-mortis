extends "res://game/feel/audio/audio_director.gd"
# Test-only subclass in the isolated project.
const SHIFT := "sfx:world_shift"
const DISCONNECT := "sfx:perspective_disconnect"
var depth := 6.0
var elapsed := -1.0

func restore_shift() -> void:
	if elapsed >= 0.0:
		_players[SHIFT].volume_db = _trims[SHIFT]
		elapsed = -1.0

func _play(key: String, identity: Variant) -> void:
	if key == SHIFT: restore_shift()
	if key == DISCONNECT and depth > 0 and _players.has(SHIFT) and _players[SHIFT].playing:
		elapsed = 0.0
		_players[SHIFT].volume_db = _trims[SHIFT] - depth
	super._play(key,identity)

func _stop(key: String) -> void:
	if key == SHIFT or key == DISCONNECT: restore_shift()
	super._stop(key)

func _process(delta: float) -> void:
	super._process(delta)
	if _paused or elapsed < 0.0: return
	elapsed += delta
	if elapsed >= 0.36 or not _players[SHIFT].playing or not _players[DISCONNECT].playing:
		restore_shift()
	else:
		_players[SHIFT].volume_db = _trims[SHIFT] - depth * (1.0 - smoothstep(0.20,0.36,elapsed))
