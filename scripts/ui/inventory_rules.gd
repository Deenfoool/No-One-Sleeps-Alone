extends RefCounted
## Pure UI policy mirrors authoritative transaction limits; controller revalidates every command.
const Catalog=preload("res://scripts/inventory/item_catalog.gd")

static func limit(info: Dictionary,source: String,item: String,verb: String,target: String = "") -> int:
	if not Catalog.valid(item) or not bool(info.get("usable",false)):return 0
	var count:int=int(info.get(source,{}).get(item,0))
	var unit:int=int(Catalog.WEIGHTS.get(item,0))
	if count<=0 or unit<=0:return 0
	match verb:
		"take":
			if source!="stock" or not info.get("storage_access",false):return 0
			return mini(count,int(maxi(0,int(info.get("free",0)))/unit))
		"store":
			return mini(count,1000000000-int(info.get("stock",{}).get(item,0))) if source=="items" and info.get("storage_access",false) else 0
		"transfer":
			if source!="items":return 0
			for peer in info.get("peers",[]):
				if peer["id"]==target:return mini(count,int(maxi(0,int(peer.get("free",0)))/unit))
		"equip":
			if source=="items" and info.get("at_home",false) and Catalog.EQUIPMENT.has(item) and bool(info.get("can_equip",{}).get(item,true)):return 1
	return 0

static func drop_command(info: Dictionary,actor: String,data: Variant,destination: String,target: String = "") -> Dictionary:
	if not data is Dictionary or data.get("type")!="nosa_inventory" or data.get("actor")!=actor:return {}
	var source:=str(data.get("source",""))
	var item:=str(data.get("item",""))
	var quantity:int=int(data.get("quantity",1))
	if quantity<1:return {}
	if source=="equipment":
		if destination!="items" or not info.get("at_home",false) or not info.get("usable",false):return {}
		if str(info.get("equipment",{}).get(item,"")).is_empty() or not info.get("can_unequip",{}).get(item,true):return {}
		return {"verb":"unequip","item":item,"quantity":1,"target":""}
	var verb: String=""
	match destination:
		"items":verb="take" if source=="stock" else ""
		"stock":verb="store" if source=="items" else ""
		"peer":verb="transfer" if source=="items" else ""
		"equipment":
			if source=="items" and Catalog.EQUIPMENT.get(item,{}).get("slot","")==target:verb="equip"
	if verb.is_empty():return {}
	var maximum:=limit(info,source,item,verb,target)
	if maximum<=0 or (verb!="equip" and quantity>maximum):return {}
	return {"verb":verb,"item":item,"quantity":1 if verb=="equip" else quantity,"target":target if verb=="transfer" else ""}
