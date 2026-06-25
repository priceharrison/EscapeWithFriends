extends AudioStreamPlayer
## SubwayAmbience — looping underground hum for Beat Zero.
## Repitches wind.wav very low to sell the enclosed tunnel resonance.
## Reacts to lever_flipped: swells briefly then settles, plus plays a one-shot surge.

const SND_WIND := preload("res://assets/audio/wind.wav")

var _surge: AudioStreamPlayer = null
var _swell: Tween = null


func _ready() -> void:
	var loop_stream = SND_WIND.duplicate()
	loop_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream = loop_stream
	volume_db = -14.0
	pitch_scale = 0.30
	play()

	# Surge player — one-shot blast on lever flip (pitched-up wind = electrical whoosh)
	_surge = AudioStreamPlayer.new()
	var surge_stream = SND_WIND.duplicate()
	surge_stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	_surge.stream = surge_stream
	_surge.volume_db = -4.0
	_surge.pitch_scale = 1.55
	add_child(_surge)

	var coord := get_tree().get_first_node_in_group("escape_chain")
	if coord and coord.has_signal("lever_flipped"):
		coord.lever_flipped.connect(_on_lever_flipped)


func _on_lever_flipped() -> void:
	if _swell:
		_swell.kill()
	# Swell up → drop to a higher baseline (train now running)
	_swell = create_tween()
	_swell.tween_property(self, "volume_db", -5.0, 0.38)
	_swell.tween_property(self, "volume_db", -9.0, 5.0)

	if _surge:
		_surge.play()
