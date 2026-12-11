extends RefCounted
## One known, actor-specific opportunity. Stable id; target/slot identify actual world objects.
const KINDS := ["escape","eat","drink","sleep","rest","warm","treat","work","comfort","help","move","interact","defend"]
const ACTIVITIES := ["idle","rest","sleep","light_work","heavy_work","run"]
var id: String = ""
var kind: String = ""
var target_id: String = ""
var slot_id: String = ""
var subject_id: String = ""
var reachable: bool = true
var enabled: bool = true
var autonomous: bool = true
var assigned: bool = false
var duty_bonus: float = 0.0
var travel_minutes: int = 0 # estimate for choosing only; arrival is externally confirmed
var duration_minutes: int = 1
var risk: float = 0.0 # perceived risk at destination
var skill_id: String = ""
var skill_level: float = 0.0
var interest: int = 0
var activity: String = "idle"

func valid() -> bool:
	return not id.is_empty() and not target_id.is_empty() and kind in KINDS and activity in ACTIVITIES and duration_minutes > 0 and travel_minutes >= 0 and is_finite(risk) and is_finite(skill_level)

func clone() -> RefCounted:
	var c = get_script().new()
	c.id = id
	c.kind = kind
	c.target_id = target_id
	c.slot_id = slot_id
	c.subject_id = subject_id
	c.reachable = reachable
	c.enabled = enabled
	c.autonomous = autonomous
	c.assigned = assigned
	c.duty_bonus = duty_bonus
	c.travel_minutes = travel_minutes
	c.duration_minutes = duration_minutes
	c.risk = risk
	c.skill_id = skill_id
	c.skill_level = skill_level
	c.interest = interest
	c.activity = activity
	return c
