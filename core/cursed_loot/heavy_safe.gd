class_name HeavySafe
extends CursedItemBase
## Curse: extremely heavy, shakes the camera continuously while carried,
## and makes a loud metallic impact sound when dropped or thrown.
## Actual movement speed cannot be reduced (player.gd constants are const),
## so the penalty is expressed through camera shake and impact noise.

const CARRY_SHAKE_INTERVAL := 0.35   # seconds between shake pulses while carried
const IMPACT_SPEED_THRESHOLD := 4.5  # m/s — below this, no loud impact
const IMPACT_NOISE_RADIUS    := 10.0 # noise radius on hard impact
const IMPACT_COOLDOWN        := 1.2  # seconds before another impact can trigger

var _shake_timer: float = 0.0
var _impact_cooldown: float = 0.0
var _prev_speed: float = 0.0
var _impact_audio: AudioStreamPlayer3D
var _dial_mats: Array[StandardMaterial3D] = []


func _ready() -> void:
	item_name = "Heavy Safe"
	item_value = 1600
	curse_description = "Extremely heavy — camera shakes, loud crashes when dropped"
	mass = 17.0  # Near the 20 kg pickup limit — hardest to pick up
	contact_monitor = true
	max_contacts_reported = 2
	super._ready()


func _build_visual() -> void:
	# Safe body
	var body := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.42, 0.50, 0.36)
	body.mesh = box
	var safe_mat := StandardMaterial3D.new()
	safe_mat.albedo_color = Color(0.18, 0.22, 0.18)  # dark military green
	safe_mat.roughness = 0.55
	safe_mat.metallic = 0.7
	body.material_override = safe_mat
	add_child(body)

	# Door panel (slightly lighter)
	var door := MeshInstance3D.new()
	var door_box := BoxMesh.new()
	door_box.size = Vector3(0.35, 0.40, 0.04)
	door.mesh = door_box
	door.position = Vector3(0.0, 0.0, 0.20)
	var door_mat := StandardMaterial3D.new()
	door_mat.albedo_color = Color(0.22, 0.26, 0.22)
	door_mat.roughness = 0.5
	door_mat.metallic = 0.75
	door.material_override = door_mat
	add_child(door)

	# Combination dial
	var dial := MeshInstance3D.new()
	var dial_cyl := CylinderMesh.new()
	dial_cyl.top_radius = 0.045
	dial_cyl.bottom_radius = 0.045
	dial_cyl.height = 0.05
	dial.mesh = dial_cyl
	dial.position = Vector3(0.04, 0.04, 0.225)
	dial.rotation_degrees.x = 90.0
	var dial_mat := StandardMaterial3D.new()
	dial_mat.albedo_color = Color(0.55, 0.45, 0.10)
	dial_mat.roughness = 0.3
	dial_mat.metallic = 0.8
	dial.material_override = dial_mat
	add_child(dial)

	# Handle
	var handle := MeshInstance3D.new()
	var h_box := BoxMesh.new()
	h_box.size = Vector3(0.08, 0.08, 0.06)
	handle.mesh = h_box
	handle.position = Vector3(-0.08, 0.0, 0.23)
	handle.material_override = dial_mat
	add_child(handle)

	# Bolt hinges (visual detail)
	for bolt_pos in [Vector3(0.18, 0.17, 0.20), Vector3(0.18, -0.17, 0.20),
					  Vector3(-0.18, 0.17, 0.20), Vector3(-0.18, -0.17, 0.20)]:
		var bolt := MeshInstance3D.new()
		var bolt_cyl := CylinderMesh.new()
		bolt_cyl.top_radius = 0.018
		bolt_cyl.bottom_radius = 0.018
		bolt_cyl.height = 0.05
		bolt.mesh = bolt_cyl
		bolt.position = bolt_pos
		bolt.rotation_degrees.x = 90.0
		bolt.material_override = dial_mat
		add_child(bolt)

	# Impact audio
	_impact_audio = AudioStreamPlayer3D.new()
	var stream = load("res://assets/audio/land.wav")
	if stream:
		_impact_audio.stream = stream
	_impact_audio.volume_db = 4.0
	_impact_audio.pitch_scale = 0.55   # pitched very low for heavy metal thud
	_impact_audio.unit_size = 10.0
	_impact_audio.max_db = 6.0
	add_child(_impact_audio)


func _build_collision() -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.44, 0.52, 0.38)
	col.shape = shape
	add_child(col)


func _on_picked_up() -> void:
	if _mgr and _mgr.has_method("set_carried_info"):
		_mgr.set_carried_info(item_name, "EXTREMELY HEAVY — don't drop it!")
	_prev_speed = 0.0


func _on_dropped() -> void:
	if _mgr and _mgr.has_method("set_carried_info"):
		_mgr.set_carried_info("", "")


func _curse_tick(delta: float) -> void:
	# Periodic camera shake while carried
	_shake_timer += delta
	if _shake_timer >= CARRY_SHAKE_INTERVAL:
		_shake_timer = 0.0
		_shake_camera(0.18)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if is_being_carried:
		_prev_speed = 0.0
		return

	var speed := state.linear_velocity.length()

	if _impact_cooldown > 0.0:
		_impact_cooldown -= state.step
	elif state.get_contact_count() > 0 and _prev_speed > IMPACT_SPEED_THRESHOLD:
		_impact_cooldown = IMPACT_COOLDOWN
		# Use call_deferred so audio and noise fire after physics step
		call_deferred("_play_impact")

	_prev_speed = speed


func _play_impact() -> void:
	if _impact_audio and _impact_audio.stream:
		_impact_audio.pitch_scale = randf_range(0.45, 0.65)
		_impact_audio.play()
	_emit_noise(IMPACT_NOISE_RADIUS)
	_shake_camera(0.65)
