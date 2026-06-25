extends Area3D
## Tractor extraction (Cornfield Escape Chain, Phase 1).
##
## Placed at the tractor. Does nothing until the return phase (Exit Gate opened).
## Then: stand at the tractor, press interact to run a short, loud startup
## sequence (~10s, the monster can still attack); completing it ends the run.
## Scripted fade/overlay for now — no drivable vehicle yet. R restarts.

const STARTUP := 10.0

var _player_in := false
var _startup := false
var _progress := 0.0
var _done := false
var _restartable := false
var _noise_timer := 0.0
var _prompt: Label3D


func _ready() -> void:
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)
	_prompt = Label3D.new()
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.no_depth_test = true
	_prompt.fixed_size = true
	_prompt.pixel_size = 0.003
	_prompt.modulate = Color(1.0, 0.85, 0.4, 1.0)
	_prompt.outline_size = 20
	_prompt.position = Vector3(0, 0.6, 0)
	_prompt.visible = false
	add_child(_prompt)


func _on_enter(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in = true


func _on_exit(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in = false
		_prompt.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if _done:
		if _restartable and event.is_action_pressed("player_restart"):
			get_tree().reload_current_scene()
		return
	if _player_in and event.is_action_pressed("player_interact"):
		var ec := _ec()
		if ec and ec.is_return_phase():
			_startup = true


func _process(delta: float) -> void:
	if _done:
		return
	if _player_in:
		_prompt.visible = true
		var ec := _ec()
		if ec == null or not ec.is_return_phase():
			_prompt.text = "TRACTOR — open the Exit Gate first"
		elif _startup:
			_prompt.text = "STARTING TRACTOR...  %d%%" % int(_progress / STARTUP * 100.0)
		else:
			_prompt.text = "[E]  Start Tractor"
	else:
		_prompt.visible = false

	if _startup and _player_in:
		_progress += delta
		_noise_timer -= delta
		if _noise_timer <= 0.0:
			_noise_timer = 1.0
			var ec := _ec()
			if ec:
				ec.emit_noise(global_position)
		if _progress >= STARTUP:
			_extract()


func _extract() -> void:
	_done = true
	_prompt.visible = false
	var ec := _ec()
	if ec:
		ec.mark_extracted()
	var player := get_tree().get_first_node_in_group("player")
	if player:
		player.velocity = Vector3.ZERO
		player.set_physics_process(false)
		player.set_process(false)
		player.set_process_unhandled_input(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_show_overlay(ec.get_secured() if ec else 0)


func _show_overlay(secured: int) -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var bg := ColorRect.new()
	bg.color = Color(0.0, 0.05, 0.0, 0.8)
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	layer.add_child(bg)

	var title := Label.new()
	title.text = "ESCAPED"
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", Color(0.2, 1.0, 0.45, 1.0))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.anchor_right = 1.0
	title.anchor_top = 0.5
	title.anchor_bottom = 0.5
	title.offset_top = -110.0
	title.offset_bottom = -40.0
	layer.add_child(title)

	var haul := Label.new()
	haul.text = "Secured Loot:  $%d" % secured
	haul.add_theme_font_size_override("font_size", 34)
	haul.add_theme_color_override("font_color", Color(0.85, 1.0, 0.85, 1.0))
	haul.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	haul.anchor_right = 1.0
	haul.anchor_top = 0.5
	haul.anchor_bottom = 0.5
	haul.offset_top = -20.0
	haul.offset_bottom = 25.0
	layer.add_child(haul)

	var hint := Label.new()
	hint.text = "Press R to Restart"
	hint.add_theme_font_size_override("font_size", 26)
	hint.add_theme_color_override("font_color", Color(0.75, 0.75, 0.75, 1.0))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.anchor_right = 1.0
	hint.anchor_top = 0.5
	hint.anchor_bottom = 0.5
	hint.offset_top = 50.0
	hint.offset_bottom = 90.0
	layer.add_child(hint)

	_restartable = true


func _ec() -> Node:
	return get_tree().get_first_node_in_group("escape_chain")
