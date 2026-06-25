extends CharacterBody3D
## Player controller (TDD section 3, Roadmap M1)
##
## Covers: first-person movement, sprinting, crouching, jumping, stamina
## drain/regen, physics object pickup and throwing.
##
## Node layout expected in player.tscn:
##   CharacterBody3D  (this script)
##   └── StandingCollider   : CollisionShape3D
##   └── CrouchingCollider  : CollisionShape3D
##   └── Head               : Node3D
##       └── Camera3D
##           └── Flashlight  : SpotLight3D
##           └── PickupPoint : Marker3D   ← held objects attach here
##           └── InteractRay : RayCast3D
##   └── StaminaComponent   : Node  (stamina.gd)

# ── Movement constants ────────────────────────────────────────────────────────
const WALK_SPEED       := 4.5   # m/s
const SPRINT_SPEED     := 8.0   # m/s
const CROUCH_SPEED     := 2.5   # m/s
const JUMP_VELOCITY    := 5.0   # m/s  → ~0.6 m apex height at GRAVITY 20
const JUMP_STAMINA     := 10.0  # flat stamina cost per jump
const ACCELERATION     := 14.0  # ground snap speed
const DECELERATION     := 20.0  # stopping friction
const GRAVITY          := 20.0  # m/s²

# ── Mouse look ────────────────────────────────────────────────────────────────
const MOUSE_SENSITIVITY := 0.002  # radians per pixel
const PITCH_MIN         := -89.0  # degrees
const PITCH_MAX         :=  89.0  # degrees

# ── Crouching ─────────────────────────────────────────────────────────────────
const STAND_HEIGHT   := 1.8   # full capsule height
const CROUCH_HEIGHT  := 1.0   # crouched capsule height
const HEAD_STAND_Y   := 0.7   # Head node local Y while standing
const HEAD_CROUCH_Y  := 0.1   # Head node local Y while crouching
const CROUCH_LERP    := 12.0  # smoothing speed

# ── Pickup / throw ────────────────────────────────────────────────────────────
const PICKUP_REACH       := 2.8   # m — how far the ray reaches for pickup
const HOLD_DISTANCE      := 1.6   # m in front of camera
const PICKUP_SPRING      := 20.0  # how fast held object follows PickupPoint
const THROW_FORCE        := 14.0  # m/s
const MAX_CARRY_MASS     := 20.0  # kg — objects heavier than this can't be picked up

# ── Reactive props ────────────────────────────────────────────────────────────
const PUSH_IMPULSE        := 0.6   # how hard walking into a loose prop nudges it

# ── Noise (how far the monster can hear this player) ──────────────────────────
const NOISE_CROUCH        := 2.0   # m — sneaking is nearly silent
const NOISE_WALK          := 6.0   # m — walking only alerts the monster up close
const NOISE_SPRINT        := 12.0  # m — sprinting is loud and dangerous

# ── Flashlight battery ────────────────────────────────────────────────────────
const BATTERY_MAX         := 100.0  # full charge
const BATTERY_DRAIN       := 1.6    # %/s while ON → ~62s of continuous light
const BATTERY_LOW         := 25.0   # below this: dim + flicker
const BATTERY_DEAD        := 0.0    # forced off at/below this
const FLASH_ENERGY_FULL   := 3.8    # matches Flashlight.light_energy in player.tscn
const FLASH_ENERGY_DIM    := 1.2    # energy floor when nearly dead

# ── Node references ───────────────────────────────────────────────────────────
@onready var standing_collider  : CollisionShape3D = $StandingCollider
@onready var crouching_collider : CollisionShape3D = $CrouchingCollider
@onready var head               : Node3D           = $Head
@onready var camera             : Camera3D         = $Head/Camera3D
@onready var pickup_point       : Marker3D         = $Head/Camera3D/PickupPoint
@onready var interact_ray       : RayCast3D        = $Head/Camera3D/InteractRay
@onready var flashlight         : SpotLight3D      = $Head/Camera3D/Flashlight
@onready var stamina            : Node             = $StaminaComponent

# ── Runtime state ─────────────────────────────────────────────────────────────
var _is_crouching   : bool        = false
var _head_target_y  : float       = HEAD_STAND_Y
var _held_object    : RigidBody3D = null

var _battery        : float       = BATTERY_MAX
var _flash_on       : bool        = false   # logical desired state (separate from .visible)
var _flicker_timer  : float       = 0.0

# While hidden (inside a hide spot) the player is locked in place: no movement,
# jumping, crouching, or pickup. Mouse-look and the flashlight stay active so you
# can peek and manage light. See core/hiding/hide_spot.gd.
var _hidden         : bool        = false


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	add_to_group("player")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_handle_mouse_look(event.relative)

	if event.is_action_pressed("ui_cancel"):
		# Let Escape toggle cursor for debug; swap out for a proper pause menu later.
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		else:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

	if event.is_action_pressed("player_interact"):
		_handle_interact()

	if event.is_action_pressed("player_throw") and _held_object:
		_throw_object()

	if event.is_action_pressed("player_flashlight"):
		if _flash_on:
			_set_flashlight(false)
		elif _battery > BATTERY_DEAD:
			_set_flashlight(true)
		# At 0 battery the toggle does nothing until recharged.


