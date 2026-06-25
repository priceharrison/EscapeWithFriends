extends SceneTree
## Headless logic test for the Cornfield Escape Chain. Instantiates the real
## level and drives the EscapeChain state machine to verify the end-to-end loop
## (since headless can't simulate the interact key).

var _scene: Node


func _initialize() -> void:
	_scene = load("res://levels/test_level_1.tscn").instantiate()
	root.add_child(_scene)
	# Let the tree process a few frames so every _ready (and deferred) has run.
	create_timer(0.3).timeout.connect(_run)


func _run() -> void:
	var scene := _scene
	var ok := true
	var ec := get_first_node_in_group("escape_chain")
	ok = _check(ec != null, "EscapeChain present")
	ok = _check(ec.get_awareness() == 0, "awareness starts at 0") and ok

	# Power and Fuel in EITHER order — do fuel first to prove it.
	ec.complete_fuel()
	ok = _check(ec.is_fuel_supplied(), "fuel completes") and ok
	ok = _check(ec.get_awareness() == 1, "awareness 1 after first station") and ok
	ok = _check(not ec.is_power_restored(), "gate prereq: power still off") and ok

	# Optional loot: collect then deposit (gate cage multiplier 1.5).
	ec.add_carried(1000)
	ok = _check(ec.get_carried() == 1000, "carried loot tracked") and ok
	var dep: int = ec.deposit(2000, 1.5)
	ok = _check(dep == 1000, "deposit moves carried") and ok
	ok = _check(ec.get_carried() == 0, "carried cleared after deposit") and ok
	ok = _check(ec.get_secured() == 1500, "secured = deposit * multiplier") and ok

	ec.complete_power()
	ok = _check(ec.is_power_restored(), "power completes") and ok
	ok = _check(ec.get_awareness() == 2, "awareness 2 after second station") and ok

	ok = _check(not ec.is_return_phase(), "not in return phase before gate") and ok
	ec.release_gate()
	ok = _check(ec.gate_released, "gate releases") and ok
	ok = _check(ec.is_return_phase(), "return phase begins on gate") and ok
	ok = _check(ec.get_awareness() == 3, "awareness 3 (frenzy) in return phase") and ok

	# Secured loot survives a wipe; carried is lost.
	ec.add_carried(500)
	ec.lose_carried()
	ok = _check(ec.get_carried() == 0, "carried lost on wipe") and ok
	ok = _check(ec.get_secured() == 1500, "secured kept on wipe") and ok

	# Scene wiring sanity.
	ok = _check(scene.find_child("PowerStation", true, false) != null, "PowerStation placed") and ok
	ok = _check(scene.find_child("FuelStation", true, false) != null, "FuelStation placed") and ok
	ok = _check(scene.find_child("GateStation", true, false) != null, "GateStation placed") and ok
	ok = _check(scene.find_child("Tractor", true, false) != null, "Tractor placed") and ok
	ok = _check(get_nodes_in_group("recovery_cage").size() == 2, "two recovery cages") and ok
	ok = _check(get_first_node_in_group("monster") != null, "monster present") and ok
	ok = _check(get_first_node_in_group("game_hud") != null, "HUD present") and ok

	print("================  ESCAPE CHAIN LOGIC: ", ("PASS" if ok else "FAIL"), "  ================")
	quit()


func _check(cond: bool, label: String) -> bool:
	print(("  [ok] " if cond else "  [FAIL] "), label)
	return cond
