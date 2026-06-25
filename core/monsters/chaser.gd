extends CharacterBody3D
## Chaser — first monster archetype (Roadmap M1.0, retuned M1.2)
##
## Patrol-and-chase AI tuned to be scary but AVOIDABLE:
##   - Acquires the player only within a short range and a narrow front cone.
##   - Requires clear line of sight (corn walls / props / barn break it).
##   - Once chasing, it pursues the last-seen position; if it loses sight for
##     MEMORY_TIME seconds it gives up and returns to patrol.
##   - Slower than a sprinting player, so reacting correctly lets you escape.
##   - Still lethal: reaching the player kills instantly.
##
## Set `waypoints` (exported PackedVector3Array) in the level for the patrol path.

enum State { PATROL, CHASE }

const GRAVITY           := 20.0  # m/s²
const SIGHT_ANGLE       := 55.0  # deg — half-FOV cone for acquisition
const CHASE_LOSE_RANGE  := 9.0   # m   — keeps sight a little further once alerted
const KILL_RANGE        := 1.0   # m   — contact kill radius
const WAYPOINT_TOL      := 0.6   # m   — distance to count a waypoint reached
const LASTSEEN_TOL      := 0.8   # m   — distance to count last-seen reached

# Awareness tiers, driven by the EscapeChain: 0 dormant, 1 after first station,
# 2 after second, 3 frenzy (Exit Gate opened). Chase speed is ALWAYS below the
# player's sprint (8.0) so the return run stays escapable.
const TIER_PATROL     := [1.6, 2.0, 2.2, 2.2]
const TIER_CHASE      := [4.2, 4.6, 5.0, 6.2]
const TIER_SIGHT      := [5.0, 6.0, 7.0, 8.5]
const TIER_MEMORY     := [2.0, 2.5, 3.0, 4.5]   # no-line-of-sight grace before giving up
const TIER_HEAR_BONUS := [0.0, 1.0, 2.0, 4.0]   # extra metres of hearing over the player's noise

# Safe-opening phase — monster dormant in its remote patrol region for ~75 s.
const SAFE_SIGHT_RANGE   := 2.5   # m  — nearly blind; only reacts if player walks into it
const SAFE_SPRINT_RADIUS := 11.0  # m  — minimum noise radius to register hearing
const SAFE_HEAR_DIST     := 6.0   # m  — must also be this close while sprinting
const SAFE_MEMORY_TIME   := 0.4   # s  — gives up almost immediately if briefly disturbed
const SAFE_NOISE_LIMIT   := 3     # hear_noise calls needed to end safe phase early

@export var waypoints: PackedVector3Array = PackedVector3Array()
@export var safe_phase_duration: float = 75.0   # seconds before safe phase auto-expires

var _state      : State           = State.PATROL
var _wp_idx     : int             = 0
var _player     : CharacterBody3D = null
var _done       : bool            = false
var _lost_timer : float           = 0.0
var _last_seen  : Vector3         = Vector3.ZERO
var _has_target : bool            = false

var _tier        : int   = 0
var _cur_patrol  : float = 1.6
var _cur_chase   : float = 4.2
var _cur_sight   : float = 5.0
var _cur_memory  : float = 2.0
var _cur_hear    : float = 0.0
var _ec          : Node  = null

# Safe opening phase state
var _safe_phase_active : bool    = true
var _safe_phase_timer  : float   = 0.0
var _safe_noise_count  : int     = 0
var _home_pos          : Vector3 = Vector3.ZERO

# ── Audio ──────────────────────────────────────────────────────────────────────
# var (not const) for the looped streams: we set loop_mode, forbidden on a const.
var SND_IDLE    := preload("res://assets/audio/monster_idle.wav")
var SND_DISTANT := preload("res://assets/audio/monster_distant.wav")
const SND_STEP    := preload("res://assets/audio/monster_step.wav")
const SND_CHASE   := preload("res://assets/audio/monster_chase.wav")
const STEP_PATROL := 0.6
const STEP_CHASE  := 0.34

@onready var _idle_player    : AudioStreamPlayer3D = $IdleGrowl
@onready var _distant_player : AudioStreamPlayer3D = $DistantMoan
@onready var _step_player    : AudioStreamPlayer3D = $Footsteps
@onready var _chase_player   : AudioStreamPlayer3D = $ChaseCue
var _step_timer : float = 0.0


