extends Control
@onready var _clock_service: Node = get_node("/root/GameClock")
@onready var _launch_service: Node = get_node("/root/SessionLaunch")
@onready var _controls_service: Node = get_node("/root/Controls")
## Player-facing campaign setup. Persistent house identifiers are retained for save compatibility.
const UI = preload("res://scripts/ui/survival_theme.gd")
const Skin = preload("res://scripts/ui/menu_skin.gd")
const Art = preload("res://scripts/ui/menu_art.gd")
const Settings = preload("res://scripts/ui/ui_settings.gd")
const Roster = preload("res://scripts/characters/starting_roster.gd")
const Rules = preload("res://scripts/core/campaign_rules.gd")
const Traits = preload("res://scripts/characters/personality/trait_catalog.gd")
const SKILLS := {"mechanics":"Механика","construction":"Строительство","medicine":"Медицина","cooking":"Кулинария","shooting":"Стрельба","melee":"Ближний бой","social":"Общение"}
var settings := Settings.new()
var roster: Roster
var seed_value: int = 0
var selected: int = 0
var page_name: String = ""
var page: Control
var root_margin: MarginContainer
var page_scroll: ScrollContainer
var _background_fx: ShaderMaterial
var _weather_fx: ShaderMaterial
var _shade_fx: ShaderMaterial
var _parallax := Vector2.ZERO
var _settings_from: String = "main"
var _settings_tab: String = "video"
var _capture_action: String = ""
var ironman_selected: bool = false
var difficulty_selected: String = Rules.DEFAULT
var tutorial_selected: bool = true
var _capture_button: Button
var _quit_dialog: ConfirmationDialog
var _delete_dialog: ConfirmationDialog
var _delete_id: String = ""
signal campaign_requested(seed_value: int,profiles: Array[Dictionary],house_id: String)
# Campaign launch remains explicitly gated by the available house.
var available_houses: Array[Dictionary] = []
var chosen_house: String = ""
var campaign_available: bool = false
var embedded_settings: bool = false
signal settings_closed

func _ready() -> void:
	theme = UI.build()
	# Menu time must never advance the campaign clock.
	if not _clock_service.tactical_paused: _clock_service.toggle_tactical_pause()
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var art := Art.image(self,Art.BACKGROUND,true)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_background_fx = ShaderMaterial.new()
	_background_fx.shader = preload("res://assets/ui/themes/menu_background.gdshader")
	art.material = _background_fx
	var weather := ColorRect.new()
	weather.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weather_fx = ShaderMaterial.new()
	_weather_fx.shader = preload("res://assets/ui/themes/menu_weather.gdshader")
	weather.material = _weather_fx
	add_child(weather)
	weather.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade_fx = ShaderMaterial.new()
	_shade_fx.shader = preload("res://assets/ui/themes/menu_gradient.gdshader")
	shade.material = _shade_fx
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_margin = MarginContainer.new()
	add_child(root_margin)
	root_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]: root_margin.add_theme_constant_override("margin_"+side,32)
	page_scroll = ScrollContainer.new()
	page_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	page_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	page_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_margin.add_child(page_scroll)
	resized.connect(_layout_page)
	_quit_dialog = ConfirmationDialog.new()
	_quit_dialog.title = "Выйти из игры?"
	_quit_dialog.dialog_text = "Закрыть No One Sleeps Alone?"
	_quit_dialog.ok_button_text = "Выйти"
	_quit_dialog.cancel_button_text = "Отмена"
	_quit_dialog.confirmed.connect(func(): get_tree().quit())
	add_child(_quit_dialog)
	_delete_dialog = ConfirmationDialog.new()
	_delete_dialog.title = "Удалить сохранение?"
	_delete_dialog.ok_button_text = "Удалить"
	_delete_dialog.cancel_button_text = "Отмена"
	_delete_dialog.confirmed.connect(_delete_confirmed)
	add_child(_delete_dialog)
	settings.read()
	settings.apply()
	_apply_visual_settings()
	if not embedded_settings: get_node("/root/Soundscape").set_context("menu",0.85)
	if embedded_settings:
		show_settings()
	else:
		available_houses = [{"id":"village_cottage","title":"Частный дом · печное отопление","description":"Одноэтажный авторский дом: кухня, гостиная, спальня, санузел, погреб и чердак."},{"id":"family_house","title":"Семейный дом · Blender","description":"Авторский дом с боковой камерой, независимыми дверями и переходами между этажами."},{"id":"preview_house","title":"Дом на окраине","description":"Убежище группы. Отсюда вы сможете выходить в город за припасами."}]
		campaign_available = true
		campaign_requested.connect(_launch)
		show_main()

