extends Node
## Mini-game coordinator for the Cursed Loot vertical slice.
##
## Responsibilities:
##   - Adds itself to "escape_chain" (so chaser.gd's _ec lookup works) and
##     "mini_game_manager" (so items can find it).
##   - Provides the EscapeChain API subset that chaser.gd calls each frame:
##       get_awareness(), lose_carried(), get_secured()
##   - Procedurally builds all level geometry, lighting, props, items,
##     deposit machine, and exit door at _ready().
##   - Manages run state: total deposited, required value, final phase.
##
## Level layout (overhead, +Z = south, +X = east):
##   [START]──CorrN──[JUNCTION]──CorrW──[MUSIC ROOM]
##                       │               (music box)
##                      CorrS──CorrE──[MONSTER ROOM]
##                       │               (heavy safe)
##                   [DEPOSIT]──CorrEx──[EXIT ROOM]
##                  (machine)           (exit door)

const DepositMachineScript := preload("res://core/cursed_loot/deposit_machine.gd")
const ExitDoorScript       := preload("res://core/cursed_loot/exit_door.gd")
const MusicBoxScript       := preload("res://core/cursed_loot/music_box.gd")
const GoldenIdolScript     := preload("res://core/cursed_loot/golden_idol.gd")
const CryingDollScript     := preload("res://core/cursed_loot/crying_doll.gd")
const HeavySafeScript      := preload("res://core/cursed_loot/heavy_safe.gd")
const HideSpotScript       := preload("res://core/hiding/hide_spot.gd")

const _BoxLargeScene  := preload("uid://bj1mdmnmf7vwg")  # box-large.glb
const _BoxSmallScene  := preload("uid://ddxx54alwmdya")  # box-small.glb
const _PipeLargeScene := preload("uid://dikb8a2d8s4pv")  # pipe-large.glb

const ROOM_H  := 3.2    # ceiling height
const WALL_T  := 0.28   # wall thickness
const FLOOR_T := 0.22   # floor/ceiling slab thickness

# Room definitions:  [cx, cz, width_x, depth_z, n_gap, s_gap, w_gap, e_gap]
# Gaps are the width of the opening in each wall face (0 = solid wall).
# N/S gap is centred on X=cx; E/W gap is centred on Z=cz.
const ROOM_DEFS := [
	[  0.0,   0.0,  8.0,  8.0,  0.0,  3.0,  0.0,  0.0],  # start
	[  0.0,   8.0,  3.0,  8.0,  3.0,  3.0,  0.0,  0.0],  # corr_n
	[  0.0,  15.0, 16.0,  6.0,  3.0,  3.0,  3.0,  3.0],  # junction
	[-11.0,  15.0,  6.0,  3.0,  0.0,  0.0,  3.0,  3.0],  # corr_w
	[-18.0,  15.0,  8.0,  8.0,  0.0,  0.0,  0.0,  3.0],  # music_room  (E open)
	[ 11.0,  15.0,  6.0,  3.0,  0.0,  0.0,  3.0,  3.0],  # corr_e
	[ 18.0,  15.0,  8.0,  8.0,  0.0,  0.0,  3.0,  0.0],  # monster_room (W open)
	[  0.0,  21.0,  3.0,  6.0,  3.0,  3.0,  0.0,  0.0],  # corr_s
	[  0.0,  29.0, 12.0, 10.0,  3.0,  3.0,  0.0,  0.0],  # deposit_room
	[  0.0,  37.0,  3.0,  6.0,  3.0,  3.0,  0.0,  0.0],  # corr_exit
	[  0.0,  44.0,  8.0,  8.0,  3.0,  0.0,  0.0,  0.0],  # exit_room   (N open)
]

# ── Game state ────────────────────────────────────────────────────────────────
var total_deposited: int = 0
var required_value:  int = 2000
var final_phase:     bool = false

# Awareness tier exposed for chaser.gd's _ec.get_awareness() poll
var _awareness: int = 0

# Carried item info (updated by item scripts for HUD)
var _carried_item_name: String = ""
var _carried_warning:   String = ""

# Runtime references
var _room_lights: Array = []   # OmniLight3D refs for final-phase dimming

signal state_changed


# ── Materials (shared across geometry) ───────────────────────────────────────
var _mat_floor:    StandardMaterial3D
var _mat_wall:     StandardMaterial3D
var _mat_wall_dk:  StandardMaterial3D   # darker, for monster/exit areas
var _mat_ceiling:  StandardMaterial3D
var _mat_wood:     StandardMaterial3D
var _mat_metal:    StandardMaterial3D
var _mat_rust:     StandardMaterial3D


