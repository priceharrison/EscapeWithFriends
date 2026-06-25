extends Node
## Ambient environment audio (Roadmap M1.3)
##
## Looping wind through the corn and a low night-farm ambience bed, plus
## randomly timed corn rustles to keep the player on edge while exploring.

# var (not const): we set loop_mode on these streams, which GDScript forbids on a const.
var SND_WIND := preload("res://assets/audio/wind.wav")
var SND_FARM := preload("res://assets/audio/farm_ambience.wav")
const SND_RUSTLE := preload("res://assets/audio/rustle.wav")

@onready var _wind: AudioStreamPlayer = $Wind
@onready var _farm: AudioStreamPlayer = $Farm
@onready var _rustle: AudioStreamPlayer = $Rustle

var _rustle_timer := 0.0


func _ready() -> void:
	SND_WIND.loop_mode = AudioStreamWAV.LOOP_FORWARD
	SND_FARM.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_wind.stream = SND_WIND
	_farm.stream = SND_FARM
	_rustle.stream = SND_RUSTLE
	_wind.play()
	_farm.play()
	_rustle_timer = randf_range(2.0, 5.0)


func _process(delta: float) -> void:
	_rustle_timer -= delta
	if _rustle_timer <= 0.0:
		_rustle_timer = randf_range(2.5, 6.5)
		_rustle.pitch_scale = randf_range(0.85, 1.2)
		_rustle.volume_db = randf_range(-22.0, -12.0)
		_rustle.play()
