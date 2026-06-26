@tool
extends Node3D
## PanicCreature — low-poly blob worker visual for Escape With Friends.
##
## Builds all geometry procedurally from Godot primitives.
## Edit color_variant and eye_state in the Inspector to preview each variant.
##
## Creature anatomy (all dimensions relative to feet at y=0):
##   Legs  :  y=0.00 – 0.30
##   Body  :  y=0.22 – 1.02  (capsule blob, center y=0.62)
##   Eyes  :  y=0.76, z=-0.22  (front-face, spread ±0.13)
##   Arms  :  y=0.60, x=±0.27  (angled slightly outward)
##   Pack  :  y=0.68, z=+0.23  (back of body)
##
## Total height ~1.0 m — clears first-person camera at y≈1.29.

@export_enum("Blue", "Green", "Yellow", "Pink", "Orange") var color_variant: int = 0:
	set(v):
		color_variant = v
		_rebuild()

@export_enum("Normal", "Scared", "Panicked", "Exhausted", "Stunned") var eye_state: int = 0:
	set(v):
		eye_state = v
		_update_eyes()

# Body colour per variant — saturated enough to read in horror ambient light
const _BODY_COLORS := [
	Color(0.18, 0.32, 0.68),   # 0 Blue
	Color(0.20, 0.52, 0.22),   # 1 Green
	Color(0.82, 0.72, 0.10),   # 2 Yellow (bright so it reads in dark)
	Color(0.58, 0.20, 0.55),   # 3 Pink/Purple
	Color(0.72, 0.28, 0.08),   # 4 Orange/Red
]

const _EYE_SPREAD := 0.13   # half-distance between eye centres (x)
const _EYE_Y      := 0.76   # eye height above feet
const _EYE_Z      := -0.22  # how far eyes protrude forward (local -z)

# Tracked for eye-state updates without full rebuild
var _eye_l:   MeshInstance3D
var _eye_r:   MeshInstance3D
var _pupil_l: MeshInstance3D
var _pupil_r: MeshInstance3D


# ── Lifecycle ─────────────────────────────────────────────────────────────────

func _ready() -> void:
	_rebuild()


# ── Full rebuild ──────────────────────────────────────────────────────────────

func _rebuild() -> void:
	# Clear any previously generated children (safe on hot-reload / property change)
	for ch in get_children():
		remove_child(ch)
		ch.free()
	_eye_l   = null
	_eye_r   = null
	_pupil_l = null
	_pupil_r = null

	var body_mat := _make_body_mat()
	_build_body(body_mat)
	_build_legs(body_mat)
	_build_arms(body_mat)
	_build_eyes()
	_build_backpack()
	_update_eyes()


# ── Body sections ─────────────────────────────────────────────────────────────

func _build_body(mat: Material) -> void:
	# Blob/bean torso — slightly wider than tall, giving a squat panicked silhouette
	var mi := _mi_capsule(mat, 0.28, 0.80)
	mi.position      = Vector3(0, 0.62, 0)
	mi.cast_shadow   = 1
	add_child(mi)


func _build_legs(mat: Material) -> void:
	const SPR := 0.10   # leg spread from centre

	var leg_l := _mi_capsule(mat, 0.057, 0.30)
	leg_l.position = Vector3(-SPR, 0.15, 0)
	add_child(leg_l)

	var leg_r := _mi_capsule(mat, 0.057, 0.30)
	leg_r.position = Vector3( SPR, 0.15, 0)
	add_child(leg_r)

	# Flat shoe/foot nubs
	var foot_mat := StandardMaterial3D.new()
	foot_mat.albedo_color = Color(0.10, 0.08, 0.12)
	foot_mat.roughness    = 0.92

	var foot_l := _mi_sphere(foot_mat, 0.072)
	foot_l.scale    = Vector3(1.25, 0.50, 1.60)   # flatten into a shoe
	foot_l.position = Vector3(-SPR, 0.038, 0.022)
	add_child(foot_l)

	var foot_r := _mi_sphere(foot_mat, 0.072)
	foot_r.scale    = Vector3(1.25, 0.50, 1.60)
	foot_r.position = Vector3( SPR, 0.038, 0.022)
	add_child(foot_r)


func _build_arms(mat: Material) -> void:
	# Tiny stubby arms drooping outward at a slight angle
	var arm_l := _mi_capsule(mat, 0.048, 0.26)
	arm_l.rotation_degrees = Vector3(0, 0,  26.0)
	arm_l.position         = Vector3(-0.27, 0.60, 0)
	add_child(arm_l)

	var arm_r := _mi_capsule(mat, 0.048, 0.26)
	arm_r.rotation_degrees = Vector3(0, 0, -26.0)
	arm_r.position         = Vector3( 0.27, 0.60, 0)
	add_child(arm_r)

	# Tiny round hand-nubs
	var hand_mat := StandardMaterial3D.new()
	hand_mat.albedo_color = _BODY_COLORS[color_variant].darkened(0.18)
	hand_mat.roughness    = 0.90

	var hand_l := _mi_sphere(hand_mat, 0.050)
	hand_l.position = Vector3(-0.325, 0.488, 0)
	add_child(hand_l)

	var hand_r := _mi_sphere(hand_mat, 0.050)
	hand_r.position = Vector3( 0.325, 0.488, 0)
	add_child(hand_r)