# ══════════════════════════════════════════════════════════════════════════════
func _ready() -> void:
	add_to_group("escape_chain")
	add_to_group("mini_game_manager")

	_setup_materials()
	_build_all_rooms()
	_add_all_lights()
	_add_props()
	_add_pipe_dressing()
	_spawn_items()
	_spawn_deposit_machine()
	_spawn_exit_door()
	_spawn_hide_spots()


# ── EscapeChain interface (chaser.gd polls these every frame) ─────────────
func get_awareness() -> int:
	return _awareness


func lose_carried() -> void:
	# Items are physics objects — they just drop on player death.
	pass


func get_secured() -> int:
	return total_deposited


# ── Public: called by CursedItemBase and DepositMachine ──────────────────────
func emit_noise(world_pos: Vector3, _radius: float = 0.0) -> void:
	# A loud event reaches every monster in the level, not just one — this is how
	# the blind Listener gets pulled toward cursed-item screams and deposits.
	for m in get_tree().get_nodes_in_group("monster"):
		if is_instance_valid(m) and m.has_method("hear_noise"):
			m.hear_noise(world_pos)


func set_carried_info(item_name: String, warning: String) -> void:
	_carried_item_name = item_name
	_carried_warning   = warning


func on_item_deposited(value: int, _item_name: String) -> void:
	total_deposited += value

	var progress := float(total_deposited) / float(required_value)
	if progress >= 1.0:
		_awareness = 3
		_start_final_phase()
	elif progress >= 0.5:
		_awareness = 2
	else:
		_awareness = 1

	state_changed.emit()


# ── Final phase ───────────────────────────────────────────────────────────────
func _start_final_phase() -> void:
	if final_phase:
		return
	final_phase = true
	_awareness  = 3

	# Every monster frenzies for the "oh no, get back" extraction phase.
	for m in get_tree().get_nodes_in_group("monster"):
		if is_instance_valid(m) and m.has_method("enter_frenzy"):
			m.enter_frenzy()

	# Dim all room lights to 25 % of original — slow over 2.5 s
	for light in _room_lights:
		if is_instance_valid(light):
			var tw := create_tween()
			tw.tween_property(light, "light_energy",
				(light as OmniLight3D).light_energy * 0.25, 2.5)

	state_changed.emit()


# ══════════════════════════════════════════════════════════════════════════════
# Level building
# ══════════════════════════════════════════════════════════════════════════════

func _setup_materials() -> void:
	_mat_floor = StandardMaterial3D.new()
	_mat_floor.albedo_color   = Color(0.14, 0.12, 0.10)
	_mat_floor.roughness      = 0.72
	_mat_floor.metallic       = 0.08
	_mat_floor.metallic_specular = 0.35   # slight wet-floor gloss

	_mat_wall = StandardMaterial3D.new()
	_mat_wall.albedo_color = Color(0.22, 0.20, 0.17)
	_mat_wall.roughness    = 0.90

	_mat_wall_dk = StandardMaterial3D.new()
	_mat_wall_dk.albedo_color = Color(0.13, 0.11, 0.10)
	_mat_wall_dk.roughness    = 0.92

	_mat_ceiling = StandardMaterial3D.new()
	_mat_ceiling.albedo_color = Color(0.08, 0.07, 0.06)
	_mat_ceiling.roughness    = 1.00

	_mat_wood = StandardMaterial3D.new()
	_mat_wood.albedo_color = Color(0.38, 0.26, 0.14)
	_mat_wood.roughness    = 0.88

	_mat_metal = StandardMaterial3D.new()
	_mat_metal.albedo_color = Color(0.28, 0.28, 0.28)
	_mat_metal.roughness    = 0.50
	_mat_metal.metallic     = 0.80

	_mat_rust = StandardMaterial3D.new()
	_mat_rust.albedo_color = Color(0.42, 0.20, 0.10)
	_mat_rust.roughness    = 0.90


func _build_all_rooms() -> void:
	# Rooms 4 and 6 (music_room, monster_room) get the darker wall material.
	var dark_room_indices := [4, 6, 10]
	for i in ROOM_DEFS.size():
		var r: Array = ROOM_DEFS[i]
		var cx: float = r[0];  var cz: float = r[1]
		var w: float  = r[2];  var d: float  = r[3]
		var n_g: float = r[4]; var s_g: float = r[5]
		var w_g: float = r[6]; var e_g: float = r[7]
		var wmat := _mat_wall_dk if i in dark_room_indices else _mat_wall
		_build_room(cx, cz, w, d, n_g, s_g, w_g, e_g, wmat)