func _ready() -> void:
	add_to_group("monster")
	_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
	_ec = get_tree().get_first_node_in_group("escape_chain")
	_apply_tier(0)
	_setup_audio()
	_home_pos = waypoints[0] if not waypoints.is_empty() else global_position


func _apply_tier(t: int) -> void:
	_tier = clampi(t, 0, 3)
	_cur_patrol = TIER_PATROL[_tier]
	_cur_chase  = TIER_CHASE[_tier]
	_cur_sight  = TIER_SIGHT[_tier]
	_cur_memory = TIER_MEMORY[_tier]
	_cur_hear   = TIER_HEAR_BONUS[_tier]


# Called by the EscapeChain when objectives complete / the gate opens.
func set_awareness(t: int) -> void:
	if t > 0 and _safe_phase_active:
		end_safe_phase("station")
	_apply_tier(t)


# Ends the safe opening phase; plays the audio wake cue.
# Called by the EscapeChain (station/cage/timer) or by direct detection.
func end_safe_phase(_reason: String = "") -> void:
	if not _safe_phase_active:
		return
	_safe_phase_active = false
	# Wake-up audio cue: pitch the distant moan up sharply then let it settle.
	_distant_player.pitch_scale = 1.7
	var tw := create_tween()
	tw.tween_interval(2.0)
	tw.tween_callback(func():
		if not _done and _state == State.PATROL:
			_distant_player.pitch_scale = 1.0
	)


func enter_frenzy() -> void:
	_apply_tier(3)
	if is_instance_valid(_player):
		_last_seen = _player.global_position
		_has_target = true
		_lost_timer = 0.0
		_state = State.CHASE
		if not _chase_player.playing:
			_chase_player.play()
		_idle_player.pitch_scale = 1.25


# Called by stations/cages (via EscapeChain) — a loud event the monster moves to.
func hear_noise(world_pos: Vector3) -> void:
	if _done:
		return
	if _safe_phase_active:
		_safe_noise_count += 1
		if _safe_noise_count >= SAFE_NOISE_LIMIT:
			end_safe_phase("repeated_noise")
		# Record the location but don't enter chase — monster is still dormant.
		_last_seen = world_pos
		_has_target = false
		return
	_last_seen = world_pos
	_has_target = true
	_lost_timer = 0.0
	if _state == State.PATROL:
		_state = State.CHASE
		if not _chase_player.playing:
			_chase_player.play()
		_idle_player.pitch_scale = 1.15


func _setup_audio() -> void:
	SND_IDLE.loop_mode = AudioStreamWAV.LOOP_FORWARD
	SND_DISTANT.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_idle_player.stream    = SND_IDLE
	_distant_player.stream = SND_DISTANT
	_step_player.stream    = SND_STEP
	_chase_player.stream   = SND_CHASE
	_idle_player.play()
	_distant_player.play()


func _unhandled_input(event: InputEvent) -> void:
	if _done and event.is_action_pressed("player_restart"):
		get_tree().reload_current_scene()


func _physics_process(delta: float) -> void:
	if _done:
		return
	if _ec == null:
		_ec = get_tree().get_first_node_in_group("escape_chain")
	if _ec and _ec.has_method("get_awareness"):
		var t: int = _ec.get_awareness()
		if t != _tier:
			_apply_tier(t)

	if _safe_phase_active:
		_safe_phase_timer += delta
		if _safe_phase_timer >= safe_phase_duration:
			end_safe_phase("timer")

	_apply_gravity(delta)
	# Sight range is heavily reduced during the safe phase so the monster won't
	# acquire the player unless they walk directly into it.
	var sight_range := SAFE_SIGHT_RANGE if _safe_phase_active else _cur_sight
	match _state:
		State.PATROL:
			_do_patrol()
			if _has_line_of_sight(true, sight_range) or _hears_for_phase():
				_enter_chase()
		State.CHASE:
			_update_chase(delta)
	move_and_slide()
	_check_kill()
	_update_footstep_audio(delta)


# ── Physics ────────────────────────────────────────────────────────────────────

