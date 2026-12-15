extends RefCounted
## Presentation of the existing duty contract: 0 off, 1 highest, 4 lowest.
const UI = preload("res://scripts/ui/survival_theme.gd")
const JOBS := [
	["cooking","Готовка","Готовит еду при нехватке порций"],
	["heating","Отопление","Следит за печью и запасом дров"],
	["repair","Ремонт","Восстанавливает повреждённое оборудование"],
	["craft","Изготовление","Пополняет запасы бинтов и компонентов"],
	["water","Водоснабжение","Топит снег и очищает воду"],
	["guard","Ночная охрана","Приоритет дежурства ночью"]
]
const LEVELS := ["Выкл.","Высокий","Средний","Обычный","Низкий"]

static func build(parent: VBoxContainer,extra: Dictionary,changed: Callable) -> void:
	UI.section(parent,"Личные обязанности")
	parent.add_child(UI.wrap_label("0 — не назначено · 1 — высший приоритет · 4 — низший. Персонаж сам выбирает доступную работу.",UI.MUTED,16))
	var priorities: Dictionary = extra.get("priorities",{})
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation",5)
	parent.add_child(list)
	for job in JOBS:
		var id: String = job[0]
		var card := UI.panel(list)
		card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var row := HBoxContainer.new()
		card.add_child(row)
		var art := TextureRect.new()
		art.texture = load("res://assets/ui/icons/duties/"+id+".svg") as Texture2D
		art.custom_minimum_size = Vector2(34,34)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(art)
		var description := VBoxContainer.new()
		description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		description.add_theme_constant_override("separation",2)
		row.add_child(description)
		description.add_child(UI.label(job[1],20))
		var supported:bool=id!="guard" or bool(extra.get("guard_supported",true))
		description.add_child(UI.wrap_label(job[2] if supported else "Физическое дежурство в этом убежище ещё не подключено.",UI.MUTED if supported else UI.AMBER,15))
		var choices := HBoxContainer.new()
		choices.add_theme_constant_override("separation",4)
		choices.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(choices)
		var group := ButtonGroup.new()
		var current := clampi(int(priorities.get(id,0)),0,4)
		for value in range(5):
			var button := UI.button("—" if value == 0 else str(value))
			button.name = "Priority_"+id+"_"+str(value)
			button.custom_minimum_size = Vector2(40,38)
			button.toggle_mode = true
			button.disabled = not supported
			button.button_group = group
			button.button_pressed = current == value
			button.tooltip_text = str(job[1])+" · "+LEVELS[value]
			button.pressed.connect(changed.bind(id,value))
			choices.add_child(button)
