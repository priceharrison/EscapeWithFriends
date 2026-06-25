extends SceneTree
## tests/test_escape_chain.gd — Headless regression for EscapeChain logic.
##
## Run from the project root:
##   $godot --headless --path . --script tests/test_escape_chain.gd
##
## Exit 0 = all pass.  Exit 1 = one or more failures.

var _pass := 0
var _fail := 0


func ok(name: String, cond: bool) -> void:
	if cond:
		print("  PASS  " + name)
		_pass += 1
	else:
		printerr("  FAIL  " + name)
		_fail += 1


func _initialize() -> void:
	print("\n── EscapeChain regression ──────────────────────────")
	_test_awareness_tiers()
	_test_loot_carried()
	_test_deposit_logic()
	_test_deposit_ends_safe_phase()
	_test_safe_phase_design_contracts()
	print("\n%d passed  %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


# ── Awareness tiers ────────────────────────────────────────────────────────────

func _test_awareness_tiers() -> void:
	var ec := _make_ec()
	ok("initial awareness is 0",            ec.get_awareness() == 0)
	ec.power_restored = true
	ok("after power: awareness is 1",       ec.get_awareness() == 1)
	ec.fuel_supplied = true
	ok("after both stations: awareness 2",  ec.get_awareness() == 2)
	ec.return_phase = true
	ok("during return phase: awareness 3",  ec.get_awareness() == 3)
	# Frenzy (return phase) overrides the station count.
	ec.power_restored = false
	ec.fuel_supplied  = false
	ok("return phase alone = tier 3",       ec.get_awareness() == 3)
	ec.free()


# ── Loot: carried tracking ─────────────────────────────────────────────────────

func _test_loot_carried() -> void:
	var ec := _make_ec()
	ok("initial carried loot is 0",        ec.get_carried() == 0)
	ec.add_carried(500)
	ok("add_carried(500) tracked",         ec.get_carried() == 500)
	ec.add_carried(300)
	ok("add_carried accumulates",          ec.get_carried() == 800)
	ec.lose_carried()
	ok("lose_carried resets to 0",         ec.get_carried() == 0)
	ec.free()


# ── Loot: deposit into cage ────────────────────────────────────────────────────

func _test_deposit_logic() -> void:
	var ec := _make_ec()
	ec.add_carried(1000)

	# Deposit 600 at 1.0× multiplier.
	var deposited: int = ec.deposit(600, 1.0)
	ok("deposit returns amount moved (600)",    deposited == 600)
	ok("carried reduced by deposited amount",   ec.get_carried() == 400)
	ok("secured reflects 1.0× multiplier",      ec.get_secured() == 600)

	# Deposit remaining 400 at 1.5× multiplier.
	deposited = ec.deposit(9999, 1.5)
	ok("deposit caps at carried amount (400)",  deposited == 400)
	ok("secured adds 400×1.5 = 600",            ec.get_secured() == 600 + 600)
	ok("carried is now 0",                       ec.get_carried() == 0)

	# Deposit when empty returns 0.
	deposited = ec.deposit(500, 1.0)
	ok("deposit with no carried returns 0",     deposited == 0)
	ec.free()


# ── deposit() ends the safe phase ─────────────────────────────────────────────

func _test_deposit_ends_safe_phase() -> void:
	# We can't run the monster in a headless unit test, but we verify that
	# _try_end_safe_phase is reachable (no script errors) by testing that
	# deposit() completes without error when there is no monster in the tree.
	var ec := _make_ec()
	ec.add_carried(200)
	var deposited: int = ec.deposit(200, 1.0)
	ok("deposit() runs without monster in tree", deposited == 200)
	ok("secured loot updated despite no monster", ec.get_secured() == 200)
	ec.free()


# ── Safe-phase design contracts (chaser constants) ────────────────────────────
# Verify that the key safe-phase constants exist in chaser.gd with the correct
# values.  A missing or renamed constant is a regression in its own right.

func _test_safe_phase_design_contracts() -> void:
	var script: GDScript = load("res://core/monsters/chaser.gd")
	ok("chaser.gd loads without error", script != null)
	if script == null:
		return

	var consts: Dictionary = script.get_script_constant_map()
	ok("SAFE_NOISE_LIMIT is 3",     consts.get("SAFE_NOISE_LIMIT") == 3)
	ok("SAFE_SIGHT_RANGE is 2.5 m", is_equal_approx(float(consts.get("SAFE_SIGHT_RANGE", -1.0)), 2.5))
	ok("SAFE_MEMORY_TIME is 0.4 s", is_equal_approx(float(consts.get("SAFE_MEMORY_TIME", -1.0)), 0.4))

	var has_duration := false
	for p: Dictionary in script.get_script_property_list():
		if p.get("name") == "safe_phase_duration":
			has_duration = true
			break
	ok("safe_phase_duration export exists", has_duration)


# ── Helpers ───────────────────────────────────────────────────────────────────

func _make_ec() -> Node:
	# Pure logic test: instantiate without entering the scene tree.
	# _push_to_hud() and _try_end_safe_phase() are guarded with is_inside_tree()
	# so they silently no-op when the node is tree-less, and all loot / awareness
	# state is initialised at declaration time — no _ready() required here.
	return load("res://core/escape/escape_chain.gd").new()
