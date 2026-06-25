extends Node
## SubwayCoordinator — lightweight EscapeChain stub for subway_beat_zero.
##
## Lives in the "escape_chain" group so chaser.gd can query it without changes.
## Only implements the slice of the EscapeChain API the subway scene actually uses:
##   get_awareness()   → 0 dormant, 3 frenzy (after lever flip)
##   lose_carried()    → called by chaser on kill (no loot in this scene)
##   get_secured()     → always 0
##   emit_noise()      → routes to monster (used by stations — not present here, safe stub)
## activate_lever() drives the whole hero moment: frenzy + headlamp + environment shift.

signal lever_flipped

var _lever_activated: bool = false
var carried_loot: int = 0


func _ready() -> void:
	add_to_group("escape_chain")
	call_deferred("_show_scene_banner")


func _show_scene_banner() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var bg := ColorRect.new()
	bg.color = Color(0.0, 0.0, 0.0, 0.72)
	bg.anchor_right = 1.0
	bg.anchor_top = 0.0
	bg.anchor_bottom = 0.0
	bg.offset_bottom = 68.0
	layer.add_child(bg)

	var title := Label.new()
	title.text = "BEAT ZERO  ·  SUBWAY PROTOTYPE"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.30, 0.82, 1.0, 1.0))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.anchor_right = 1.0
	title.anchor_top = 0.0
	title.anchor_bottom = 0.0
	title.offset_top = 8.0
	title.offset_bottom = 38.0
	layer.add_child(title)

	var hint := Label.new()
	hint.text = "Find the signal lever  ·  [E] flip it  ·  Sprint to the maintenance cab"
	hint.add_theme_font_size_override("font_size", 17)
	hint.add_theme_color_override("font_color", Color(0.72, 0.80, 0.88, 1.0))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.anchor_right = 1.0
	hint.anchor_top = 0.0
	hint.anchor_bottom = 0.0
	hint.offset_top = 38.0
	hint.offset_bottom = 62.0
	layer.add_child(hint)

	var t := get_tree().create_timer(8.0)
	t.timeout.connect(func(): if is_instance_valid(layer): layer.queue_free())


# ── EscapeChain interface (queried by chaser.gd every frame) ─────────────────

func get_awareness() -> int:
	return 3 if _lever_activated else 0


func is_power_restored() -> bool:
	return false


func is_fuel_supplied() -> bool:
	return false


func is_return_phase() -> bool:
	return _lever_activated


func get_secured() -> int:
	return 0


func lose_carried() -> void:
	carried_loot = 0


func emit_noise(world_pos: Vector3) -> void:
	var monster := get_tree().get_first_node_in_group("monster")
	if monster and monster.has_method("hear_noise"):
		monster.hear_noise(world_pos)


# ── Lever activation ──────────────────────────────────────────────────────────

func activate_lever() -> void:
	if _lever_activated:
		return
	_lever_activated = true
	lever_flipped.emit()
	_wake_monster()
	_intensify_environment()
	_enable_headlamp()


func _wake_monster() -> void:
	var monster := get_tree().get_first_node_in_group("monster")
	if monster == null:
		return
	if monster.has_method("end_safe_phase"):
		monster.end_safe_phase("lever")
	if monster.has_method("enter_frenzy"):
		monster.enter_frenzy()


func _intensify_environment() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var we := scene.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if we == null or we.environment == null:
		return
	var env: Environment = we.environment

	# Brief surge (lights flicker up) then plunge — power diverted to the train
	var base_ambient := env.ambient_light_energy
	env.ambient_light_energy = base_ambient * 1.9

	var ta := create_tween()
	ta.tween_property(env, "ambient_light_energy", maxf(base_ambient * 0.20, 0.008), 1.1)

	var tf := create_tween()
	tf.tween_property(env, "fog_density", minf(env.fog_density * 2.8, 0.078), 1.4)

	var tv := create_tween()
	tv.tween_property(env, "volumetric_fog_density",
			minf(env.volumetric_fog_density * 2.5, 0.14), 1.7)


func _enable_headlamp() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var lamp := scene.find_child("TrainHeadlamp", true, false)
	if lamp == null:
		return
	lamp.visible = true
	lamp.light_energy = 0.0
	var t := create_tween()
	t.tween_interval(0.18)
	t.tween_property(lamp, "light_energy", 18.0, 0.85)
