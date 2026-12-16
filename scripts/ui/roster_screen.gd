extends RefCounted
## Campaign setup presentation. The roster remains the sole owner of generated profiles.
const UI = preload("res://scripts/ui/survival_theme.gd")
const Portraits = preload("res://scripts/ui/portrait_library.gd")
const Preview = preload("res://scripts/ui/avatar_preview.gd")
const Clothes = preload("res://scripts/characters/civilian_models.gd")
const Traits = preload("res://scripts/characters/personality/trait_catalog.gd")
const Skin = preload("res://scripts/ui/menu_skin.gd")
const SKILLS := {"mechanics":"Механика","construction":"Строительство","medicine":"Медицина","cooking":"Кулинария","shooting":"Стрельба","melee":"Ближний бой","social":"Общение"}
const TABS := ["skills","traits","story"]

static func build(root: VBoxContainer,profiles: Array[Dictionary],selected: int,state: Dictionary,choose: Callable,reroll: Callable,back: Callable,next: Callable,view_height: float) -> void:
	if profiles.is_empty(): return
	selected = clampi(selected,0,profiles.size()-1)
	var profile: Dictionary = profiles[selected]
	var columns := BoxContainer.new()
	columns.name = "RosterColumns"
	columns.add_theme_constant_override("separation",16)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(columns)
	var left := UI.panel(columns)
	left.name = "RosterList"
	left.custom_minimum_size.x = 244
	var left_frame := left.get_parent() as PanelContainer
	left_frame.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	UI.section(left,"Выжившие")
	left.add_child(UI.label("%d человека в группе" % profiles.size(),16,UI.MUTED))
	for i in range(profiles.size()):
		var member: Dictionary = profiles[i]
		var button := UI.button("",choose.bind(i))
		button.name = "RosterMember_"+str(i)
		button.custom_minimum_size.y = 82
		button.tooltip_text = full_name(member)
		Skin.navigation(button,i==selected)
		left.add_child(button)
		var inset := MarginContainer.new()
		inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for side in ["top","bottom","left","right"]: inset.add_theme_constant_override("margin_"+side,8)
		button.add_child(inset)
		var line := HBoxContainer.new()
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_theme_constant_override("separation",10)
		inset.add_child(line)
		Portraits.view(line,str(member.get("appearance",{}).get("portrait_id","")),Vector2(62,62))
		var labels := VBoxContainer.new()
		labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
		labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		labels.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		labels.add_theme_constant_override("separation",3)
		line.add_child(labels)
		var name := UI.wrap_label(full_name(member),UI.AMBER if i==selected else UI.TEXT,17)
		name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		labels.add_child(name)
		var occupation := UI.wrap_label(str(member.get("profession_name","")),UI.MUTED,14)
		occupation.mouse_filter = Control.MOUSE_FILTER_IGNORE
		labels.add_child(occupation)
	left.add_child(UI.wrap_label("Вы можете заменить любого выжившего, не меняя остальных.",UI.MUTED,15))
	var center := UI.panel(columns)
	center.name = "RosterPreview"
	center.custom_minimum_size.x = 300
	var center_frame := center.get_parent() as PanelContainer
	center_frame.size_flags_stretch_ratio = 1.15
	var name := UI.wrap_label(full_name(profile),UI.TEXT,32)
	name.name = "RosterSelectedName"
	name.add_theme_font_override("font",UI.heading_font())
	center.add_child(name)
	center.add_child(UI.wrap_label("%s · %d лет" % [profile.get("profession_name",""),profile.get("age",0)],UI.MUTED,19))
	var preview := Preview.new()
	preview.name = "RosterAvatar"
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.custom_minimum_size.y = clampf(view_height*0.43,310,490)
	center.add_child(preview)
	preview.configure(profile,selected)
	var appearance: Dictionary = profile.get("appearance",{})
	center.add_child(UI.wrap_label("%d см · %s" % [int(appearance.get("height_cm",175)),Clothes.LABELS[Clothes.outfit(profile)]],UI.TEXT,16))
	var tools := HBoxContainer.new()
	center.add_child(tools)
	var rotate := UI.label("ЛКМ: вращение",15,UI.MUTED)
	rotate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools.add_child(rotate)
	var reset := UI.button("Сброс ракурса",preview.reset_view)
	reset.name = "RosterResetView"
	tools.add_child(reset)
	var roll := UI.button("Заменить персонажа",reroll)
	roll.name = "RosterReroll"
	roll.custom_minimum_size.y = 46
	center.add_child(roll)
	var right := UI.panel(columns)
	right.name = "RosterDetails"
	right.custom_minimum_size.x = 370
	var right_frame := right.get_parent() as PanelContainer
	right_frame.size_flags_stretch_ratio = 1.0
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation",4)
	right.add_child(tabs)
	var details_scroll := ScrollContainer.new()
	details_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	details_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	details_scroll.follow_focus=true
	details_scroll.custom_minimum_size.y = 300
	right.add_child(details_scroll)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details_scroll.add_child(details)
	if str(state.get("tab","skills")) not in TABS: state["tab"] = "skills"
	var group := ButtonGroup.new()
	for i in range(TABS.size()):
		var id: String = TABS[i]
		var tab := UI.button(["Навыки","Характер","История"][i])
		tab.name = "RosterTab_"+id
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.add_theme_font_size_override("font_size",18)
		tab.toggle_mode = true
		tab.button_group = group
		tab.button_pressed = id == state["tab"]
		tab.pressed.connect(_switch.bind(details,details_scroll,profile,state,id))
		tabs.add_child(tab)
	_render(details,profile,str(state["tab"]))
	var footer := HBoxContainer.new()
	root.add_child(footer)
	var prev := UI.button("Назад",back)
	prev.name = "RosterBack"
	footer.add_child(prev)
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(space)
	var proceed := UI.button("Выбрать убежище",next)
	proceed.name = "RosterNext"
	proceed.custom_minimum_size = Vector2(220,48)
	UI.accent(proceed)
	footer.add_child(proceed)

