extends RefCounted
## Abstract gameplay ratings, not engineering specifications.
const GENERATOR_WATTS := 2000
const GRID_WATTS := 10000
const LAMP_MINUTES_PER_FUEL := 360
const DEMAND := {"lamp":60,"heater":1200,"stove":1000,"workbench":400,"radio":30}
const WEAR_PER_MINUTE := {"generator":0.025,"heater":0.015,"lamp":0.005}
const REPAIR_COST := {"components":1}
const INSULATION_COST := {"boards":2,"cloth":2}
const INSULATION_LIMIT := 0.95
const INSULATION_GAIN := 0.10

static func efficiency(integrity: float) -> float:
	return 0.0 if integrity <= 0.0 else 0.5+0.5*clampf(integrity/100.0,0.0,1.0)

static func demand(o) -> int:
	if not o.usable() or not o.electric: return 0
	if o.kind in ["lamp","heater"] and not o.switched_on: return 0
	return int(DEMAND.get(o.kind,0))
