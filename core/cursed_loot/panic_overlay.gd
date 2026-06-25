extends Control
## Mini-game HUD and panic visual overlay.
##
## Shows: deposited / required value, carried item name + warning,
## final phase message. Also draws a red vignette when the monster is
## within scare range.

const MONSTER_SCARE_RANGE  := 8.0   # metres — vignette starts here
const MONSTER_PANIC_RANGE  := 3.5   # metres — full panic vignette

var _mgr: Node = null
var _player: Node = null

# HUD labels
var _quota_label: Label
var _item_label: Label
var _warn_label: Label
var _phase_label: Label
var _hidden_label: Label
var _vignette: ColorRect


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_build_hud()

	await get_tree().process_frame
	_mgr     = get_tree().get_first_node_in_group("mini_game_manager")
	_player  = get_tree().get_first_node_in_group("player")

	if _mgr:
		_mgr.connect("state_changed", _on_state_changed)


func _build_hud() -> void:
	# Panic vignette (red edges when monster is near)
	_vignette = ColorRect.new()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.color = Color(0.6, 0.0, 0.0, 0.0)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_vignette)

	# Dark top bar background
	var top_bg := ColorRect.new()
	top_bg.anchor_right = 1.0
	top_bg.offset_bottom = 56.0
	top_bg.color = Color(0.0, 0.0, 0.0, 0.55)
	top_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_bg)

	# Quota label (top centre)
	_quota_label = Label.new()
	_quota_label.text = "$0 / $2000"
	_quota_label.add_theme_font_size_override("font_size", 26)
	_quota_label.add_theme_color_override("font_color", Color(0.85, 1.0, 0.85))
	_quota_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_quota_label.anchor_left   = 0.0
	_quota_label.anchor_right  = 1.0
	_quota_label.offset_top    = 8.0
	_quota_label.offset_bottom = 38.0
	add_child(_quota_label)

	# Dark bottom bar background
	var bot_bg := ColorRect.new()
	bot_bg.anchor_top    = 1.0
	bot_bg.anchor_right  = 1.0
	bot_bg.anchor_bottom = 1.0
	bot_bg.offset_top    = -66.0
	bot_bg.color = Color(0.0, 0.0, 0.0, 0.55)
	bot_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bot_bg)

	# Carried item label (bottom left)
	_item_label = Label.new()
	_item_label.text = ""
	_item_label.add_theme_font_size_override("font_size", 20)
	_item_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	_item_label.anchor_top    = 1.0
	_item_label.anchor_bottom = 1.0
	_item_label.offset_left   = 20.0
	_item_label.offset_top    = -60.0
	_item_label.offset_bottom = -8.0
	_item_label.offset_right  = 500.0
	add_child(_item_label)

	# Warning label (bottom centre)
	_warn_label = Label.new()
	_warn_label.text = ""
	_warn_label.add_theme_font_size_override("font_size", 20)
	_warn_label.add_theme_color_override("font_color", Color(1.0, 0.3, 0.1))
	_warn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warn_label.anchor_left   = 0.0
	_warn_label.anchor_right  = 1.0
	_warn_label.anchor_top    = 1.0
	_warn_label.anchor_bottom = 1.0
	_warn_label.offset_top    = -60.0
	_warn_label.offset_bottom = -8.0
	add_child(_warn_label)

	# Phase message label (centre screen, large — hidden until final phase)
	_phase_label = Label.new()
	_phase_label.text = ""
	_phase_label.add_theme_font_size_override("font_size", 38)
	_phase_label.add_theme_color_override("font_color", Color(1.0, 0.2, 0.1))
	_phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phase_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_phase_label.offset_top    = 80.0
	_phase_label.offset_bottom = 130.0
	_phase_label.visible = false
	add_child(_phase_label)

	# Hidden indicator (shown while the player is inside a hide spot)
	_hidden_label = Label.new()
	_hidden_label.text = "[ HIDDEN ]"
	_hidden_label.add_theme_font_size_override("font_size", 22)
	_hidden_label.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	_hidden_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hidden_label.anchor_left   = 0.0
	_hidden_label.anchor_right  = 1.0
	_hidden_label.offset_top    = 64.0
	_hidden_label.offset_bottom = 92.0
	_hidden_label.visible = false
	add_child(_hidden_label)


func _process(_delta: float) -> void:
	_update_quota()
	_update_carried()
	_update_panic_vignette()
	_update_hidden()


func _update_quota() -> void:
	if _mgr == null:
		return
	var deposited: int = _mgr.get("total_deposited") if _mgr.has_method("get") else 0
	var required: int  = _mgr.get("required_value") if _mgr.has_method("get") else 2000
	_quota_label.text  = "DEPOSITED   $%d / $%d" % [deposited, required]

	# Colour shift as quota fills
	var progress := clampf(float(deposited) / float(required), 0.0, 1.0)
	_quota_label.add_theme_color_override("font_color",
		Color(0.85 + progress * 0.15, 1.0 - progress * 0.5, 0.85 - progress * 0.6))


func _update_carried() -> void:
	if _mgr == null:
		return
	var item_name: String = _mgr.get("_carried_item_name") if _mgr.has_method("get") else ""
	var warning: String   = _mgr.get("_carried_warning") if _mgr.has_method("get") else ""

	if item_name.is_empty():
		_item_label.text = ""
		_warn_label.text = ""
	else:
		_item_label.text = "Carrying:  %s" % item_name
		_warn_label.text = warning


func _update_panic_vignette() -> void:
	if not is_instance_valid(_player):
		_vignette.color.a = 0.0
		return
	# Vignette intensity tracks the NEAREST monster, so either threat triggers it.
	var dist := _nearest_monster_distance()
	var t := 0.0
	if dist < MONSTER_SCARE_RANGE:
		t = 1.0 - clampf((dist - MONSTER_PANIC_RANGE) / (MONSTER_SCARE_RANGE - MONSTER_PANIC_RANGE), 0.0, 1.0)
	_vignette.color.a = lerpf(_vignette.color.a, t * 0.55, 0.08)


func _nearest_monster_distance() -> float:
	var ppos: Vector3 = (_player as Node3D).global_position
	var best := INF
	for m in get_tree().get_nodes_in_group("monster"):
		if is_instance_valid(m):
			var d := (m as Node3D).global_position.distance_to(ppos)
			if d < best:
				best = d
	return best


func _update_hidden() -> void:
	if not is_instance_valid(_player):
		return
	var hidden: bool = _player.has_method("is_hidden") and _player.call("is_hidden")
	_hidden_label.visible = hidden


func _on_state_changed() -> void:
	if _mgr and _mgr.get("final_phase") == true:
		_phase_label.text = "QUOTA MET — RETURN TO EXIT!"
		_phase_label.visible = true
		# Animate flash then fade to smaller size
		var tw := create_tween()
		tw.tween_interval(3.0)
		tw.tween_callback(func(): _phase_label.add_theme_font_size_override("font_size", 24))