func _physics_process(delta: float) -> void:
	_apply_gravity(delta)
	_handle_jump()
	_handle_crouch(delta)
	_handle_movement(delta)
	_update_held_object()
	move_and_slide()
	_push_rigidbodies()


# ── Flashlight battery ────────────────────────────────────────────────────────
func _process(delta: float) -> void:
	if _flash_on:
		_battery = maxf(_battery - BATTERY_DRAIN * delta, 0.0)
		if _battery <= BATTERY_DEAD:
			_set_flashlight(false)   # battery died — force off
		else:
			_update_flashlight_visual(delta)
	_push_battery_to_hud()


func _set_flashlight(on: bool) -> void:
	_flash_on = on
	flashlight.visible = on
	if on:
		flashlight.light_energy = FLASH_ENERGY_FULL
		_flicker_timer = 0.0


func _update_flashlight_visual(delta: float) -> void:
	# Above the low threshold: steady full-strength light.
	if _battery > BATTERY_LOW:
		flashlight.light_energy = FLASH_ENERGY_FULL
		flashlight.visible = true
		return
	# Low battery: dim toward the floor and flicker harder as it empties.
	var t := _battery / BATTERY_LOW            # 1.0 at threshold → 0.0 at dead
	var base_energy := lerpf(FLASH_ENERGY_DIM, FLASH_ENERGY_FULL, t)
	_flicker_timer -= delta
	if _flicker_timer <= 0.0:
		_flicker_timer = randf_range(0.04, 0.12 + t * 0.25)
		if randf() < (0.25 * (1.0 - t)):
			flashlight.visible = false
		else:
			flashlight.visible = true
			flashlight.light_energy = base_energy * randf_range(0.55, 1.0)


func add_battery(amount: float) -> void:
	_battery = clampf(_battery + amount, 0.0, BATTERY_MAX)


func get_battery() -> float:
	return _battery


func _push_battery_to_hud() -> void:
	var hud := get_tree().get_first_node_in_group("game_hud")
	if hud and hud.has_method("set_battery"):
		hud.set_battery(_battery, BATTERY_MAX, _flash_on)


# ── Mouse look ────────────────────────────────────────────────────────────────
func _handle_mouse_look(relative: Vector2) -> void:
	rotate_y(-relative.x * MOUSE_SENSITIVITY)
	head.rotate_x(-relative.y * MOUSE_SENSITIVITY)
	head.rotation_degrees.x = clampf(head.rotation_degrees.x, PITCH_MIN, PITCH_MAX)


# ── Gravity ───────────────────────────────────────────────────────────────────
func _apply_gravity(delta: float) -> void:
	if is_on_floor():
		# Prevent tiny negative Y from accumulating while standing; preserve upward
		# velocity so a jump applied this same frame isn't cancelled.
		velocity.y = maxf(velocity.y, 0.0)
	else:
		velocity.y -= GRAVITY * delta


# ── Jump ──────────────────────────────────────────────────────────────────────
func _handle_jump() -> void:
	if _hidden:
		return
	if Input.is_action_just_pressed("player_jump") and is_on_floor() and not _is_crouching:
		if stamina.has_stamina():
			velocity.y = JUMP_VELOCITY
			stamina.consume_flat(JUMP_STAMINA)


# ── Movement ──────────────────────────────────────────────────────────────────
func _handle_movement(delta: float) -> void:
	if _hidden:
		# Locked in place while hiding; bleed off any residual horizontal motion.
		velocity.x = move_toward(velocity.x, 0.0, DECELERATION * delta)
		velocity.z = move_toward(velocity.z, 0.0, DECELERATION * delta)
		return

	var wish_dir := _get_wish_direction()

	var wants_sprint: bool = Input.is_action_pressed("player_sprint") and not _is_crouching and stamina.has_stamina()

	var target_speed: float = WALK_SPEED

	if _is_crouching:
		target_speed = CROUCH_SPEED
	elif wants_sprint:
		target_speed = SPRINT_SPEED
	else:
		target_speed = WALK_SPEED

	if wants_sprint and wish_dir != Vector3.ZERO:
		stamina.consume(delta)
	else:
		stamina.regenerate(delta)

	var target_velocity := wish_dir * target_speed
	var accel := ACCELERATION if wish_dir != Vector3.ZERO else DECELERATION

	velocity.x = move_toward(velocity.x, target_velocity.x, accel * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, accel * delta)


