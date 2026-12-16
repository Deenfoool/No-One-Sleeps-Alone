extends RefCounted
## Presentation of authored dialogue graphs. Only the controller can execute decisions.
const UI = preload("res://scripts/ui/survival_theme.gd")
const Portraits = preload("res://scripts/ui/portrait_library.gd")
const Skin = preload("res://scripts/ui/menu_skin.gd")

static func art(parent: Node,id: String,dimensions: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = load("res://assets/ui/icons/narrative/"+id+".svg") as Texture2D
	rect.custom_minimum_size = dimensions
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	return rect

static func dialogue(root: VBoxContainer,actor_name: String,graph: Dictionary,page_id: String,history: Array,navigate: Callable,decide: Callable,leave: Callable) -> void:
	var page: Dictionary = graph["pages"][page_id]
	var header := UI.panel(root)
	header.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var speaker := HBoxContainer.new()
	header.add_child(speaker)
	var portrait_id := str(graph.get("portrait",""))
	var portrait := Portraits.view(speaker,portrait_id,Vector2(112,112))
	if portrait.texture == null:
		portrait.texture = load("res://assets/ui/icons/narrative/speaker.svg") as Texture2D
	var meta := VBoxContainer.new()
	meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	speaker.add_child(meta)
	var title := UI.wrap_label(str(graph.get("title","Собеседник")),UI.TEXT,29)
	title.add_theme_font_override("font",UI.heading_font())
	meta.add_child(title)
	meta.add_child(UI.wrap_label(str(graph.get("subtitle","")),UI.MUTED,18))
	if not actor_name.is_empty(): meta.add_child(UI.wrap_label("Разговаривает: "+actor_name,UI.COLD,16))
	meta.add_child(UI.label("Время остановлено",15,UI.AMBER))
	if not history.is_empty() and not str(history.back()).is_empty():
		var previous := UI.wrap_label("Ранее: "+str(history.back()),UI.MUTED,15)
		previous.max_lines_visible = 3
		previous.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		previous.tooltip_text = str(history.back())
		root.add_child(previous)
	var question := str(page.get("question",""))
	if not question.is_empty():
		_speech(root,actor_name if not actor_name.is_empty() else "Вы", [question],true)
	_speech(root,str(graph.get("title","Собеседник")),page.get("lines",[]),false)
	var choices: Array = page.get("choices",[])
	if not choices.is_empty():
		UI.section(root,"Ваш ответ")
		var index := 0
		for option in choices:
			if not option.has("next") and not option.has("action"): continue
			index += 1
			var action: bool = option.has("action")
			var enabled: bool = bool(option.get("enabled",true))
			var card := UI.panel(root)
			card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			var row := HBoxContainer.new()
			card.add_child(row)
			art(row,"decision" if action else "question",Vector2(26,26))
			var kind := UI.label("РЕШЕНИЕ" if action else "РАЗГОВОР",14,UI.AMBER if action else UI.COLD)
			kind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(kind)
			if action: row.add_child(UI.label("%d мин" % int(option.get("minutes",0)),16,UI.MUTED))
			var response := UI.wrap_label(str(option.get("label","")),UI.TEXT if enabled else UI.MUTED,20)
			card.add_child(response)
			var detail := str(option.get("detail",""))
			if not detail.is_empty(): card.add_child(UI.wrap_label(detail,UI.MUTED,16))
			var button: Button
			if action:
				button = UI.button("Принять решение" if enabled else "Недоступно",decide.bind(str(option["action"])),not enabled)
				if enabled: UI.accent(button)
				else: card.add_child(UI.wrap_label(str(option.get("reason","Не выполнены игровые условия.")),UI.RED,15))
			else:
				var prior: Array = history.duplicate()
				var lines: Array = page.get("lines",[])
				prior.append(str(lines.back()) if not lines.is_empty() else "")
				if prior.size()>8: prior.pop_front()
				button = UI.button("Ответить  ›",navigate.bind(str(option["next"]),prior))
				Skin.navigation(button)
			button.name = "DialogueChoice_"+str(index)
			card.add_child(button)
	var footer := UI.button("Продолжить" if choices.is_empty() else "Завершить разговор без решения",leave)
	footer.name = "DialogueLeave"
	root.add_child(footer)

static func _speech(root: VBoxContainer,speaker: String,lines: Array,player: bool) -> void:
	var card := UI.panel(root)
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var frame := card.get_parent() as PanelContainer
	var style := UI.card_style()
	style.border_width_left = 3
	style.border_color = UI.COLD if player else UI.AMBER
	frame.add_theme_stylebox_override("panel",style)
	card.add_child(UI.label(speaker,17,UI.COLD if player else UI.AMBER))
	for line in lines: card.add_child(UI.wrap_label(str(line),UI.TEXT,20))

static func journal(root: VBoxContainer,events: Array) -> void:
	var row := HBoxContainer.new()
	root.add_child(row)
	art(row,"journal",Vector2(34,34))
	var search := LineEdit.new()
	search.name = "JournalSearch"
	search.placeholder_text = "Поиск по событиям или дню"
	search.clear_button_enabled=true
	search.custom_minimum_size.y=44
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(search)
	var count := UI.label("",15,UI.MUTED)
	root.add_child(count)
	var feed := VBoxContainer.new()
	feed.name = "JournalFeed"
	root.add_child(feed)
	search.text_changed.connect(func(value: String): _journal_rows(feed,count,events,value))
	_journal_rows(feed,count,events,"")

static func _journal_rows(feed: VBoxContainer,count: Label,events: Array,query: String) -> void:
	for child in feed.get_children():
		feed.remove_child(child)
		child.queue_free()
	var needle := query.strip_edges().to_lower()
	var shown := 0
	for i in range(events.size()-1,-1,-1):
		var event: Dictionary = events[i]
		var time := str(event.get("time",""))
		var message := str(event.get("text",""))
		if not needle.is_empty() and not needle in (time+" "+message).to_lower(): continue
		shown += 1
		var card := UI.panel(feed)
		card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		card.add_child(UI.label(time,15,UI.COLD))
		card.add_child(UI.wrap_label(message,UI.TEXT,19))
	count.text = "%d из %d событий · новые сверху" % [shown,events.size()]
	if shown==0: feed.add_child(UI.wrap_label("Нет известных событий" if events.is_empty() else "Ничего не найдено",UI.MUTED,18))

static func vote_row(parent: VBoxContainer,vote: Dictionary,names: Dictionary) -> void:
	var card := UI.panel(parent)
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var row := HBoxContainer.new()
	card.add_child(row)
	var title := UI.wrap_label(str(names.get(vote["id"],vote["id"])),UI.TEXT,20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	var yes := bool(vote.get("yes",false))
	row.add_child(UI.label("ЗА" if yes else "ПРОТИВ",17,UI.GREEN if yes else UI.RED))
	card.add_child(UI.wrap_label(str(vote.get("reason","")),UI.MUTED,17))

static func vote_meter(parent: VBoxContainer,yes: int,total: int) -> void:
	parent.add_child(UI.label("%d из %d голосов за" % [yes,total],17,UI.MUTED))
	var meter := ProgressBar.new()
	meter.max_value = maxi(1,total)
	meter.value = yes
	meter.show_percentage = false
	meter.custom_minimum_size.y = 7
	parent.add_child(meter)