func _apply_gravity(delta: float) -> void:
	if is_on_floor():
		velocity.y = maxf(velocity.y, 0.0)
	else:
		velocity.y -= GRAVITY * delta


# ── Patrol ─────────────────────────────────────────────────────────────────────

func _do_patrol() -> void:
	if waypoints.is_empty():
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var target := waypoints[_wp_idx]
	var diff := target - global_position
	diff.y = 0.0
	if diff.length() < WAYPOINT_TOL:
		_wp_idx = (_wp_idx + 1) % waypoints.size()
		return
	var dir := diff.normalized()
	velocity.x = dir.x * _cur_patrol
	velocity.z = dir.z * _cur_patrol
	_face(dir)


# ── Chase ──────────────────────────────────────────────────────────────────────

func _enter_chase() -> void:
	var was_patrolling := _state == State.PATROL
	_state = State.CHASE
	_lost_timer = 0.0
	_last_seen = _player.global_position
	_has_target = true
	if was_patrolling:
		if not _chase_player.playing:
			_chase_player.play()
		_idle_player.pitch_scale = 1.15


func _update_chase(delta: float) -> void:
	if not is_instance_valid(_player):
		_give_up()
		return

	# Refresh memory if we can still see OR hear the player; else tick the timer.
	var still_detected := _has_line_of_sight(false, CHASE_LOSE_RANGE)
	if not still_detected:
		still_detected = _hears_for_phase()
	if still_detected:
		_last_seen = _player.global_position
		_has_target = true
		_lost_timer = 0.0
	else:
		_lost_timer += delta
		var memory := SAFE_MEMORY_TIME if _safe_phase_active else _cur_memory
		if _lost_timer >= memory:
			_give_up()
			return

	# Move toward the last position we saw the player.
	var diff := _last_seen - global_position
	diff.y = 0.0
	if diff.length() < LASTSEEN_TOL:
		# Arrived where we last saw them and still can't see them → give up.
		if not _has_line_of_sight(false, CHASE_LOSE_RANGE):
			_give_up()
		else:
			velocity.x = 0.0
			velocity.z = 0.0
		return

	var dir := diff.normalized()
	velocity.x = dir.x * _cur_chase
	velocity.z = dir.z * _cur_chase
	_face(dir)


func _give_up() -> void:
	_state = State.PATROL
	_has_target = false
	_lost_timer = 0.0
	velocity.x = 0.0
	velocity.z = 0.0
	_idle_player.pitch_scale = 1.0


func _face(dir: Vector3) -> void:
	var look_target := global_position + Vector3(dir.x, 0.0, dir.z)
	if not look_target.is_equal_approx(global_position):
		look_at(look_target, Vector3.UP)


# ── Detection ──────────────────────────────────────────────────────────────────

func _has_line_of_sight(use_cone: bool, max_range: float) -> bool:
	if not is_instance_valid(_player):
		return false

	# A player inside a hide spot cannot be seen — sight-based acquisition only.
	# (Hearing still applies elsewhere, but a hidden player is locked still and
	# therefore silent, so hiding reliably defeats this monster.)
	if _player.has_method("is_hidden") and _player.is_hidden():
		return false

	var to_player := _player.global_position - global_position
	var flat := Vector3(to_player.x, 0.0, to_player.z)
	var dist := flat.length()
	if dist > max_range:
		return false
	if dist < 0.05:
		return true

	if use_cone:
		var forward := Vector3(-global_transform.basis.z.x, 0.0, -global_transform.basis.z.z).normalized()
		var angle := rad_to_deg(acos(clampf(forward.dot(flat.normalized()), -1.0, 1.0)))
		if angle > SIGHT_ANGLE:
			return false

	# Raycast eye → player chest. Corn walls / barn / props block this.
	var eye_pos    := global_position + Vector3(0.0, 1.4, 0.0)
	var player_pos := _player.global_position + Vector3(0.0, 0.9, 0.0)
	var query      := PhysicsRayQueryParameters3D.create(eye_pos, player_pos)
	query.exclude  = [self]
	var hit        := get_world_3d().direct_space_state.intersect_ray(query)
	return hit and hit.collider == _player


