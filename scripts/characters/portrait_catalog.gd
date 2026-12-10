extends RefCounted
## Stable portrait identities, independent of renderer. Six variants per age/sex.
const GROUPS := ["young","adult","mature","senior"]
const SEXES := ["male","female"]

static func age_group(age: int) -> String:
	if age <= 25: return "young"
	if age <= 35: return "adult"
	if age <= 49: return "mature"
	return "senior"

static func choose(sex: String,age: int,identity: String,excluded: Array[String] = []) -> String:
	if sex not in SEXES: return ""
	var prefix: String = sex+"/"+age_group(age)+"_"
	var start: int = posmod(hash(identity),6)
	for i in range(6):
		var id: String = prefix+"%02d" % (posmod(start+i,6)+1)
		if id not in excluded: return id
	return prefix+"%02d" % (start+1)

static func cell(id: String) -> Vector2i:
	var parts := id.split("/")
	if parts.size() != 2 or parts[0] not in SEXES: return Vector2i(-1,-1)
	var detail := parts[1].split("_")
	if detail.size() != 2 or detail[0] not in GROUPS or not detail[1].is_valid_int(): return Vector2i(-1,-1)
	var variant: int = detail[1].to_int()
	if variant < 1 or variant > 6 or detail[1] != "%02d" % variant: return Vector2i(-1,-1)
	var index: int = GROUPS.find(detail[0])*6+variant-1
	return Vector2i(index%4,floori(float(index)/4.0))
