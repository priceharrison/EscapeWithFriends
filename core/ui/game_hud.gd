extends CanvasLayer
## Game HUD (Cornfield Escape Chain, Phase 1).
##
## Shows the required ESCAPE CHAIN checklist, the optional SECURED LOOT total,
## and the flashlight battery. Optional loot never gates extraction — it is
## displayed purely as score. Driven by EscapeChain (group "escape_chain") and
## the player (battery).

const COL_DONE  := Color(0.3, 1.0, 0.45, 1.0)
const COL_TODO  := Color(0.85, 0.85, 0.85, 1.0)

@onready var _title: Label = $Title
@onready var _power: Label = $Power
@onready var _fuel: Label = $Fuel
@onready var _gate: Label = $Gate
@onready var _loot: Label = $Loot
@onready var _battery_label: Label = $Battery
@onready var _battery_bar: ProgressBar = $BatteryBar


func _ready() -> void:
	add_to_group("game_hud")
	set_objectives(false, false, false, false)
	set_loot(0, 0)


func set_objectives(power: bool, fuel: bool, gate: bool, return_phase: bool) -> void:
	if return_phase:
		_title.text = "RETURN TO THE TRACTOR"
		_title.add_theme_color_override("font_color", Color(1.0, 0.55, 0.2, 1.0))
		_power.visible = false
		_fuel.visible = false
		_gate.visible = false
		return
	_title.text = "ESCAPE CHAIN"
	_title.add_theme_color_override("font_color", Color(0.9, 0.9, 0.95, 1.0))
	_power.visible = true
	_fuel.visible = true
	_gate.visible = true
	_set_item(_power, "Restore Power", power)
	_set_item(_fuel, "Supply Fuel", fuel)
	_set_item(_gate, "Release Exit Gate", gate)


func _set_item(label: Label, text: String, done: bool) -> void:
	label.text = ("[X]  " if done else "[ ]  ") + text
	label.add_theme_color_override("font_color", COL_DONE if done else COL_TODO)


func set_loot(secured: int, carried: int) -> void:
	if carried > 0:
		_loot.text = "SECURED LOOT: $%d   (carrying $%d)" % [secured, carried]
	else:
		_loot.text = "SECURED LOOT: $%d" % secured


# ── Battery (unchanged behaviour) ───────────────────────────────────────────────
func set_battery(value: float, maximum: float, flash_on: bool) -> void:
	var pct: float = 0.0 if maximum <= 0.0 else (value / maximum) * 100.0
	_battery_bar.value = pct
	_battery_label.text = "BATTERY  %d%%" % int(round(pct))
	var col: Color
	if not flash_on:
		col = Color(0.55, 0.55, 0.55, 1.0)
	elif pct <= 25.0:
		col = Color(1.0, 0.25, 0.2, 1.0)
	elif pct <= 50.0:
		col = Color(1.0, 0.75, 0.2, 1.0)
	else:
		col = Color(0.4, 1.0, 0.55, 1.0)
	_battery_label.add_theme_color_override("font_color", col)
