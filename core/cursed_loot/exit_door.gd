extends Node3D
## Exit door for the cursed loot mini-game.
##
## A locked door/gate that only opens after the deposit quota is met
## (final phase active). The player walks through the door's Area3D
## trigger to win the run.

var _is_open: bool = false
var _mgr: Node = null
var _trigger: Area3D
var _door_body: StaticBody3D
var _indicator_light: OmniLight3D
var _gate_mesh: MeshInstance3D


func _ready() -> void:
	_mgr = get_tree().get_first_node_in_group("mini_game_manager")
	if _mgr:
		_mgr.connect("state_changed", _on_state_changed)
	_build_door()


func _build_door() -> void:
	# Door frame (always visible)
	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.25, 0.23, 0.20)
	frame_mat.roughness = 0.5
	frame_mat.metallic = 0.6

	for frame_pos in [
		[Vector3(-0.95, 1.5, 0.0), Vector3(0.10, 3.0, 0.25)],   # left post
		[Vector3(0.95, 1.5, 0.0),  Vector3(0.10, 3.0, 0.25)],   # right post
		[Vector3(0.0, 3.05, 0.0),  Vector3(2.0, 0.10, 0.25)],   # top beam
	]:
		var post := MeshInstance3D.new()
		var post_box := BoxMesh.new()
		post_box.size = frame_pos[1]
		post.mesh = post_box
		post.position = frame_pos[0]
		post.material_override = frame_mat
		add_child(post)

	# Gate mesh (bars) — starts closed (blocking)
	_gate_mesh = MeshInstance3D.new()
	var gate_box := BoxMesh.new()
	gate_box.size = Vector3(1.7, 2.8, 0.12)
	_gate_mesh.mesh = gate_box
	_gate_mesh.position = Vector3(0.0, 1.4, 0.0)
	var gate_mat := StandardMaterial3D.new()
	gate_mat.albedo_color = Color(0.20, 0.18, 0.16)
	gate_mat.roughness = 0.4
	gate_mat.metallic = 0.85
	_gate_mesh.material_override = gate_mat
	add_child(_gate_mesh)

	# Bar detail lines
	for bar_x in [-0.55, -0.18, 0.18, 0.55]:
		var bar := MeshInstance3D.new()
		var bar_box := BoxMesh.new()
		bar_box.size = Vector3(0.06, 2.7, 0.14)
		bar.mesh = bar_box
		bar.position = Vector3(bar_x, 1.35, 0.0)
		var bar_mat := StandardMaterial3D.new()
		bar_mat.albedo_color = Color(0.14, 0.13, 0.12)
		bar_mat.roughness = 0.35
		bar_mat.metallic = 0.9
		bar.material_override = bar_mat
		add_child(bar)

	# Collision body (blocks player when locked)
	_door_body = StaticBody3D.new()
	var door_col := CollisionShape3D.new()
	var door_shape := BoxShape3D.new()
	door_shape.size = Vector3(1.7, 2.8, 0.15)
	door_col.shape = door_shape
	_door_body.add_child(door_col)
	_door_body.position = Vector3(0.0, 1.4, 0.0)
	add_child(_door_body)

	# Indicator light (red = locked, green = open)
	_indicator_light = OmniLight3D.new()
	_indicator_light.light_color = Color(1.0, 0.1, 0.05)
	_indicator_light.light_energy = 1.5
	_indicator_light.omni_range = 3.0
	_indicator_light.position = Vector3(0.0, 3.2, 0.2)
	add_child(_indicator_light)

	var lock_label := Label3D.new()
	lock_label.text = "LOCKED"
	lock_label.font_size = 32
	lock_label.modulate = Color(1.0, 0.1, 0.1)
	lock_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lock_label.position = Vector3(0.0, 3.5, 0.0)
	lock_label.name = "LockLabel"
	add_child(lock_label)

	# Trigger zone (only active after door opens)
	_trigger = Area3D.new()
	var trig_col := CollisionShape3D.new()
	var trig_shape := BoxShape3D.new()
	trig_shape.size = Vector3(1.8, 2.8, 1.2)
	trig_col.shape = trig_shape
	_trigger.add_child(trig_col)
	_trigger.position = Vector3(0.0, 1.4, 0.4)
	_trigger.body_entered.connect(_on_trigger_body_entered)
	_trigger.monitoring = false  # off until door opens
	add_child(_trigger)


func _on_state_changed() -> void:
	if _mgr and _mgr.get("final_phase") == true and not _is_open:
		_open_door()


func _open_door() -> void:
	_is_open = true

	# Remove collision so player can pass
	_door_body.queue_free()

	# Animate gate sliding up
	var tw := create_tween()
	tw.set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_gate_mesh, "position:y", 4.0, 1.2)

	# Change indicator to green
	_indicator_light.light_color = Color(0.1, 1.0, 0.2)
	_indicator_light.light_energy = 3.0

	# Update lock label
	var lock_lbl := get_node_or_null("LockLabel") as Label3D
	if lock_lbl:
		lock_lbl.text = "EXIT OPEN"
		lock_lbl.modulate = Color(0.1, 1.0, 0.3)

	# Enable trigger
	_trigger.monitoring = true


func _on_trigger_body_entered(body: Node3D) -> void:
	if not _is_open:
		return
	if not body.is_in_group("player"):
		return
	_trigger.monitoring = false
	_show_escape_screen()


func _show_escape_screen() -> void:
	# Freeze the player
	var player := get_tree().get_first_node_in_group("player")
	if is_instance_valid(player):
		player.set_physics_process(false)
		player.set_process(false)
		player.set_process_unhandled_input(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	var secured := 0
	if _mgr and _mgr.has_method("get_secured"):
		secured = _mgr.get_secured()

	var layer := CanvasLayer.new()
	add_child(layer)

	var bg := ColorRect.new()
	bg.color = Color(0.0, 0.12, 0.0, 0.88)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)

	var title := Label.new()
	title.text = "ESCAPED!"
	title.add_theme_font_size_override("font_size", 80)
	title.add_theme_color_override("font_color", Color(0.1, 1.0, 0.2))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.offset_top = -80.0
	layer.add_child(title)

	var sub := Label.new()
	sub.text = "Total deposited:  $%d" % secured
	sub.add_theme_font_size_override("font_size", 32)
	sub.add_theme_color_override("font_color", Color(0.8, 1.0, 0.8))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.set_anchors_preset(Control.PRESET_FULL_RECT)
	sub.offset_top = 30.0
	layer.add_child(sub)

	var hint := Label.new()
	hint.text = "Press R to play again"
	hint.add_theme_font_size_override("font_size", 28)
	hint.add_theme_color_override("font_color", Color(0.7, 0.85, 0.7))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.set_anchors_preset(Control.PRESET_FULL_RECT)
	hint.offset_top = 90.0
	layer.add_child(hint)

	# Re-enable R key via unhandled input on the layer itself
	var restart_watcher := _RestartWatcher.new()
	layer.add_child(restart_watcher)


class _RestartWatcher extends Node:
	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("player_restart"):
			get_tree().reload_current_scene()
