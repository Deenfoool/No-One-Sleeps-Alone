extends RefCounted
## Contacts are authored once, not spawned by the clock.
const ENTRIES := {
	"north":{"name":"Северные","location":"83a50cd9-66a5-42db-b519-b00b280bb5a4","stock":{"fuel":6,"meal":8,"medicine":3,"water":10},"trade_cost":{"components":1},"trade_reward":{"meal":2},"gift":{"meal":2},"request":{"medicine":2},"reward":{"fuel":3},"request_text":"Доставить 2 медикамента","hours":24},
	"mechanics":{"name":"Механики","location":"ef528f1e-5d86-432e-b609-1bad0deb4a09","stock":{"components":8,"fuel":4,"metal":6,"meal":8,"water":10},"trade_cost":{"meal":2},"trade_reward":{"components":1},"gift":{"water":2},"request":{"boards":3},"reward":{"components":3},"request_text":"Доставить 3 доски","hours":24}
}
const TRADE_TRUST := 10
const ALLY_TRUST := 40
const HOSTILE_TRUST := -25
static func entry(id: String) -> Dictionary:
	return ENTRIES.get(id,{}).duplicate(true)
