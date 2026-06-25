class_name CursedItemBase
extends RigidBody3D
## Base class for all cursed valuables in the mini-game.
##
## Subclasses override _build_visual(), _build_collision(), and _curse_tick()
## to define their unique look and curse behavior.
##
## Carry detection: when the player picks this up, player.gd sets
## freeze=true and collision_layer=0. We watch for that combination.

@export var item_name: String = "Unknown"
@export var item_value: int = 500
@export var curse_description: String = "Cursed"

var is_being_carried: bool = false
var _mgr: Node = null


func _ready() -> void:
	add_to_group("cursed_item")
	_build_visual()
	_build_collision()
	await get_tree().process_frame
	_mgr = get_tree().get_first_node_in_group("mini_game_manager")


func _build_visual() -> void:
	pass  # override in subclass


func _build_collision() -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.35, 0.35, 0.35)
	col.shape = shape
	add_child(col)


func _physics_process(delta: float) -> void:
	var carried := freeze and collision_layer == 0
	if carried != is_being_carried:
		is_being_carried = carried
		if carried:
			_on_picked_up()
		else:
			_on_dropped()
	if is_being_carried:
		_curse_tick(delta)


func _curse_tick(_delta: float) -> void:
	pass  # override in subclass


func _on_picked_up() -> void:
	pass  # override in subclass


func _on_dropped() -> void:
	pass  # override in subclass


func _emit_noise(radius: float) -> void:
	if _mgr and _mgr.has_method("emit_noise"):
		_mgr.emit_noise(global_position, radius)


# Momentary camera shake by offsetting Camera3D local position.
func _shake_camera(intensity: float) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if not is_instance_valid(player):
		return
	var cam := player.get_node_or_null("Head/Camera3D") as Camera3D
	if cam == null:
		return
	var tw := create_tween()
	tw.set_loops(4)
	tw.tween_property(cam, "position",
		Vector3(randf_range(-1.0, 1.0) * intensity * 0.06,
				randf_range(-0.5, 0.5) * intensity * 0.04, 0.0), 0.04)
	tw.tween_property(cam, "position", Vector3.ZERO, 0.04)


func get_item_value() -> int:
	return item_value


func get_item_name() -> String:
	return item_name


func get_curse_description() -> String:
	return curse_description