func _apply_visual_settings() -> void:
	var active := settings.menu_motion and not embedded_settings
	_weather_fx.set_shader_parameter("motion",active)
	_background_fx.set_shader_parameter("motion",active)
	if not active:
		_parallax = Vector2.ZERO
		_background_fx.set_shader_parameter("shift",_parallax)
	set_process(active)

func _process(delta: float) -> void:
	if size.x <= 0.0 or size.y <= 0.0: return
	var target := (get_local_mouse_position()/size-Vector2(0.5,0.5)).clamp(Vector2(-0.5,-0.5),Vector2(0.5,0.5))*0.018
	_parallax = _parallax.lerp(target,1.0-exp(-delta*2.0))
	_background_fx.set_shader_parameter("shift",_parallax)

func _page(id: String) -> VBoxContainer:
	page_name = id
	_capture_action = ""
	if is_instance_valid(page):
		page_scroll.remove_child(page)
		page.queue_free()
	var v := VBoxContainer.new()
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_scroll.add_child(v)
	page_scroll.scroll_vertical = 0
	page_scroll.scroll_horizontal = 0
	page = v
	_layout_page()
	if is_instance_valid(_shade_fx):
		_shade_fx.set_shader_parameter("page_dim",0.0 if id=="main" else 0.58)
	if settings.menu_motion and not embedded_settings:
		v.modulate.a = 0.0
		v.create_tween().tween_property(v,"modulate:a",1.0,0.18)
	return v

func _layout_page() -> void:
	if not is_instance_valid(root_margin): return
	var target: float = 1120.0 if page_name=="settings" else (1440.0 if page_name=="roster" else 1060.0)
	var margin := roundi(maxf(28.0,(size.x-target)*0.5))
	if page_name in ["main","intro"]: margin = roundi(clampf(size.x*0.055,28.0,108.0))
	root_margin.add_theme_constant_override("margin_left",margin)
	root_margin.add_theme_constant_override("margin_right",margin)
	var vertical := roundi(clampf(size.y*0.04,24.0,48.0))
	root_margin.add_theme_constant_override("margin_top",vertical)
	root_margin.add_theme_constant_override("margin_bottom",vertical)


func _heading(v: VBoxContainer,title: String,subtitle: String = "") -> void:
	var heading := UI.label(title,40)
	heading.add_theme_font_override("font",UI.heading_font())
	v.add_child(heading)
	if not subtitle.is_empty(): v.add_child(UI.wrap_label(subtitle,UI.MUTED,19))
	var line := ColorRect.new()
	line.color = UI.BORDER
	line.custom_minimum_size.y = 1
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(line)


func _gap(v: VBoxContainer) -> void:
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(spacer)

func _menu_button(v: VBoxContainer,title: String,cb: Callable,disabled: bool = false,primary: bool = false) -> Button:
	var b := UI.button(title,cb,disabled)
	b.custom_minimum_size = Vector2(340,52)
	b.add_theme_font_override("font",UI.heading_font())
	b.add_theme_font_size_override("font_size",27)
	Skin.navigation(b,primary)
	b.mouse_entered.connect(func():
		if not b.disabled: UI.sound(UI.SWITCH,-26.0))
	v.add_child(b)
	return b