static func full_name(profile: Dictionary) -> String:
	return (str(profile.get("first_name",""))+" "+str(profile.get("last_name",""))).strip_edges()

static func _switch(details: VBoxContainer,scroll: ScrollContainer,profile: Dictionary,state: Dictionary,id: String) -> void:
	state["tab"] = id
	_render(details,profile,id)
	scroll.set_deferred("scroll_vertical",0)

static func _render(details: VBoxContainer,profile: Dictionary,id: String) -> void:
	for child in details.get_children():
		details.remove_child(child)
		child.queue_free()
	match id:
		"skills":
			UI.section(details,"Опыт и навыки")
			details.add_child(UI.wrap_label("Шкала от 0 до 20. Знаки + показывают интерес к навыку.",UI.MUTED,15))
			for skill in SKILLS:
				var level := clampi(int(profile.get("skills",{}).get(skill,0)),0,20)
				var interest := int(profile.get("interests",{}).get(skill,0))
				var row := HBoxContainer.new()
				details.add_child(row)
				var title := UI.label(SKILLS[skill],18)
				title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.add_child(title)
				if interest>0: row.add_child(UI.label("+" if interest==1 else "++",16,UI.AMBER))
				row.add_child(UI.label("%02d / 20" % level,17,UI.TEXT))
				var bar := ProgressBar.new()
				bar.max_value = 20
				bar.value = level
				bar.show_percentage = false
				bar.custom_minimum_size.y = 7
				details.add_child(bar)
		"traits":
			_trait(details,"Сильные стороны",profile.get("positive_traits",[]),UI.GREEN)
			_trait(details,"Слабые стороны",profile.get("negative_traits",[]),UI.RED)
			_trait(details,"Особенности",profile.get("mixed_traits",[]),UI.AMBER)
			_trait(details,"Привычки",profile.get("habits",[]),UI.TEXT)
			_trait(details,"Здоровье",profile.get("health_conditions",[]),UI.TEXT)
		"story":
			UI.section(details,"Детство")
			details.add_child(UI.wrap_label(str(profile.get("childhood","")),UI.TEXT,19))
			UI.section(details,"До катастрофы")
			details.add_child(UI.wrap_label(str(profile.get("adulthood","")),UI.TEXT,19))

static func _trait(parent: VBoxContainer,title: String,ids: Array,color: Color) -> void:
	UI.section(parent,title)
	if ids.is_empty():
		parent.add_child(UI.label("Нет",16,UI.MUTED))
		return
	for id in ids:
		var row := HBoxContainer.new()
		parent.add_child(row)
		var marker := ColorRect.new()
		marker.color = color
		marker.custom_minimum_size = Vector2(4,17)
		marker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(marker)
		var caption := UI.wrap_label(str(Traits.get_entry(str(id)).get("name",id)),UI.TEXT,18)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(caption)
