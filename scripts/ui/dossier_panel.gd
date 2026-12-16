extends RefCounted
const UI=preload("res://scripts/ui/survival_theme.gd")
const Icons=preload("res://scripts/ui/reference_hud_skin.gd")
const Portrait=preload("res://scripts/ui/portrait_library.gd")
const Traits=preload("res://scripts/characters/personality/trait_catalog.gd")
const Model=preload("res://scripts/ui/dossier_model.gd")

static func _icon(parent:Control,key:String,dimension:float=24)->void:
	var art:=TextureRect.new()
	art.texture=Icons.icon(key);art.custom_minimum_size=Vector2(dimension,dimension)
	art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(art)

static func _clear(parent:Node)->void:
	for child in parent.get_children():parent.remove_child(child);child.queue_free()

static func header(parent:VBoxContainer,profile:Dictionary,extra:Dictionary,inventory:Callable)->Dictionary:
	var hero:=UI.panel(parent)
	hero.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",16);hero.add_child(row)
	var portrait:=Portrait.view(row,str(profile.get("appearance",{}).get("portrait_id","")),Vector2(92,92))
	if extra.get("portrait") is Texture2D:portrait.texture=extra["portrait"]
	var identity:=VBoxContainer.new()
	identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(identity)
	var name:=UI.wrap_label(str(profile.get("first_name",""))+" "+str(profile.get("last_name","")),UI.TEXT,30)
	name.add_theme_font_override("font",UI.heading_font());identity.add_child(name)
	identity.add_child(UI.wrap_label("%s · %s лет" % [profile.get("profession_name","Выживший"),profile.get("age","—")],UI.MUTED,18))
	var task:=UI.wrap_label("",UI.TEXT,18);identity.add_child(task)
	var place:=UI.label("",16,UI.COLD);identity.add_child(place)
	var button:=UI.button("Личные вещи",inventory)
	button.name="DossierInventory";button.icon=Icons.icon("pack");button.expand_icon=true;button.add_theme_constant_override("icon_max_width",20)
	button.visible=bool(extra.get("personal",false));row.add_child(button)
	return {"task":task,"place":place,"portrait":portrait}

static func overview(parent:VBoxContainer)->Dictionary:
	UI.section(parent,"Самочувствие")
	var grid:=GridContainer.new();grid.columns=2;grid.add_theme_constant_override("h_separation",8);grid.add_theme_constant_override("v_separation",8);parent.add_child(grid)
	var vitals:Dictionary={}
	for entry in Model.NEEDS:
		var id:String=entry[0]
		var card:=UI.panel(grid);card.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
		var row:=HBoxContainer.new();card.add_child(row);_icon(row,entry[2])
		var title:=UI.label(entry[1],18);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(title)
		var value:=UI.label("—",20);value.add_theme_font_override("font",UI.numeric_font());row.add_child(value)
		var bar:=ProgressBar.new();bar.max_value=100;bar.show_percentage=false;bar.custom_minimum_size.y=6
		bar.add_theme_stylebox_override("background",UI.style(Color("#11191e"),Color.TRANSPARENT,0));card.add_child(bar)
		var status:=UI.label("",15,UI.MUTED);card.add_child(status)
		vitals[id]={"value":value,"bar":bar,"status":status,"color":Color.TRANSPARENT}
	var demand:=UI.wrap_label("",UI.AMBER,18);parent.add_child(demand)
	UI.section(parent,"Травмы и болезни")
	var conditions:=VBoxContainer.new();conditions.add_theme_constant_override("separation",6);parent.add_child(conditions)
	return {"vitals":vitals,"demand":demand,"conditions":conditions,"condition_key":null}

