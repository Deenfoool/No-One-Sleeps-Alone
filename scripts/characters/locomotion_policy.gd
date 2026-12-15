extends RefCounted
## Pure presentation policy; no movement or survivor state changes.
const MOVE_THRESHOLD := 0.08
const WALK_TO_JOG := 2.8
const JOG_TO_RUN := 4.2
const HYSTERESIS := 0.18

static func gait(speed: float,mode: String,previous: String,injured: bool) -> String:
	if speed<=MOVE_THRESHOLD:
		return "crouch_idle" if mode=="crouch" else ("hurt_idle" if injured else "idle")
	if mode=="crouch": return "crouch_walk"
	if mode=="run": return "run"
	if injured and speed<WALK_TO_JOG: return "hurt_walk"
	var jog_at := WALK_TO_JOG+(HYSTERESIS if previous in ["walk","hurt_walk"] else (-HYSTERESIS if previous in ["jog","run"] else 0.0))
	var run_at := JOG_TO_RUN+(HYSTERESIS if previous=="jog" else (-HYSTERESIS if previous=="run" else 0.0))
	if speed>=run_at: return "run"
	if speed>=jog_at: return "jog"
	return "walk"

static func stride_speed(clip: String) -> float:
	return float({"walk":1.6,"hurt_walk":1.3,"jog":3.2,"run":5.2,"crouch_walk":0.85}.get(clip,1.0))

static func blend_time(previous: String,next: String) -> float:
	if next=="death": return 0.12
	if next=="climb" or previous=="climb": return 0.18
	if next in ["sleep","rest","use"] or previous in ["sleep","rest","use"]: return 0.26
	if next in ["idle","hurt_idle","crouch_idle"]: return 0.22
	return 0.17

static func follow_position(current: Vector3,target: Vector3,delta: float,speed: float,paused: bool) -> Vector3:
	if paused: return current
	# Large changes are zone transitions, not a long animated walk through walls.
	if current.distance_to(target)>2.8: return target
	return current.move_toward(target,maxf(0.0,delta)*maxf(0.0,speed))
