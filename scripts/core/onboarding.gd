extends RefCounted
## Non-blocking, order-independent learning milestones. UI never owns progression.
signal changed
const STEPS := [
	{"id":"select","title":"Выберите выжившего","hint":"ЛКМ по персонажу или его портрету. ПКМ по персонажу открывает досье."},
	{"id":"inventory","title":"Проверьте припасы","hint":"ПКМ по стеллажу и выберите «Посмотреть запасы»."},
	{"id":"order","title":"Дайте бытовой приказ","hint":"ПКМ по кровати, печи или стеллажу. Выберите доступное действие. Shift добавляет приказ в очередь."},
	{"id":"resume","title":"Запустите время","hint":"Нажмите кнопку паузы на HUD. Скорость времени регулируется кнопками ×1, ×2 и ×4."},
	{"id":"complete","title":"Дождитесь выполнения действия","hint":"Персонажу нужно подойти к предмету и закончить действие. Отменённые и неудачные действия не засчитываются."},
	{"id":"map","title":"Изучите город","hint":"Откройте карту, выберите здание и оцените маршрут. Необязательно отправляться немедленно."}
]
var enabled: bool = false
var done: Dictionary = {}
var revision: int = 0

func _init(active: bool = false) -> void:
	enabled = active

static func valid_step(id: String) -> bool:
	for step in STEPS:
		if step["id"] == id: return true
	return false

func mark(id: String) -> bool:
	if not enabled or not valid_step(id) or done.has(id): return false
	done[id] = true
	revision += 1
	changed.emit()
	return true

func observe_action(action: String,reason: String,at_home: bool) -> bool:
	if not at_home or reason != "completed" or not action.contains("|") or action.contains("move:") or action.contains("route:"): return false
	return mark("complete")

func skip() -> void:
	if not enabled: return
	enabled = false
	revision += 1
	changed.emit()

func info() -> Dictionary:
	if not enabled: return {}
	for step in STEPS:
		if not done.has(step["id"]):
			return {"title":step["title"],"hint":step["hint"],"done":done.size(),"total":STEPS.size()}
	return {}

func snapshot() -> Dictionary:
	return {"enabled":enabled,"done":done.duplicate()}

func restore(data: Variant) -> bool:
	if not data is Dictionary or not data.get("enabled") is bool or not data.get("done") is Dictionary: return false
	for id in data["done"]:
		if not id is String or not valid_step(id) or data["done"][id] != true or not data["done"][id] is bool: return false
	enabled = data["enabled"]
	done = data["done"].duplicate()
	revision += 1
	return true
