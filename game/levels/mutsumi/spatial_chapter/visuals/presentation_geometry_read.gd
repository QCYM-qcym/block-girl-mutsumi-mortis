extends RefCounted
## Optional per-Host read cache. No Runtime writes, signals, or process callbacks.
const Geometry = preload("res://foundation/spatial/surface_geometry.gd")
var _runtime: WeakRef
var _entry: Dictionary = {}
var _hits := 0
var _misses := 0

func clear() -> void:
	_runtime = null
	_entry = {}

func statistics() -> Dictionary:
	return {"hits":_hits,"misses":_misses,"cached":not _entry.is_empty()}

func snapshot(runtime: Object, state: Dictionary) -> Dictionary:
	if not is_instance_valid(runtime) or not runtime.is_loaded():
		clear()
		return {"ok":false,"issues":["PRESENTATION_RUNTIME_UNAVAILABLE"],"value":{}}
	var scope: Dictionary = runtime.get_presentation_scope()
	var count: int = runtime.get_commit_count()
	var level: Dictionary = runtime.get_level()
	var current: Dictionary = runtime.get_state()
	var same_owner: bool = _runtime != null and _runtime.get_ref() == runtime
	if not same_owner or (not _entry.is_empty() and (_entry.scope != scope or _entry.count != count or _entry.level != level)):
		clear()
	_runtime = weakref(runtime)
	# Projected/non-current reads remain supported, but never populate or hit cache.
	if state == current and not _entry.is_empty() and _entry.state == state:
		_hits += 1
		return _entry.result.duplicate(true)
	_misses += 1
	var result: Dictionary = Geometry.snapshot(level,state)
	if result.get("ok",false) and runtime.is_loaded() and runtime.get_presentation_scope() == scope and runtime.get_commit_count() == count and runtime.get_level() == level and runtime.get_state() == state:
		_entry = {"scope":scope.duplicate(true),"count":count,"level":level.duplicate(true),"state":state.duplicate(true),"result":result.duplicate(true)}
	return result
