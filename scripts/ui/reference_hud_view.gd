extends Control
## World-first HUD: compact bottom rail, raised campaign clock, live roster and stock.
const HudArt=preload("res://scripts/ui/reference_hud_skin.gd")
const Plaque=preload("res://scripts/ui/reference_time_plaque.gd")
const ThemeSource=preload("res://scripts/ui/survival_theme.gd")
const Portrait=preload("res://scripts/ui/portrait_library.gd")
const Art=preload("res://scripts/ui/menu_art.gd")
const Status=preload("res://scripts/ui/hud_status.gd")
const Settings=preload("res://scripts/ui/ui_settings.gd")
const PRIMARY=["meal","water","wood","medicine","boards","fuel","ammo"]
const TITLES={"meal":"Готовая еда","water":"Вода","wood":"Дрова","medicine":"Лекарства","boards":"Доски","fuel":"Топливо","ammo":"Боезапас"}
const BASE_WIDTH := 1672.0
const RAIL_HEIGHT := 104.0
const DESIGN_HEIGHT := 940.5
const CARD_WIDTH := 184.0
const MIN_READABLE_SCALE := 0.8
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
var warning_button:Button
var warning_icon:TextureRect
var warning_text:Label
var warning_count:Label
var warnings:Array=[]
var _tasks_body:VBoxContainer
var _tasks_snapshot:Array=[]
var previous_selection:Array[String]=[]
var motion_enabled:bool=true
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
	var settings:=Settings.new()
	settings.read()
	motion_enabled=settings.menu_motion and DisplayServer.get_name()!="headless"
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
	resource_scroll=ScrollContainer.new();resource_scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;resource_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO;resource_panel.add_child(resource_scroll)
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
	portrait_scroll.follow_focus=true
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
	warning_button=Button.new();warning_button.name="GroupWarnings";HudArt.button(warning_button);content.add_child(warning_button)
	warning_icon=_image(warning_button,"warning")
	warning_text=_label(warning_button,"",17)
	warning_count=_label(warning_button,"",15)
	warning_count.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	warning_button.pressed.connect(show_tasks)
	warning_button.hide()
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
	var resource_scale:=maxf(MIN_READABLE_SCALE,scale_factor)
	rail_left=maxf(0,(size.x-BASE_WIDTH*scale_factor)*.5)
	panel.offset_top=-RAIL_HEIGHT*scale_factor;panel.offset_bottom=0
	_rect(resource_panel,Rect2(10,8,432,88))
	_rect(resource_scroll,Rect2(6,0,420,88))
	var resource_height:=maxf(0.0,88*scale_factor-(14.0 if scale_factor<MIN_READABLE_SCALE else 0.0))
	resources.custom_minimum_size.y=resource_height
	for i in range(1,PRIMARY.size()):
		var divider:Control=resource_panel.get_node("ResourceDivider"+str(i))
		divider.visible=scale_factor>=MIN_READABLE_SCALE
		_rect(divider,Rect2(6+60*i,15,1,58))
	for id in PRIMARY:
		resource_cells[id].cell.custom_minimum_size=Vector2(60*resource_scale,resource_height)
		resource_cells[id].cell.add_theme_constant_override("separation",1)
		resource_cells[id].icon.custom_minimum_size=Vector2(25,25)*scale_factor
		resource_values[id].add_theme_font_size_override("font_size",maxi(17,roundi(23*resource_scale)))
		resource_cells[id].name.add_theme_font_size_override("font_size",maxi(11,roundi(13*resource_scale)))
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
	_rect(warning_button,Rect2(10,-38,432,36))
	_rect(warning_icon,Rect2(10,8,21,21))
	_rect(warning_text,Rect2(39,0,338,36))
	_rect(warning_count,Rect2(382,0,40,36))
	warning_text.add_theme_font_size_override("font_size",maxi(13,roundi(17*scale_factor)))
	warning_count.add_theme_font_size_override("font_size",maxi(12,roundi(15*scale_factor)))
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
	_rect(p.condition_icon,Rect2(67,54,15,15))
	_rect(p.alert,Rect2(85,54,94,17) if p.condition_icon.visible else Rect2(67,54,112,17))
	_rect(p.severity_strip,Rect2(0,3,3,71))
	_rect(p.progress,Rect2(67,72,112,3))
	_rect(p.key_bg,Rect2(5,5,21,19))
	_rect(p.key,Rect2(5,5,21,19))
	p.key.add_theme_font_size_override("font_size",maxi(11,roundi(13*scale_factor)))
	p.name.add_theme_font_size_override("font_size",maxi(13,roundi(18*scale_factor)))
	p.health_text.add_theme_font_size_override("font_size",maxi(11,roundi(13*scale_factor)))
	p.task.add_theme_font_size_override("font_size",maxi(12,roundi(15*scale_factor)))
	p.alert.add_theme_font_size_override("font_size",maxi(11,roundi(13*scale_factor)))