static func refresh_overview(parts:Dictionary,head:Dictionary,state:Dictionary,extra:Dictionary)->void:
	head["task"].text=str(extra.get("task","Ожидание"))
	head["place"].text=str(extra.get("location",""))
	head["portrait"].modulate=Color(.55,.55,.55) if float(state.get("health",100))<=0 else Color.WHITE
	for id in parts["vitals"]:
		var cell:Dictionary=parts["vitals"][id]
		if not state.has(id):
			cell["value"].text="—";cell["status"].text="Нет данных";cell["bar"].value=0
			cell["status"].add_theme_color_override("font_color",UI.MUTED)
			cell["bar"].hide()
			continue
		cell["bar"].show()
		var model:=Model.vital(id,float(state[id]))
		cell["value"].text=model["value"];cell["status"].text=model["label"]
		cell["status"].add_theme_color_override("font_color",model["color"])
		cell["bar"].value=100.0*float(model["ratio"])
		if cell["color"]!=model["color"]:
			cell["color"]=model["color"];cell["bar"].add_theme_stylebox_override("fill",UI.style(model["color"],Color.TRANSPARENT,0))
	var d:Dictionary=extra.get("demand",{})
	parts["demand"].visible=not d.is_empty() and d.get("phase","calm")!="calm"
	parts["demand"].text="Недовольство: "+str(extra.get("demand_text",""))+" · %d мин" % int(d.get("minutes",0))
	var symptoms:int=0 if int(state.get("n17_minutes",-1))<360 else (2 if int(state.get("n17_minutes",-1))>=1440 else 1)
	var shown_conditions:Dictionary={}
	for id in state.get("conditions",{}):shown_conditions[id]=Model.condition(state["conditions"][id])
	var key:Array=[shown_conditions,state.get("chronic_conditions",[]).duplicate(),symptoms]
	if key==parts["condition_key"]:return
	parts["condition_key"]=key
	var container:VBoxContainer=parts["conditions"];_clear(container)
	if symptoms>0:container.add_child(UI.wrap_label("N-17: тяжёлое состояние" if symptoms==2 else "Подозрение на N-17: выраженная слабость и тревога",UI.RED if symptoms==2 else UI.AMBER,18))
	for id in state.get("conditions",{}):
		var model:Dictionary=shown_conditions[id]
		var card:=UI.panel(container);card.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
		var line:=HBoxContainer.new();card.add_child(line);_icon(line,"medicine")
		var title:=UI.label(model["title"],19);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;line.add_child(title)
		line.add_child(UI.label(model["status"],16,model["color"]))
		card.add_child(UI.wrap_label(model["details"],UI.MUTED,16))
	for id in state.get("chronic_conditions",[]):container.add_child(UI.wrap_label("Хроническое: "+str(Traits.get_entry(str(id)).get("name","Особенность здоровья")),UI.MUTED,17))
	if container.get_child_count()==0:container.add_child(UI.label("Нет зарегистрированных состояний",17,UI.MUTED))

static func biography(parent:VBoxContainer,profile:Dictionary)->void:
	UI.section(parent,"Навыки")
	var grid:=GridContainer.new();grid.columns=2;grid.add_theme_constant_override("h_separation",8);grid.add_theme_constant_override("v_separation",6);parent.add_child(grid)
	for id in Model.SKILLS:
		var card:=UI.panel(grid);card.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
		var line:=HBoxContainer.new();card.add_child(line)
		var title:=UI.label(Model.SKILLS[id],19);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;line.add_child(title)
		var level:int=int(profile.get("skills",{}).get(id,0))
		line.add_child(UI.label("%d / 20" % level,20))
		var bar:=ProgressBar.new();bar.max_value=20;bar.value=level;bar.show_percentage=false;bar.custom_minimum_size.y=5;card.add_child(bar)
		var interest:int=int(profile.get("interests",{}).get(id,0))
		card.add_child(UI.label(["Без особого интереса","Интерес","Сильный интерес"][clampi(interest,0,2)],15,UI.AMBER if interest>0 else UI.MUTED))
	UI.section(parent,"Характер и привычки")
	var traits:=GridContainer.new();traits.columns=2;parent.add_child(traits)
	for group in [["positive_traits","Сильные стороны",UI.GREEN],["negative_traits","Слабые стороны",UI.RED],["mixed_traits","Особенности",UI.AMBER],["habits","Привычки",UI.MUTED]]:
		var card:=UI.panel(traits);card.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
		card.add_child(UI.label(group[1],18,group[2]))
		var ids:Array=profile.get(group[0],[])
		if ids.is_empty():card.add_child(UI.label("Нет",16,UI.MUTED))
		for id in ids:card.add_child(UI.wrap_label(str(Traits.get_entry(str(id)).get("name","Неизвестная черта")),UI.TEXT,18))
	UI.section(parent,"До катастрофы")
	for pair in [["childhood","Детство"],["adulthood","Взрослая жизнь"]]:
		var card:=UI.panel(parent);card.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
		card.add_child(UI.label(pair[1],18,UI.MUTED))
		var story:=str(profile.get(pair[0],""))
		card.add_child(UI.wrap_label(story if not story.is_empty() else "Нет сведений.",UI.TEXT,19))

