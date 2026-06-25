extends CharacterBody3D
## The Listener — second monster archetype (blind, sound-driven).
##
## Design role: teaches NOISE DISCIPLINE. The Listener cannot see at all — it
## has no eyes and never uses line of sight. It navigates entirely by sound:
##   - A player who MOVES (walks/sprints) emits a noise radius it homes in on.
##   - A player who stands STILL (or hides and stays still) is silent and safe.
##   - Loud events (cursed-item screams, deposits) pull it across the map.
##
## Because it is blind, HIDING in a locker does not fool it — only silence does.
## This is deliberate: a player hiding from the sight-based Stalker is forced to
## stay still, which also keeps them silent; but a cursed item that cries while
## you hide will still bring the Listener to your door.
##
## Like the Stalker it is ALWAYS slower than a sprinting player (8.0), so the
## correct counter is to stop making noise — go still — not to outrun it.
##
## Self-contained: builds its own body, collision, and audio in _ready().
## Set `waypoints` and `safe_phase_duration` per level.

enum State { PATROL, HUNT }

const GRAVITY        := 20.0
const KILL_RANGE     := 1.0
const WAYPOINT_TOL   := 0.6
const HEARD_TOL      := 0.9   # distance to count a heard position as reached

# Tier scaling (0 dormant … 3 frenzy), read from the EscapeChain like the Stalker.
# HEAR_BONUS is extra metres added to the player's own noise radius — this is the
# Listener's whole sensory range, so it is generous.
const TIER_PATROL    := [1.3, 1.5, 1.7, 1.9]
const TIER_HUNT      := [3.6, 4.0, 4.4, 5.4]   # always < player sprint (8.0)
const TIER_HEAR      := [2.5, 3.5, 4.5, 6.5]   # metres over the player's noise radius
const TIER_MEMORY    := [2.2, 2.6, 3.0, 4.0]   # grace after losing the sound

# Safe opening phase — dormant, nearly deaf, until woken by the timer or by
# repeated loud events.
const SAFE_HEAR_BONUS := 0.5
const SAFE_NOISE_LIMIT := 2

@export var waypoints: PackedVector3Array = PackedVector3Array()
@export var safe_phase_duration: float = 25.0

var _state      : State           = State.PATROL
var _wp_idx     : int             = 0
var _player     : CharacterBody3D = null
var _ec         : Node            = null
var _done       : bool            = false

var _last_heard : Vector3 = Vector3.ZERO
var _has_target : bool    = false
var _lost_timer : float   = 0.0

var _tier        : int   = 0
var _cur_patrol  : float = 1.3
var _cur_hunt    : float = 3.6
var _cur_hear    : float = 2.5
var _cur_memory  : float = 2.2

var _safe_active : bool  = true
var _safe_timer  : float = 0.0
var _safe_noise  : int   = 0

# ── Audio ─────────────────────────────────────────────────────────────────────
var SND_BREATH := preload("res://assets/audio/breathing.wav")
const SND_STEP   := preload("res://assets/audio/monster_step.wav")
const STEP_PATROL := 0.7
const STEP_HUNT   := 0.38
var _breath_player : AudioStreamPlayer3D
var _step_player   : AudioStreamPlayer3D
var _step_timer    : float = 0.0

# Glow refs for frenzy/state feedback (it has no eyes, so the "ear dishes" pulse).
var _ear_mats : Array[StandardMaterial3D] = []
var _pulse_t  : float = 0.0


func _ready() -> void:
	add_to_group("monster")
	_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
	_ec = get_tree().get_first_node_in_group("escape_chain")
	_build_body()
	_build_audio()
	_apply_tier(0)


func _apply_tier(t: int) -> void:
	_tier = clampi(t, 0, 3)
	_cur_patrol = TIER_PATROL[_tier]
	_cur_hunt   = TIER_HUNT[_tier]
	_cur_hear   = TIER_HEAR[_tier]
	_cur_memory = TIER_MEMORY[_tier]


# ── EscapeChain-compatible API (mirrors chaser.gd so the manager can drive it) ──
func set_awareness(t: int) -> void:
	if t > 0 and _safe_active:
		_wake("station")
	_apply_tier(t)


func enter_frenzy() -> void:
	_wake("frenzy")
	_apply_tier(3)
	if is_instance_valid(_player):
		_last_heard = _player.global_position
		_has_target = true
		_lost_timer = 0.0
		_state = State.HUNT


# Called by the manager when ANY loud event happens (item scream, deposit).
func hear_noise(world_pos: Vector3) -> void:
	if _done:
		return
	if _safe_active:
		_safe_noise += 1
		_last_heard = world_pos
		if _safe_noise >= SAFE_NOISE_LIMIT:
			_wake("repeated_noise")
		return
	_last_heard = world_pos
	_has_target = true
	_lost_timer = 0.0
	if _state == State.PATROL:
		_state = State.HUNT


