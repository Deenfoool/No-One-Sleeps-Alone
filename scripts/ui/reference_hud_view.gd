extends Control
## World-first HUD: compact bottom rail, raised campaign clock, live roster and stock.
const HudArt=preload("res://scripts/ui/reference_hud_skin.gd")
const Plaque=preload("res://scripts/ui/reference_time_plaque.gd")
const ThemeSource=preload("res://scripts/ui/survival_theme.gd")
const Portrait=preload("res://scripts/ui/portrait_library.gd")
const Art=preload("res://scripts/ui/menu_art.gd")
const PRIMARY=["meal","water","wood","medicine","boards","fuel","ammo"]
const TITLES={"meal":"Готовая еда","water":"Вода","wood":"Дрова","medicine":"Лекарства","boards":"Доски","fuel":"Топливо","ammo":"Боезапас"}
const BASE_WIDTH := 1672.0
const RAIL_HEIGHT := 104.0
const DESIGN_HEIGHT := 940.5
const CARD_WIDTH := 184.0
var owner_ui:Control
var panel:PanelContainer
var content:Control
var resource_panel:Panel
var resource_scroll:ScrollContainer
var resources:GridContainer
var resource_values:Dictionary={}
var resource_cells:Dictionary={}
var portrait_scroll:ScrollContainer
var portraits:HBoxContainer
var actor_buttons:Dictionary={}
var card_parts:Dictionary={}
var speed_buttons:Dictionary={}
var pause_button:Button
var action_buttons:Dictionary={}
var time_bar:Control
var time_label:Label
var day_label:Label
var weather_label:Label
var evacuation:RichTextLabel
var tasks_label:Label
var logo:TextureRect
var notice:Label
var notice_seconds:float=0
var actors:Array=[]
var scale_factor:float=1
var rail_left:float=0
var last_ids:Array=[]
var cached_stock:Dictionary={}
var _paused:bool=false
var _clock_pattern := RegEx.new()
var _day_pattern := RegEx.new()