func _push_rigidbodies() -> void:
	# After moving, nudge any loose RigidBody we slid against so crates slide,
	# barrels roll, buckets tip and chairs fall when bumped. Held/frozen objects
	# (collision_layer 0) never appear in slide collisions, so they're skipped.
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var collider := collision.get_collider()
		if collider is RigidBody3D and not (collider as RigidBody3D).freeze:
			var body := collider as RigidBody3D
			var push := -collision.get_normal()
			push.y = 0.0
			if push.length() > 0.01:
				var speed := clampf(velocity.length(), 0.5, SPRINT_SPEED)
				var impulse := push.normalized() * speed * PUSH_IMPULSE
				# Apply at the contact point so props tip and roll instead of
				# just sliding flat — barrels roll, chairs topple, buckets tip.
				var offset := collision.get_position() - body.global_position
				body.apply_impulse(impulse, offset)


func get_noise_radius() -> float:
	# How far the monster can hear the player right now, based on gait.
	# Standing still is silent; crouching is sneaky; sprinting is loud.
	if _hidden:
		return 0.0   # locked still inside a hide spot — gait is silent
	var speed := Vector2(velocity.x, velocity.z).length()
	if speed < 0.6:
		return 0.0
	if _is_crouching:
		return NOISE_CROUCH
	if speed > WALK_SPEED + 0.5:
		return NOISE_SPRINT
	return NOISE_WALK


func _get_wish_direction() -> Vector3:
	var input := Input.get_vector(
		"player_move_left", "player_move_right",
		"player_move_forward", "player_move_back"
	)
	# Project onto the horizontal plane — camera pitch must not affect movement.
	var forward := -transform.basis.z
	var right   :=  transform.basis.x
	forward.y = 0.0
	right.y   = 0.0
	return (forward * -input.y + right * input.x).normalized()


# ── Crouching ─────────────────────────────────────────────────────────────────
func _handle_crouch(delta: float) -> void:
	if _hidden:
		return
	var wants_crouch := Input.is_action_pressed("player_crouch")

	if wants_crouch and not _is_crouching:
		_start_crouch()
	elif not wants_crouch and _is_crouching:
		if _can_stand_up():
			_end_crouch()

	# Smooth the head and collider height together.
	head.position.y = lerp(head.position.y, _head_target_y, CROUCH_LERP * delta)


func _start_crouch() -> void:
	_is_crouching = true
	standing_collider.disabled  = true
	crouching_collider.disabled = false
	_head_target_y = HEAD_CROUCH_Y


func _end_crouch() -> void:
	_is_crouching = false
	standing_collider.disabled  = false
	crouching_collider.disabled = true
	_head_target_y = HEAD_STAND_Y


func _can_stand_up() -> bool:
	# Test whether the standing capsule fits above the crouched player. The test
	# shape is nudged up slightly so its base clears the floor the player is
	# standing on (otherwise the floor reads as an obstruction and you can never
	# stand back up); it still covers the head's standing space to catch a real
	# low ceiling. Exclude the player's own body by RID.
	var space  := get_world_3d().direct_space_state
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape      = standing_collider.shape
	var xform := standing_collider.global_transform
	xform.origin += Vector3.UP * 0.1
	params.transform  = xform
	params.exclude    = [self.get_rid()]
	params.margin     = 0.0
	var result := space.intersect_shape(params, 1)
	return result.is_empty()


# ── Pickup / throw ────────────────────────────────────────────────────────────
func _handle_interact() -> void:
	# While hidden, interact is owned by the hide spot (it handles leaving), so the
	# player must not pick up or drop anything through the locker walls.
	if _hidden:
		return

	if _held_object:
		_drop_object()
		return

	if not interact_ray.is_colliding():
		return

	var collider := interact_ray.get_collider()
	if collider is RigidBody3D:
		var body := collider as RigidBody3D
		if body.mass <= MAX_CARRY_MASS:
			_pickup_object(body)


func _pickup_object(body: RigidBody3D) -> void:
	_held_object = body
	_held_object.freeze = true  # hand-control position ourselves
	_held_object.collision_layer = 0
	_held_object.collision_mask  = 0


func _drop_object() -> void:
	if not _held_object:
		return
	_held_object.freeze = false
	_held_object.collision_layer = 1
	_held_object.collision_mask  = 1
	_held_object.linear_velocity  = velocity  # inherit player momentum
	_held_object = null


func _throw_object() -> void:
	if not _held_object:
		return
	var throw_target := _held_object
	# Unfreeze before applying force so the physics engine accepts it.
	throw_target.freeze = false
	throw_target.collision_layer = 1
	throw_target.collision_mask  = 1
	throw_target.linear_velocity = -camera.global_transform.basis.z * THROW_FORCE
	_held_object = null


func _update_held_object() -> void:
	if not _held_object:
		return
	# Move the held object smoothly toward the pickup point each frame.
	var target_pos := pickup_point.global_position
	var current_pos := _held_object.global_position
	_held_object.global_position = lerp(current_pos, target_pos, PICKUP_SPRING * get_physics_process_delta_time())


# ── Hiding (driven by core/hiding/hide_spot.gd) ───────────────────────────────
func set_hidden(h: bool) -> void:
	_hidden = h
	if h:
		velocity.x = 0.0
		velocity.z = 0.0


func is_hidden() -> bool:
	return _hidden
