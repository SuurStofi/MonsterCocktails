# hunt_rules.gd
# Data for hunt zones, monster traits, win bonuses and the daily streak.
# Tune the numbers here; the hunt and the search screen read them.
class_name HuntRules
extends RefCounted

# Zones the drone can find. speed / dodge / flee multiply the Monsters node's settings.
# offset moves the drone's search circle on the map.
const ZONES := {
	"flats": {
		"name": "Dusty Flats", "difficulty": "Easy",
		"about": "Calm monsters. A good place to start.",
		"speed": 0.85, "dodge": 0.7, "flee": 0.9, "win_bonus": 5,
		"offset": Vector2(-260, -120),
	},
	"canyon": {
		"name": "Cactus Canyon", "difficulty": "Normal",
		"about": "Monsters run and hop when you get close.",
		"speed": 1.0, "dodge": 1.0, "flee": 1.0, "win_bonus": 15,
		"offset": Vector2(0, 0),
	},
	"bones": {
		"name": "Bone Valley", "difficulty": "Hard",
		"about": "Fast, jumpy monsters. Big win bonus.",
		"speed": 1.2, "dodge": 1.4, "flee": 1.2, "win_bonus": 40,
		"offset": Vector2(300, 140),
	},
}
const DEFAULT_ZONE := "canyon"

# Per monster type. Shown nowhere yet; players learn them by playing.
const TRAITS := {
	"Blue Monster": {"speed": 1.0, "dodge": 1.5, "flee": 1.0},    # hops a lot
	"Purple Monster": {"speed": 1.15, "dodge": 1.0, "flee": 1.0}, # quick
	"Violet Monster": {"speed": 1.0, "dodge": 1.0, "flee": 1.25}, # spooks early
	"Orange Monster": {"speed": 0.85, "dodge": 0.6, "flee": 0.9}, # slow and heavy
}

const STREAK_BONUS_PER_DAY := 10
const STREAK_MAX_DAYS := 7

static func zone(id: String) -> Dictionary:
	return ZONES.get(id, ZONES[DEFAULT_ZONE])

static func monster_trait(monster_type: String) -> Dictionary:
	return TRAITS.get(monster_type, {"speed": 1.0, "dodge": 1.0, "flee": 1.0})

## Zones unlock as you win: Easy always, Normal after 1 win, Hard after 3.
static func unlocked_zones(total_wins: int) -> Array:
	var ids := ["flats"]
	if total_wins >= 1:
		ids.append("canyon")
	if total_wins >= 3:
		ids.append("bones")
	return ids

## Daily streak: the first win of each day pays STREAK_BONUS_PER_DAY x streak days (max 7).
## Returns {"streak", "bonus", "last_day"} after a win on `today` (YYYY-MM-DD).
static func streak_after_win(last_day: String, streak: int, today: String, yesterday: String) -> Dictionary:
	if last_day == today:
		return {"streak": streak, "bonus": 0, "last_day": today}
	var new_streak := streak + 1 if last_day == yesterday else 1
	return {
		"streak": new_streak,
		"bonus": STREAK_BONUS_PER_DAY * mini(new_streak, STREAK_MAX_DAYS),
		"last_day": today,
	}
