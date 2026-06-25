extends Area3D
## Battery pickup (Roadmap M1.6) — restores flashlight charge.
##
## On contact with the player, adds `charge` to that player's flashlight battery
## (via player.add_battery) and removes itself. Set `charge` per instance.

@export var charge: float = 40.0

var _taken := false


func _ready() -> void:
	add_to_group("battery")
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if _taken or not body.is_in_group("player"):
		return
	if not body.has_method("add_battery"):
		return
	_taken = true
	body.add_battery(charge)
	queue_free()