func _build_room(cx: float, cz: float, w: float, d: float,
				 n_gap: float, s_gap: float, w_gap: float, e_gap: float,
				 wall_mat: Material) -> void:
	var hy  := ROOM_H / 2.0
	var yw  := hy           # wall vertical centre
	var yf  := -FLOOR_T / 2.0
	var yc  := ROOM_H + FLOOR_T / 2.0

	# Floor and ceiling slabs
	_add_static_box(Vector3(cx, yf, cz), Vector3(w + WALL_T * 2.0, FLOOR_T, d + WALL_T * 2.0), _mat_floor)
	_add_static_box(Vector3(cx, yc, cz), Vector3(w + WALL_T * 2.0, FLOOR_T, d + WALL_T * 2.0), _mat_ceiling)

	# North wall  (Z = cz - d/2)
	_build_wall_ns(cx, cz - d * 0.5, w, yw, n_gap, wall_mat, false)
	# South wall  (Z = cz + d/2)
	_build_wall_ns(cx, cz + d * 0.5, w, yw, s_gap, wall_mat, false)
	# West wall   (X = cx - w/2)
	_build_wall_ew(cx - w * 0.5, cz, d, yw, w_gap, wall_mat)
	# East wall   (X = cx + w/2)
	_build_wall_ew(cx + w * 0.5, cz, d, yw, e_gap, wall_mat)


# N/S wall along X, centred at (wx, yw, wz); gap centred on wx.
func _build_wall_ns(wx: float, wz: float, face_w: float,
					yw: float, gap: float, mat: Material, _unused: bool) -> void:
	if gap >= face_w:
		return  # entire face is open
	if gap <= 0.0:
		_add_static_box(Vector3(wx, yw, wz), Vector3(face_w, ROOM_H, WALL_T), mat)
		return
	var seg := (face_w - gap) * 0.5
	var off := (face_w + gap) * 0.25
	_add_static_box(Vector3(wx - off, yw, wz), Vector3(seg, ROOM_H, WALL_T), mat)
	_add_static_box(Vector3(wx + off, yw, wz), Vector3(seg, ROOM_H, WALL_T), mat)


# E/W wall along Z, at X=wx, centred on cz; gap centred on cz.
func _build_wall_ew(wx: float, cz: float, face_d: float,
					yw: float, gap: float, mat: Material) -> void:
	if gap >= face_d:
		return
	if gap <= 0.0:
		_add_static_box(Vector3(wx, yw, cz), Vector3(WALL_T, ROOM_H, face_d), mat)
		return
	var seg := (face_d - gap) * 0.5
	var off := (face_d + gap) * 0.25
	_add_static_box(Vector3(wx, yw, cz - off), Vector3(WALL_T, ROOM_H, seg), mat)
	_add_static_box(Vector3(wx, yw, cz + off), Vector3(WALL_T, ROOM_H, seg), mat)


func _add_static_box(pos: Vector3, size: Vector3, mat: Material) -> void:
	var body  := StaticBody3D.new()
	var mesh  := MeshInstance3D.new()
	var bm    := BoxMesh.new()
	bm.size   = size
	mesh.mesh = bm
	mesh.material_override = mat
	var col   := CollisionShape3D.new()
	var cs    := BoxShape3D.new()
	cs.size   = size
	col.shape = cs
	body.add_child(mesh)
	body.add_child(col)
	body.position = pos
	add_child(body)


# ── Lighting ──────────────────────────────────────────────────────────────────

