extends RefCounted
## Pure presentation mapping: never infer a critical condition from translated task text.
const UI=preload("res://scripts/ui/survival_theme.gd")
const Critical=preload("res://scripts/core/critical_pause.gd")
const FLAGS := [
	["dead","ПОГИБ","cross",3],
	["danger","УГРОЗА","warning",3],
	["n17_critical","N-17","medicine",3],
	["ongoing_damage","ЗДОРОВЬЕ ↓","medicine",3],
	["severe_cold","ЗАМЕРЗАЕТ","temperature",3],
	["starving","ГОЛОД","meal",3],
	["dehydrated","НЕТ ВОДЫ","water",3],
	["n17_symptoms","СИМПТОМЫ","medicine",3],
	["hypothermia","ХОЛОД","temperature",2],
	["exhausted","УСТАЛ","bed",2],
	["panic","ПАНИКА","warning",2],
	["severe_pain","БОЛЬ","medicine",2],
	["thirsty","ЖАЖДА","water",2],
	["low_morale","МОРАЛЬ ↓","warning",2]
]
const RESOURCES := {"meal":"Готовая еда","water":"Чистая вода","wood":"Дрова","fuel":"Топливо"}

static func condition(actor: Dictionary) -> Dictionary:
	var flags: Array=actor.get("flags",[])
	var health:float=float(actor.get("health",100))
	if health<=0:return {"text":"ПОГИБ","icon":"cross","level":3}
	for entry in FLAGS:
		if entry[0] in flags:return {"text":entry[1],"icon":entry[2],"level":entry[3]}
	if health<65:
		return {"text":"РАНЕН" if not actor.has("flags") else "ЗДОРОВЬЕ ↓","icon":"medicine","level":2}
	if not str(actor.get("critical","")).is_empty():return {"text":"ВНИМАНИЕ","icon":"warning","level":2}
	return {"text":"","icon":"warning","level":0}

static func progress(actor: Dictionary) -> Dictionary:
	var action: Dictionary=actor.get("action",{})
	var total:int=int(action.get("duration",0))
	var remaining:int=int(action.get("remaining",0))
	if action.get("phase","") not in ["work","result"] or total<=0:return {}
	return {"value":clampf(1.0-float(remaining)/float(total),0.0,1.0),"remaining":maxi(0,remaining),"token":str(action.get("token",""))}

const VERBS := {
	"recipe:cook_meals":["готовит","meal"],
	"recipe:melt_snow":["топит снег","water"],
	"recipe:boil_water":["очищает воду","water"],
	"recipe:split_firewood":["рубит дрова","wood"],
	"recipe:saw_boards":["пилит доски","hammer"],
	"recipe:make_bandage":["делает бинт","medicine"],
	"recipe:salvage_components":["разбирает металл","work"],
	"refuel":["добавляет дрова","wood"],
	"warm":["греется","wood"],
	"switch_on":["включает","settings"],
	"switch_off":["выключает","settings"],
	"radio_check":["слушает эфир","radio"],
	"access_storage":["открывает склад","pack"],
	"search":["обыскивает","pack"],
	"repair":["чинит","hammer"],
	"open":["открывает","work"],
	"close":["закрывает","work"],
	"insulate":["утепляет","hammer"],
	"barricade":["укрепляет","hammer"],
	"unbarricade":["снимает доски","hammer"]
}
const KINDS := {
	"eat":["ест","meal"],"drink":["пьёт","drink"],"sleep":["спит","bed"],
	"rest":["отдыхает","bed"],"warm":["греется","wood"],"move":["идёт","walk"],
	"run":["бежит","walk"],"escape":["отступает","walk"],"treat":["лечится","medicine"],
	"defend":["защищается","guard"],"watch":["дежурит","guard"]
}

static func task_display(actor: Dictionary) -> Dictionary:
	if float(actor.get("health",100))<=0:return {"text":"погиб","icon":"cross"}
	var action:Dictionary=actor.get("action",{})
	if actor.get("zone","")=="road":return {"text":"в пути","icon":"walk"}
	if action.get("phase","")=="travel":return {"text":"идёт к цели","icon":"walk"}
	var id:String=str(action.get("action_id",""))
	if id.begins_with("build:work:"):return {"text":"строит","icon":"hammer"}
	var verb:String=id.get_slice("|",2 if id.begins_with("site:") else 1)
	if verb.begins_with("take:"):return {"text":"собирает","icon":"pack"}
	if verb.begins_with("leave:"):return {"text":"складывает","icon":"pack"}
	var pair:Array=VERBS.get(verb,[])
	if pair.is_empty():pair=KINDS.get(str(action.get("kind","")),[])
	if not pair.is_empty():return {"text":pair[0],"icon":pair[1]}
	if not action.is_empty():return {"text":str(actor.get("task","Выполняет действие")).to_lower(),"icon":"work"}
	return {}

static func color(level: int) -> Color:
	return UI.RED if level>=3 else (UI.AMBER if level==2 else UI.MUTED)

static func alerts(roster: Array,stock: Dictionary,targets: Dictionary) -> Array:
	var result:Array=[]
	for actor in roster:
		var state:=condition(actor)
		if int(state["level"])<=0 or float(actor.get("health",0))<=0:continue
		var text:=str(actor.get("critical",""))
		if text.is_empty():text=str(state["text"])
		result.append({"text":str(actor.get("name",actor.get("id","")))+" · "+text,"level":state["level"],"icon":state["icon"]})
	for id in RESOURCES:
		if not targets.has(id):continue
		var amount:int=int(stock.get(id,0))
		var goal:int=int(targets[id])
		if amount>=goal or goal<=0:continue
		result.append({"text":"%s: %d / %d" % [RESOURCES[id],amount,goal],"level":3 if amount==0 and id in ["meal","water","wood"] else 2,"icon":id})
	result.sort_custom(func(a,b):return int(a["level"])>int(b["level"]))
	return result

static func detail(actor: Dictionary) -> String:
	var vitals:Dictionary=actor.get("vitals",{})
	var lines:Array[String]=[]
	if vitals.has("satiety"):lines.append("Сытость: %d%%" % roundi(float(vitals["satiety"])))
	if vitals.has("energy"):lines.append("Энергия: %d%%" % roundi(float(vitals["energy"])))
	if vitals.has("body_temperature"):lines.append("Температура тела: %.1f°C" % float(vitals["body_temperature"]))
	if vitals.has("pain"):lines.append("Боль: %d%%" % roundi(float(vitals["pain"])))
	if vitals.has("fear"):lines.append("Страх: %d%%" % roundi(float(vitals["fear"])))
	var action:=progress(actor)
	if not action.is_empty():lines.append("До завершения действия: %d мин" % int(action["remaining"]))
	var queued:int=int(actor.get("queued",0))
	if queued>0:lines.append("В очереди: %d" % queued)
	return "\n".join(lines)