func update(stock:Dictionary,roster:Array,clock:String,temperature:float,days:int,task:String,selected:Array[String],targets:Dictionary={})->void:
	actors=roster.duplicate(true);cached_stock=stock.duplicate();tasks_label.text=task
	_paused="ПАУЗА" in clock
	pause_button.get_node("PauseIcon").texture=HudArt.icon("play" if _paused else "pause")
	HudArt.button(pause_button,_paused)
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
		var below:bool=targets.has(id) and int(stock.get(id,0))<int(targets[id])
		var tint:Color=ThemeSource.RED if empty_essential else (ThemeSource.AMBER if below else ThemeSource.TEXT)
		resource_values[id].add_theme_color_override("font_color",tint)
		resource_cells[id].icon.modulate=tint
		if targets.has(id):details+="\nЦелевой запас: "+str(targets[id])
		if id=="meal":details+="\nСырые продукты: "+str(stock.get("raw_food",0))
		if id=="medicine":details+="\nБинты: "+str(stock.get("bandage",0))
		if id=="boards":details+="\nМеталл: %d · Детали: %d · Ткань: %d"%[stock.get("metal",0),stock.get("components",0),stock.get("cloth",0)]
		if id=="fuel":details+="\nДрова: "+str(stock.get("wood",0))
		resource_cells[id].cell.tooltip_text=details
	var ids:Array=[]
	for a in roster:ids.append(str(a.get("id","")))
	if ids!=last_ids:
		for id in actor_buttons.keys():
			if id in ids:continue
			var removed:Button=actor_buttons[id]
			portraits.remove_child(removed);removed.queue_free()
			actor_buttons.erase(id);card_parts.erase(id)
		for a in roster:
			if not actor_buttons.has(a.id):_card(a)
		for i in range(ids.size()):portraits.move_child(actor_buttons[ids[i]],i)
		last_ids=ids
		layout()
	warnings=Status.alerts(roster,stock,targets)
	warning_button.visible=not warnings.is_empty()
	if not warnings.is_empty():
		var first:Dictionary=warnings[0]
		warning_icon.texture=HudArt.icon(first["icon"])
		warning_icon.modulate=Status.color(first["level"])
		warning_text.text=str(first["text"])
		warning_text.add_theme_color_override("font_color",Status.color(first["level"]))
		warning_count.text="+%d" % (warnings.size()-1) if warnings.size()>1 else ""
		warning_count.add_theme_color_override("font_color",ThemeSource.TEXT)
		var messages:Array[String]=[]
		for alert in warnings:messages.append(str(alert["text"]))
		warning_button.tooltip_text="\n".join(messages)+"\nНажмите для подробностей."
	for a in roster:
		var id:String=a.id;var b:Button=actor_buttons[id];var p:Dictionary=card_parts[id]
		var health:float=float(a.get("health",0));var critical:String=str(a.get("critical",""))
		var injured:bool=health<65 or "ongoing_damage" in a.get("flags",[])
		var description:Dictionary=Status.task_display(a)
		if description.is_empty():description=_task(str(a.get("task","Ожидание")),injured,health)
		p.name.text=str(a.get("name",id));p.health.value=health;p.task.text=description.text;p.task_icon.texture=HudArt.icon(description.icon)
		p.key.text=str(a.get("shortcut",""))
		p.key_bg.visible=not p.key.text.is_empty();p.key.visible=p.key_bg.visible
		var action:=Status.progress(a)
		p.progress.visible=not action.is_empty() and health>0
		if p.progress.visible:
			var value:float=float(action["value"])*100.0
			if str(p.get("token",""))!=str(action["token"]) or not motion_enabled:p.progress.value=value
			p["target_progress"]=value
			p["token"]=action["token"]
		else:
			p["token"]="";p["target_progress"]=0.0;p.progress.value=0.0
		p.health_text.text="%d%%" % roundi(health)
		p.health_text.add_theme_font_override("font",ThemeSource.numeric_font())
		p.health_text.add_theme_color_override("font_color",ThemeSource.RED if injured else ThemeSource.MUTED)
		p.health.add_theme_stylebox_override("fill",HudArt.health_fill(injured))
		var state:=Status.condition(a)
		p.alert.text=state["text"]
		var severity:int=int(state["level"])
		var severity_color:Color=Status.color(severity)
		p.alert.add_theme_color_override("font_color",severity_color)
		p.condition_icon.visible=severity>0
		p.condition_icon.texture=HudArt.icon(state["icon"])
		p.condition_icon.modulate=severity_color
		p.severity_strip.visible=severity>0
		p.severity_strip.color=severity_color
		_rect(p.alert,Rect2(85,54,94,17) if severity>0 else Rect2(67,54,112,17))
		if p.alert.text.is_empty() and p.progress.visible:
			p.alert.text="Ещё %d мин" % int(action["remaining"])
			p.alert.add_theme_color_override("font_color",ThemeSource.COLD)
		p.task.add_theme_color_override("font_color",ThemeSource.MUTED if health<=0 else ThemeSource.TEXT)
		p.task_icon.modulate=ThemeSource.MUTED if health<=0 else Color.WHITE
		p.image.texture=a.get("portrait") if a.get("portrait") is Texture2D else Portrait.texture(str(a.get("portrait_id","")))
		b.disabled=health<=0;HudArt.button(b,id in selected)
		p.image.modulate=Color(.55,.55,.55,1) if health<=0 else Color.WHITE
		b.tooltip_text="%s · здоровье %d%%\n%s%s"%[a.get("name",id),roundi(health),a.get("task",""),("\n"+critical) if not critical.is_empty() else ""]
		var detail:=Status.detail(a)
		if not detail.is_empty():b.tooltip_text+="\n"+detail
		b.tooltip_text+="\nЛКМ — выбрать · Ctrl + ЛКМ — группа · двойной клик — камера"
	if selected!=previous_selection:
		previous_selection=selected.duplicate()
		if not selected.is_empty() and actor_buttons.has(selected.back()):
			_reveal_selected.call_deferred(selected.back())

	_refresh_tasks()

