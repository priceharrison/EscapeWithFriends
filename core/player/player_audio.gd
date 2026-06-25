extends Node
## Player audio (Roadmap M1.3)
##
## Gait-aware footsteps, jump-landing thud, and exhausted breathing. Reads
## movement state from the parent player each frame; it never changes movement.

const FS_WALK    := preload("res://assets/audio/footstep_walk.wav")
const FS_SPRINT  := preload("res://assets/audio/footstep_sprint.wav")
const FS_CROUCH  := preload("res://assets/audio/footstep_crouch.wav")
const SND_LAND   := preload("res://assets/audio/land.wav")
# var (not const): we set loop_mode on this stream, which GDScript forbids on a const.
var SND_BREATH := preload("res://assets/audio/breathing.wav")

const STEP_WALK      := 0.5
const STEP_SPRINT    := 0.32
const STEP_CROUCH    := 0.7
const MOVE_THRESHOLD := 0.6
const SPRINT_SPEED   := 5.0   # horizontal speed above this counts as a sprint stride

@onready var _player = get_parent()
@onready var _footstep: AudioStreamPlayer = $Footstep
@onready var _land: AudioStreamPlayer = $Land
@onready var _breath: AudioStreamPlayer = $Breath

var _step_timer := 0.0
var _was_on_floor := true
var _breathing := false


func _ready() -> void:
	SND_BREATH.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_breath.stream = SND_BREATH
	_land.stream = SND_LAND


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player):
		return

	var on_floor: bool = _player.is_on_floor()
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	var crouching: bool = _player._is_crouching

	# Landing thud when we touch down after being airborne.
	if on_floor and not _was_on_floor:
		_land.play()
	_was_on_floor = on_floor

	# Footsteps on a gait-dependent cadence.
	if on_floor and speed > MOVE_THRESHOLD:
		_step_timer -= delta
		if _step_timer <= 0.0:
			_play_step(speed, crouching)
	else:
		_step_timer = 0.0

	_update_breathing()


func _play_step(speed: float, crouching: bool) -> void:
	if crouching:
		_footstep.stream = FS_CROUCH
		_footstep.volume_db = -10.0
		_step_timer = STEP_CROUCH
	elif speed > SPRINT_SPEED:
		_footstep.stream = FS_SPRINT
		_footstep.volume_db = -3.0
		_step_timer = STEP_SPRINT
	else:
		_footstep.stream = FS_WALK
		_footstep.volume_db = -7.0
		_step_timer = STEP_WALK
	_footstep.pitch_scale = randf_range(0.92, 1.08)
	_footstep.play()


func _update_breathing() -> void:
	var stamina = _player.stamina
	var exhausted: bool = stamina != null and not stamina.has_stamina()
	if exhausted and not _breathing:
		_breathing = true
		_breath.play()
	elif not exhausted and _breathing:
		_breathing = false
		_breath.stop()