func show_main() -> void:
	var v := _page("main")
	var row := HBoxContainer.new()
	v.add_child(row)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var menu := VBoxContainer.new()
	menu.name = "MainNavigation"
	menu.custom_minimum_size.x = 430
	menu.add_theme_constant_override("separation",5)
	menu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(menu)
	var logo := Art.image(menu,Art.LOGO)
	logo.custom_minimum_size = Vector2(430,172)
	if logo.texture == null:
		var fallback := UI.label("NO ONE SLEEPS ALONE",36)
		fallback.add_theme_font_override("font",UI.heading_font())
		menu.add_child(fallback)
	menu.add_child(UI.label("ЭПИДЕМИЯ N-17  /  ЗИМА",16,UI.COLD))
	menu.add_child(UI.wrap_label("Тридцать дней до последней эвакуации.",UI.MUTED,19))
	var divider := ColorRect.new()
	divider.color = UI.BORDER
	divider.custom_minimum_size.y = 1
	menu.add_child(divider)
	var first := _menu_button(menu,"Новая игра",_new_game,false,true)
	first.name = "MainNewGame"
	var continue_button := _menu_button(menu,"Продолжить",_continue_game,_launch_service.latest_slot().is_empty())
	continue_button.name = "MainContinue"
	_menu_button(menu,"Загрузить игру",show_load).name = "MainLoad"
	_menu_button(menu,"Настройки",func(): _settings_from="main"; show_settings()).name = "MainSettings"
	_menu_button(menu,"Об игре",show_about).name = "MainAbout"
	_menu_button(menu,"Выход",func(): _quit_dialog.popup_centered()).name = "MainExit"
	if not _launch_service.last_error.is_empty():
		menu.add_child(UI.wrap_label(_launch_service.last_error,UI.RED,16))
		_launch_service.last_error = ""
	first.grab_focus()
	var footer := HBoxContainer.new()
	v.add_child(footer)
	var version := UI.label("PRE-ALPHA 0.0.16",14,UI.MUTED)
	version.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(version)
	footer.add_child(UI.label("DEENFOOOL  /  N.O.S.A.",14,UI.MUTED))


func _new_game() -> void:
	roster = null
	ironman_selected = false
	difficulty_selected = Rules.DEFAULT
	tutorial_selected = true
	chosen_house = ""
	selected = 0
	_launch_service.last_error = ""
	show_campaign()

func _launch(seed: int,profiles: Array[Dictionary],house: String) -> void:
	if not _launch_service.new_game(seed,profiles,house,ironman_selected,difficulty_selected,tutorial_selected):
		show_confirm()
		return
	get_tree().change_scene_to_file.call_deferred("res://scenes/world/locations/village_cottage.tscn" if _launch_service.pending.get("house") == "village_cottage" else "res://scenes/world/locations/family_house.tscn" if _launch_service.pending.get("house") == "family_house" else "res://scenes/world/preview_game.tscn")

func _continue_game() -> void:
	_load_slot("")

func _load_slot(slot: String) -> void:
	if _launch_service.load_game(slot):
		get_tree().change_scene_to_file.call_deferred("res://scenes/world/locations/village_cottage.tscn" if _launch_service.pending.get("house") == "village_cottage" else "res://scenes/world/locations/family_house.tscn" if _launch_service.pending.get("house") == "family_house" else "res://scenes/world/preview_game.tscn")
	else: show_load()

func show_load() -> void:
	var v := _page("load")
	_heading(v,"ЗАГРУЗИТЬ ИГРУ","Выберите сохранение.")
	var panel := UI.panel(v)
	if not _launch_service.last_error.is_empty():
		panel.add_child(UI.wrap_label(_launch_service.last_error,UI.RED,15))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for info in _launch_service.slots():
		var id: String = info["id"]
		var row := HBoxContainer.new()
		list.add_child(row)
		var details := VBoxContainer.new()
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(details)
		details.add_child(UI.label(info["title"],18,UI.AMBER))
		details.add_child(UI.wrap_label(info["detail"],UI.MUTED,14))
		var load_button := UI.button("ЗАГРУЗИТЬ",_load_slot.bind(id),not info["available"])
		row.add_child(load_button)
		if id != "legacy":
			var remove := UI.button("УДАЛИТЬ",_ask_delete.bind(id),not info["exists"])
			UI.danger(remove)
			row.add_child(remove)
	v.add_child(UI.button("НАЗАД",show_main))

func _ask_delete(slot: String) -> void:
	_delete_id = slot
	_delete_dialog.dialog_text = "Удалить «%s» и резервную копию? Это действие необратимо." % _launch_service.slot_label(slot)
	_delete_dialog.popup_centered()