func _build_eyes() -> void:
	var sclera_mat := StandardMaterial3D.new()
	sclera_mat.albedo_color = Color(0.94, 0.94, 0.91)   # slightly warm white
	sclera_mat.roughness    = 0.38

	var pupil_mat := StandardMaterial3D.new()
	pupil_mat.albedo_color = Color(0.04, 0.03, 0.06)    # near-black
	pupil_mat.roughness    = 0.72

	# Left eye
	_eye_l          = _mi_sphere(sclera_mat, 0.085)
	_eye_l.position = Vector3(-_EYE_SPREAD, _EYE_Y, _EYE_Z)
	add_child(_eye_l)

	# Right eye
	_eye_r          = _mi_sphere(sclera_mat, 0.085)
	_eye_r.position = Vector3( _EYE_SPREAD, _EYE_Y, _EYE_Z)
	add_child(_eye_r)

	# Left pupil — sits just in front of sclera
	_pupil_l          = _mi_sphere(pupil_mat, 0.048)
	_pupil_l.position = Vector3(-_EYE_SPREAD, _EYE_Y, _EYE_Z - 0.055)
	add_child(_pupil_l)

	# Right pupil
	_pupil_r          = _mi_sphere(pupil_mat, 0.048)
	_pupil_r.position = Vector3( _EYE_SPREAD, _EYE_Y, _EYE_Z - 0.055)
	add_child(_pupil_r)


func _build_backpack() -> void:
	var pack_mat := StandardMaterial3D.new()
	pack_mat.albedo_color = Color(0.17, 0.13, 0.09)   # worn dark canvas
	pack_mat.roughness    = 0.95

	var tank_mat := StandardMaterial3D.new()
	tank_mat.albedo_color = Color(0.34, 0.31, 0.27)   # dull aluminium
	tank_mat.roughness    = 0.50
	tank_mat.metallic     = 0.50

	var led_mat := StandardMaterial3D.new()
	led_mat.albedo_color               = Color(0.6, 0.08, 0.04)
	led_mat.emission_enabled           = true
	led_mat.emission                   = Color(1.0, 0.22, 0.07)
	led_mat.emission_energy_multiplier = 0.90   # tiny red warning LED

	# Main pack block
	var pack := _mi_box(pack_mat, Vector3(0.18, 0.24, 0.09))
	pack.position = Vector3(0, 0.68, 0.235)
	add_child(pack)

	# Side canister (gas/oxygen tank vibe)
	var tank := _mi_capsule(tank_mat, 0.042, 0.175)
	tank.rotation_degrees.x = 90.0
	tank.position            = Vector3(0.07, 0.73, 0.295)
	add_child(tank)

	# Warning LED dot
	var led := _mi_sphere(led_mat, 0.017)
	led.position = Vector3(0.0, 0.835, 0.282)
	add_child(led)


# ── Eye states ────────────────────────────────────────────────────────────────
# Changes scale and pupil x-offset only — no full rebuild needed.

func _update_eyes() -> void:
	if not is_instance_valid(_eye_l):
		return

	# Reset to baseline each call so states don't stack
	_eye_l.scale   = Vector3.ONE
	_eye_r.scale   = Vector3.ONE
	_pupil_l.scale = Vector3.ONE
	_pupil_r.scale = Vector3.ONE
	_pupil_l.position.x = -_EYE_SPREAD
	_pupil_r.position.x =  _EYE_SPREAD

	match eye_state:
		0:  # Normal — done by reset
			pass

		1:  # Scared — sclera wider, pupils dilated (fight-or-flight)
			_eye_l.scale   = Vector3(1.20, 1.32, 1.0)
			_eye_r.scale   = Vector3(1.20, 1.32, 1.0)
			_pupil_l.scale = Vector3(1.40, 1.40, 1.40)
			_pupil_r.scale = Vector3(1.40, 1.40, 1.40)

		2:  # Panicked — maximum sclera, pinpoint pupils (pure terror)
			_eye_l.scale   = Vector3(1.45, 1.55, 1.0)
			_eye_r.scale   = Vector3(1.45, 1.55, 1.0)
			_pupil_l.scale = Vector3(0.38, 0.38, 0.38)
			_pupil_r.scale = Vector3(0.38, 0.38, 0.38)

		3:  # Exhausted — heavy lid squint, pupils slightly narrowed
			_eye_l.scale   = Vector3(1.10, 0.40, 1.0)
			_eye_r.scale   = Vector3(1.10, 0.40, 1.0)
			_pupil_l.scale = Vector3(1.10, 0.52, 1.0)
			_pupil_r.scale = Vector3(1.10, 0.52, 1.0)

		4:  # Stunned — pupils drift inward (cross-eyed, dazed)
			_eye_l.scale   = Vector3(1.15, 1.15, 1.0)
			_eye_r.scale   = Vector3(1.15, 1.15, 1.0)
			_pupil_l.position.x = -0.06   # drift toward centre
			_pupil_r.position.x =  0.06


# ── Material helper ───────────────────────────────────────────────────────────

func _make_body_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = _BODY_COLORS[color_variant]
	m.roughness    = 0.86
	return m


# ── Mesh factory helpers ──────────────────────────────────────────────────────

func _mi_capsule(mat: Material, r: float, h: float) -> MeshInstance3D:
	var mi  := MeshInstance3D.new()
	var cm  := CapsuleMesh.new()
	cm.radius = r
	cm.height = h
	mi.mesh             = cm
	mi.material_override = mat
	mi.cast_shadow      = 0
	return mi


func _mi_sphere(mat: Material, r: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	mi.mesh             = sm
	mi.material_override = mat
	mi.cast_shadow      = 0
	return mi


func _mi_box(mat: Material, size: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh             = bm
	mi.material_override = mat
	mi.cast_shadow      = 0
	return mi
