extends VBoxContainer
## Persistent group duty editor. Refresh values without rebuilding controls each game minute.
const UI=preload("res://scripts/ui/survival_theme.gd")
const Portrait=preload("res://scripts/ui/portrait_library.gd")
const Icons=preload("res://scripts/ui/reference_hud_skin.gd")
const JOBS:=[["cooking","Готовка","meal"],["heating","Отопление","wood"],["water","Вода","water"],["repair","Ремонт","work"],["craft","Изготовление","hammer"],["guard","Охрана","guard"]]
const COLORS:=[Color("#232d33"),Color("#3a5847"),Color("#58583c"),Color("#514538"),Color("#37434a")]
const LEVELS:=["Не назначено","Высший","Важный","Обычный","Низкий"]
var _rows:Dictionary={}
var _ids:Array=[]
var _grid:GridContainer
var _targets:Dictionary={}
var _stock_labels:Dictionary={}
var _priority:Callable
var _autonomy:Callable
var _reserves:Callable
var _water:Callable
var _dossier:Callable
var _updating:bool=false

func build(data: Dictionary,priority: Callable,autonomy: Callable,reserves: Callable,water: Callable,dossier: Callable) -> void:
	_priority=priority;_autonomy=autonomy;_reserves=reserves;_water=water;_dossier=dossier
	add_theme_constant_override("separation",10)
	add_child(UI.wrap_label("ЛКМ — следующий приоритет, ПКМ — предыдущий. 1 — высший, 4 — низший, — выключено. Под номером: навык и состояние работы. Навыки, потребности и расстояние влияют на выбор ИИ.",UI.MUTED,17))
	var legend:=HFlowContainer.new()
	add_child(legend)
	for i in [1,2,3,4,0]:
		var badge:=Label.new()
		badge.text=("%d" % i if i>0 else "—")+"  "+LEVELS[i]
		badge.add_theme_font_size_override("font_size",16)
		badge.add_theme_stylebox_override("normal",UI.style(COLORS[i],UI.BORDER,5))
		legend.add_child(badge)
	var table:=ScrollContainer.new()
	table.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	table.follow_focus=true
	table.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	add_child(table)
	_grid=GridContainer.new()
	_grid.columns=8
	_grid.add_theme_constant_override("h_separation",5)
	_grid.add_theme_constant_override("v_separation",5)
	_grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	table.add_child(_grid)
	UI.section(self,"Целевые запасы")
	var target_row:=GridContainer.new()
	target_row.columns=2
	add_child(target_row)
	for pair in [["meal","Готовая еда","meal"],["water","Чистая вода","water"],["wood","Резерв дров","wood"],["fuel","Резерв горючего","fuel"]]:
		var id:String=pair[0]
		var card:=UI.panel(target_row)
		card.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
		var line:=HBoxContainer.new()
		card.add_child(line)
		var art:=TextureRect.new()
		art.texture=Icons.icon(pair[2]);art.custom_minimum_size=Vector2(24,24);art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		line.add_child(art)
		var label:=UI.label(pair[1],19);label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;line.add_child(label)
		var spin:=SpinBox.new();spin.name="DutyTarget_"+id;spin.min_value=0;spin.max_value=100;spin.step=1;spin.custom_minimum_size.x=96
		line.add_child(spin)
		_targets[id]=spin
		var stock:=UI.label("",16,UI.MUTED);card.add_child(stock);_stock_labels[id]=stock
		spin.value_changed.connect(_target_changed.bind(id))
	add_child(UI.wrap_label("Запасы общие для группы. Цели еды и воды управляют производством, резерв дров ограничивает назначения, но включённая печь продолжает расходовать топливо. Резерв горючего — целевой показатель запаса.",UI.MUTED,15))
	refresh(data)

func _target_changed(value:float,id:String)->void:
	if _updating:return
	if id=="water":_water.call(roundi(value))
	else:_reserves.call(roundi(_targets["meal"].value),roundi(_targets["wood"].value),roundi(_targets["fuel"].value))

func _header(text:String,width:float)->Label:
	var label:=UI.wrap_label(text,UI.MUTED,16)
	label.custom_minimum_size.x=width
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_grid.add_child(label)
	return label