func bind(ui:Control)->void:
	owner_ui=ui;mouse_filter=Control.MOUSE_FILTER_IGNORE
	_clock_pattern.compile("[0-9]{2}:[0-9]{2}")
	_day_pattern.compile("Д([0-9]+)")
	panel=PanelContainer.new();panel.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE);panel.add_theme_stylebox_override("panel",HudArt.box("panel"))
	content=Control.new();content.mouse_filter=Control.MOUSE_FILTER_IGNORE;panel.add_child(content)
	var graphite:=TextureRect.new()
	graphite.name="GraphiteSurface"
	graphite.texture=preload("res://assets/ui/themes/graphite_rail.svg")
	graphite.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	graphite.stretch_mode=TextureRect.STRETCH_SCALE
	graphite.mouse_filter=Control.MOUSE_FILTER_IGNORE
	graphite.modulate.a=.42
	content.add_child(graphite)
	graphite.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resource_panel=Panel.new();resource_panel.add_theme_stylebox_override("panel",HudArt.box("panel"));content.add_child(resource_panel)
	resource_scroll=ScrollContainer.new();resource_scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;resource_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;resource_panel.add_child(resource_scroll)
	resources=GridContainer.new();resources.columns=PRIMARY.size();resources.add_theme_constant_override("h_separation",0);resources.size_flags_vertical=Control.SIZE_SHRINK_CENTER;resource_scroll.add_child(resources)
	for id in PRIMARY:
		var cell:=VBoxContainer.new();cell.alignment=BoxContainer.ALIGNMENT_CENTER;cell.add_theme_constant_override("separation",3);resources.add_child(cell)
		var image:=_image(cell,id)
		var amount:=_label(cell,"0",22);amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		amount.add_theme_font_override("font",ThemeSource.numeric_font())
		cell.mouse_filter=Control.MOUSE_FILTER_STOP
		var name_label:=_label(cell,{"meal":"Еда","water":"Вода","wood":"Дрова","medicine":"Мед.","boards":"Доски","fuel":"Топл.","ammo":"Патроны"}[id],13)
		name_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		resource_values[id]=amount;resource_cells[id]={"cell":cell,"icon":image,"name":name_label}
	for i in range(1,PRIMARY.size()):
		var divider:=ColorRect.new();divider.name="ResourceDivider"+str(i);divider.color=ThemeSource.BORDER;divider.mouse_filter=Control.MOUSE_FILTER_IGNORE;resource_panel.add_child(divider)
	portrait_scroll=ScrollContainer.new();portrait_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO;portrait_scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;content.add_child(portrait_scroll)
	portraits=HBoxContainer.new();portraits.size_flags_vertical=Control.SIZE_SHRINK_BEGIN;portrait_scroll.add_child(portraits)
	for pair in [["tasks","Задания"],["map","Карта"],["journal","Журнал"]]:
		var b:=Button.new();b.text="";b.tooltip_text=pair[1];b.mouse_filter=Control.MOUSE_FILTER_STOP;HudArt.button(b);content.add_child(b)
		var image:=_image(b,pair[0]);var label:=_label(b,pair[1],22)
		action_buttons[pair[0]]={"button":b,"icon":image,"label":label}
		if pair[0]=="tasks":b.pressed.connect(show_tasks)
		elif pair[0]=="map":b.pressed.connect(func():owner_ui.map_requested.emit())
		else:b.pressed.connect(func():owner_ui.journal_requested.emit())
		b.pressed.connect(func():ThemeSource.sound(ThemeSource.CLICK))
	pause_button=Button.new();HudArt.button(pause_button);content.add_child(pause_button);pause_button.pressed.connect(func():owner_ui.pause_requested.emit())
	_image(pause_button,"pause").name="PauseIcon";_label(pause_button,"Пауза",22).name="PauseText"
	for rate in [1,2,4]:
		var b:=Button.new();b.text="x"+str(rate);b.add_theme_font_size_override("font_size",22);HudArt.button(b);content.add_child(b);speed_buttons[rate]=b
		b.pressed.connect(func():owner_ui.speed_requested.emit(rate))
	time_bar=Plaque.new();content.add_child(time_bar)
	_image(time_bar,"clock").name="ClockIcon";time_label=_label(time_bar,"00:00",22)
	day_label=_label(time_bar,"",16)
	_image(time_bar,"temperature").name="WeatherIcon";weather_label=_label(time_bar,"На улице: −19°C",22)
	_image(time_bar,"bus").name="BusIcon";evacuation=RichTextLabel.new();evacuation.bbcode_enabled=true;evacuation.scroll_active=false;evacuation.mouse_filter=Control.MOUSE_FILTER_IGNORE;time_bar.add_child(evacuation)
	for i in range(2):
		var line:=ColorRect.new();line.color=ThemeSource.BORDER;line.mouse_filter=Control.MOUSE_FILTER_IGNORE;line.name="Divider"+str(i);time_bar.add_child(line)
	tasks_label=_label(content,"",18);tasks_label.hide()
	logo=TextureRect.new();logo.texture=Art.texture(Art.LOGO);logo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;logo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;logo.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(logo)
	notice=_label(self,"",19);notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;notice.add_theme_color_override("font_shadow_color",Color.BLACK);notice.add_theme_constant_override("shadow_outline_size",6);notice.hide()
	resized.connect(layout);layout()

func _image(parent:Node,kind:String)->TextureRect:
	var image:=TextureRect.new();image.texture=HudArt.icon(kind);image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;image.mouse_filter=Control.MOUSE_FILTER_IGNORE;parent.add_child(image);return image

func _label(parent:Node,value:String,font_size:int)->Label:
	var label:=Label.new();label.text=value;label.add_theme_font_size_override("font_size",font_size);label.add_theme_color_override("font_color",ThemeSource.TEXT);label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;parent.add_child(label);return label

func _rect(node:Control,rect:Rect2)->void:
	node.position=rect.position*scale_factor;node.size=rect.size*scale_factor
	if node.get_parent()==content:node.position.x+=rail_left

