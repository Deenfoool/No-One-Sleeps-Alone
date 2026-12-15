extends RefCounted
const REASONS := {"waiting_for_slot":"Ожидает освобождения предмета","waiting_for_retry":"Ожидает повторной попытки","waiting_for_order":"Ожидает выполнения приказа","duty_no_longer_needed":"Обязанность выполнена или отключена","refuse_protest":"Отказ от строительства: длительный конфликт или низкая мораль","refuse_panic":"Отказ: паника","refuse_exhaustion":"Отказ: истощение или ранение","refuse_needs":"Отказ: голод или жажда","refuse_cold":"Отказ: сильное переохлаждение","started":"Задача выбрана","completed":"Задача выполнена","target_unavailable":"Объект или ресурсы недоступны","path_failed":"Путь недоступен","travel_timeout":"Не удалось добраться","result_timeout":"Нет подтверждения результата","interrupted_by_danger":"Прервано из-за угрозы","interrupted_by_higher_priority":"Более срочная задача","replaced_by_order":"Новый приказ","no_available_action":"Нет подходящей задачи","danger_no_reachable_escape":"Нет известного пути отхода","world_requirements_changed":"Условия действия изменились","site_requirements_changed":"Условия на локации изменились","cancelled":"Приказ отменён","dead":"Персонаж погиб","disabled":"Управление временно отключено"}
static func reason(code: String) -> String:
	return str(REASONS.get(code,code))
static func describe(data: Dictionary) -> String:
	var active: Dictionary = data.get("active",{})
	if active.is_empty(): return reason(str(data.get("last_reason","no_available_action")))
	var source: String = "Приказ игрока" if active.get("player",false) else "Самостоятельное решение"
	return "%s · %s · %s" % [source,active.get("kind",""),active.get("target_id","")]
