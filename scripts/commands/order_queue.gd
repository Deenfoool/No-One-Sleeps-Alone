extends RefCounted
## A command is an intent, not a reservation. FIFO, independent of world objects.
var _orders: Array[String] = []

func submit(action_id: String, append: bool = false) -> bool:
	if action_id.is_empty():
		return false
	if not append:
		_orders.clear()
	_orders.append(action_id)
	return true

func front() -> String:
	return "" if _orders.is_empty() else _orders[0]

func pop_front() -> String:
	return "" if _orders.is_empty() else _orders.pop_front()

func prepend(action_id: String) -> void:
	if not action_id.is_empty():
		_orders.push_front(action_id)

func clear() -> void:
	_orders.clear()

func snapshot() -> Array[String]:
	return _orders.duplicate()