static func relations(parent:VBoxContainer,items:Array,actor:String,talk:Callable,comfort:Callable,open:Callable)->Dictionary:
	var parts:Dictionary={}
	UI.section(parent,"Отношения с группой")
	if items.is_empty():parent.add_child(UI.wrap_label("Других участников пока нет.",UI.MUTED,18))
	for relation in items:
		var id:String=str(relation["id"])
		var card:=UI.panel(parent);card.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
		var row:=HBoxContainer.new();card.add_child(row)
		var portrait:=Portrait.view(row,str(relation.get("portrait_id","")),Vector2(54,54))
		if relation.get("portrait") is Texture2D:portrait.texture=relation["portrait"]
		var info:=VBoxContainer.new();info.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(info)
		var name:=UI.button(str(relation.get("name",id)),open.bind(id));name.alignment=HORIZONTAL_ALIGNMENT_LEFT;info.add_child(name)
		var label:=UI.label("",18,UI.MUTED);info.add_child(label)
		var metrics:=GridContainer.new();metrics.columns=3;card.add_child(metrics)
		var values:Dictionary={}
		for pair in [["trust","Доверие"],["affinity","Симпатия"],["attachment","Привязанность"]]:
			var col:=VBoxContainer.new();col.size_flags_horizontal=Control.SIZE_EXPAND_FILL;metrics.add_child(col)
			col.add_child(UI.label(pair[1],15,UI.MUTED))
			var value:=UI.label("",21);value.add_theme_font_override("font",UI.numeric_font());col.add_child(value);values[pair[0]]=value
		var actions:=HBoxContainer.new();card.add_child(actions)
		var chat:=UI.button("Поговорить",talk.bind(actor,"dialogue:group:"+id));chat.name="DossierTalk_"+id;actions.add_child(chat)
		var support:=UI.button("Поддержать · 10 мин",comfort.bind(actor,id));support.name="DossierComfort_"+id;actions.add_child(support)
		parts[id]={"label":label,"values":values,"chat":chat,"support":support,"portrait":portrait}
	return parts

static func refresh_relations(parts:Dictionary,items:Array)->void:
	for item in items:
		var id:=str(item["id"])
		if not parts.has(id):continue
		var p:Dictionary=parts[id]
		var label:=str(item.get("label","neutral"))
		p["label"].text=str(Model.RELATIONS.get(label,"Нейтрально")) if item.get("alive",true) else "Погиб"
		p["label"].add_theme_color_override("font_color",UI.RED if label in ["hostile","dislikes"] or not item.get("alive",true) else (UI.GREEN if label in ["friend","close","trusts"] else UI.MUTED))
		for key in p["values"]:
			var v:float=float(item.get(key,0));p["values"][key].text=("%+.0f" if key!="attachment" else "%.0f") % v
			p["values"][key].add_theme_color_override("font_color",UI.RED if v<0 else (UI.GREEN if v>0 else UI.MUTED))
		p["chat"].disabled=not item.get("can_talk",false)
		p["support"].disabled=not item.get("can_comfort",false)
		p["chat"].tooltip_text="Нужно находиться рядом, в безопасности; собеседник должен быть доступен." if p["chat"].disabled else "Начать разговор"
		p["support"].tooltip_text="Нужен доступный товарищ, которому требуется поддержка." if p["support"].disabled else "Поддержать товарища"
		p["portrait"].modulate=Color.WHITE if item.get("alive",true) else Color(.55,.55,.55)

static func history(parent:VBoxContainer,extra:Dictionary)->Dictionary:
	UI.section(parent,"Хроника выживания")
	var filter:=OptionButton.new()
	for text in ["Все записи","События жизни","Воспоминания"]:filter.add_item(text)
	parent.add_child(filter)
	var list:=VBoxContainer.new();parent.add_child(list)
	var parts:Dictionary={"filter":filter,"list":list,"extra":extra,"key":null}
	filter.item_selected.connect(func(_index):refresh_history(parts,parts["extra"]))
	refresh_history(parts,extra)
	return parts

static func refresh_history(parts:Dictionary,extra:Dictionary)->void:
	parts["extra"]=extra
	var selected:int=parts["filter"].selected
	var entries:=Model.timeline(extra,["all","events","memories"][clampi(selected,0,2)])
	if entries==parts["key"]:return
	parts["key"]=entries
	var list:VBoxContainer=parts["list"];_clear(list)
	if entries.is_empty():list.add_child(UI.label("Пока нет записей.",18,UI.MUTED))
	for entry in entries:
		var card:=UI.panel(list);card.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
		card.add_child(UI.label(Model.date(entry["minute"])+" · "+("Воспоминание" if entry["type"]=="memory" else "Событие"),15,UI.COLD))
		card.add_child(UI.wrap_label(entry["text"],UI.TEXT,19))
