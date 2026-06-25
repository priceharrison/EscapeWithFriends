extends Node3D
## A hide spot (locker / alcove) the player can step into to break a monster's
## line of sight.
##
## Design role: the counter-verb to running. Hiding makes the player invisible
## to SIGHT-based monsters (the Stalker) and locks them still, which also drops
## their gait noise to zero. It is NOT a magic safe button:
##   - You cannot hide while carrying a cursed valuable — drop it first. (This
##     also avoids fighting player.gd's interact-drops-held-object behaviour.)
##   - A blind, sound-driven monster (the Listener) is not fooled by hiding; only
##     staying silent saves you, and a screaming carried item would betray you.
##
## Self-contained: builds its shell, collision, and prompt in _ready(). The
## opening faces the node's local -Z; rotate the node (rotation.y) to aim it.

const ACTIVATE_RANGE := 2.2   # metres — how close the player must be to use it
const AIM_DOT        := 0.25  # how directly the player must face the spot to enter

var _player: Node = null
var _camera: Camera3D = null
var _prompt: Label3D
var _hidden_here: bool = false


func _ready() -> void:
	await get_tree().process_frame
	_player = get_tree().get_first_node_in_group("player")
	if is_instance_valid(_player):
		_camera = _player.get_node_or_null("Head/Camera3D") as Camera3D
	_build_shell()


func _build_shell() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.20, 0.24, 0.22)
	mat.roughness = 0.55
	mat.metallic = 0.75

	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color(0.10, 0.12, 0.11)
	trim.roughness = 0.6
	trim.metallic = 0.85

	# Shell walls (interior ~1.0 wide × 0.85 deep × 2.0 tall, open toward -Z).
	var body := StaticBody3D.new()
	add_child(body)

	# back wall (+Z), left/right sides, top
	for spec in [
		[Vector3(0.0, 1.0, 0.46),  Vector3(1.16, 2.0, 0.08), mat],   # back
		[Vector3(-0.54, 1.0, 0.0), Vector3(0.08, 2.0, 0.92), mat],   # left
		[Vector3(0.54, 1.0, 0.0),  Vector3(0.08, 2.0, 0.92), mat],   # right
		[Vector3(0.0, 2.0, 0.0),   Vector3(1.16, 0.08, 1.00), trim], # top
		[Vector3(0.0, 0.04, 0.0),  Vector3(1.16, 0.08, 1.00), trim], # base lip
	]:
		var pos: Vector3 = spec[0]
		var size: Vector3 = spec[1]
		var m: Material = spec[2]
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = size
		mesh.mesh = box
		mesh.material_override = m
		mesh.position = pos
		body.add_child(mesh)
		var col := CollisionShape3D.new()
		var cs := BoxShape3D.new()
		cs.size = size
		col.shape = cs
		col.position = pos
		body.add_child(col)

	# Slat detail on the back wall
	for sy in [0.6, 1.0, 1.4]:
		var slat := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		sbox.size = Vector3(0.9, 0.02, 0.02)
		slat.mesh = sbox
		slat.material_override = trim
		slat.position = Vector3(0.0, sy, 0.41)
		body.add_child(slat)

	# Prompt
	_prompt = Label3D.new()
	_prompt.text = "PRESS E TO HIDE"
	_prompt.font_size = 26
	_prompt.modulate = Color(0.55, 0.85, 1.0)
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.position = Vector3(0.0, 2.3, 0.0)
	_prompt.visible = false
	add_child(_prompt)


func _process(_delta: float) -> void:
	if not is_instance_valid(_player):
		return

	var dist := global_position.distance_to((_player as Node3D).global_position)
	var near := dist < ACTIVATE_RANGE

	# Prompt visibility: when hidden here, always show the leave prompt; otherwise
	# only offer to hide when the player is near and has empty hands.
	var hands_empty: bool = _player.get("_held_object") == null
	if _hidden_here:
		_prompt.text = "PRESS E TO LEAVE"
		_prompt.visible = true
	else:
		_prompt.visible = near and hands_empty
		_prompt.text = "PRESS E TO HIDE"

	if not Input.is_action_just_pressed("player_interact"):
		return

	if _hidden_here:
		# Pressing interact while hidden here leaves the spot.
		_exit_hide()
	elif near and hands_empty and _is_player_aiming():
		_enter_hide()


func _is_player_aiming() -> bool:
	if not is_instance_valid(_camera):
		return true   # fall back to proximity-only if camera missing
	var forward := -_camera.global_transform.basis.z
	var to_spot := (global_position - _camera.global_position)
	to_spot.y = 0.0
	forward.y = 0.0
	if to_spot.length() < 0.05:
		return true
	return forward.normalized().dot(to_spot.normalized()) > AIM_DOT


func _enter_hide() -> void:
	# Another spot may already hold the player (closely spaced spots) — ignore.
	if _player.has_method("is_hidden") and _player.is_hidden():
		return
	_hidden_here = true
	# Snap the player to the interior and face them out of the opening (-Z).
	var p := _player as Node3D
	p.global_position = global_position
	p.rotation.y = rotation.y
	if _player.has_method("set_hidden"):
		_player.call("set_hidden", true)


func _exit_hide() -> void:
	_hidden_here = false
	if _player.has_method("set_hidden"):
		_player.call("set_hidden", false)
	# Nudge the player out through the opening (local -Z in world space).
	var front := -global_transform.basis.z
	front.y = 0.0
	if front.length() > 0.01:
		(_player as Node3D).global_position += front.normalized() * 0.7