func _rebuild(actors:Array)->void:
	for child in _grid.get_children():_grid.remove_child(child);child.queue_free()
	_rows.clear()
	_header("Выживший",204)
	_header("Авто",64)
	for job in JOBS:
		var col:=VBoxContainer.new()
		col.custom_minimum_size.x=83
		col.alignment=BoxContainer.ALIGNMENT_CENTER
		_grid.add_child(col)
		var icon:=TextureRect.new()
		icon.texture=Icons.icon(job[2]);icon.custom_minimum_size=Vector2(24,24);icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		col.add_child(icon)
		var label:=UI.label(job[1],15,UI.MUTED);label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(label)
	for actor in actors:
		var id:=str(actor["id"])
		var identity:=UI.button("",func():_dossier.call(id))
		identity.custom_minimum_size=Vector2(204,70)
		_grid.add_child(identity)
		var inside:=HBoxContainer.new()
		inside.mouse_filter=Control.MOUSE_FILTER_IGNORE
		identity.add_child(inside)
		inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,6)
		var portrait:=Portrait.view(inside,str(actor.get("portrait_id","")),Vector2(44,52))
		if actor.get("portrait") is Texture2D:portrait.texture=actor["portrait"]
		var caption:=VBoxContainer.new();caption.mouse_filter=Control.MOUSE_FILTER_IGNORE;caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		inside.add_child(caption)
		var name:=UI.label(str(actor.get("name",id)),18);name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;name.mouse_filter=Control.MOUSE_FILTER_IGNORE;caption.add_child(name)
		var task:=UI.label("",15,UI.MUTED);task.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;task.mouse_filter=Control.MOUSE_FILTER_IGNORE;caption.add_child(task)
		var auto:=CheckButton.new();auto.name="DutyAuto_"+id;auto.custom_minimum_size.x=64
		_grid.add_child(auto);auto.toggled.connect(func(value): 
			if not _updating:_autonomy.call(id,value))
		var cells:Dictionary={}
		for job in JOBS:
			var key:String=job[0]
			var cell:=VBoxContainer.new();cell.add_theme_constant_override("separation",2);_grid.add_child(cell)
			var button:=UI.button("");button.name="DutyCell_"+id+"_"+key;button.custom_minimum_size=Vector2(83,42);cell.add_child(button)
			var skill:=UI.label("",14,UI.MUTED);skill.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;cell.add_child(skill)
			var state:=UI.label("",13,UI.MUTED);state.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;state.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;cell.add_child(state)
			button.pressed.connect(_cycle.bind(id,key,1))
			button.gui_input.connect(func(event):
				if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
					button.accept_event()
					if not button.disabled:_cycle(id,key,-1))
			cells[key]={"button":button,"skill":skill,"state":state,"value":0,"style_key":""}
		_rows[id]={"identity":identity,"task":task,"auto":auto,"cells":cells}

func _cycle(actor:String,job:String,delta:int)->void:
	if _updating or not _rows.has(actor):return
	var cell:Dictionary=_rows[actor]["cells"][job]
	if cell["button"].disabled:return
	var value:=posmod(int(cell["value"])+delta,5)
	_priority.call(actor,job,value)

func _paint(button:Button,value:int,blocked:bool)->void:
	var s:=UI.style(COLORS[value],UI.BORDER,4)
	s.set_corner_radius_all(3)
	button.add_theme_stylebox_override("normal",s)
	var hover:=s.duplicate() as StyleBoxFlat
	hover.bg_color=s.bg_color.lightened(.12)
	hover.border_color=UI.AMBER
	button.add_theme_stylebox_override("hover",hover)
	button.add_theme_stylebox_override("pressed",hover)
	button.text="×" if blocked else ("—" if value==0 else str(value))
	button.add_theme_font_override("font",UI.numeric_font())
	button.add_theme_font_size_override("font_size",24)

func refresh(data:Dictionary)->void:
	_updating=true
	var actors:Array=data.get("actors",[])
	var ids:Array=[]
	for actor in actors:ids.append(str(actor["id"]))
	if ids!=_ids:
		_ids=ids
		_rebuild(actors)
	for actor in actors:
		var id:=str(actor["id"])
		var row:Dictionary=_rows[id]
		row["task"].text=str(actor.get("task",""))
		row["identity"].tooltip_text=str(actor.get("name",id))+" · "+str(actor.get("location",""))+"\n"+str(actor.get("decision",""))
		row["auto"].set_pressed_no_signal(bool(actor.get("autonomous",false)))
		row["auto"].disabled=not bool(actor.get("ai_enabled",false)) or not bool(actor.get("alive",true))
		row["auto"].tooltip_text="Обычная автономия. Критические потребности остаются приоритетными."
		for job in JOBS:
			var key:String=job[0]
			var cell:Dictionary=row["cells"][key]
			var p:=clampi(int(actor.get("priorities",{}).get(key,0)),0,4)
			var blocked:bool=key=="guard" and not data.get("guard_supported",true)
			var button:Button=cell["button"]
			cell["value"]=p
			button.disabled=blocked or not actor.get("alive",true)
			var style_key: String=str(p)+":"+str(blocked)+":"+str(button.disabled)
			if cell["style_key"]!=style_key:
				cell["style_key"]=style_key;_paint(button,p,button.disabled)
			var status:Dictionary=actor.get("jobs",{}).get(key,{})
			cell["skill"].text="Навык "+str(status.get("skill","—"))
			var short_state:String=str(status.get("status","—"))
			cell["state"].text="Недоступно" if button.disabled else short_state
			cell["state"].add_theme_color_override("font_color",UI.GREEN if status.get("active",false) else (UI.AMBER if short_state in ["Занято","Нет доступа","Нет места"] else UI.MUTED))
			button.tooltip_text=job[1]+" · "+LEVELS[p]+"\n"+str(status.get("reason","Нет данных"))+"\n"+str(status.get("skill_detail",""))
	for key in _targets:
		var goal:int=int(data.get("targets",{}).get(key,0))
		var current:int=int(data.get("stock",{}).get(key,0))
		_targets[key].set_value_no_signal(goal)
		_stock_labels[key].text="В наличии %d / %d" % [current,goal]
		_stock_labels[key].add_theme_color_override("font_color",UI.RED if current<=0 and goal>0 else (UI.AMBER if current<goal else UI.GREEN))
	_updating=false