func layout()->void:
	if panel==null:return
	scale_factor=maxf(.01,minf(size.x/BASE_WIDTH,size.y/DESIGN_HEIGHT))
	rail_left=maxf(0,(size.x-BASE_WIDTH*scale_factor)*.5)
	panel.offset_top=-RAIL_HEIGHT*scale_factor;panel.offset_bottom=0
	_rect(resource_panel,Rect2(10,8,432,88))
	_rect(resource_scroll,Rect2(6,0,420,88))
	resources.custom_minimum_size.y=88*scale_factor
	for i in range(1,PRIMARY.size()):
		_rect(resource_panel.get_node("ResourceDivider"+str(i)),Rect2(6+60*i,15,1,58))
	for id in PRIMARY:
		resource_cells[id].cell.custom_minimum_size=Vector2(60,88)*scale_factor
		resource_cells[id].cell.add_theme_constant_override("separation",1)
		resource_cells[id].icon.custom_minimum_size=Vector2(25,25)*scale_factor
		resource_values[id].add_theme_font_size_override("font_size",maxi(17,roundi(23*scale_factor)))
		resource_cells[id].name.add_theme_font_size_override("font_size",maxi(11,roundi(13*scale_factor)))
	_rect(portrait_scroll,Rect2(454,8,778,88))
	portraits.add_theme_constant_override("separation",roundi(8*scale_factor))
	for id in card_parts:_layout_card(id)
	var i:int=0
	for key in ["tasks","map","journal"]:
		var part:Dictionary=action_buttons[key]
		_rect(part.button,Rect2(1246+i*139,8,131,41))
		_rect(part.icon,Rect2(10,10,21,21))
		_rect(part.label,Rect2(36,0,90,41))
		part.label.add_theme_font_size_override("font_size",maxi(13,roundi(18*scale_factor)))
		i+=1
	_rect(pause_button,Rect2(1246,55,170,41))
	_rect(pause_button.get_node("PauseIcon"),Rect2(17,10,21,21))
	_rect(pause_button.get_node("PauseText"),Rect2(48,0,115,41))
	pause_button.get_node("PauseText").add_theme_font_size_override("font_size",maxi(15,roundi(20*scale_factor)))
	i=0
	for rate in [1,2,4]:
		_rect(speed_buttons[rate],Rect2(1426+i*78,55,70,41))
		speed_buttons[rate].add_theme_font_size_override("font_size",maxi(15,roundi(20*scale_factor)))
		i+=1
	_rect(time_bar,Rect2(454,-38,778,39))
	_rect(time_bar.get_node("ClockIcon"),Rect2(20,8,23,23))
	_rect(day_label,Rect2(52,0,75,39))
	_rect(time_label,Rect2(134,0,86,39))
	_rect(time_bar.get_node("WeatherIcon"),Rect2(245,7,21,25))
	_rect(weather_label,Rect2(276,0,170,39))
	_rect(time_bar.get_node("BusIcon"),Rect2(472,6,29,25))
	_rect(evacuation,Rect2(510,6,256,30))
	_rect(time_bar.get_node("Divider0"),Rect2(230,9,1,21))
	_rect(time_bar.get_node("Divider1"),Rect2(456,9,1,21))
	for label in [time_label,weather_label]:
		label.add_theme_font_size_override("font_size",maxi(15,roundi(21*scale_factor)))
	time_label.add_theme_font_override("font",ThemeSource.heading_font())
	day_label.add_theme_font_size_override("font_size",maxi(12,roundi(16*scale_factor)))
	day_label.add_theme_color_override("font_color",ThemeSource.MUTED)
	evacuation.add_theme_font_size_override("normal_font_size",maxi(14,roundi(19*scale_factor)))
	evacuation.add_theme_color_override("default_color",ThemeSource.TEXT)
	logo.hide()
	_rect(notice,Rect2(450,maxf(0.0,size.y/scale_factor-RAIL_HEIGHT-78),772,34))
	notice.position.x=(size.x-notice.size.x)*.5
	notice.add_theme_font_size_override("font_size",maxi(15,roundi(19*scale_factor)))

func _layout_card(id:String)->void:
	var p:Dictionary=card_parts[id];var b:Button=actor_buttons[id]
	b.custom_minimum_size=Vector2(CARD_WIDTH,77)*scale_factor
	_rect(p.image,Rect2(3,3,59,71))
	_rect(p.shade,Rect2(47,3,15,71))
	_rect(p.name,Rect2(67,3,111,21))
	_rect(p.health,Rect2(67,26,72,5))
	_rect(p.health_text,Rect2(143,19,37,18))
	_rect(p.task_icon,Rect2(67,36,16,16))
	_rect(p.task,Rect2(87,32,93,24))
	_rect(p.alert,Rect2(67,55,112,18))
	p.name.add_theme_font_size_override("font_size",maxi(13,roundi(18*scale_factor)))
	p.health_text.add_theme_font_size_override("font_size",maxi(11,roundi(13*scale_factor)))
	p.task.add_theme_font_size_override("font_size",maxi(12,roundi(15*scale_factor)))
	p.alert.add_theme_font_size_override("font_size",maxi(11,roundi(13*scale_factor)))

