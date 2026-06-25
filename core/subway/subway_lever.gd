extends Node3D
## SubwayLever — one-shot signal relay.
##
## Stand in the zone (Area3D child "Zone"), press E to flip.
## Calls SubwayCoordinator.activate_lever() which drives the full hero sequence.

var _used: bool = false
var _player_in: bool = false

@onready var _prompt: Label3D = $Prompt
@onready var _zone: Area3D = $Zone


func _ready() -> void:
	_zone.body_entered.connect(_on_enter)
	_zone.body_exited.connect(_on_exit)
	_prompt.visible = false


func _on_enter(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in = true
		if not _used:
			_prompt.visible = true


func _on_exit(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in = false
		_prompt.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if _used or not _player_in:
		return
	if event.is_action_pressed("player_interact"):
		_activate()


func _activate() -> void:
	_used = true
	_prompt.visible = false
	var coord := get_tree().get_first_node_in_group("escape_chain")
	if coord and coord.has_method("activate_lever"):
		coord.activate_lever()