func _add_all_lights() -> void:
	# start room — warm lamp
	_add_room_light(Vector3(0, ROOM_H - 0.2, 0), 1.6, Color(1.0, 0.82, 0.55), 6.0)

	# corr_n — single cold point
	_add_room_light(Vector3(0, ROOM_H - 0.2, 8), 0.55, Color(0.75, 0.80, 1.0), 4.5, true)

	# junction — two overhead points
	_add_room_light(Vector3(-4, ROOM_H - 0.2, 15), 1.0, Color(0.9, 0.85, 0.75), 6.0)
	_add_room_light(Vector3( 4, ROOM_H - 0.2, 15), 1.0, Color(0.9, 0.85, 0.75), 6.0)

	# corr_w — single dim
	_add_room_light(Vector3(-11, ROOM_H - 0.2, 15), 0.40, Color(0.70, 0.75, 0.95), 4.0, true)

	# music room — eerie blue/purple
	_add_room_light(Vector3(-18, ROOM_H - 0.2, 15), 0.70, Color(0.45, 0.40, 1.0), 5.5, true)

	# corr_e — reddish (approaching danger)
	_add_room_light(Vector3(11, ROOM_H - 0.2, 15), 0.35, Color(1.0, 0.55, 0.30), 4.0, true)

	# monster room — dim red emergency
	_add_room_light(Vector3(18, ROOM_H - 0.2, 14), 0.45, Color(1.0, 0.10, 0.05), 5.0, true)
	_add_room_light(Vector3(18, ROOM_H - 0.2, 17), 0.30, Color(1.0, 0.08, 0.04), 4.0, true)

	# corr_s — dim
	_add_room_light(Vector3(0, ROOM_H - 0.2, 21), 0.38, Color(0.80, 0.78, 0.70), 3.5, true)

	# deposit room — warm cluster (main play space)
	_add_room_light(Vector3(-3, ROOM_H - 0.2, 29), 1.3, Color(1.0, 0.78, 0.50), 6.0)
	_add_room_light(Vector3( 3, ROOM_H - 0.2, 29), 1.3, Color(1.0, 0.78, 0.50), 6.0)

	# corr_exit — cold, tense
	_add_room_light(Vector3(0, ROOM_H - 0.2, 37), 0.42, Color(0.65, 0.80, 1.0), 3.5, true)

	# exit room — bright safety green
	_add_room_light(Vector3(0, ROOM_H - 0.2, 44), 1.8, Color(0.40, 1.0, 0.45), 7.0)


func _add_room_light(pos: Vector3, energy: float, color: Color,
					 range_m: float, track_for_dimming: bool = false) -> void:
	var light := OmniLight3D.new()
	light.light_color  = color
	light.light_energy = energy
	light.omni_range   = range_m
	light.shadow_enabled = false
	light.position = pos
	add_child(light)
	if track_for_dimming:
		_room_lights.append(light)


# ── Props ─────────────────────────────────────────────────────────────────────

func _add_props() -> void:
	# Start room
	_add_crate(Vector3(-2.5, 0.25, -2.5))
	_add_crate(Vector3(-2.8, 0.75, -2.5))   # stacked

	# Corridor N
	_add_barrel(Vector3(0.8, 0.3, 6.5))

	# Junction — scattered boxes
	_add_small_box(Vector3(-5.0, 0.15, 14.5))
	_add_small_box(Vector3( 5.5, 0.15, 15.5))
	_add_crate(Vector3(-6.5, 0.25, 16.0))

	# Music room
	_add_barrel(Vector3(-20.5, 0.3, 12.5))
	_add_crate(Vector3(-15.5, 0.25, 18.5))
	_add_small_box(Vector3(-16.0, 0.15, 12.2))

	# Monster room
	_add_crate(Vector3(15.5, 0.25, 12.5))
	_add_crate(Vector3(15.8, 0.75, 12.5))   # stacked
	_add_barrel(Vector3(20.5, 0.3, 17.5))

	# Deposit room — busier
	_add_crate(Vector3(-4.5, 0.25, 27.0))
	_add_crate(Vector3( 4.5, 0.25, 27.0))
	_add_barrel(Vector3(-5.0, 0.3, 31.0))
	_add_small_box(Vector3( 3.0, 0.15, 32.5))
	_add_small_box(Vector3( 3.4, 0.15, 31.8))

	# Exit corridor
	_add_small_box(Vector3(0.6, 0.15, 35.5))


func _add_crate(pos: Vector3) -> void:
	_add_prop_body(pos, Vector3(0.5, 0.5, 0.5), _mat_wood, 8.0)


func _add_barrel(pos: Vector3) -> void:
	var body := RigidBody3D.new()
	body.mass = 14.0
	var mesh := MeshInstance3D.new()
	var cyl  := CylinderMesh.new()
	cyl.top_radius    = 0.22
	cyl.bottom_radius = 0.22
	cyl.height        = 0.58
	mesh.mesh = cyl
	mesh.material_override = _mat_metal
	body.add_child(mesh)
	var col := CollisionShape3D.new()
	var cs  := CylinderShape3D.new()
	cs.radius = 0.22
	cs.height = 0.58
	col.shape = cs
	body.add_child(col)
	body.position = pos
	add_child(body)


func _add_small_box(pos: Vector3) -> void:
	_add_prop_body(pos, Vector3(0.28, 0.28, 0.28), _mat_rust, 2.0)


