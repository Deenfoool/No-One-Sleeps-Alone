extends RefCounted
## Exclusive slots. World adapter exposes distinct slot IDs for multi-seat objects.
var _owners: Dictionary = {}

func available(slot: String, token: String = "") -> bool:
	return slot.is_empty() or not _owners.has(slot) or _owners[slot] == token

func acquire(slot: String, token: String) -> bool:
	if token.is_empty() or not available(slot, token):
		return false
	if not slot.is_empty():
		_owners[slot] = token
	return true

func release(slot: String, token: String) -> bool:
	if slot.is_empty() or _owners.get(slot, "") != token:
		return false
	_owners.erase(slot)
	return true

func snapshot() -> Dictionary:
	return _owners.duplicate()