func update(stock:Dictionary,roster:Array,clock:String,temperature:float,days:int,task:String,selected:Array[String])->void:
	actors=roster.duplicate(true);cached_stock=stock.duplicate();tasks_label.text=task
	_paused="ПАУЗА" in clock
	pause_button.get_node("PauseIcon").texture=HudArt.icon("play" if _paused else "pause")
	pause_button.get_node("PauseText").text="Старт" if _paused else "Пауза";pause_button.tooltip_text="Продолжить · Space" if _paused else "Тактическая пауза · Space"
	var found:RegExMatch=_clock_pattern.search(clock);time_label.text=found.get_string() if found else clock
	var day_match:RegExMatch=_day_pattern.search(clock)
	day_label.text="День "+day_match.get_string(1) if day_match else ""
	time_bar.tooltip_text=clock;weather_label.text="Улица: %s%d°C"%["+" if temperature>=0 else "−",abs(roundi(temperature))]
	evacuation.text="До эвакуации: [color=#cfa36b]%d %s[/color]"%[maxi(0,days),_days_word(maxi(0,days))]
	for rate in speed_buttons:HudArt.button(speed_buttons[rate],("×"+str(rate)) in clock or (rate==1 and not "×" in clock))
	for id in PRIMARY:
		resource_values[id].text=str(stock.get(id,0));var details:String=TITLES[id]+": "+str(stock.get(id,0))
		var empty_essential:bool=id in ["meal","water","wood"] and int(stock.get(id,0))<=0
		resource_values[id].add_theme_color_override("font_color",ThemeSource.RED if empty_essential else ThemeSource.TEXT)
		resource_cells[id].icon.modulate=ThemeSource.RED if empty_essential else Color.WHITE
		if id=="meal":details+="\nСырые продукты: "+str(stock.get("raw_food",0))
		if id=="medicine":details+="\nБинты: "+str(stock.get("bandage",0))
		if id=="boards":details+="\nМеталл: %d · Детали: %d · Ткань: %d"%[stock.get("metal",0),stock.get("components",0),stock.get("cloth",0)]
		if id=="fuel":details+="\nДрова: "+str(stock.get("wood",0))
		resource_cells[id].cell.tooltip_text=details
	var ids:Array=[]
	for a in roster:ids.append(str(a.get("id","")))
	if ids!=last_ids:
		for b in actor_buttons.values():portraits.remove_child(b);b.queue_free()
		actor_buttons.clear();card_parts.clear();last_ids=ids
		for a in roster:_card(a)
		layout()
	for a in roster:
		var id:String=a.id;var b:Button=actor_buttons[id];var p:Dictionary=card_parts[id]
		var health:float=float(a.get("health",0));var critical:String=str(a.get("critical",""));var injured:bool=health<65 or "ран" in critical.to_lower() or "кровотеч" in critical.to_lower()
		var description:Dictionary=_task(str(a.get("task","Ожидание")),injured,health)
		p.name.text=str(a.get("name",id));p.health.value=health;p.task.text=description.text;p.task_icon.texture=HudArt.icon(description.icon)
		p.health_text.text="%d%%" % roundi(health)
		p.health_text.add_theme_font_override("font",ThemeSource.numeric_font())
		p.health_text.add_theme_color_override("font_color",ThemeSource.RED if injured else ThemeSource.MUTED)
		p.health.add_theme_stylebox_override("fill",HudArt.health_fill(injured))
		p.alert.text="ПОГИБ" if health<=0 else ("РАНЕН" if injured else ("ВНИМАНИЕ" if not critical.is_empty() else ""))
		p.alert.add_theme_color_override("font_color",ThemeSource.RED if injured else ThemeSource.AMBER)
		p.task.add_theme_color_override("font_color",ThemeSource.MUTED if health<=0 else ThemeSource.TEXT)
		p.task_icon.modulate=ThemeSource.MUTED if health<=0 else Color.WHITE
		p.image.texture=a.get("portrait") if a.get("portrait") is Texture2D else Portrait.texture(str(a.get("portrait_id","")))
		b.disabled=health<=0;HudArt.button(b,id in selected)
		p.image.modulate=Color(.55,.55,.55,1) if health<=0 else Color.WHITE
		b.tooltip_text="%s · здоровье %d%%\n%s%s"%[a.get("name",id),roundi(health),a.get("task",""),("\n"+critical) if not critical.is_empty() else ""]