func _delete_confirmed() -> void:
	_launch_service.last_error = "" if _launch_service.delete_slot(_delete_id) else "Не удалось удалить сохранение."
	_delete_id = ""
	show_load()

func _settings_back() -> void:
	settings.read()
	settings.apply_audio()
	if embedded_settings: settings_closed.emit()
	else: show_main()

func show_campaign() -> void:
	var v := _page("campaign")
	_heading(v,"НОВАЯ КАМПАНИЯ","30 дней до последней эвакуации.")
	var panel := UI.panel(v)
	panel.add_child(UI.label("Параметры кампании",23))
	panel.add_child(UI.wrap_label("Четыре выживших. Зимний город. Найдите припасы, поддерживайте тепло в убежище и продержитесь до эвакуации.",UI.MUTED))
	var input := LineEdit.new()
	input.placeholder_text = "Код мира (необязательно)"
	input.max_length = 18
	input.text = str(seed_value) if roster != null else ""
	panel.add_child(UI.wrap_label("Оставьте поле пустым, чтобы создать случайный мир.",UI.MUTED))
	panel.add_child(input)
	var difficulty := OptionButton.new()
	for id in Rules.ORDER:
		difficulty.add_item(str(Rules.preset(id)["title"]))
	difficulty.select(Rules.ORDER.find(difficulty_selected))
	_setting_row(panel,"Сложность",difficulty)
	var difficulty_info := UI.wrap_label(str(Rules.preset(difficulty_selected)["description"]),UI.MUTED)
	panel.add_child(difficulty_info)
	difficulty.item_selected.connect(func(index):
		difficulty_selected = Rules.ORDER[index]
		difficulty_info.text = str(Rules.preset(difficulty_selected)["description"]))
	var iron := CheckButton.new()
	iron.text = "Железный человек — один слот, без загрузки во время игры"
	iron.button_pressed = ironman_selected
	iron.toggled.connect(func(value): ironman_selected = value)
	panel.add_child(iron)
	var tutorial := CheckButton.new()
	tutorial.text = "Подсказки в начале кампании"
	tutorial.button_pressed = tutorial_selected
	tutorial.toggled.connect(func(value): tutorial_selected = value)
	panel.add_child(tutorial)
	var error := UI.wrap_label("",UI.RED)
	panel.add_child(error)
	_gap(panel)
	var next := UI.button("К СОСТАВУ ГРУППЫ",func():
		var raw: String = input.text.strip_edges()
		if not raw.is_empty() and not raw.is_valid_int():
			error.text = "Введите целое число."
			return
		var requested: int = randi() if raw.is_empty() else raw.to_int()
		if roster == null or requested != seed_value:
			seed_value = requested
			roster = Roster.new(seed_value)
			selected = 0
		show_roster())
	UI.accent(next)
	panel.add_child(next)
	v.add_child(UI.button("НАЗАД",show_main))