func _hears_player() -> bool:
	# The player emits a noise radius based on gait (sprint loud, crouch quiet).
	# Hearing pierces corn walls, so sprinting is risky even out of sight.
	if not is_instance_valid(_player) or not _player.has_method("get_noise_radius"):
		return false
	var radius: float = _player.call("get_noise_radius")
	if radius <= 0.0:
		return false   # silent (standing/crouch-still) — unheard regardless of tier
	return global_position.distance_to(_player.global_position) <= radius + _cur_hear


func _hears_for_phase() -> bool:
	# Routes to the appropriate hearing check for the current phase.
	if not _safe_phase_active:
		return _hears_player()
	# Safe phase: only detect a sprinting player who is very close (deliberate provocation).
	if not is_instance_valid(_player) or not _player.has_method("get_noise_radius"):
		return false
	var radius: float = _player.call("get_noise_radius")
	return radius >= SAFE_SPRINT_RADIUS and \
		global_position.distance_to(_player.global_position) <= SAFE_HEAR_DIST


func _update_footstep_audio(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	if speed < 0.4 or not is_on_floor():
		return
	_step_timer -= delta
	if _step_timer <= 0.0:
		_step_timer = STEP_CHASE if _state == State.CHASE else STEP_PATROL
		_step_player.pitch_scale = randf_range(0.9, 1.05)
		_step_player.play()


func _check_kill() -> void:
	if not is_instance_valid(_player):
		return
	if global_position.distance_to(_player.global_position) < KILL_RANGE:
		_kill()


# ── Death ──────────────────────────────────────────────────────────────────────

func _kill() -> void:
	_done    = true
	velocity = Vector3.ZERO

	var secured := 0
	if _ec:
		if _ec.has_method("lose_carried"):
			_ec.lose_carried()           # carried (un-deposited) loot is lost
		if _ec.has_method("get_secured"):
			secured = _ec.get_secured()  # secured loot is kept even on a wipe

	_player.velocity = Vector3.ZERO
	_player.set_physics_process(false)
	_player.set_process(false)   # stops battery drain/flicker behind the death screen
	_player.set_process_unhandled_input(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	_show_death_screen(secured)


func _show_death_screen(secured: int) -> void:
	# Parent the overlay to the monster (which lives in the current scene) so
	# reload_current_scene() frees it. Adding it to the window root instead would
	# leave the "YOU DIED" screen on top after restarting.
	var layer := CanvasLayer.new()
	add_child(layer)

	var bg := ColorRect.new()
	bg.color         = Color(0.12, 0.0, 0.0, 0.85)
	bg.anchor_left   = 0.0
	bg.anchor_top    = 0.0
	bg.anchor_right  = 1.0
	bg.anchor_bottom = 1.0
	layer.add_child(bg)

	var title := Label.new()
	title.text = "YOU DIED"
	title.add_theme_font_size_override("font_size", 72)
	title.add_theme_color_override("font_color", Color(0.9, 0.05, 0.05, 1.0))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.anchor_left   = 0.0
	title.anchor_right  = 1.0
	title.anchor_top    = 0.5
	title.anchor_bottom = 0.5
	title.offset_top    = -90.0
	title.offset_bottom = -20.0
	layer.add_child(title)

	var haul := Label.new()
	haul.text = "Secured Loot (banked):  $%d" % secured
	haul.add_theme_font_size_override("font_size", 28)
	haul.add_theme_color_override("font_color", Color(0.85, 0.95, 0.85, 1.0))
	haul.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	haul.anchor_left   = 0.0
	haul.anchor_right  = 1.0
	haul.anchor_top    = 0.5
	haul.anchor_bottom = 0.5
	haul.offset_top    = -5.0
	haul.offset_bottom = 35.0
	layer.add_child(haul)

	var hint := Label.new()
	hint.text = "Press R to Restart"
	hint.add_theme_font_size_override("font_size", 28)
	hint.add_theme_color_override("font_color", Color(0.75, 0.75, 0.75, 1.0))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.anchor_left   = 0.0
	hint.anchor_right  = 1.0
	hint.anchor_top    = 0.5
	hint.anchor_bottom = 0.5
	hint.offset_top    = 55.0
	hint.offset_bottom = 95.0
	layer.add_child(hint)