func _card(a:Dictionary)->void:
	var id:String=a.id;var b:=Button.new();b.clip_contents=true;b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND;portraits.add_child(b);b.pressed.connect(owner_ui._select.bind(id));b.pressed.connect(func():ThemeSource.sound(ThemeSource.CLICK));actor_buttons[id]=b
	var image:=TextureRect.new();image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED;image.mouse_filter=Control.MOUSE_FILTER_IGNORE;b.add_child(image)
	var shade:=ColorRect.new();var shader:=Shader.new();shader.code="shader_type canvas_item; void fragment(){ COLOR=vec4(0.02,0.025,0.02,smoothstep(0.0,0.48,UV.x)*0.82); }";var material:=ShaderMaterial.new();material.shader=shader;shade.material=material;shade.mouse_filter=Control.MOUSE_FILTER_IGNORE;b.add_child(shade)
	var name_label:=_label(b,"",18);var task_icon:=_image(b,"idle");var task_label:=_label(b,"",17)
	var health_text:=_label(b,"",13);var alert:=_label(b,"",12)
	var health:=ProgressBar.new();health.max_value=100;health.show_percentage=false;health.mouse_filter=Control.MOUSE_FILTER_IGNORE
	health.add_theme_stylebox_override("background",ThemeSource.style(Color("#111719"),Color("#3a4040"),0))
	health.add_theme_stylebox_override("fill",ThemeSource.style(Color("#91a88b"),Color("#91a88b"),0))
	b.add_child(health)
	card_parts[id]={"image":image,"shade":shade,"name":name_label,"task_icon":task_icon,"task":task_label,"health":health,"health_text":health_text,"alert":alert}

func _task(value:String,_injured:bool,health:float)->Dictionary:
	if health<=0:return {"text":"погиб","icon":"cross"}
	var t:String=value.to_lower()
	if "готов" in t:return {"text":"готовит","icon":"meal"}
	if "стро" in t or "ремонт" in t:return {"text":"строит" if "стро" in t else "чинит","icon":"hammer"}
	if "спать" in t or "спит" in t:return {"text":"спит","icon":"bed"}
	if "отдых" in t:return {"text":"отдыхает","icon":"bed"}
	if "дров" in t or "включ" in t or "печ" in t:return {"text":"топит печь","icon":"wood"}
	if "идёт" in t or "путь" in t or "движ" in t or "беж" in t:return {"text":"в пути","icon":"walk"}
	if "охран" in t or "дежур" in t or "защищ" in t:return {"text":"охраняет","icon":"guard"}
	if "пить" in t or "воду" in t or "снег" in t:return {"text":"вода","icon":"drink"}
	if "обыск" in t or "добыч" in t or "взять" in t:return {"text":"ищет","icon":"pack"}
	if "работ" in t or "бинт" in t:return {"text":"работает","icon":"work"}
	return {"text":"ожидает" if "ожидан" in t or "задач" in t else value.to_lower(),"icon":"idle"}


func _days_word(value:int)->String:
	if value%100 in [11,12,13,14]:return "дней"
	if value%10==1:return "день"
	if value%10 in [2,3,4]:return "дня"
	return "дней"

func show_tasks()->void:
	var column:VBoxContainer=owner_ui._open_window("tasks","Задачи группы")
	ThemeSource.section(column,"Цель кампании")
	column.add_child(ThemeSource.wrap_label(tasks_label.text,ThemeSource.TEXT,22))
	ThemeSource.section(column,"Текущие занятия")
	for a in actors:
		var card := ThemeSource.panel(column)
		card.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
		var row := HBoxContainer.new()
		card.add_child(row)
		var portrait := Portrait.view(row,str(a.get("portrait_id","")),Vector2(52,52))
		if a.get("portrait") is Texture2D: portrait.texture=a["portrait"]
		var caption := VBoxContainer.new()
		caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(caption)
		caption.add_child(ThemeSource.label(str(a.get("name",a.id)),20))
		caption.add_child(ThemeSource.wrap_label(str(a.get("task","Ожидание")),ThemeSource.MUTED,17))
		var critical := str(a.get("critical",""))
		if not critical.is_empty():caption.add_child(ThemeSource.wrap_label(critical,ThemeSource.RED,16))


func show_notice(message:String)->void:
	notice.text=message;notice_seconds=3;notice.modulate.a=1;notice.show()
func _process(delta:float)->void:
	if notice_seconds<=0:return
	notice_seconds=maxf(0,notice_seconds-delta);notice.modulate.a=minf(1,notice_seconds);notice.visible=notice_seconds>0
