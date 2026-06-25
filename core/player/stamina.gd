extends Node
## StaminaComponent (Roadmap M1)
##
## Attach as a child of the player. Drain stamina while sprinting,
## regenerate when walking or idle. Emits signals so the HUD can react
## without polling.

signal stamina_changed(current: float, max_value: float)
signal stamina_depleted()
signal stamina_recovered()

const MAX_STAMINA    := 100.0
const DRAIN_RATE     := 22.0   # units per second while sprinting
const REGEN_RATE     := 15.0   # units per second while not sprinting
const REGEN_DELAY    := 1.2    # seconds of rest before regen starts
const MIN_TO_SPRINT  := 10.0   # minimum stamina needed to start/continue sprint

var current_stamina   : float = MAX_STAMINA
var _regen_timer      : float = 0.0
var _is_depleted      : bool  = false


func has_stamina() -> bool:
	return current_stamina > MIN_TO_SPRINT


func consume(delta: float) -> void:
	_regen_timer = 0.0
	current_stamina = maxf(current_stamina - DRAIN_RATE * delta, 0.0)
	stamina_changed.emit(current_stamina, MAX_STAMINA)

	if current_stamina <= 0.0 and not _is_depleted:
		_is_depleted = true
		stamina_depleted.emit()


func consume_flat(amount: float) -> void:
	_regen_timer = 0.0
	current_stamina = maxf(current_stamina - amount, 0.0)
	stamina_changed.emit(current_stamina, MAX_STAMINA)

	if current_stamina <= 0.0 and not _is_depleted:
		_is_depleted = true
		stamina_depleted.emit()


func regenerate(delta: float) -> void:
	if current_stamina >= MAX_STAMINA:
		return

	_regen_timer += delta
	if _regen_timer < REGEN_DELAY:
		return

	current_stamina = minf(current_stamina + REGEN_RATE * delta, MAX_STAMINA)
	stamina_changed.emit(current_stamina, MAX_STAMINA)

	if _is_depleted and current_stamina >= MIN_TO_SPRINT:
		_is_depleted = false
		stamina_recovered.emit()
