extends Area3D
## Money pickup (Roadmap M1.2) — the core loot objective.
##
## On contact with the player, adds `value` to the run total tracked by the
## GameHUD (group "game_hud") and removes itself. Set `value` per instance in
## the level to make some stashes worth more than others.

@export var value: int = 500

var _taken := false


func _ready() -> void:
	add_to_group("money")
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if _taken or not body.is_in_group("player"):
		return
	_taken = true
	var ec := get_tree().get_first_node_in_group("escape_chain")
	if ec and ec.has_method("add_carried"):
		ec.add_carried(value)   # optional loot — carried until secured at a cage
	queue_free()