func _wake(_reason: String = "") -> void:
	if not _safe_active:
		return
	_safe_active = false
	if _breath_player:
		_breath_player.pitch_scale = 1.4
		var tw := create_tween()
		tw.tween_property(_breath_player, "pitch_scale", 1.0, 2.0)


func _physics_process(delta: float) -> void:
	if _done:
		return

	if _ec == null:
		_ec = get_tree().get_first_node_in_group("escape_chain")
	if _ec and _ec.has_method("get_awareness"):
		var t: int = _ec.get_awareness()
		if t != _tier:
			_apply_tier(t)

	if _safe_active:
		_safe_timer += delta
		if _safe_timer >= safe_phase_duration:
			_wake("timer")

	_apply_gravity(delta)

	match _state:
		State.PATROL:
			_do_patrol()
			if _hears_player():
				_enter_hunt()
		State.HUNT:
			_update_hunt(delta)

	move_and_slide()
	_check_kill()
	_update_step_audio(delta)
	_update_pulse(delta)


func _apply_gravity(delta: float) -> void:
	if is_on_floor():
		velocity.y = maxf(velocity.y, 0.0)
	else:
		velocity.y -= GRAVITY * delta


# ── Hearing (the only sense) ──────────────────────────────────────────────────
func _hears_player() -> bool:
	if _safe_active:
		return false
	if not is_instance_valid(_player) or not _player.has_method("get_noise_radius"):
		return false
	var radius: float = _player.call("get_noise_radius")
	if radius <= 0.0:
		return false   # the player is silent (still/hidden) — invisible to a blind hunter
	return global_position.distance_to(_player.global_position) <= radius + _cur_hear


# ── Patrol ────────────────────────────────────────────────────────────────────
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


# ── Hunt ──────────────────────────────────────────────────────────────────────
func _enter_hunt() -> void:
	_state = State.HUNT
	_last_heard = _player.global_position
	_has_target = true
	_lost_timer = 0.0


func _update_hunt(delta: float) -> void:
	# Refresh the target if we can still hear the player; else tick the give-up timer.
	if _hears_player():
		_last_heard = _player.global_position
		_has_target = true
		_lost_timer = 0.0
	else:
		_lost_timer += delta
		if _lost_timer >= _cur_memory:
			_give_up()
			return

	var diff := _last_heard - global_position
	diff.y = 0.0
	if diff.length() < HEARD_TOL:
		# Reached the last sound and hear nothing new → give up.
		if not _hears_player():
			_give_up()
		else:
			velocity.x = 0.0
			velocity.z = 0.0
		return

	var dir := diff.normalized()
	velocity.x = dir.x * _cur_hunt
	velocity.z = dir.z * _cur_hunt
	_face(dir)


func _give_up() -> void:
	_state = State.PATROL
	_has_target = false
	_lost_timer = 0.0
	velocity.x = 0.0
	velocity.z = 0.0


func _face(dir: Vector3) -> void:
	var look_target := global_position + Vector3(dir.x, 0.0, dir.z)
	if not look_target.is_equal_approx(global_position):
		look_at(look_target, Vector3.UP)


func _check_kill() -> void:
	if not is_instance_valid(_player):
		return
	if _player.has_method("is_hidden") and _player.is_hidden():
		# Being inside a hide spot only saves you from the Listener if it has not
		# already homed onto your exact position — at contact range it still kills.
		if global_position.distance_to(_player.global_position) > KILL_RANGE:
			return
	if global_position.distance_to(_player.global_position) < KILL_RANGE:
		_kill()


# ── Audio & feedback ──────────────────────────────────────────────────────────
func _build_audio() -> void:
	SND_BREATH.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_breath_player = AudioStreamPlayer3D.new()
	_breath_player.stream = SND_BREATH
	_breath_player.volume_db = -3.0
	_breath_player.unit_size = 8.0
	_breath_player.max_distance = 28.0
	_breath_player.position.y = 1.4
	add_child(_breath_player)
	_breath_player.play()

	_step_player = AudioStreamPlayer3D.new()
	_step_player.stream = SND_STEP
	_step_player.volume_db = -3.0
	_step_player.unit_size = 6.0
	_step_player.max_distance = 20.0
	_step_player.pitch_scale = 0.8   # heavier, slower-sounding than the Stalker
	add_child(_step_player)


