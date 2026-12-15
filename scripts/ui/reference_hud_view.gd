extends Control
## Owner reference, 1672x941: normalized geometry; every label comes from live game data.
const HudArt=preload("res://scripts/ui/reference_hud_skin.gd")
const Plaque=preload("res://scripts/ui/reference_time_plaque.gd")
const ThemeSource=preload("res://scripts/ui/survival_theme.gd")
const Portrait=preload("res://scripts/ui/portrait_library.gd")
const Art=preload("res://scripts/ui/menu_art.gd")
const PRIMARY=["meal","water","medicine","boards","fuel","ammo"]
const TITLES={"meal":"Готовая еда","water":"Вода","medicine":"Лекарства","boards":"Доски","fuel":"Топливо","ammo":"Боезапас"}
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
var weather_label:Label
var evacuation:RichTextLabel
var tasks_label:Label
var logo:TextureRect
var notice:Label
var notice_seconds:float=0
var actors:Array=[]
var scale_factor:float=1
var last_ids:Array=[]
var cached_stock:Dictionary={}
var _paused:bool=false

func bind(ui:Control)->void:
	owner_ui=ui;mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel=PanelContainer.new();panel.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE);panel.add_theme_stylebox_override("panel",HudArt.box("panel"))
	content=Control.new();content.mouse_filter=Control.MOUSE_FILTER_IGNORE;panel.add_child(content)
	resource_panel=Panel.new();resource_panel.add_theme_stylebox_override("panel",HudArt.box("panel"));content.add_child(resource_panel)
	resource_scroll=ScrollContainer.new();resource_scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;resource_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;resource_panel.add_child(resource_scroll)
	resources=GridContainer.new();resources.columns=6;resources.add_theme_constant_override("h_separation",0);resources.size_flags_vertical=Control.SIZE_SHRINK_CENTER;resource_scroll.add_child(resources)
	for id in PRIMARY:
		var cell:=VBoxContainer.new();cell.alignment=BoxContainer.ALIGNMENT_CENTER;cell.add_theme_constant_override("separation",7);resources.add_child(cell)
		var image:=_image(cell,id)
		var amount:=_label(cell,"0",22);amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var name_label:=_label(cell,{"meal":"Еда","water":"Вода","medicine":"Мед.","boards":"Доски","fuel":"Топл.","ammo":"Патроны"}[id],13)
		name_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		resource_values[id]=amount;resource_cells[id]={"cell":cell,"icon":image,"name":name_label}
	for i in range(1,6):
		var divider:=ColorRect.new();divider.name="ResourceDivider"+str(i);divider.color=Color("615f51");divider.mouse_filter=Control.MOUSE_FILTER_IGNORE;resource_panel.add_child(divider)
	portrait_scroll=ScrollContainer.new();portrait_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO;portrait_scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;content.add_child(portrait_scroll)
	portraits=HBoxContainer.new();portraits.size_flags_vertical=Control.SIZE_SHRINK_BEGIN;portrait_scroll.add_child(portraits)
	for pair in [["tasks","Задания"],["map","Карта"],["journal","Журнал"]]:
		var b:=Button.new();b.text="";b.mouse_filter=Control.MOUSE_FILTER_STOP;HudArt.button(b);content.add_child(b)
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
	_image(time_bar,"temperature").name="WeatherIcon";weather_label=_label(time_bar,"На улице: −19°C",22)
	_image(time_bar,"bus").name="BusIcon";evacuation=RichTextLabel.new();evacuation.bbcode_enabled=true;evacuation.scroll_active=false;evacuation.mouse_filter=Control.MOUSE_FILTER_IGNORE;time_bar.add_child(evacuation)
	for i in range(2):
		var line:=ColorRect.new();line.color=Color("615f51");line.mouse_filter=Control.MOUSE_FILTER_IGNORE;line.name="Divider"+str(i);time_bar.add_child(line)
	tasks_label=_label(content,"",18);tasks_label.hide()
	logo=TextureRect.new();logo.texture=Art.texture(Art.LOGO);logo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;logo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;logo.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(logo)
	notice=_label(self,"",19);notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;notice.add_theme_color_override("font_shadow_color",Color.BLACK);notice.add_theme_constant_override("shadow_outline_size",6);notice.hide()
	resized.connect(layout);layout()

func _image(parent:Node,kind:String)->TextureRect:
	var image:=TextureRect.new();image.texture=HudArt.icon(kind);image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;image.mouse_filter=Control.MOUSE_FILTER_IGNORE;parent.add_child(image);return image

