extends Node3D
## Closeable fence gate (Cornfield Escape Chain, Phase 1).
##
## Starts OPEN (passable — never softlocks the required path). Stand near it and
## press interact to close it: the panel blocks the corridor for BOTH the player
## and the monster. Press again to reopen. The "close the door behind you while
## the monster chases" decision.

var _closed := false
var _player_in := false

@onready var _panel_mesh: MeshInstance3D = $Body/Mesh
@onready var _panel_col: CollisionShape3D = $Body/CollisionShape3D
@onready var _zone: Area3D = $Zone
@onready var _prompt: Label3D = $Prompt


func _ready() -> void:
	_zone.body_entered.connect(_on_enter)
	_zone.body_exited.connect(_on_exit)
	_apply()
	_prompt.visible = false


func _on_enter(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in = true


func _on_exit(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in = false
		_prompt.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if _player_in and event.is_action_pressed("player_interact"):
		_closed = not _closed
		_apply()


func _apply() -> void:
	_panel_col.disabled = not _closed
	_panel_mesh.visible = _closed


func _process(_delta: float) -> void:
	if _player_in:
		_prompt.visible = true
		_prompt.text = "[E]  " + ("Open Gate" if _closed else "Close Gate")
	else:
		_prompt.visible = false