func _update_step_audio(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	if speed < 0.4 or not is_on_floor():
		return
	_step_timer -= delta
	if _step_timer <= 0.0:
		_step_timer = STEP_HUNT if _state == State.HUNT else STEP_PATROL
		_step_player.pitch_scale = randf_range(0.72, 0.86)
		_step_player.play()


func _update_pulse(delta: float) -> void:
	# The ear dishes glow brighter while actively hunting and pulse faster at
	# higher tiers — a wordless tell that it has heard something.
	_pulse_t += delta * (2.0 + float(_tier) * 1.5)
	var base := 0.6 if _state == State.HUNT else 0.18
	var amp := 0.5 if _state == State.HUNT else 0.12
	var e := base + amp * (0.5 + 0.5 * sin(_pulse_t))
	for m in _ear_mats:
		m.emission_energy_multiplier = e * 4.0


# ── Visual body (pale, eyeless, big listening dishes) ─────────────────────────
func _build_body() -> void:
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.62, 0.60, 0.56)
	skin.roughness = 0.85
	skin.metallic = 0.0

	var dish_mat := StandardMaterial3D.new()
	dish_mat.albedo_color = Color(0.40, 0.20, 0.22)
	dish_mat.emission_enabled = true
	dish_mat.emission = Color(0.85, 0.25, 0.30)
	dish_mat.emission_energy_multiplier = 1.0
	_ear_mats.append(dish_mat)

	# Tall, thin, hunched torso
	var torso := MeshInstance3D.new()
	var torso_mesh := CapsuleMesh.new()
	torso_mesh.radius = 0.20
	torso_mesh.height = 1.5
	torso.mesh = torso_mesh
	torso.material_override = skin
	torso.position = Vector3(0.0, 1.25, 0.0)
	torso.rotation_degrees.x = 8.0
	add_child(torso)

	# Small smooth eyeless head
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.16
	head_mesh.height = 0.34
	head.mesh = head_mesh
	head.material_override = skin
	head.position = Vector3(0.0, 2.05, 0.05)
	add_child(head)

	# Two big listening dishes where ears would be
	for side in [-1.0, 1.0]:
		var dish := MeshInstance3D.new()
		var dish_mesh := CylinderMesh.new()
		dish_mesh.top_radius = 0.22
		dish_mesh.bottom_radius = 0.04
		dish_mesh.height = 0.10
		dish.mesh = dish_mesh
		dish.material_override = dish_mat
		dish.position = Vector3(0.22 * side, 2.06, 0.02)
		dish.rotation_degrees = Vector3(90.0, 0.0, 75.0 * side)
		add_child(dish)

	# Long thin arms
	for side in [-1.0, 1.0]:
		var arm := MeshInstance3D.new()
		var arm_mesh := CapsuleMesh.new()
		arm_mesh.radius = 0.05
		arm_mesh.height = 1.1
		arm.mesh = arm_mesh
		arm.material_override = skin
		arm.position = Vector3(0.26 * side, 1.0, 0.04)
		arm.rotation_degrees.z = 12.0 * side
		add_child(arm)

	# Legs
	for side in [-1.0, 1.0]:
		var leg := MeshInstance3D.new()
		var leg_mesh := CapsuleMesh.new()
		leg_mesh.radius = 0.06
		leg_mesh.height = 0.9
		leg.mesh = leg_mesh
		leg.material_override = skin
		leg.position = Vector3(0.10 * side, 0.45, 0.0)
		add_child(leg)

	# Faint personal light so the silhouette reads in the dark
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.9, 0.4, 0.45)
	glow.light_energy = 0.5
	glow.omni_range = 3.5
	glow.shadow_enabled = false
	glow.position = Vector3(0.0, 1.6, 0.0)
	add_child(glow)

	# Collision capsule
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.32
	shape.height = 1.7
	col.shape = shape
	col.position = Vector3(0.0, 0.85, 0.0)
	add_child(col)


# ── Death (mirrors chaser.gd's behaviour for a consistent restart flow) ───────
func _unhandled_input(event: InputEvent) -> void:
	if _done and event.is_action_pressed("player_restart"):
		get_tree().reload_current_scene()


func _kill() -> void:
	_done = true
	velocity = Vector3.ZERO

	var secured := 0
	if _ec:
		if _ec.has_method("lose_carried"):
			_ec.lose_carried()
		if _ec.has_method("get_secured"):
			secured = _ec.get_secured()

	if is_instance_valid(_player):
		_player.velocity = Vector3.ZERO
		_player.set_physics_process(false)
		_player.set_process(false)
		_player.set_process_unhandled_input(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	_show_death_screen(secured)


func _show_death_screen(secured: int) -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.0, 0.0, 0.85)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)

	var title := Label.new()
	title.text = "THE LISTENER FOUND YOU"
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_color_override("font_color", Color(0.9, 0.05, 0.05))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.offset_top = -90.0
	title.offset_bottom = -20.0
	layer.add_child(title)

	var haul := Label.new()
	haul.text = "Secured Loot (banked):  $%d" % secured
	haul.add_theme_font_size_override("font_size", 28)
	haul.add_theme_color_override("font_color", Color(0.85, 0.95, 0.85))
	haul.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	haul.set_anchors_preset(Control.PRESET_FULL_RECT)
	haul.offset_top = -5.0
	haul.offset_bottom = 35.0
	layer.add_child(haul)

	var hint := Label.new()
	hint.text = "Press R to Restart"
	hint.add_theme_font_size_override("font_size", 28)
	hint.add_theme_color_override("font_color", Color(0.75, 0.75, 0.75))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.set_anchors_preset(Control.PRESET_FULL_RECT)
	hint.offset_top = 55.0
	hint.offset_bottom = 95.0
	layer.add_child(hint)
