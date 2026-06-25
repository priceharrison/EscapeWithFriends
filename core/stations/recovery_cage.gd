extends Node3D
## Recovery Cage — optional loot bank (Cornfield Escape Chain, Phase 1).
##
## Usable only after Power is restored. Press interact to deposit carried loot
## (up to capacity) into secured loot — which pays out even on a wipe. Depositing
## is loud (draws the monster). Locks when the return phase begins. The Gate cage
## uses a >1 multiplier because depositing there is more dangerous.

@export var capacity: int = 1500        # raw loot value this cage can hold
@export var multiplier: float = 1.0     # payout multiplier on deposit

var _stored := 0
var _locked := false
var _player_in := false
var _flash_timer := 0.0
var _ind_mat: StandardMaterial3D

@onready var _indicator: MeshInstance3D = $Indicator
@onready var _prompt: Label3D = $Prompt
@onready var _zone: Area3D = $Zone


func _ready() -> void:
	add_to_group("recovery_cage")
	_zone.body_entered.connect(_on_enter)
	_zone.body_exited.connect(_on_exit)
	_ind_mat = StandardMaterial3D.new()
	_ind_mat.emission_enabled = true
	_ind_mat.emission_energy_multiplier = 1.5
	_indicator.material_override = _ind_mat
	_prompt.visible = false


func lock() -> void:
	_locked = true


func _on_enter(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in = true


func _on_exit(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in = false
		_prompt.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if _player_in and event.is_action_pressed("player_interact"):
		_deposit()


func _deposit() -> void:
	var ec := _ec()
	if ec == null:
		return
	if _locked:
		_flash("CAGE LOCKED"); return
	if not ec.is_power_restored():
		_flash("NEEDS POWER"); return
	if _stored >= capacity:
		_flash("CAGE FULL"); return
	if ec.get_carried() <= 0:
		_flash("NO LOOT TO DEPOSIT"); return
	var deposited: int = ec.deposit(capacity - _stored, multiplier)
	_stored += deposited
	ec.emit_noise(global_position)   # loud — draws the monster
	_flash("SECURED  +$%d" % int(round(deposited * multiplier)))


func _process(delta: float) -> void:
	_ind_mat.albedo_color = _state_color()
	_ind_mat.emission = _state_color()
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			_prompt.visible = false
		return
	if _player_in:
		var ec := _ec()
		var carried := 0
		if ec:
			carried = ec.get_carried()
		_prompt.visible = true
		if _locked:
			_prompt.text = "CAGE LOCKED"
		elif ec and not ec.is_power_restored():
			_prompt.text = "NEEDS POWER"
		elif _stored >= capacity:
			_prompt.text = "CAGE FULL"
		else:
			_prompt.text = "[E]  Deposit Loot  (carrying $%d)" % carried
	else:
		_prompt.visible = false


func _state_color() -> Color:
	if _locked:
		return Color(0.6, 0.05, 0.05)
	var ec := _ec()
	if ec == null or not ec.is_power_restored():
		return Color(0.4, 0.1, 0.1)
	if _stored >= capacity:
		return Color(1.0, 0.7, 0.1)
	return Color(0.2, 0.7, 1.0)


func _flash(msg: String) -> void:
	_prompt.visible = true
	_prompt.text = msg
	_flash_timer = 2.0


func _ec() -> Node:
	return get_tree().get_first_node_in_group("escape_chain")
