extends Node
## AudioManager (Technical Design Document section 2.1 / 11)
##
## Central SFX/ambience bus control.
##
## M0 SCOPE NOTE: this is a thin stub. Ambience stem crossfading driven by
## the EscalationController's phase signal, and proximity voice ducking, are
## Roadmap M3/M6 tasks. Add "Music" and "SFX" buses under Project Settings >
## Audio > Buses before using set_bus_volume() with those names -- only
## "Master" exists in a fresh project.

func set_bus_volume(bus_name: String, linear_volume: float) -> void:
	var bus_index: int = AudioServer.get_bus_index(bus_name)
	if bus_index == -1:
		push_warning("[AudioManager] No audio bus named '%s'. Add it in Project Settings > Audio > Buses." % bus_name)
		return
	AudioServer.set_bus_volume_db(bus_index, linear_to_db(linear_volume))
