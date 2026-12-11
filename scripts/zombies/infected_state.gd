extends RefCounted
## N-17 infected are living actors. No reanimation.
var id: String = ""
var health: float = 100.0
var temperature: float = 37.0
var position: Vector2 = Vector2.ZERO
var facing: Vector2 = Vector2.RIGHT
var mode: String = "wander"
var target_id: String = ""
var last_known_point: String = ""
var memory_until: int = -1
var next_attack_minute: int = 0

func is_alive() -> bool:
	return health > 0.0

func damage(amount: float) -> void:
	if not is_alive() or not is_finite(amount) or amount <= 0.0: return
	health = maxf(0.0,health-amount)
	if health <= 0.0:
		mode = "dead"
		target_id = ""
		last_known_point = ""

func mobility() -> float:
	if not is_alive(): return 0.0
	var cold: float = clampf((temperature-27.0)/10.0,0.2,1.0)
	return lerpf(0.35,1.0,health/100.0)*cold

func snapshot() -> Dictionary:
	return {"id":id,"health":health,"temperature":temperature,"mode":mode,"target_id":target_id,
		"last_known_point":last_known_point,"memory_until":memory_until,"next_attack_minute":next_attack_minute,"position":position,"facing":facing}
