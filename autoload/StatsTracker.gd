extends Node
## T-47: end-of-match AoE II-like stats (military / economy / tech + score).

## Score (documented in docs/DESIGN.md):
##   military = killed×20 + converted×25
##   economy  = gathered_total÷10 + max_villagers×10 + market_trades×5
##   tech     = (age−1)×100 + research_count×20
##   total    = military + economy + tech

var _elapsed_sec: float = 0.0
var _teams: Dictionary = {}
var _signals_wired: bool = false


func _ready() -> void:
	reset()
	_wire_signals()


func _process(delta: float) -> void:
	# Autoload inherits pause → stops while get_tree().paused (T-48).
	# Delta already respects Engine.time_scale.
	_elapsed_sec += delta


func reset() -> void:
	_elapsed_sec = 0.0
	_teams = {
		0: _empty_bag(),
		1: _empty_bag(),
	}
	# Age 1 starts at match begin.
	(_teams[0]["age_times"] as Dictionary)[1] = 0.0
	(_teams[1]["age_times"] as Dictionary)[1] = 0.0


func _empty_bag() -> Dictionary:
	return {
		"units_trained": 0,
		"units_killed": 0,
		"units_lost": 0,
		"units_converted": 0,
		"gathered_food": 0,
		"gathered_wood": 0,
		"gathered_gold": 0,
		"gathered_stone": 0,
		"max_villagers": 0,
		"villagers_alive": 0,
		"market_trades": 0,
		"age": 1,
		"age_times": {1: -1.0, 2: -1.0, 3: -1.0, 4: -1.0},
		"research_count": 0,
	}


func _wire_signals() -> void:
	if _signals_wired:
		return
	_signals_wired = true
	if not GameManager.age_changed.is_connected(_on_player_age_changed):
		GameManager.age_changed.connect(_on_player_age_changed)
	if not GameManager.tech_researched.is_connected(_on_tech_researched):
		GameManager.tech_researched.connect(_on_tech_researched)


func elapsed_sec() -> float:
	## Match clock: advances with game speed, freezes while paused (T-48).
	return _elapsed_sec


func bag(team: int) -> Dictionary:
	if not _teams.has(team):
		_teams[team] = _empty_bag()
	return _teams[team] as Dictionary


func record_unit_trained(unit: Unit) -> void:
	if unit == null or not is_instance_valid(unit):
		return
	var b := bag(unit.team)
	b["units_trained"] = int(b["units_trained"]) + 1
	if _is_villager(unit):
		_bump_villagers(unit.team, 1)


func record_unit_died(unit: Unit) -> void:
	if unit == null:
		return
	var team := unit.team
	var b := bag(team)
	b["units_lost"] = int(b["units_lost"]) + 1
	var other := 1 if team == 0 else 0
	var ob := bag(other)
	ob["units_killed"] = int(ob["units_killed"]) + 1
	if _is_villager(unit):
		_bump_villagers(team, -1)


func record_converted(by_team: int, unit: Unit) -> void:
	var b := bag(by_team)
	b["units_converted"] = int(b["units_converted"]) + 1
	if unit != null and is_instance_valid(unit) and _is_villager(unit):
		# Team already flipped on the unit — adjust villager peaks.
		var old_team := 1 if unit.team == 0 else 0
		_bump_villagers(old_team, -1)
		_bump_villagers(unit.team, 1)


func record_gathered(team: int, resource_type: String, amount: int) -> void:
	if amount <= 0:
		return
	var b := bag(team)
	match resource_type:
		"food":
			b["gathered_food"] = int(b["gathered_food"]) + amount
		"wood":
			b["gathered_wood"] = int(b["gathered_wood"]) + amount
		"gold":
			b["gathered_gold"] = int(b["gathered_gold"]) + amount
		"stone":
			b["gathered_stone"] = int(b["gathered_stone"]) + amount


func record_market_trade(team: int) -> void:
	var b := bag(team)
	b["market_trades"] = int(b["market_trades"]) + 1


func note_age(team: int, age: int) -> void:
	if age < 1:
		return
	var b := bag(team)
	b["age"] = age
	var times: Dictionary = b["age_times"]
	if float(times.get(age, -1.0)) < 0.0:
		times[age] = elapsed_sec()


func note_research(team: int) -> void:
	var b := bag(team)
	b["research_count"] = int(b["research_count"]) + 1


func military_score(team: int) -> int:
	var b := bag(team)
	return int(b["units_killed"]) * 20 + int(b["units_converted"]) * 25


func economy_score(team: int) -> int:
	var b := bag(team)
	var gathered := (
		int(b["gathered_food"])
		+ int(b["gathered_wood"])
		+ int(b["gathered_gold"])
		+ int(b["gathered_stone"])
	)
	return int(gathered / 10) + int(b["max_villagers"]) * 10 + int(b["market_trades"]) * 5


func tech_score(team: int) -> int:
	var b := bag(team)
	return (int(b["age"]) - 1) * 100 + int(b["research_count"]) * 20


func total_score(team: int) -> int:
	return military_score(team) + economy_score(team) + tech_score(team)


func format_age_time(team: int, age: int) -> String:
	var times: Dictionary = bag(team)["age_times"]
	var t := float(times.get(age, -1.0))
	if t < 0.0:
		return "—"
	return _format_mmss(t)


func _format_mmss(secs: float) -> String:
	var total := int(floor(secs))
	var m := total / 60
	var s := total % 60
	return "%d:%02d" % [m, s]


func _is_villager(unit: Unit) -> bool:
	return unit is Villager or unit.unit_id == "villager"


func _bump_villagers(team: int, delta: int) -> void:
	var b := bag(team)
	var alive := maxi(0, int(b["villagers_alive"]) + delta)
	b["villagers_alive"] = alive
	if alive > int(b["max_villagers"]):
		b["max_villagers"] = alive


func _on_player_age_changed() -> void:
	# Player age lives on GameManager; AI age is noted from SimpleEnemyAI.
	note_age(0, GameManager.current_age)


func _on_tech_researched(team: int, _tech_id: String) -> void:
	note_research(team)
