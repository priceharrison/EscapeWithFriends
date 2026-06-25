extends Node3D
## Deposit machine for the cursed loot mini-game.
##
## Player drops a CursedItemBase into the deposit zone (Area3D on the floor).
## The item is automatically accepted after a short settle delay and freed with
## a visual/audio flourish. Value is credited via mini_game_manager.

const SETTLE_DELAY := 0.45   # seconds to wait after item enters zone
const RANGE_FOR_PROMPT := 3.5
const _MachineFortifiedScene := preload("uid://cdajmvrt6nf5n")  # machine-fortified.glb

var _mgr: Node = null
var _pending_item: CursedItemBase = null
var _settle_timer: float = 0.0
var _settling: bool = false
var _deposit_zone: Area3D
var _indicator_light: OmniLight3D
var _prompt_label: Label3D
var _accept_audio: AudioStreamPlayer3D
var _player: Node = null


func _ready() -> void:
	_mgr = get_tree().get_first_node_in_group("mini_game_manager")
	await get_tree().process_frame
	_player = get_tree().get_first_node_in_group("player")
	_build_machine()


func _build_machine() -> void:
	# ── Visual machine body ──────────────────────────────────────────────────
	var base_body := StaticBody3D.new()
	var base_col := CollisionShape3D.new()
	var base_shape := BoxShape3D.new()
	base_shape.size = Vector3(1.0, 0.9, 0.6)
	base_col.shape = base_shape
	base_body.add_child(base_col)
	var base_mesh := MeshInstance3D.new()
	var base_box := BoxMesh.new()
	base_box.size = Vector3(1.0, 0.9, 0.6)
	base_mesh.mesh = base_box
	var machine_mat := StandardMaterial3D.new()
	machine_mat.albedo_color = Color(0.18, 0.20, 0.22)
	machine_mat.roughness = 0.4
	machine_mat.metallic = 0.8
	base_mesh.material_override = machine_mat
	base_body.add_child(base_mesh)
	base_body.position.y = 0.45
	add_child(base_body)

	# Slot opening on top
	var slot_mesh := MeshInstance3D.new()
	var slot_box := BoxMesh.new()
	slot_box.size = Vector3(0.32, 0.06, 0.28)
	slot_mesh.mesh = slot_box
	slot_mesh.position = Vector3(0.0, 0.93, 0.0)
	var slot_mat := StandardMaterial3D.new()
	slot_mat.albedo_color = Color(0.05, 0.05, 0.05)
	slot_mesh.material_override = slot_mat
	add_child(slot_mesh)

	# Panel stripes (industrial detail)
	for stripe_x in [-0.3, 0.3]:
		var stripe := MeshInstance3D.new()
		var stripe_box := BoxMesh.new()
		stripe_box.size = Vector3(0.08, 0.91, 0.61)
		stripe.mesh = stripe_box
		stripe.position = Vector3(stripe_x, 0.455, 0.0)
		var stripe_mat := StandardMaterial3D.new()
		stripe_mat.albedo_color = Color(0.12, 0.13, 0.14)
		stripe_mat.roughness = 0.5
		stripe_mat.metallic = 0.9
		stripe.material_override = stripe_mat
		add_child(stripe)

	# Indicator light (green = ready, amber = accepting)
	_indicator_light = OmniLight3D.new()
	_indicator_light.light_color = Color(0.1, 1.0, 0.2)
	_indicator_light.light_energy = 1.2
	_indicator_light.omni_range = 2.5
	_indicator_light.position = Vector3(0.0, 1.2, 0.0)
	add_child(_indicator_light)

	# Indicator bulb mesh
	var bulb := MeshInstance3D.new()
	var bulb_sphere := SphereMesh.new()
	bulb_sphere.radius = 0.055
	bulb_sphere.height = 0.11
	bulb.mesh = bulb_sphere
	bulb.position = Vector3(0.0, 0.97, 0.0)
	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = Color(0.1, 1.0, 0.2)
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color(0.1, 1.0, 0.2)
	bulb_mat.emission_energy_multiplier = 3.0
	bulb.material_override = bulb_mat
	add_child(bulb)

	# ── Deposit zone (Area3D on the floor in front of machine) ───────────────
	_deposit_zone = Area3D.new()
	var zone_col := CollisionShape3D.new()
	var zone_shape := BoxShape3D.new()
	zone_shape.size = Vector3(1.4, 0.6, 1.4)
	zone_col.shape = zone_shape
	_deposit_zone.add_child(zone_col)
	_deposit_zone.position = Vector3(0.0, 0.3, 0.0)
	_deposit_zone.body_entered.connect(_on_zone_body_entered)
	_deposit_zone.body_exited.connect(_on_zone_body_exited)
	add_child(_deposit_zone)

	# Floor marker ring (glowing circle under the zone)
	var ring := MeshInstance3D.new()
	var ring_box := BoxMesh.new()
	ring_box.size = Vector3(1.4, 0.02, 1.4)
	ring.mesh = ring_box
	ring.position = Vector3(0.0, 0.01, 0.0)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.1, 0.9, 0.2, 0.5)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(0.05, 0.6, 0.1)
	ring_mat.emission_energy_multiplier = 0.8
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = ring_mat
	add_child(ring)

	# ── Prompt label ─────────────────────────────────────────────────────────
	_prompt_label = Label3D.new()
	_prompt_label.text = "DROP ITEM TO DEPOSIT"
	_prompt_label.font_size = 28
	_prompt_label.modulate = Color(0.1, 1.0, 0.3)
	_prompt_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt_label.position = Vector3(0.0, 1.6, 0.0)
	_prompt_label.visible = false
	add_child(_prompt_label)

	# ── Accept audio ─────────────────────────────────────────────────────────
	_accept_audio = AudioStreamPlayer3D.new()
	var stream = load("res://assets/audio/land.wav")
	if stream:
		_accept_audio.stream = stream
	_accept_audio.volume_db = 2.0
	_accept_audio.pitch_scale = 2.5   # pitched high for a sharp "ding" effect
	_accept_audio.unit_size = 12.0
	add_child(_accept_audio)

	# ── Kenney machine-fortified visual overlay ──────────────────────────────
	# Additive: sits over the existing box body, covering it with the Kenney
	# mesh shape. All collision, zone, lights, and slots remain unchanged.
	var machine_visual := _MachineFortifiedScene.instantiate()
	machine_visual.position = Vector3.ZERO
	machine_visual.scale    = Vector3(1.0, 0.9, 0.6)
	for mi: MeshInstance3D in machine_visual.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = machine_mat
	add_child(machine_visual)