func show_roster() -> void:
	if roster == null: return
	var v := _page("roster")
	_heading(v,"ВАША ГРУППА","Выберите выжившего, изучите навыки и подготовьте группу к эвакуации.")
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(columns)
	var left := UI.panel(columns)
	left.custom_minimum_size.x = 245
	left.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(UI.label("ГРУППА",20,UI.AMBER))
	for i in range(roster.size()):
		var p = roster.member(i)
		var b := UI.button("%02d  %s\n%s" % [i+1,p.full_name(),p.profession_name],_select_member.bind(i))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var portrait := preload("res://scripts/ui/avatar_portrait.gd").new()
		left.add_child(portrait)
		portrait.configure(p.to_dict(), i)
		b.icon = portrait.get_texture()
		b.expand_icon = false
		b.custom_minimum_size.y = 64
		b.add_theme_constant_override("icon_max_width",52)
		if i == selected: UI.accent(b)
		left.add_child(b)
	var p = roster.member(selected)
	var center := UI.panel(columns)
	center.custom_minimum_size.x = 320
	center.add_child(UI.label(p.full_name(),24))
	center.add_child(UI.wrap_label("%d лет  /  %s" % [p.age,p.profession_name],UI.AMBER))
	var preview := preload("res://scripts/ui/avatar_preview.gd").new()
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.add_child(preview)
	preview.configure(p.to_dict(), selected)
	const Clothes = preload("res://scripts/characters/civilian_models.gd")
	center.add_child(UI.wrap_label(Clothes.LABELS[Clothes.outfit(p.to_dict())], UI.TEXT, 15))
	center.add_child(UI.wrap_label("Перетащите модель ЛКМ для осмотра.",UI.MUTED,14))
	center.add_child(UI.button("СГЕНЕРИРОВАТЬ ЗАНОВО",func(): roster.reroll(selected); show_roster()))
	var right := UI.panel(columns)
	right.custom_minimum_size.x = 400
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(details)
	details.add_child(UI.label("НАВЫКИ",20,UI.AMBER))
	for skill in SKILLS:
		var r := HBoxContainer.new()
		details.add_child(r)
		var l := UI.label(SKILLS[skill],15)
		l.custom_minimum_size.x = 135
		r.add_child(l)
		var bar := ProgressBar.new()
		bar.max_value = 20
		bar.value = float(p.skills.get(skill,0))
		bar.show_percentage = false
		bar.custom_minimum_size.y = 12
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(bar)
		r.add_child(UI.label("%d /20" % int(p.skills.get(skill,0)),14,UI.MUTED))
		var interest: int = int(p.interests.get(skill,0))
		if interest > 0: r.add_child(UI.label("+" if interest == 1 else "++",14,UI.AMBER))
	_trait_section(details,"Сильные стороны",p.positive_traits,UI.GREEN)
	_trait_section(details,"Недостатки",p.negative_traits,UI.RED)
	_trait_section(details,"Особенности",p.mixed_traits,UI.AMBER)
	_trait_section(details,"Привычки",p.habits,UI.MUTED)
	_trait_section(details,"Здоровье",p.health_conditions,UI.MUTED)
	details.add_child(UI.label("ПРЕДЫСТОРИЯ",20,UI.AMBER))
	details.add_child(UI.wrap_label(p.childhood))
	details.add_child(UI.wrap_label(p.adulthood))
	var footer := HBoxContainer.new()
	v.add_child(footer)
	footer.add_child(UI.button("НАЗАД",show_campaign))
	var next := UI.button("ВЫБРАТЬ УБЕЖИЩЕ",show_houses)
	next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.accent(next)
	footer.add_child(next)

func _select_member(slot: int) -> void:
	selected = slot
	show_roster()

func _trait_section(v: VBoxContainer,title: String,ids: Array[String],color: Color) -> void:
	if ids.is_empty(): return
	v.add_child(UI.label(title,17,color))
	for id in ids:
		v.add_child(UI.wrap_label(str(Traits.get_entry(id).get("name",id)),color))

func show_houses() -> void:
	var v := _page("houses")
	_heading(v,"ВЫБОР УБЕЖИЩА","Выберите место, где ваша группа будет жить.")
	var content := UI.panel(v)
	if available_houses.is_empty():
		content.add_child(UI.wrap_label("Нет доступных убежищ. Вернитесь к группе и попробуйте снова.",UI.MUTED))
	else:
		if chosen_house.is_empty() and available_houses.size() == 1:
			chosen_house = str(available_houses[0].get("id",""))
		for house in available_houses:
			var id: String = str(house.get("id",""))
			if id.is_empty(): continue
			var b := UI.button(str(house.get("title",id)),_select_house.bind(id))
			if chosen_house == id: UI.accent(b)
			content.add_child(b)
			if chosen_house == id:
				content.add_child(UI.wrap_label(str(house.get("description","")),UI.MUTED))
	_gap(content)
	var next := UI.button("ПРОДОЛЖИТЬ",show_confirm,chosen_house.is_empty())
	UI.accent(next)
	content.add_child(next)
	v.add_child(UI.button("НАЗАД",show_roster))

func _select_house(id: String) -> void:
	chosen_house = id
	show_houses()

