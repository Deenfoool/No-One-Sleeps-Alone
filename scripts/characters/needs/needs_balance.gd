extends RefCounted
## First-pass game balance, not a medical model. Tune through playtests.
const HOURS_PER_MINUTE := 1.0 / 60.0
const ACTIVITY := {
	"idle": {"food":4.0, "energy":4.2, "heat":0.0},
	"rest": {"food":3.0, "energy":-2.0, "heat":0.0},
	"sleep": {"food":2.5, "energy":-12.5, "heat":0.0},
	"light_work": {"food":5.0, "energy":5.5, "heat":2.0},
	"heavy_work": {"food":6.5, "energy":8.0, "heat":4.0},
	"run": {"food":8.0, "energy":12.0, "heat":5.0}
}
const MEAL_SATIETY := 45.0
const HUNGER_THRESHOLD := 30.0
const CRITICAL_HUNGER := 10.0
const STARVATION_DAMAGE_PER_HOUR := 2.0
const HUNGER_ENERGY_EXTRA := 2.0
const LOW_ENERGY := 25.0
const NORMAL_TEMP := 37.0
const COLD_THRESHOLD := 35.5
const SEVERE_COLD := 32.0
const COMFORT_AMBIENT := 18.0
const CLOTHING_WARMTH := 25.0
const COLD_TARGET_SCALE := 0.12
const HEAT_TARGET_SCALE := 0.06
const THERMAL_RESPONSE := 0.45
const COLD_ENERGY_EXTRA := 2.0
const COLD_DAMAGE_SCALE := 1.5
const DARK_ALONE_FEAR_TARGET := 40.0
const DARK_COMPANY_TARGET_FACTOR := 0.20
const FEAR_SAFE_RISE := 8.0
const FEAR_SAFE_RECOVERY := 4.0
const LIGHT_RECOVERY_BONUS := 6.0
const COMPANY_RECOVERY_BONUS := 6.0
const THREAT_BASE_RISE := 20.0
const THREAT_RISE_SCALE := 60.0
const THREAT_LIGHT_REDUCTION := 4.0
const THREAT_COMPANY_REDUCTION := 6.0
const PANIC_THRESHOLD := 80.0
const LOW_MORALE := 25.0
const HIGH_PAIN := 60.0
const SLEEP_PAIN_PENALTY := 0.55
const SLEEP_FEAR_PENALTY := 0.40
const SLEEP_COLD_PENALTY := 0.35
const INSOMNIA_SLEEP_FACTOR := 0.75
const ENDURING_FATIGUE_FACTOR := 0.85
const COLD_SENSITIVE_WARMTH_PENALTY := 3.0
const COWARDLY_FEAR_FACTOR := 1.35
const BRAVE_FEAR_FACTOR := 0.75
const CALM_FEAR_FACTOR := 0.85
const ANXIOUS_FEAR_FACTOR := 1.15
const MORALE_COMFORT_RECOVERY := 0.7
const MORALE_HUNGER_LOSS := 0.8
const MORALE_EXHAUSTION_LOSS := 0.6
const MORALE_FEAR_LOSS := 1.2
const MORALE_PAIN_LOSS := 0.6
const MORALE_COLD_LOSS := 0.6
const MORALE_COMPANY_BONUS := 0.25
const HEALTH_RECOVERY_PER_HOUR := 1.0
const OPTIMISTIC_RECOVERY_FACTOR := 1.25
const PESSIMISTIC_LOSS_FACTOR := 1.25

# Hydration is a normalized gameplay reserve, not litres or clinical thresholds.
const DRINK_HYDRATION := 40.0
const THIRST_THRESHOLD := 30.0
const CRITICAL_HYDRATION := 10.0
const DEHYDRATION_DAMAGE_PER_HOUR := 3.0
const THIRST_ENERGY_EXTRA := 2.5
const HYDRATION_DRAIN := {"idle":3.5,"rest":3.0,"sleep":2.5,"light_work":4.5,"heavy_work":6.0,"run":8.0}
