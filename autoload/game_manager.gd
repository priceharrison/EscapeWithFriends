extends Node
## GameManager (Technical Design Document section 2.1)
##
## Owns overall game state. Other systems should ask GameManager to change
## state rather than calling get_tree().change_scene_to_file() directly, so
## there's a single place that knows what's allowed to happen when.
##
## M0 SCOPE NOTE: this only tracks state for now. Real scene transitions
## get wired in once a main menu / lobby / level scenes exist (Roadmap M1+).

enum GameState {
	MAIN_MENU,
	LOBBY,
	IN_LEVEL,
	EXTRACTING,
	HOME_BASE,
	RESULTS,
}

signal game_state_changed(previous_state: GameState, new_state: GameState)

var current_state: GameState = GameState.MAIN_MENU


func change_state(new_state: GameState) -> void:
	if new_state == current_state:
		return
	var previous_state: GameState = current_state
	current_state = new_state
	print("[GameManager] State: %s -> %s" % [GameState.keys()[previous_state], GameState.keys()[new_state]])
	game_state_changed.emit(previous_state, new_state)