func _label(parent:Node,value:String,font_size:int)->Label:
	var label:=Label.new();label.text=value;label.add_theme_font_size_override("font_size",font_size);label.add_theme_color_override("font_color",Color("e0ddce"));label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;parent.add_child(label);return label

func _rect(node:Control,rect:Rect2)->void:
	node.position=rect.position*scale_factor;node.size=rect.size*scale_factor

func layout()->void:
	if panel==null:return
	scale_factor=size.x/1672.0
	panel.offset_top=-173*scale_factor;panel.offset_bottom=0
	_rect(resource_panel,Rect2(8,16,432,140));_rect(resource_scroll,Rect2(7,0,420,140))
	resources.custom_minimum_size.y=140*scale_factor
	for i in range(1,6):_rect(resource_panel.get_node("ResourceDivider"+str(i)),Rect2(7+70*i,28,1,86))
	for id in PRIMARY:
		resource_cells[id].cell.custom_minimum_size=Vector2(70,140)*scale_factor
		resource_cells[id].icon.custom_minimum_size=Vector2(38,38)*scale_factor
		resource_values[id].add_theme_font_size_override("font_size",roundi(22*scale_factor))
		resource_cells[id].name.add_theme_font_size_override("font_size",roundi(13*scale_factor))
	_rect(portrait_scroll,Rect2(455,28,780,132));portraits.add_theme_constant_override("separation",roundi(9*scale_factor))
	for id in card_parts:_layout_card(id)
	var i:int=0
	for key in ["tasks","map","journal"]:
		var part:Dictionary=action_buttons[key];_rect(part.button,Rect2(1255,16+i*46,181,40));_rect(part.icon,Rect2(20,6,26,28));_rect(part.label,Rect2(60,0,115,40));part.label.add_theme_font_size_override("font_size",roundi(22*scale_factor));i+=1
	_rect(pause_button,Rect2(1467,24,188,51));_rect(pause_button.get_node("PauseIcon"),Rect2(45,12,24,27));_rect(pause_button.get_node("PauseText"),Rect2(82,0,103,51))
	pause_button.get_node("PauseText").add_theme_font_size_override("font_size",roundi(22*scale_factor))
	i=0
	for rate in [1,2,4]:_rect(speed_buttons[rate],Rect2(1467+i*64,88,56,39));speed_buttons[rate].add_theme_font_size_override("font_size",roundi(22*scale_factor));i+=1
	_rect(time_bar,Rect2(446,-29,770,43));_rect(time_bar.get_node("ClockIcon"),Rect2(41,9,25,25));_rect(time_label,Rect2(76,0,83,43))
	_rect(time_bar.get_node("WeatherIcon"),Rect2(202,7,23,29));_rect(weather_label,Rect2(234,0,178,43));_rect(time_bar.get_node("BusIcon"),Rect2(461,8,32,28));_rect(evacuation,Rect2(506,7,260,32))
	for j in range(2):_rect(time_bar.get_node("Divider"+str(j)),Rect2(167+j*245,10,1,24))
	for label in [time_label,weather_label]:label.add_theme_font_size_override("font_size",roundi(22*scale_factor))
	evacuation.add_theme_font_size_override("normal_font_size",roundi(22*scale_factor));evacuation.add_theme_color_override("default_color",Color("e0ddce"))
	logo.hide();_rect(notice,Rect2(450,125,772,34));notice.add_theme_font_size_override("font_size",roundi(19*scale_factor))

func _layout_card(id:String)->void:
	var p:Dictionary=card_parts[id];var b:Button=actor_buttons[id]
	b.custom_minimum_size=Vector2(187,121)*scale_factor
	_rect(p.image,Rect2(3,3,77,115));_rect(p.shade,Rect2(65,3,15,115));_rect(p.name,Rect2(86,12,97,24));_rect(p.health,Rect2(87,43,91,7));_rect(p.task_icon,Rect2(86,68,20,20));_rect(p.task,Rect2(110,62,73,35))
	p.name.add_theme_font_size_override("font_size",roundi(19*scale_factor));p.task.add_theme_font_size_override("font_size",roundi(16*scale_factor))

