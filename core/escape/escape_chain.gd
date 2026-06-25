extends Node
## EscapeChain — the per-run objective coordinator (Cornfield Escape Chain, Phase 1).
##
## A single level-scoped node (placed by the generator, in group "escape_chain").
## Holds the minimum objective state, pushes it to the HUD, drives monster
## awareness, and runs the return-phase transition. Deliberately NOT an autoload
## and NOT a big manager — just the run's shared state + a few signals.

signal changed

var power_restored := false
var fuel_supplied  := false
var gate_released   := false
var return_phase    := false
var extracted       := false

var carried_loot := 0   # collected but not yet secured (lost on death/wipe)
var secured_loot := 0   # banked in a Recovery Cage (paid out even on a wipe)


func _ready() -> void:
	add_to_group("escape_chain")
	call_deferred("_push_to_hud")   # wait one frame so the HUD's _ready has run


# ── Objective completion ────────────────────────────────────────────────────────
func complete_power() -> void:
	if power_restored:
		return
	power_restored = true
	_on_station_done()


func complete_fuel() -> void:
	if fuel_supplied:
		return
	fuel_supplied = true
	_on_station_done()


func release_gate() -> void:
	if gate_released:
		return
	gate_released = true
	_start_return_phase()
	changed.emit()
	_push_to_hud()


func _on_station_done() -> void:
	_bump_monster_awareness()
	changed.emit()
	_push_to_hud()


# ── Queries used by stations / cages / monster ──────────────────────────────────
func is_power_restored() -> bool:
	return power_restored


func is_fuel_supplied() -> bool:
	return fuel_supplied


func is_return_phase() -> bool:
	return return_phase


func get_secured() -> int:
	return secured_loot


func get_awareness() -> int:
	# 0 dormant, 1 after first station, 2 after second, 3 frenzy (return phase).
	if return_phase:
		return 3
	return (1 if power_restored else 0) + (1 if fuel_supplied else 0)


# ── Loot ────────────────────────────────────────────────────────────────────────
func add_carried(value: int) -> void:
	carried_loot += value
	_push_to_hud()


func get_carried() -> int:
	return carried_loot


func deposit(max_amount: int, multiplier: float) -> int:
	# Move up to max_amount of carried loot into secured (at the cage's multiplier).
	var amount: int = mini(max_amount, carried_loot)
	if amount <= 0:
		return 0
	carried_loot -= amount
	secured_loot += int(round(amount * multiplier))
	_push_to_hud()
	# Cage deposit is a major noise event: ends the safe opening phase immediately.
	_try_end_safe_phase("cage_deposit")
	return amount


func lose_carried() -> void:
	carried_loot = 0
	_push_to_hud()


# ── Noise → monster ─────────────────────────────────────────────────────────────
func emit_noise(world_pos: Vector3) -> void:
	var monster := get_tree().get_first_node_in_group("monster")
	if monster and monster.has_method("hear_noise"):
		monster.hear_noise(world_pos)


func _bump_monster_awareness() -> void:
	var monster := get_tree().get_first_node_in_group("monster")
	if monster and monster.has_method("set_awareness"):
		monster.set_awareness(get_awareness())


# ── Safe opening phase ───────────────────────────────────────────────────────────
# Called by deposit() and by the monster's own timer path (via chaser.end_safe_phase).
# Also re-called defensively from any event that should end the safe phase.
func _try_end_safe_phase(reason: String) -> void:
	if not is_inside_tree():
		return
	var monster := get_tree().get_first_node_in_group("monster")
	if monster and monster.has_method("end_safe_phase"):
		monster.end_safe_phase(reason)
	_pulse_environment()


func _pulse_environment() -> void:
	# Brief ambient-light flicker as a visual environmental wake-up cue.
	var scene := get_tree().current_scene
	if scene == null:
		return
	var we := scene.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if we == null or we.environment == null:
		return
	var env: Environment = we.environment
	var base := env.ambient_light_energy
	env.ambient_light_energy = base * 0.35
	var t := get_tree().create_timer(0.25)
	t.timeout.connect(func(): env.ambient_light_energy = base)


# ── Return phase ────────────────────────────────────────────────────────────────
func _start_return_phase() -> void:
	return_phase = true
	for cage in get_tree().get_nodes_in_group("recovery_cage"):
		if cage.has_method("lock"):
			cage.lock()
	var monster := get_tree().get_first_node_in_group("monster")
	if monster and monster.has_method("enter_frenzy"):
		monster.enter_frenzy()
	_intensify_environment()


func _intensify_environment() -> void:
	# Push the night hostile WITHOUT crushing the ~15-20 ft baseline visibility.
	var scene := get_tree().current_scene
	if scene == null:
		return
	var we := scene.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if we and we.environment:
		var env: Environment = we.environment
		env.fog_density = minf(env.fog_density * 1.6, 0.05)
		env.volumetric_fog_density = minf(env.volumetric_fog_density * 1.5, 0.09)
		env.ambient_light_energy = maxf(env.ambient_light_energy * 0.7, 0.018)


func mark_extracted() -> void:
	extracted = true
	changed.emit()


# ── HUD ─────────────────────────────────────────────────────────────────────────
func _push_to_hud() -> void:
	if not is_inside_tree():
		return
	var hud := get_tree().get_first_node_in_group("game_hud")
	if hud and hud.has_method("set_objectives"):
		hud.set_objectives(power_restored, fuel_supplied, gate_released, return_phase)
		hud.set_loot(secured_loot, carried_loot)
