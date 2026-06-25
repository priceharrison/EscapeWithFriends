extends Area3D
## SubwayCab — the extraction trigger inside the maintenance train cab.
##
## Entering this area ends the run. If the lever has not been flipped, a sealed
## prompt shows and the trigger does nothing. Once the lever is flipped (return
## phase active on SubwayCoordinator), the first player body to enter wins.

var _done: bool = false
var _restartable: bool = false

@onready var _prompt: Label3D = $Prompt


func _ready() -> void:
	body_entered.connect(_on_enter)
	_prompt.visible = false


func _on_enter(body: Node3D) -> void:
	if _done or not body.is_in_group("player"):
		return
	var coord := get_tree().get_first_node_in_group("escape_chain")
	if coord and not coord.is_return_phase():
		_prompt.visible = true
		_prompt.text = "SEALED — flip the signal relay first"
		return
	_arrive(body)


func _arrive(player: Node3D) -> void:
	_done = true
	_prompt.visible = false

	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	player.set_process(false)
	player.set_process_unhandled_input(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	var monster := get_tree().get_first_node_in_group("monster")
	if monster:
		monster.set_physics_process(false)

	# Fade to black, then reveal the success overlay
	var layer := CanvasLayer.new()
	add_child(layer)
	var fade := ColorRect.new()
	fade.color = Color(0.0, 0.0, 0.0, 0.0)
	fade.anchor_right = 1.0
	fade.anchor_bottom = 1.0
	layer.add_child(fade)

	var t := create_tween()
	t.tween_property(fade, "color", Color(0.0, 0.0, 0.0, 1.0), 0.85)
	t.tween_callback(func(): _show_overlay(layer))


func _show_overlay(layer: CanvasLayer) -> void:
	var title := Label.new()
	title.text = "TRAIN DEPARTED"
	title.add_theme_font_size_override("font_size", 70)
	title.add_theme_color_override("font_color", Color(0.32, 0.90, 1.0, 1.0))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.anchor_right = 1.0
	title.anchor_top = 0.5
	title.anchor_bottom = 0.5
	title.offset_top = -130.0
	title.offset_bottom = -48.0
	layer.add_child(title)

	var sub := Label.new()
	sub.text = "You escaped the Maintenance Tunnel."
	sub.add_theme_font_size_override("font_size", 30)
	sub.add_theme_color_override("font_color", Color(0.72, 0.84, 0.94, 1.0))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.anchor_right = 1.0
	sub.anchor_top = 0.5
	sub.anchor_bottom = 0.5
	sub.offset_top = -12.0
	sub.offset_bottom = 26.0
	layer.add_child(sub)

	var beat := Label.new()
	beat.text = "Beat Zero complete."
	beat.add_theme_font_size_override("font_size", 20)
	beat.add_theme_color_override("font_color", Color(0.42, 0.62, 0.72, 1.0))
	beat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	beat.anchor_right = 1.0
	beat.anchor_top = 0.5
	beat.anchor_bottom = 0.5
	beat.offset_top = 34.0
	beat.offset_bottom = 60.0
	layer.add_child(beat)

	var hint := Label.new()
	hint.text = "Press  R  to restart"
	hint.add_theme_font_size_override("font_size", 24)
	hint.add_theme_color_override("font_color", Color(0.55, 0.55, 0.55, 1.0))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.anchor_right = 1.0
	hint.anchor_top = 0.5
	hint.anchor_bottom = 0.5
	hint.offset_top = 76.0
	hint.offset_bottom = 106.0
	layer.add_child(hint)

	_restartable = true


func _unhandled_input(event: InputEvent) -> void:
	if _restartable and event.is_action_pressed("player_restart"):
		get_tree().reload_current_scene()