func _add_prop_body(pos: Vector3, size: Vector3, mat: Material, mass_kg: float) -> void:
	var body := RigidBody3D.new()
	body.mass = mass_kg
	# Visual: Kenney box mesh scaled to match the collision footprint.
	# box-large for heavy crates (>= 5 kg), box-small for lighter debris.
	var scene := _BoxLargeScene if mass_kg >= 5.0 else _BoxSmallScene
	var visual := scene.instantiate()
	visual.position = Vector3.ZERO
	visual.scale    = size  # Kenney boxes are ~1 m cubes; scale drives apparent size
	for mi: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = mat
	body.add_child(visual)
	var col := CollisionShape3D.new()
	var cs  := BoxShape3D.new()
	cs.size = size
	col.shape = cs
	body.add_child(col)
	body.position = pos
	add_child(body)


# ── Kenney environment dressing ───────────────────────────────────────────────

func _add_static_kenney(scene: PackedScene, pos: Vector3, scale_v: Vector3,
                        mat: Material, y_rot: float = 0.0) -> void:
	var n := Node3D.new()
	n.position   = pos
	n.rotation.y = y_rot
	var visual := scene.instantiate()
	visual.position = Vector3.ZERO
	visual.scale    = scale_v
	for mi: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = mat
	n.add_child(visual)
	add_child(n)


func _add_pipe_dressing() -> void:
	# Deposit room (cx=0, cz=29, w=12, d=10) — west wall at x=−6
	_add_static_kenney(_PipeLargeScene,
			Vector3(-5.6, 1.5, 27.5), Vector3(0.4, 2.8, 0.4), _mat_metal)
	_add_static_kenney(_PipeLargeScene,
			Vector3(-5.6, 1.5, 31.0), Vector3(0.4, 2.8, 0.4), _mat_rust)

	# Music room (cx=−18, cz=15, w=8, d=8) — east wall at x=−14
	_add_static_kenney(_PipeLargeScene,
			Vector3(-14.3, 1.5, 13.5), Vector3(0.4, 2.8, 0.4), _mat_rust)

	# Monster room (cx=18, cz=15, w=8, d=8) — west wall at x=14
	_add_static_kenney(_PipeLargeScene,
			Vector3(14.3, 1.5, 16.0), Vector3(0.4, 2.8, 0.4), _mat_metal)

	# Junction (cx=0, cz=15, w=16, d=6) — south wall at z=18, west side
	_add_static_kenney(_PipeLargeScene,
			Vector3(-7.5, 1.5, 17.9), Vector3(0.4, 2.8, 0.4), _mat_rust)


# ── Cursed items ──────────────────────────────────────────────────────────────

func _spawn_items() -> void:
	# Music Box — on a small table in the music room
	var mb := MusicBoxScript.new()
	mb.position = Vector3(-18.0, 0.9, 14.5)
	add_child(mb)

	# Crying Doll — mid corridor N, hard to miss
	var cd := CryingDollScript.new()
	cd.position = Vector3(0.0, 0.5, 8.5)
	add_child(cd)

	# Golden Idol — displayed on junction wall, hard to ignore
	var gi := GoldenIdolScript.new()
	gi.position = Vector3(-6.5, 1.1, 12.8)
	add_child(gi)

	# Heavy Safe — deep in monster room
	var hs := HeavySafeScript.new()
	hs.position = Vector3(20.0, 0.5, 17.5)
	add_child(hs)


# ── Deposit machine ───────────────────────────────────────────────────────────

func _spawn_deposit_machine() -> void:
	var dm := DepositMachineScript.new()
	dm.position = Vector3(0.0, 0.0, 29.0)
	add_child(dm)


# ── Exit door ─────────────────────────────────────────────────────────────────

func _spawn_exit_door() -> void:
	var door := ExitDoorScript.new()
	# Place on the south wall of the exit room (Z = 47.9, inside the room)
	door.position = Vector3(0.0, 0.0, 47.6)
	add_child(door)


# ── Hide spots ────────────────────────────────────────────────────────────────

func _spawn_hide_spots() -> void:
	# Each entry: [position, yaw_radians]. The opening faces the node's local -Z,
	# so yaw aims the alcove's mouth into the room. Spots are concentrated near the
	# loud deposit room (where the Listener patrols) and along the main routes.
	var spots := [
		[Vector3(-4.0, 0.0, 12.6), PI],          # junction, north wall → opens south
		[Vector3(5.4, 0.0, 30.5),  PI * 0.5],    # deposit room, east wall → opens west
		[Vector3(-5.4, 0.0, 32.5), -PI * 0.5],   # deposit room, west wall → opens east
		[Vector3(-20.0, 0.0, 11.7), PI],         # music room, north wall → opens south
		[Vector3(-3.3, 0.0, 44.0), -PI * 0.5],   # exit room, west wall → opens east
	]
	for s in spots:
		var spot := HideSpotScript.new()
		spot.position = s[0]
		spot.rotation.y = s[1]
		add_child(spot)