func show_confirm() -> void:
	if roster == null or chosen_house.is_empty(): return
	var v := _page("confirm")
	_heading(v,"ПОДТВЕРЖДЕНИЕ")
	var p := UI.panel(v)
	for i in range(roster.size()):
		var member = roster.member(i)
		p.add_child(UI.label(member.full_name()+"  /  "+member.profession_name))
	var house_title := chosen_house
	for house in available_houses:
		if house["id"] == chosen_house: house_title = str(house["title"])
	p.add_child(UI.label("Убежище: "+house_title,18,UI.MUTED))
	p.add_child(UI.label("Сложность: "+str(Rules.preset(difficulty_selected)["title"]),18,UI.MUTED))
	p.add_child(UI.label("Режим: "+("Железный человек" if ironman_selected else "Обычная кампания"),18,UI.MUTED))
	p.add_child(UI.label("Подсказки: "+("включены" if tutorial_selected else "выключены"),18,UI.MUTED))
	if not _launch_service.last_error.is_empty():
		p.add_child(UI.wrap_label(_launch_service.last_error,UI.RED))
		_launch_service.last_error = ""
	_gap(p)
	var b := UI.button("НАЧАТЬ КАМПАНИЮ",show_intro,not campaign_available)
	UI.accent(b)
	p.add_child(b)
	v.add_child(UI.button("НАЗАД",show_houses))

const INTRO := [
	{"art":"checkpoint","title":"ПОСЛЕДНИЙ СИГНАЛ","body":"Ночь. Эпидемия N-17. Эвакуационный автобус ПАЗ пробирается сквозь метель. Последний эвакуационный коридор закроется через тридцать дней."},
	{"art":"bus","title":"АВАРИЯ","body":"Встречная машина вылетает из пурги. Удар. Тишина. Через час шестеро выживших выбираются из перевёрнутого автобуса. Шум привлёк заражённых."},
	{"art":"forest","title":"НИКТО НЕ СПИТ ОДИН","body":"Группа бежит через лес. Один человек падает, другой остаётся отвлечь заражённых. Четверо добираются до дома на окраине. Дверь закрывается. Теперь нужно выжить."}
]
var intro_index: int = 0

func show_intro() -> void:
	if roster == null or chosen_house.is_empty() or not campaign_available: return
	intro_index = 0
	_render_intro()

func _render_intro() -> void:
	var v := _page("intro")
	var entry: Dictionary = INTRO[intro_index]
	_heading(v,str(entry["title"]),"Вступление  /  %d из %d" % [intro_index+1,INTRO.size()])
	var art := Art.image(v,str(Art.LOADING[entry["art"]]))
	art.custom_minimum_size.y = 340
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var panel := UI.panel(v)
	panel.add_child(UI.wrap_label(str(entry["body"]),UI.TEXT,25))
	var row := HBoxContainer.new()
	panel.add_child(row)
	row.add_child(UI.button("НАЗАД",_intro_back))
	var next := UI.button("ВОЙТИ В УБЕЖИЩЕ" if intro_index == INTRO.size()-1 else "ДАЛЕЕ",_intro_next)
	next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.accent(next)
	row.add_child(next)
	if intro_index < INTRO.size()-1:
		row.add_child(UI.button("ПРОПУСТИТЬ",_finish_intro))

func _intro_back() -> void:
	if intro_index == 0: show_confirm()
	else:
		intro_index -= 1
		_render_intro()

func _intro_next() -> void:
	if intro_index >= INTRO.size()-1:
		_finish_intro()
		return
	intro_index += 1
	_render_intro()

func _finish_intro() -> void:
	if page_name != "intro" or roster == null or not campaign_available or chosen_house.is_empty(): return
	campaign_requested.emit(seed_value,roster.snapshot(),chosen_house)

