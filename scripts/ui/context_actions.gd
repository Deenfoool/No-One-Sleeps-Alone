extends RefCounted
## Compact, shared world interaction rows. Action IDs and availability are authoritative.
const UI=preload("res://scripts/ui/survival_theme.gd")
const Art=preload("res://scripts/ui/reference_hud_skin.gd")
const ICONS := {"eat":"meal","drink":"drink","drink_dirty":"warning","sleep":"bed","rest":"bed","warm":"wood","refuel":"wood","switch_on":"settings","switch_off":"settings","repair":"hammer","open":"work","close":"work","barricade":"guard","unbarricade":"hammer","insulate":"hammer","radio_check":"radio","access_storage":"pack","search":"pack","recipe:cook_meals":"meal","recipe:boil_water":"water","recipe:melt_snow":"water","recipe:split_firewood":"wood","recipe:make_bandage":"medicine","recipe:saw_boards":"hammer","recipe:salvage_components":"work"}

static func glyph(action: Dictionary) -> String:
	var id:=str(action.get("id",""))
	var verb:=id.get_slice("|",2 if id.begins_with("site:") else 1)
	if id.begins_with("ui:"):return "inventory" if "inventory" in id else "journal"
	if id.begins_with("build:"):return "hammer"
	if "dialogue:" in id or id.begins_with("npc:") or id.begins_with("refugee:") or id.begins_with("faction:"):return "radio"
	if verb.begins_with("take:") or verb.begins_with("leave:"):return "pack"
	if verb.begins_with("treat:"):return "medicine"
	if "defend:" in id:return "guard"
	return str(ICONS.get(verb if not verb.is_empty() else id,"work"))

static func row(parent: VBoxContainer,action: Dictionary,request: Callable,node_name: String = "") -> Button:
	var id:=str(action.get("id",""))
	var enabled:=bool(action.get("enabled",false))
	var duration:=int(action.get("minutes",0))
	var title:=str(action.get("label",id))
	var summary:=title.get_slice("\n",0)
	var reason:=str(action.get("reason",""))
	var cost:=str(action.get("cost_text",""))
	var detail:=str(action.get("detail",""))
	var waiting:=bool(action.get("waiting",false))
	var container:=VBoxContainer.new()
	container.add_theme_constant_override("separation",2)
	parent.add_child(container)
	var button:=UI.button(summary,request.bind(id),not enabled)
	if not node_name.is_empty():button.name=node_name
	button.custom_minimum_size.y=44
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	button.add_theme_font_size_override("font_size",19)
	button.icon=Art.icon(glyph(action))
	button.add_theme_constant_override("icon_max_width",21)
	button.expand_icon=true
	# Keep duration independent of the action title.
	var line:=HBoxContainer.new()
	container.add_child(line)
	line.add_child(button)
	if duration>0:
		var timing:=UI.label("%d мин" % duration,16,UI.MUTED)
		timing.custom_minimum_size.x=58
		timing.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		timing.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		line.add_child(timing)
	var info:Array[String]=[]
	if "\n" in title:info.append(title.substr(title.find("\n")+1))
	if not cost.is_empty():info.append(cost)
	if not detail.is_empty():info.append(detail)
	if not enabled:info.append(reason if not reason.is_empty() else "Сейчас недоступно")
	elif waiting:info.append("Занято · приказ будет ожидать")
	elif not reason.is_empty() and cost.is_empty() and detail.is_empty():info.append(reason)
	for text in info:
		var label:=UI.wrap_label(text,UI.AMBER if not enabled or waiting else UI.MUTED,15)
		label.mouse_filter=Control.MOUSE_FILTER_IGNORE
		container.add_child(label)
	button.tooltip_text=title+("\n"+str(duration)+" мин работы" if duration>0 else "")+("\n"+"\n".join(info) if not info.is_empty() else "")
	container.tooltip_text=button.tooltip_text
	container.mouse_filter=Control.MOUSE_FILTER_PASS
	return button

static func unique_actions(actions: Array) -> Array:
	# Only collapse explicitly grouped equivalent slots. Different items/recipes
	# and contacts always retain their own commands.
	var result:Array=[]
	var indices:Dictionary={}
	for action in actions:
		var key:=str(action.get("group_key",""))
		if key.is_empty():
			result.append(action)
			continue
		if not indices.has(key):
			indices[key]=result.size()
			result.append(action)
			continue
		var index:int=int(indices[key])
		var previous:Dictionary=result[index]
		if _rank(action)>_rank(previous):result[index]=action
	return result

static func _rank(action: Dictionary) -> int:
	if not bool(action.get("enabled",false)):return 0
	return 1 if bool(action.get("waiting",false)) else 2

static func build(root: VBoxContainer,actions: Array,request: Callable,dialogue: String = "") -> void:
	if not dialogue.is_empty():root.add_child(UI.wrap_label(dialogue,UI.AMBER,17))
	var available:Array=[]
	var blocked:Array=[]
	for action in unique_actions(actions):
		if str(action.get("id","")).is_empty():continue
		if bool(action.get("enabled",false)):available.append(action)
		else:blocked.append(action)
	if available.is_empty() and blocked.is_empty():
		root.add_child(UI.wrap_label("Для выбранного персонажа нет действий с этим объектом.",UI.MUTED,18))
		return
	if not available.is_empty():
		UI.section(root,"Доступные действия")
		for action in available:row(root,action,request)
	if not blocked.is_empty():
		UI.section(root,"Недоступно сейчас")
		for action in blocked:row(root,action,request)
