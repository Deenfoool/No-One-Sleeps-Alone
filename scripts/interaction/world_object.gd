extends RefCounted
## Logical furniture/fixture; mesh, collision and animation are owned by scene.
const KINDS := ["storage","bed","chair","stove","workbench","heater","generator","lamp","door","window","medical_cabinet","radio","safe_point"]
var id: String = ""
var kind: String = ""
var room_id: String = ""
var integrity: float = 100.0
var switched_on: bool = false
var opened: bool = false
var barricaded: bool = false
var electric: bool = false
var slots: int = 1

func valid() -> bool:
	return not id.is_empty() and not room_id.is_empty() and kind in KINDS and slots > 0 and slots <= 16 and is_finite(integrity) and integrity >= 0.0 and integrity <= 100.0

func usable() -> bool:
	return integrity > 0.0

func snapshot() -> Dictionary:
	return {"id":id,"kind":kind,"room_id":room_id,"integrity":integrity,"switched_on":switched_on,"opened":opened,"barricaded":barricaded,"electric":electric,"slots":slots}
