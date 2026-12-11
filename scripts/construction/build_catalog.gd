extends RefCounted
## Model-independent blueprints; cost is escrowed on placement.
const ENTRIES := {
	"bed":{"title":"Кровать","kind":"bed","cost":{"boards":3,"cloth":2},"work":60,"electric":false},
	"heater":{"title":"Печь","kind":"heater","cost":{"metal":3,"components":1},"work":90,"electric":false},
	"workbench":{"title":"Верстак","kind":"workbench","cost":{"boards":3,"metal":1},"work":60,"electric":false},
	"generator":{"title":"Генератор","kind":"generator","cost":{"metal":3,"components":3},"work":120,"electric":false},
	"lamp":{"title":"Электрическая лампа","kind":"lamp","cost":{"metal":1,"components":1},"work":30,"electric":true}
}
static func entry(id: String) -> Dictionary:
	return ENTRIES.get(id,{}).duplicate(true)
