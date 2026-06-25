class_name CryingDoll
extends CursedItemBase
## Curse: randomly cries or laughs while carried, emitting a loud noise
## pulse each time. The burst interval is unpredictable, making the doll
## feel unreliable and impossible to manage silently.

const BURST_INTERVAL_MIN := 4.0
const BURST_INTERVAL_MAX := 12.0
const BURST_NOISE_RADIUS := 11.0

var _burst_timer: float = 0.0
var _next_burst: float = 0.0
var _audio: AudioStreamPlayer3D
var _eye_mats: Array[StandardMaterial3D] = []


func _ready() -> void:
	item_name = "Crying Doll"
	item_value = 950
	curse_description = "Randomly cries — you cannot predict when"
	mass = 1.5
	super._ready()
	_reset_burst_timer()


func _build_visual() -> void:
	# Body (rounded cylinder approximated with capsule mesh)
	var body := MeshInstance3D.new()
	var body_box := BoxMesh.new()
	body_box.size = Vector3(0.18, 0.32, 0.14)
	body.mesh = body_box
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.85, 0.78, 0.70)  # pale porcelain
	body_mat.roughness = 0.35
	body.material_override = body_mat
	add_child(body)

	# Dress (wider lower half)
	var dress := MeshInstance3D.new()
	var dress_box := BoxMesh.new()
	dress_box.size = Vector3(0.24, 0.18, 0.20)
	dress.mesh = dress_box
	dress.position.y = -0.10
	var dress_mat := StandardMaterial3D.new()
	dress_mat.albedo_color = Color(0.62, 0.18, 0.18)  # dark red dress
	dress_mat.roughness = 0.8
	dress.material_override = dress_mat
	add_child(dress)

	# Head
	var head := MeshInstance3D.new()
	var head_box := BoxMesh.new()
	head_box.size = Vector3(0.18, 0.17, 0.17)
	head.mesh = head_box
	head.position.y = 0.24
	head.material_override = body_mat
	add_child(head)

	# Eyes — emit red while crying (updated in _on_burst)
	for eye_side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var eye_box := BoxMesh.new()
		eye_box.size = Vector3(0.04, 0.04, 0.03)
		eye.mesh = eye_box
		eye.position = Vector3(eye_side * 0.05, 0.24, 0.085)
		var eye_mat := StandardMaterial3D.new()
		eye_mat.albedo_color = Color(0.05, 0.05, 0.08)
		eye_mat.emission_enabled = true
		eye_mat.emission = Color(0.5, 0.0, 0.0)
		eye_mat.emission_energy_multiplier = 0.3
		eye.material_override = eye_mat
		_eye_mats.append(eye_mat)
		add_child(eye)

	# Audio: rustle.wav used as a stand-in for crying sounds.
	# Replace with an actual doll-crying WAV for the audio pass.
	_audio = AudioStreamPlayer3D.new()
	var stream = load("res://assets/audio/rustle.wav")
	if stream:
		_audio.stream = stream
	_audio.volume_db = 0.0
	_audio.unit_size = 8.0
	_audio.max_db = 3.0
	add_child(_audio)


func _build_collision() -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.24, 0.50, 0.20)
	col.shape = shape
	add_child(col)


func _on_picked_up() -> void:
	if _mgr and _mgr.has_method("set_carried_info"):
		_mgr.set_carried_info(item_name, "It might cry any second...")
	_reset_burst_timer()


func _on_dropped() -> void:
	if _mgr and _mgr.has_method("set_carried_info"):
		_mgr.set_carried_info("", "")
	_reset_eye_glow()


func _curse_tick(delta: float) -> void:
	_burst_timer += delta
	if _burst_timer >= _next_burst:
		_burst_timer = 0.0
		_reset_burst_timer()
		_do_burst()


func _do_burst() -> void:
	# Play the cry sound
	if _audio and _audio.stream:
		_audio.pitch_scale = randf_range(0.7, 1.3)
		_audio.play()

	# Eyes flash red
	for mat in _eye_mats:
		mat.emission = Color(1.0, 0.0, 0.0)
		mat.emission_energy_multiplier = 6.0
	var tw := create_tween()
	tw.tween_interval(0.8)
	tw.tween_callback(_reset_eye_glow)

	# Large noise pulse
	_emit_noise(BURST_NOISE_RADIUS)
	_shake_camera(0.25)

	# Warn HUD
	if _mgr and _mgr.has_method("set_carried_info"):
		_mgr.set_carried_info(item_name, "IT CRIED! Monster heard!")
	var restore_tw := create_tween()
	restore_tw.tween_interval(3.0)
	restore_tw.tween_callback(func():
		if is_being_carried and _mgr and _mgr.has_method("set_carried_info"):
			_mgr.set_carried_info(item_name, "It might cry any second..."))


func _reset_eye_glow() -> void:
	for mat in _eye_mats:
		mat.emission = Color(0.5, 0.0, 0.0)
		mat.emission_energy_multiplier = 0.3


func _reset_burst_timer() -> void:
	_next_burst = randf_range(BURST_INTERVAL_MIN, BURST_INTERVAL_MAX)
