class_name TargetRegistry
extends RefCounted
## Authoritative level target registry: unique IDs, non-target exclusion,
## duplicate-destroy guard, pending-event gate, and atomic victory/defeat claim.

var _targets: Dictionary = {} # id -> { "alive": bool, "kind": String }
var _alive_count: int = 0
var _total_count: int = 0
var _pending_events: int = 0
var _outcome: String = "" # "", "won", "lost"


func reset() -> void:
	_targets.clear()
	_alive_count = 0
	_total_count = 0
	_pending_events = 0
	_outcome = ""


func register_target(id: String, kind: String, is_target: bool) -> bool:
	if not is_target:
		return false
	if id.is_empty():
		push_error("TargetRegistry: empty target id")
		return false
	if _targets.has(id):
		push_error("TargetRegistry: duplicate target id '%s'" % id)
		return false
	_targets[id] = {"alive": true, "kind": kind}
	_alive_count += 1
	_total_count += 1
	return true


func mark_destroyed(id: String) -> bool:
	if not _targets.has(id):
		return false
	var entry: Dictionary = _targets[id]
	if not bool(entry["alive"]):
		return false
	entry["alive"] = false
	_alive_count = maxi(0, _alive_count - 1)
	return true


func begin_pending_event() -> void:
	_pending_events += 1


func end_pending_event() -> void:
	_pending_events = maxi(0, _pending_events - 1)


func has_pending_events() -> bool:
	return _pending_events > 0


func get_pending_events_count() -> int:
	return _pending_events


func clear_pending_events() -> void:
	_pending_events = 0


func get_remaining_count() -> int:
	return _alive_count


func get_total_count() -> int:
	return _total_count


func is_target_alive(id: String) -> bool:
	return _targets.has(id) and bool(_targets[id]["alive"])


func can_declare_victory() -> bool:
	return _outcome.is_empty() and _total_count > 0 and _alive_count == 0 and _pending_events == 0


func claim_victory() -> bool:
	if not can_declare_victory():
		return false
	_outcome = "won"
	return true


func claim_defeat(balls_left: int, active_projectiles: int) -> bool:
	if not _outcome.is_empty():
		return false
	if _alive_count <= 0 or _pending_events > 0:
		return false
	if balls_left > 0 or active_projectiles > 0:
		return false
	_outcome = "lost"
	return true


func reopen_after_rescue() -> void:
	if _outcome == "lost":
		_outcome = ""


func get_outcome() -> String:
	return _outcome
