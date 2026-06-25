extends Node3D
## Station — a required Escape-Chain objective the player activates (Phase 1).
##
## kind = "power" | "fuel" | "gate". Stand in the Zone, press interact to begin a
## simple timed activation (~10-20s). It is loud (emits noise that draws the
## monster) and on completion reports to the EscapeChain. The "gate" kind also
## requires power and warns/confirms if fuel isn't supplied yet.

@export var kind: String = "power"
@export var duration: float = 15.0

var _done := false
var _active := false
var _progress := 0.0
var _player_in := false
var _gate_confirmed := false
var _noise_timer := 0.0
var _flash_timer := 0.0

var _ind_mat: StandardMaterial3D

@onready var _indicator: MeshInstance3D = $Indicator
@onready var _prompt: Label3D = $Prompt
@onready var _zone: Area3D = $Zone
@onready var _gate_prop: Node3D = $GateProp


func _ready() -> void:
	_zone.body_entered.connect(_on_enter)
	_zone.body_exited.connect(_on_exit)
	_gate_prop.visible = (kind == "gate")
	_ind_mat = StandardMaterial3D.new()
	_ind_mat.emission_enabled = true
	_ind_mat.emission_energy_multiplier = 2.0
	_indicator.material_override = _ind_mat
	_set_color(Color(1.0, 0.2, 0.1))   # idle red
	_prompt.visible = false


func _verb() -> String:
	match kind:
		"power": return "Restore Power"
		"fuel": return "Supply Fuel"
		"gate": return "Release Exit Gate"
	return "Activate"


func _on_enter(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in = true
		_refresh_prompt()


func _on_exit(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in = false
		_refresh_prompt()


func _unhandled_input(event: InputEvent) -> void:
	if _done or not _player_in:
		return
	if event.is_action_pressed("player_interact"):
		_interact()


func _interact() -> void:
	if _active:
		return
	var ec := _ec()
	if kind == "gate":
		if ec == null or not ec.is_power_restored():
			_flash("NEEDS POWER FIRST")
			return
		if not ec.is_fuel_supplied() and not _gate_confirmed:
			_gate_confirmed = true
			_flash("TRACTOR HAS NO FUEL —\nOPENING THE GATE STARTS THE FINAL HUNT.\nPress again to confirm.")
			return
	_active = true
	_refresh_prompt()


func _process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			_refresh_prompt()
		return

	if _active and not _done and _player_in:
		_progress += delta
		_set_color(Color(1.0, 0.7, 0.1))   # working amber
		_noise_timer -= delta
		if _noise_timer <= 0.0:
			_noise_timer = 1.0
			var ec := _ec()
			if ec:
				ec.emit_noise(global_position)
		_refresh_prompt()
		if _progress >= duration:
			_complete()


func _complete() -> void:
	_done = true
	_active = false
	_set_color(Color(0.15, 1.0, 0.35))   # done green
	_prompt.visible = true
	_prompt.text = _verb() + " — DONE"
	var ec := _ec()
	if ec:
		match kind:
			"power": ec.complete_power()
			"fuel": ec.complete_fuel()
			"gate": ec.release_gate()
	if kind == "gate":
		var t := create_tween()
		t.tween_property(_gate_prop, "position:y", _gate_prop.position.y + 3.0, 1.2)


func _refresh_prompt() -> void:
	if _done or _flash_timer > 0.0:
		return
	if not _player_in:
		_prompt.visible = false
		return
	_prompt.visible = true
	if _active:
		_prompt.text = "%s...  %d%%" % [_verb(), int(_progress / duration * 100.0)]
	else:
		_prompt.text = "[E]  %s" % _verb()


func _flash(msg: String) -> void:
	_prompt.visible = true
	_prompt.text = msg
	_flash_timer = 3.0


func _set_color(c: Color) -> void:
	_ind_mat.albedo_color = c
	_ind_mat.emission = c


func _ec() -> Node:
	return get_tree().get_first_node_in_group("escape_chain")