func _process(delta: float) -> void:
	# Show prompt when player is near and holding a cursed item
	if is_instance_valid(_player):
		var dist := global_position.distance_to(_player.global_position)
		var holding_cursed := _player.get("_held_object") is CursedItemBase
		_prompt_label.visible = dist < RANGE_FOR_PROMPT and holding_cursed

	# Settle timer for pending item
	if _settling and is_instance_valid(_pending_item):
		_settle_timer += delta
		if _settle_timer >= SETTLE_DELAY:
			_settling = false
			if _deposit_zone.overlaps_body(_pending_item):
				_accept_deposit(_pending_item)
			_pending_item = null
			_settle_timer = 0.0


func _on_zone_body_entered(body: Node3D) -> void:
	if body is CursedItemBase and not _settling:
		_pending_item = body as CursedItemBase
		_settling = true
		_settle_timer = 0.0
		# Amber light while settling
		if _indicator_light:
			_indicator_light.light_color = Color(1.0, 0.6, 0.05)


func _on_zone_body_exited(body: Node3D) -> void:
	if body == _pending_item:
		_pending_item = null
		_settling = false
		_settle_timer = 0.0
		if _indicator_light:
			_indicator_light.light_color = Color(0.1, 1.0, 0.2)


func _accept_deposit(item: CursedItemBase) -> void:
	var value := item.item_value
	var name_str := item.item_name

	# Animate item flying into machine slot then disappear
	item.freeze = true
	item.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	item.collision_layer = 0
	item.collision_mask = 0
	var tw := create_tween()
	tw.tween_property(item, "global_position",
		global_position + Vector3(0.0, 1.1, 0.0), 0.35)
	tw.tween_property(item, "scale", Vector3(0.1, 0.1, 0.1), 0.25)
	tw.tween_callback(item.queue_free)

	# Sound + light flash
	if _accept_audio and _accept_audio.stream:
		_accept_audio.play()
	if _indicator_light:
		_indicator_light.light_color = Color(1.0, 1.0, 0.5)
		_indicator_light.light_energy = 4.0
		var flash_tw := create_tween()
		flash_tw.tween_interval(0.5)
		flash_tw.tween_callback(func():
			_indicator_light.light_color = Color(0.1, 1.0, 0.2)
			_indicator_light.light_energy = 1.2)

	# Emit deposit noise (this is LOUD — monster will respond)
	if _mgr and _mgr.has_method("emit_noise"):
		_mgr.emit_noise(global_position, 20.0)

	# Credit to game manager
	if _mgr and _mgr.has_method("on_item_deposited"):
		_mgr.on_item_deposited(value, name_str)
