class_name MusicBox
extends CursedItemBase
## Curse: gets louder the longer it is carried.
##
## Escalation (0–1) rises at ESCALATION_RATE per second while carried and
## slowly decays when set down. Higher escalation → wider noise radius →
## higher monster-alert frequency.

const ESCALATION_RATE    := 0.07   # units/sec while carried
const ESCALATION_DECAY   := 0.3    # subtracted from escalation on drop
const NOISE_RADIUS_MIN   := 3.0
const NOISE_RADIUS_MAX   := 20.0
const PULSE_INTERVAL_MAX := 5.0    # seconds between noise pulses at escalation=0
const PULSE_INTERVAL_MIN := 1.2    # seconds between noise pulses at escalation=1

var _escalation: float = 0.0
var _noise_timer: float = 0.0
var _glow_mat: StandardMaterial3D
var _audio: AudioStreamPlayer3D


func _ready() -> void:
	item_name = "Music Box"
	item_value = 800
	curse_description = "Gets louder the longer you carry it"
	mass = 2.5
	super._ready()


func _build_visual() -> void:
	# Dark wood box body
	var body := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.32, 0.20, 0.22)
	body.mesh = box
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.30, 0.18, 0.08)
	body_mat.roughness = 0.75
	body.material_override = body_mat
	add_child(body)

	# Lid (lighter stripe)
	var lid := MeshInstance3D.new()
	var lid_box := BoxMesh.new()
	lid_box.size = Vector3(0.32, 0.04, 0.22)
	lid.mesh = lid_box
	lid.position.y = 0.12
	var lid_mat := StandardMaterial3D.new()
	lid_mat.albedo_color = Color(0.45, 0.28, 0.12)
	lid_mat.roughness = 0.6
	lid.material_override = lid_mat
	add_child(lid)

	# Emissive glow overlay (shows escalation)
	var glow := MeshInstance3D.new()
	var glow_box := BoxMesh.new()
	glow_box.size = Vector3(0.34, 0.22, 0.24)
	glow.mesh = glow_box
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.albedo_color = Color(1.0, 0.65, 0.1, 0.0)
	_glow_mat.emission_enabled = true
	_glow_mat.emission = Color(1.0, 0.55, 0.05)
	_glow_mat.emission_energy_multiplier = 0.0
	_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.material_override = _glow_mat
	add_child(glow)

	# Small handle nub on top
	var handle := MeshInstance3D.new()
	var h_box := BoxMesh.new()
	h_box.size = Vector3(0.06, 0.07, 0.06)
	handle.mesh = h_box
	handle.position = Vector3(0.12, 0.17, 0.0)
	var h_mat := StandardMaterial3D.new()
	h_mat.albedo_color = Color(0.65, 0.50, 0.15)
	h_mat.roughness = 0.4
	h_mat.metallic = 0.6
	handle.material_override = h_mat
	add_child(handle)

	# Audio: uses the creepy idle loop as a substitute for music-box melody.
	# Replace with an actual music-box WAV for final audio pass.
	_audio = AudioStreamPlayer3D.new()
	var stream = load("res://assets/audio/monster_idle.wav") as AudioStreamWAV
	if stream:
		stream = stream.duplicate() as AudioStreamWAV
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		_audio.stream = stream
	_audio.volume_db = -60.0
	_audio.unit_size = 4.0
	_audio.max_db = -3.0
	add_child(_audio)


func _build_collision() -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.34, 0.24, 0.24)
	col.shape = shape
	add_child(col)


func _on_picked_up() -> void:
	if _audio and not _audio.playing:
		_audio.play()
	if _mgr and _mgr.has_method("set_carried_info"):
		_mgr.set_carried_info(item_name, "Faint melody... don't carry too long")


func _on_dropped() -> void:
	if _audio:
		_audio.stop()
	_escalation = maxf(_escalation - ESCALATION_DECAY, 0.0)
	if _mgr and _mgr.has_method("set_carried_info"):
		_mgr.set_carried_info("", "")


func _curse_tick(delta: float) -> void:
	_escalation = minf(_escalation + ESCALATION_RATE * delta, 1.0)

	# Volume rises with escalation
	if _audio and _audio.stream:
		_audio.volume_db = lerpf(-45.0, -6.0, _escalation)

	# Glow intensifies with escalation
	if _glow_mat:
		_glow_mat.emission_energy_multiplier = _escalation * 3.0
		var c := _glow_mat.albedo_color
		c.a = _escalation * 0.45
		_glow_mat.albedo_color = c

	# Noise pulses grow more frequent
	var pulse_interval := lerpf(PULSE_INTERVAL_MAX, PULSE_INTERVAL_MIN, _escalation)
	_noise_timer += delta
	if _noise_timer >= pulse_interval:
		_noise_timer = 0.0
		var radius := lerpf(NOISE_RADIUS_MIN, NOISE_RADIUS_MAX, _escalation)
		_emit_noise(radius)

	# Camera unease at high escalation
	if _escalation > 0.75 and randf() < 0.005:
		_shake_camera(0.12)

	# HUD warning
	if _mgr and _mgr.has_method("set_carried_info"):
		var warn: String
		if _escalation < 0.30:
			warn = "Faint melody..."
		elif _escalation < 0.60:
			warn = "Getting louder!"
		else:
			warn = "VERY LOUD — monster is coming!"
		_mgr.set_carried_info(item_name, warn)