func _reveal_selected(id: String) -> void:
	if is_instance_valid(portrait_scroll) and actor_buttons.has(id):portrait_scroll.ensure_control_visible(actor_buttons[id])

func _card(a:Dictionary)->void:
	var id:String=a.id;var b:=Button.new();b.clip_contents=true;b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND;portraits.add_child(b);b.pressed.connect(owner_ui._select.bind(id));b.pressed.connect(func():ThemeSource.sound(ThemeSource.CLICK));actor_buttons[id]=b
	var image:=TextureRect.new();image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED;image.mouse_filter=Control.MOUSE_FILTER_IGNORE;b.add_child(image)
	var shade:=ColorRect.new();var shader:=Shader.new();shader.code="shader_type canvas_item; void fragment(){ COLOR=vec4(0.02,0.025,0.02,smoothstep(0.0,0.48,UV.x)*0.82); }";var material:=ShaderMaterial.new();material.shader=shader;shade.material=material;shade.mouse_filter=Control.MOUSE_FILTER_IGNORE;b.add_child(shade)
	var name_label:=_label(b,"",18);var task_icon:=_image(b,"idle");var task_label:=_label(b,"",17)
	var condition_icon:=_image(b,"warning");condition_icon.hide()
	var severity_strip:=ColorRect.new();severity_strip.mouse_filter=Control.MOUSE_FILTER_IGNORE;b.add_child(severity_strip);severity_strip.hide()
	var health_text:=_label(b,"",13);var alert:=_label(b,"",12)
	var health:=ProgressBar.new();health.max_value=100;health.show_percentage=false;health.mouse_filter=Control.MOUSE_FILTER_IGNORE
	health.add_theme_stylebox_override("background",ThemeSource.style(Color("#111719"),Color("#3a4040"),0))
	health.add_theme_stylebox_override("fill",ThemeSource.style(Color("#91a88b"),Color("#91a88b"),0))
	b.add_child(health)
	var progress:=ProgressBar.new();progress.max_value=100;progress.show_percentage=false;progress.mouse_filter=Control.MOUSE_FILTER_IGNORE
	progress.add_theme_stylebox_override("background",ThemeSource.style(Color("#151c20"),Color.TRANSPARENT,0))
	progress.add_theme_stylebox_override("fill",ThemeSource.style(ThemeSource.COLD,Color.TRANSPARENT,0))
	b.add_child(progress);progress.hide()
	var key_bg:=ColorRect.new();key_bg.color=Color("#151c20");key_bg.mouse_filter=Control.MOUSE_FILTER_IGNORE;b.add_child(key_bg)
	var key:=_label(b,"",13);key.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	card_parts[id]={"condition_icon":condition_icon,"severity_strip":severity_strip,"key_bg":key_bg,"key":key,"progress":progress,"target_progress":0.0,"token":"","image":image,"shade":shade,"name":name_label,"task_icon":task_icon,"task":task_label,"health":health,"health_text":health_text,"alert":alert}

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
	column.add_child(ThemeSource.button("Назначения группы",func():owner_ui.duties_requested.emit()))
	_tasks_body=VBoxContainer.new()
	_tasks_body.name="LiveTasksBody"
	column.add_child(_tasks_body)
	_tasks_snapshot=[]
	_refresh_tasks()

