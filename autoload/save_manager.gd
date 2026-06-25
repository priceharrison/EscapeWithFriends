extends Node
## SaveManager (Technical Design Document section 2.1 / 9)
##
## Owns the two-tier persistence split from GDD section 8 -- this is the
## single most important economic decision in the game (see Design Review
## section 2.2 for why): a bad run can never take back something a player
## already permanently earned.
##
##   - permanent_data: cosmetics, bunker upgrades, stats. Never lost.
##     Intended to sync to Steam Cloud (Roadmap M4 / M6).
##   - run_data: the current run's cash and loadout. Cleared on run end
##     (banked into permanent_data first on a successful extraction).
##
## M0 SCOPE NOTE: this only stubs local-file save/load for permanent_data.
## Steam Cloud sync and full item/cosmetic Resource integration (instead of
## raw dictionaries) are Roadmap M4 tasks.

const SAVE_PATH: String = "user://permanent_save.dat"

var permanent_data: Dictionary = {
	"unlocked_cosmetics": [],
	"bunker_upgrades": [],
	"stats": {},
}

var run_data: Dictionary = {
	"team_cash": 0,
	"run_loadout": [],
}


func _ready() -> void:
	load_permanent_data()


func save_permanent_data() -> void:
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("[SaveManager] Failed to open save file for writing: %s" % FileAccess.get_open_error())
		return
	file.store_var(permanent_data)
	file.close()


func load_permanent_data() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_warning("[SaveManager] Failed to open save file for reading: %s" % FileAccess.get_open_error())
		return
	permanent_data = file.get_var()
	file.close()


## Call this when a run is lost (full team wipe) or successfully banked.
## GDD section 8.3: losing a run never touches permanent_data.
func clear_run_data() -> void:
	run_data = {"team_cash": 0, "run_loadout": []}
