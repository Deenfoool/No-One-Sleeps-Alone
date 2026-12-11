extends RefCounted
## First-pass gameplay balance; durations are in game days.
# Values: trust, affinity, attachment, morale, half-life days, permanent fraction.
const EVENTS := {
	"aid_stranger":[3.0,4.0,0.0,3.0,4.0,0.0],
	"refuse_stranger":[-2.0,-3.0,0.0,-3.0,4.0,0.0],
	"aid_stranger_scarce":[3.0,4.0,0.0,3.0,4.0,0.0],
	"refuse_stranger_scarce":[-2.0,-3.0,0.0,-3.0,4.0,0.0],
	"help": [6.0,5.0,1.0,2.0,5.0,0.0],
	"rescue": [26.0,18.0,15.0,8.0,15.0,0.45],
	"shared_work": [3.0,3.0,1.0,1.0,3.0,0.0],
	"shared_food": [6.0,5.0,2.0,3.0,5.0,0.0],
	"comfort": [4.0,7.0,4.0,4.0,5.0,0.0],
	"talk": [1.0,2.0,1.0,1.0,3.0,0.0],
	"council_override": [-8.0,-5.0,0.0,-3.0,6.0,0.0],
	"apology": [2.0,5.0,0.0,2.0,4.0,0.0],
	"insult": [-3.0,-12.0,-2.0,-4.0,4.0,0.0],
	"unfair_food": [-10.0,-9.0,-3.0,-5.0,7.0,0.0],
	"betrayal": [-35.0,-24.0,-18.0,-10.0,20.0,0.5],
	"external_promise_kept":[8.0,3.0,1.0,2.0,7.0,0.0],
	"external_promise_broken":[-12.0,-6.0,-3.0,-4.0,7.0,0.0],
	"promise_kept": [8.0,3.0,1.0,2.0,7.0,0.0],
	"promise_broken": [-12.0,-6.0,-3.0,-4.0,7.0,0.0],
	"death": [0.0,0.0,0.0,-3.0,10.0,0.35],
	"intro_crash": [0.0,0.0,0.0,0.0,30.0,0.5],
	"intro_sacrifice": [15.0,10.0,5.0,0.0,30.0,0.45],
	"intro_shelter": [0.0,0.0,0.0,0.0,30.0,0.35]
}
const GRIEF_MAX := 0.45
const GRIEF_MINUTES := 10080.0
const DEATH_MORALE_EXTRA := 18.0

static func strength(memory: Dictionary, minute: int) -> float:
	var age: float = float(maxi(0, minute - int(memory["learned_minute"])))
	var half_life: float = maxf(1.0, float(memory["days"]) * 1440.0)
	var floor_value: float = float(memory["floor"])
	return floor_value + (1.0 - floor_value) * pow(0.5, age / half_life)
