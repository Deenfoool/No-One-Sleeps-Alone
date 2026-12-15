extends RefCounted
## Pure presentation of existing gameplay data. No hidden infection stage or anatomical guesses.
const UI=preload("res://scripts/ui/survival_theme.gd")
const Balance=preload("res://scripts/characters/needs/needs_balance.gd")
const SKILLS:={"mechanics":"Механика","construction":"Строительство","medicine":"Медицина","cooking":"Кулинария","shooting":"Стрельба","melee":"Ближний бой","social":"Общение"}
const NEEDS:=[["health","Здоровье","medicine"],["satiety","Сытость","meal"],["hydration","Вода","water"],["energy","Энергия","bed"],["body_temperature","Температура тела","temperature"],["fear","Страх","warning"],["morale","Мораль","radio"],["pain","Боль","medicine"]]
const CONDITIONS:={"bruise":"Ушиб","injury":"Травма","wound":"Рана","bite":"Укус","scratch":"Царапина","bleeding":"Кровотечение","fracture":"Перелом","water_illness":"Болезнь от грязной воды"}
const RELATIONS:={"neutral":"Нейтрально","trusts":"Доверяет","friend":"Дружба","close":"Близкий человек","dislikes":"Неприязнь","hostile":"Враждебность"}
const MEMORIES:={"aid_stranger":"Помощь незнакомцу","refuse_stranger":"Отказ помочь незнакомцу","aid_stranger_scarce":"Помощь при нехватке запасов","refuse_stranger_scarce":"Отказ при нехватке запасов","council_override":"Решение вопреки моему голосу","talk":"Личный разговор","apology":"Извинение после ссоры","help":"Полученная помощь","rescue":"Спасение","shared_work":"Совместная работа","shared_food":"Обмен припасами","comfort":"Поддержка","insult":"Ссора","unfair_food":"Несправедливое распределение еды","betrayal":"Предательство","external_promise_kept":"Выполненное обещание незнакомцу","external_promise_broken":"Нарушенное обещание незнакомцу","promise_kept":"Выполненное обещание","promise_broken":"Нарушенное обещание","death":"Известие о гибели","intro_crash":"Авария эвакуационного автобуса","intro_sacrifice":"Самопожертвование","intro_shelter":"Прибытие в убежище"}

static func vital(id:String,value:float)->Dictionary:
	var label:="Стабильно"
	var color:Color=UI.GREEN
	var ratio:float=clampf(value/100.0,0.0,1.0)
	var display:="%d / 100" % roundi(value)
	match id:
		"health":
			if value<=0:label="Погиб";color=UI.RED
			elif value<=30:label="Критически";color=UI.RED
			elif value<65:label="Ослаблен";color=UI.AMBER
		"satiety","hydration":
			var critical:float=Balance.CRITICAL_HUNGER if id=="satiety" else Balance.CRITICAL_HYDRATION
			var low:float=Balance.HUNGER_THRESHOLD if id=="satiety" else Balance.THIRST_THRESHOLD
			if value<=critical:label="Критически";color=UI.RED
			elif value<low:label="Голод" if id=="satiety" else "Жажда";color=UI.AMBER
		"energy":
			if value<=12:label="Истощение";color=UI.RED
			elif value<=Balance.LOW_ENERGY:label="Усталость";color=UI.AMBER
		"body_temperature":
			display="%.1f °C" % value
			ratio=clampf((value-32.0)/5.0,0.0,1.0)
			if value<=Balance.SEVERE_COLD:label="Сильный холод";color=UI.RED
			elif value<=Balance.COLD_THRESHOLD:label="Переохлаждение";color=UI.COLD
			elif value<36.5:label="Зябнет";color=UI.COLD
			elif value>38:label="Повышена";color=UI.AMBER
		"fear":
			label="Спокоен"
			if value>=Balance.PANIC_THRESHOLD:label="Паника";color=UI.RED
			elif value>=45:label="Тревога";color=UI.AMBER
		"morale":
			if value<=Balance.LOW_MORALE:label="Подавлен";color=UI.AMBER
		"pain":
			label="Нет боли" if value<=0 else "Боль"
			if value>=Balance.HIGH_PAIN:label="Сильная боль";color=UI.RED
			elif value>0:color=UI.AMBER
	return {"value":display,"ratio":ratio,"label":label,"color":color}

static func condition(c:Dictionary)->Dictionary:
	var damage:float=float(c.get("damage_per_hour",0))
	var treated:bool=bool(c.get("treated",false))
	return {"title":str(CONDITIONS.get(c.get("kind","injury"),"Травма или состояние")),"status":"Потеря здоровья" if damage>0 else ("Обработано" if treated else "Без лечения"),"color":UI.RED if damage>0 else (UI.GREEN if treated else UI.AMBER),"details":"Боль: %.0f · потеря здоровья: %.1f/ч · остаток восстановления: %.1f ч" % [float(c.get("pain",0)),damage,float(c.get("recovery_hours_remaining",0))]}

static func timeline(extra:Dictionary,filter:String="all")->Array:
	var result:Array=[]
	if filter!="memories":
		for item in extra.get("life_log",[]):
			result.append({"minute":int(item.get("minute",0)),"text":str(item.get("text","")),"type":"event"})
	if filter!="events":
		for item in extra.get("memories",[]):
			var subject:=str(extra.get("names",{}).get(item.get("subject_id",""),""))
			var title:=str(MEMORIES.get(item.get("kind",""),"Воспоминание"))
			result.append({"minute":int(item.get("learned_minute",0)),"text":title+(" · "+subject if not subject.is_empty() else ""),"type":"memory"})
	result.sort_custom(func(a,b):return int(a["minute"])>int(b["minute"]))
	return result

static func date(minute:int)->String:
	return "День %d · %02d:%02d" % [floori(float(minute)/1440.0)+1,floori(float(posmod(minute,1440))/60.0),posmod(minute,60)]