func show_settings() -> void:
	var v := _page("settings")
	_heading(v,"Настройки","Настройте игру под свой экран, звук и управление.")
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation",20)
	v.add_child(columns)
	var sidebar := VBoxContainer.new()
	sidebar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	sidebar.add_theme_constant_override("separation",6)
	columns.add_child(sidebar)
	for item in [["video","Графика"],["audio","Звук"],["controls","Управление"],["game","Интерфейс"]]:
		sidebar.add_child(Skin.settings_tab(item[0],item[1],_settings_tab==item[0],_select_settings.bind(item[0])))
	var content := UI.panel(columns)
	content.name = "SettingsContent"
	var content_frame := content.get_parent() as PanelContainer
	content_frame.add_theme_stylebox_override("panel",UI.window_style())
	content_frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	content.add_theme_constant_override("separation",14)
	match _settings_tab:
		"video":
			UI.section(content,"Экран и изображение")
			content.add_child(UI.wrap_label("Разрешение и режим отображения. Настройки применяются кнопкой ниже.",UI.MUTED))
			var modes := OptionButton.new()
			for size in Settings.RESOLUTIONS: modes.add_item("%d × %d" % [size.x,size.y])
			modes.select(settings.resolution_index)
			modes.item_selected.connect(func(i): settings.resolution_index=i)
			modes.name = "ResolutionChoice"
			_setting_row(content,"Разрешение окна",modes,"Применяется в оконном режиме.")
			_toggle(content,"Полноэкранный режим",settings.fullscreen,func(value): settings.fullscreen=value)
			_toggle(content,"Вертикальная синхронизация",settings.vsync,func(value): settings.vsync=value)
		"audio":
			UI.section(content,"Громкость")
			content.add_child(UI.wrap_label("Изменения звука слышны сразу. Примените, чтобы сохранить.",UI.MUTED))
			_volume(content,"Общая громкость",settings.master_volume,func(value): settings.master_volume=value; settings.apply_audio(),"MasterVolume","Все звуки игры.")
			_volume(content,"Громкость музыки",settings.music_volume,func(value): settings.music_volume=value; settings.apply_audio(),"MusicVolume","Музыкальное сопровождение.")
			_volume(content,"Эффекты",settings.effects_volume,func(value): settings.effects_volume=value; settings.apply_audio(),"EffectsVolume","Окружение, действия и звуки интерфейса.")
		"controls":
			UI.section(content,"Горячие клавиши")
			content.add_child(UI.wrap_label("Нажмите на клавишу справа, чтобы переназначить действие.",UI.MUTED))
			var scroll := ScrollContainer.new()
			scroll.custom_minimum_size.y=clampf(size.y*.48,230,460)
			scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
			content.add_child(scroll)
			var rows := VBoxContainer.new()
			rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			scroll.add_child(rows)
			for action in _controls_service.defaults:
				if action == "cancel_or_menu": continue
				var b := UI.button(OS.get_keycode_string(_controls_service.binding(action)))
				b.pressed.connect(_capture_key.bind(action,b))
				b.name = "Binding_"+str(action)
				_setting_row(rows,_binding_label(action),b)
			rows.add_child(UI.wrap_label("ЛКМ — выбор, Ctrl + ЛКМ — группа. ПКМ по полу — идти, Ctrl + ПКМ — бежать, Alt + ПКМ — в присяде (частный дом). Shift + ПКМ — очередь. ПКМ по предмету — действия. Esc — закрыть окно.",UI.MUTED))
			rows.add_child(UI.button("СБРОСИТЬ КЛАВИШИ",func(): _controls_service.reset_bindings(); _controls_service.save_bindings(); show_settings()))
		"game":
			UI.section(content,"Читаемость и анимация")
			content.add_child(UI.wrap_label("Размер элементов и движение декоративного фона меню.",UI.MUTED))
			var scales := OptionButton.new()
			var closest := 0
			for i in range(Settings.UI_SCALES.size()):
				scales.add_item("%d%%" % roundi(Settings.UI_SCALES[i]*100.0))
				if absf(Settings.UI_SCALES[i]-settings.ui_scale) < absf(Settings.UI_SCALES[closest]-settings.ui_scale): closest = i
			scales.select(closest)
			scales.item_selected.connect(func(i): settings.ui_scale = Settings.UI_SCALES[i])
			scales.name = "InterfaceScale"
			_setting_row(content,"Масштаб интерфейса",scales,"Размер текста и элементов.")
			_toggle(content,"Анимации меню и снег",settings.menu_motion,func(value): settings.menu_motion=value)
			content.add_child(UI.wrap_label("Язык интерфейса: русский.",UI.MUTED))
	var result := UI.label("",16,UI.AMBER)
	content.add_child(result)
	var buttons := HBoxContainer.new()
	content.add_child(buttons)
	var back := UI.button("Назад",_settings_back)
	back.name = "SettingsBack"
	buttons.add_child(back)
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(space)
	var apply := UI.button("Применить",func():
		settings.apply()
		_apply_visual_settings()
		result.text = "Настройки сохранены." if settings.save() == OK else "Не удалось записать настройки.")
	apply.name = "SettingsApply"
	apply.custom_minimum_size.x = 180
	UI.accent(apply)
	buttons.add_child(apply)