func _refresh_tasks()->void:
	if not is_instance_valid(_tasks_body) or owner_ui._window_name!="tasks":return
	if _tasks_body.get_parent()!=owner_ui._window:return
	var snapshot:Array=[tasks_label.text,warnings.duplicate(true)]
	for a in actors:
		snapshot.append([a.get("id"),a.get("name"),roundi(float(a.get("health",0))),a.get("task"),a.get("critical"),a.get("portrait_id"),a.get("portrait"),Status.condition(a),Status.progress(a),Status.task_display(a)])
	if snapshot==_tasks_snapshot:return
	_tasks_snapshot=snapshot
	for child in _tasks_body.get_children():
		_tasks_body.remove_child(child)
		child.queue_free()
	_render_tasks(_tasks_body)

func _render_tasks(column:VBoxContainer)->void:
	var summary:=HBoxContainer.new()
	column.add_child(summary)
	var goal:=ThemeSource.panel(summary)
	goal.size_flags_stretch_ratio=2.0
	ThemeSource.section(goal,"Цель кампании")
	goal.add_child(ThemeSource.wrap_label(tasks_label.text,ThemeSource.TEXT,22))
	var management:=ThemeSource.panel(summary)
	ThemeSource.section(management,"Состав группы")
	var alive_count:=0
	for actor in actors:
		if float(actor.get("health",0))>0:alive_count+=1
	management.add_child(ThemeSource.label("%d / %d живы" % [alive_count,actors.size()],22,ThemeSource.TEXT))
	ThemeSource.section(column,"Требуют внимания · %d" % warnings.size())
	if warnings.is_empty():
		column.add_child(ThemeSource.wrap_label("Нет активных предупреждений",ThemeSource.GREEN,18))
	for alert in warnings:
		var row:=HBoxContainer.new()
		column.add_child(row)
		var glyph:=_image(row,str(alert["icon"]))
		glyph.custom_minimum_size=Vector2(22,22)
		glyph.modulate=Status.color(alert["level"])
		var caption:=ThemeSource.wrap_label(str(alert["text"]),Status.color(alert["level"]),18)
		caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(caption)
	ThemeSource.section(column,"Текущие занятия · %d" % actors.size())
	for a in actors:
		var card:=ThemeSource.panel(column)
		var row:=HBoxContainer.new()
		card.add_child(row)
		var portrait:=Portrait.view(row,str(a.get("portrait_id","")),Vector2(52,52))
		if a.get("portrait") is Texture2D:portrait.texture=a["portrait"]
		var caption:=VBoxContainer.new()
		caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		caption.add_theme_constant_override("separation",3)
		row.add_child(caption)
		caption.add_child(ThemeSource.wrap_label(str(a.get("name",a.id)),ThemeSource.TEXT,20))
		var health:float=float(a.get("health",0))
		var description:=Status.task_display(a)
		if description.is_empty():description=_task(str(a.get("task","Ожидание")),health<65,health)
		caption.add_child(ThemeSource.wrap_label(str(description["text"]).capitalize(),ThemeSource.MUTED,17))
		var state:=Status.condition(a)
		if int(state["level"])>0:
			var critical:=str(a.get("critical",""))
			caption.add_child(ThemeSource.wrap_label(str(state["text"]) if critical.is_empty() else critical,Status.color(state["level"]),16))
		var metrics:=VBoxContainer.new()
		metrics.custom_minimum_size.x=96
		row.add_child(metrics)
		var hp:=ThemeSource.label("%d%%" % roundi(health),22,ThemeSource.RED if health<65 else ThemeSource.GREEN)
		hp.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		hp.add_theme_font_override("font",ThemeSource.numeric_font())
		metrics.add_child(hp)
		var bar:=ProgressBar.new()
		bar.max_value=100
		bar.value=health
		bar.show_percentage=false
		bar.custom_minimum_size.y=5
		bar.add_theme_stylebox_override("fill",HudArt.health_fill(health<65))
		metrics.add_child(bar)
		var action:=Status.progress(a)
		if not action.is_empty() and health>0:
			var remaining:=ThemeSource.label("%d мин" % int(action["remaining"]),16,ThemeSource.COLD)
			remaining.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
			metrics.add_child(remaining)


func show_notice(message:String)->void:
	notice.text=message;notice_seconds=3;notice.modulate.a=1;notice.show()
func _process(delta:float)->void:
	if motion_enabled:
		for part in card_parts.values():
			if part.progress.visible:part.progress.value=move_toward(part.progress.value,float(part["target_progress"]),delta*500.0)
	if notice_seconds<=0:return
	notice_seconds=maxf(0,notice_seconds-delta);notice.modulate.a=minf(1,notice_seconds);notice.visible=notice_seconds>0
