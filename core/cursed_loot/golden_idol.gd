class_name GoldenIdol
extends CursedItemBase
## Curse: passively attracts the monster while carried, and causes the
## player's flashlight to flicker.
##
## The idol does not escalate — it is a constant, steady drain. The
## flashlight flicker uses spot_range (which player.gd never touches) so
## there is no per-frame conflict with the player's battery management.

const ATTRACT_INTERVAL  := 2.5   # seconds between monster alerts while carried
const ATTRACT_RADIUS    := 12.0  # noise radius sent to monster
const FLICKER_INTERVAL_MIN := 0.6
const FLICKER_INTERVAL_MAX := 2.5

var _attract_timer: float = 0.0
var _flicker_timer: float = 0.0
var _next_flicker: float = 1.5
var _idol_light: OmniLight3D


func _ready() -> void:
	item_name = "Golden Idol"
	item_value = 1250
	curse_description = "Attracts the monster and flickers your flashlight"
	mass = 2.0
	super._ready()


func _build_visual() -> void:
	# Pyramid body
	var body := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(0.22, 0.36, 0.22)
	body.mesh = prism
	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(0.85, 0.65, 0.05)
	gold_mat.roughness = 0.25
	gold_mat.metallic = 0.9
	gold_mat.metallic_specular = 0.8
	body.material_override = gold_mat
	add_child(body)

	# Base pedestal
	var base := MeshInstance3D.new()
	var base_box := BoxMesh.new()
	base_box.size = Vector3(0.26, 0.06, 0.26)
	base.mesh = base_box
	base.position.y = -0.21
	base.material_override = gold_mat
	add_child(base)

	# Gem eyes (emissive)
	for eye_side in [-1.0, 1.0]:
		var gem := MeshInstance3D.new()
		var gem_box := BoxMesh.new()
		gem_box.size = Vector3(0.04, 0.04, 0.04)
		gem.mesh = gem_box
		gem.position = Vector3(eye_side * 0.04, 0.05, 0.09)
		var gem_mat := StandardMaterial3D.new()
		gem_mat.albedo_color = Color(1.0, 0.2, 0.0)
		gem_mat.emission_enabled = true
		gem_mat.emission = Color(1.0, 0.15, 0.0)
		gem_mat.emission_energy_multiplier = 4.0
		gem.material_override = gem_mat
		add_child(gem)

	# Warm golden glow (always on while in world)
	_idol_light = OmniLight3D.new()
	_idol_light.light_color = Color(1.0, 0.75, 0.1)
	_idol_light.light_energy = 0.6
	_idol_light.omni_range = 3.0
	add_child(_idol_light)


func _build_collision() -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.26, 0.40, 0.26)
	col.shape = shape
	add_child(col)


func _on_picked_up() -> void:
	if _idol_light:
		_idol_light.light_energy = 1.5  # brighter when held
	if _mgr and _mgr.has_method("set_carried_info"):
		_mgr.set_carried_info(item_name, "Monster is drawn to it — move fast!")


func _on_dropped() -> void:
	if _idol_light:
		_idol_light.light_energy = 0.6
	if _mgr and _mgr.has_method("set_carried_info"):
		_mgr.set_carried_info("", "")


func _curse_tick(delta: float) -> void:
	# Constant monster attraction
	_attract_timer += delta
	if _attract_timer >= ATTRACT_INTERVAL:
		_attract_timer = 0.0
		_emit_noise(ATTRACT_RADIUS)

	# Flashlight flicker via spot_range (player.gd only touches light_energy / visible)
	_flicker_timer += delta
	if _flicker_timer >= _next_flicker:
		_flicker_timer = 0.0
		_next_flicker = randf_range(FLICKER_INTERVAL_MIN, FLICKER_INTERVAL_MAX)
		_do_flicker()


func _do_flicker() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if not is_instance_valid(player):
		return
	var fl := player.get_node_or_null("Head/Camera3D/Flashlight") as SpotLight3D
	if fl == null:
		return
	var original_range: float = fl.spot_range
	var tw := create_tween()
	tw.tween_property(fl, "spot_range", 0.8, 0.06)
	tw.tween_interval(randf_range(0.04, 0.12))
	tw.tween_property(fl, "spot_range", original_range * randf_range(0.4, 0.7), 0.04)
	tw.tween_interval(0.08)
	tw.tween_property(fl, "spot_range", original_range, 0.07)