func _select_settings(id: String) -> void:
	_settings_tab = id
	show_settings()

func _setting_row(v: VBoxContainer,name: String,control: Control,detail: String = "") -> void:
	Skin.setting_row(v,name,control,detail)


func _toggle(v: VBoxContainer,name: String,value: bool,cb: Callable) -> void:
	var toggle := CheckButton.new()
	toggle.button_pressed = value
	toggle.toggled.connect(cb)
	_setting_row(v,name,toggle)

func _volume(v: VBoxContainer,name: String,value: float,cb: Callable,id: String = "",detail: String = "") -> void:
	var row := HBoxContainer.new()
	var slider := HSlider.new()
	if not id.is_empty(): slider.name = id
	slider.max_value = 1.0
	slider.step = 0.01
	slider.value = value
	slider.custom_minimum_size = Vector2(168,30)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var number := UI.label("%d%%" % roundi(value*100.0),17,UI.TEXT)
	number.custom_minimum_size.x = 48
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slider.value_changed.connect(func(x): number.text="%d%%" % roundi(x*100.0); cb.call(x))
	row.add_child(slider)
	row.add_child(number)
	_setting_row(v,name,row,detail)


func show_about() -> void:
	var v := _page("about")
	_heading(v,"ОБ ИГРЕ")
	var p := UI.panel(v)
	p.add_child(UI.label("NO ONE SLEEPS ALONE",28))
	p.add_child(UI.wrap_label("Зима. Эпидемия N-17. Группа незнакомцев пытается пережить распад мира и добраться до последней эвакуации."))
	p.add_child(UI.label("Разработка: Deenfoool",18,UI.AMBER))
	p.add_child(UI.wrap_label("PRE-ALPHA 0.0.16. Игра находится в ранней разработке.",UI.MUTED))
	_gap(p)
	v.add_child(UI.button("НАЗАД",show_main))

func _binding_label(action: String) -> String:
	var labels := {"camera_up":"Камера вверх","camera_down":"Камера вниз","camera_left":"Камера влево","camera_right":"Камера вправо","tactical_pause":"Тактическая пауза","speed_1":"Скорость ×1","speed_2":"Скорость ×2","speed_4":"Скорость ×4"}
	if action.begins_with("select_survivor_"): return "Выбор персонажа "+action.trim_prefix("select_survivor_")
	return str(labels.get(action,action))

func _capture_key(action: String,b: Button) -> void:
	_capture_action = action
	_capture_button = b
	b.text = "Нажмите клавишу"

func _input(event: InputEvent) -> void:
	if _capture_action.is_empty() or not event is InputEventKey or not event.pressed or event.echo: return
	get_viewport().set_input_as_handled()
	if not is_instance_valid(_capture_button):
		_capture_action = ""
		return
	if event.physical_keycode == KEY_ESCAPE:
		_capture_button.text = OS.get_keycode_string(_controls_service.binding(_capture_action))
	elif _controls_service.rebind(_capture_action,event.physical_keycode):
		_controls_service.save_bindings()
		_capture_button.text = OS.get_keycode_string(_controls_service.binding(_capture_action))
	else:
		_capture_button.text = "Занята / запрещена"
	_capture_action = ""

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"): return
	get_viewport().set_input_as_handled()
	match page_name:
		"main": _quit_dialog.popup_centered()
		"roster": show_campaign()
		"houses": show_roster()
		"confirm": show_houses()
		"intro": _intro_back()
		"settings": _settings_back()
		_: show_main()