func update(stock:Dictionary,roster:Array,clock:String,temperature:float,days:int,task:String,selected:Array[String])->void:
	actors=roster.duplicate(true);cached_stock=stock.duplicate();tasks_label.text=task
	_paused="ПАУЗА" in clock
	pause_button.get_node("PauseIcon").texture=HudArt.icon("play" if _paused else "pause")
	pause_button.get_node("PauseText").text="Старт" if _paused else "Пауза";pause_button.tooltip_text="Продолжить · Space" if _paused else "Тактическая пауза · Space"
	var regex:=RegEx.new();regex.compile("[0-9]{2}:[0-9]{2}");var found:RegExMatch=regex.search(clock);time_label.text=found.get_string() if found else clock
	time_bar.tooltip_text=clock;weather_label.text="На улице: %s%d°C"%["+" if temperature>=0 else "−",abs(roundi(temperature))]
	evacuation.text="До эвакуации: [color=#d6a35c]%d %s[/color]"%[maxi(0,days),_days_word(maxi(0,days))]
	for rate in speed_buttons:HudArt.button(speed_buttons[rate],("×"+str(rate)) in clock or (rate==1 and not "×" in clock))
	for id in PRIMARY:
		resource_values[id].text=str(stock.get(id,0));var details:String=TITLES[id]+": "+str(stock.get(id,0))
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
		p.task.add_theme_color_override("font_color",Color("c96057") if injured else Color("c4bda5"));p.task_icon.modulate=Color("c75a50") if injured else Color.WHITE
		p.image.texture=a.get("portrait") if a.get("portrait") is Texture2D else Portrait.texture(str(a.get("portrait_id","")))
		b.disabled=health<=0;HudArt.button(b,id in selected)
		b.tooltip_text="%s · здоровье %d%%\n%s%s"%[a.get("name",id),roundi(health),a.get("task",""),("\n"+critical) if not critical.is_empty() else ""]

func _card(a:Dictionary)->void:
	var id:String=a.id;var b:=Button.new();b.clip_contents=true;b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND;portraits.add_child(b);b.pressed.connect(owner_ui._select.bind(id));b.pressed.connect(func():ThemeSource.sound(ThemeSource.CLICK));actor_buttons[id]=b
	var image:=TextureRect.new();image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED;image.mouse_filter=Control.MOUSE_FILTER_IGNORE;b.add_child(image)
	var shade:=ColorRect.new();var shader:=Shader.new();shader.code="shader_type canvas_item; void fragment(){ COLOR=vec4(0.02,0.025,0.02,smoothstep(0.0,0.48,UV.x)*0.82); }";var material:=ShaderMaterial.new();material.shader=shader;shade.material=material;shade.mouse_filter=Control.MOUSE_FILTER_IGNORE;b.add_child(shade)
	var name_label:=_label(b,"",18);var task_icon:=_image(b,"bed");var task_label:=_label(b,"",17)
	var health:=ProgressBar.new();health.max_value=100;health.show_percentage=false;health.mouse_filter=Control.MOUSE_FILTER_IGNORE
	health.add_theme_stylebox_override("background",ThemeSource.style(Color("#111719"),Color("#3a4040"),0))
	health.add_theme_stylebox_override("fill",ThemeSource.style(Color("#91a88b"),Color("#91a88b"),0))
	b.add_child(health)
	card_parts[id]={"image":image,"shade":shade,"name":name_label,"task_icon":task_icon,"task":task_label,"health":health}

func _task(value:String,injured:bool,health:float)->Dictionary:
	if health<=0:return {"text":"погиб","icon":"cross"}
	if injured:return {"text":"ранен","icon":"cross"}
	var t:String=value.to_lower()
	if "готов" in t:return {"text":"готовит","icon":"meal"}
	if "стро" in t or "ремонт" in t:return {"text":"строит" if "стро" in t else "чинит","icon":"hammer"}
	if "спать" in t or "спит" in t:return {"text":"спит","icon":"bed"}
	if "отдых" in t:return {"text":"отдыхает","icon":"bed"}
	if "дров" in t or "включ" in t:return {"text":"топит печь","icon":"fuel"}
	if "идёт" in t or "путь" in t:return {"text":"идёт","icon":"map"}
	return {"text":"ожидает" if "ожидан" in t or "задач" in t else value.to_lower(),"icon":"bed"}

func _days_word(value:int)->String:
	if value%100 in [11,12,13,14]:return "дней"
	if value%10==1:return "день"
	if value%10 in [2,3,4]:return "дня"
	return "дней"

func show_tasks()->void:
	var column:VBoxContainer=owner_ui._open_window("tasks","ЗАДАНИЯ")
	column.add_child(ThemeSource.wrap_label(tasks_label.text,ThemeSource.AMBER,22))
	for a in actors:column.add_child(ThemeSource.wrap_label("%s — %s"%[a.get("name",a.id),a.get("task","Ожидание")],ThemeSource.TEXT,20))

func show_notice(message:String)->void:
	notice.text=message;notice_seconds=3;notice.modulate.a=1;notice.show()
func _process(delta:float)->void:
	if notice_seconds<=0:return
	notice_seconds=maxf(0,notice_seconds-delta);notice.modulate.a=minf(1,notice_seconds);notice.visible=notice_seconds>0
