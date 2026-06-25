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

const _BoxLargeScene      := preload("uid://bj1mdmnmf7vwg")  # box-large.glb
const _BoxSmallScene      := preload("uid://ddxx54alwmdya")  # box-small.glb
const _PipeLargeScene     := preload("uid://dikb8a2d8s4pv")  # pipe-large.glb
const _PipeLargeLongScene := preload("uid://bqalv4lwhmk14")  # pipe-large-long.glb
const _MachineScene       := preload("uid://dga6rj5gnkcva")  # machine.glb
const _MachineFortScene   := preload("uid://cdajmvrt6nf5n")  # machine-fortified.glb
const _MachineWinScene    := preload("uid://bk6046x4bi81t")  # machine-window.glb
const _ScannerHighScene   := preload("uid://cjirkx32qi56l")  # scanner-high.glb
const _WarningScene       := preload("uid://e8kkckfqlx5n")   # warning-orange.glb

const _SceneWallIndustrial := preload("res://assets/scenes/environment/custom_kit/wall_panel_industrial.tscn")
const _SceneWallDamaged    := preload("res://assets/scenes/environment/custom_kit/wall_panel_damaged.tscn")
const _SceneWallPipes      := preload("res://assets/scenes/environment/custom_kit/wall_panel_with_pipes.tscn")
const _SceneWallVent       := preload("res://assets/scenes/environment/custom_kit/wall_panel_with_vent.tscn")
const _SceneCornerTrim     := preload("res://assets/scenes/environment/custom_kit/corner_trim.tscn")
const _SceneLandmarkGreen  := preload("res://assets/scenes/environment/custom_kit/large_landmark_green_machine_wall.tscn")
const _SceneLandmarkYellow := preload("res://assets/scenes/environment/custom_kit/large_landmark_yellow_hazard_wall.tscn")
const _SceneLandmarkRed    := preload("res://assets/scenes/environment/custom_kit/large_landmark_red_danger_wall.tscn")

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
var _mat_trim:     StandardMaterial3D   # dark steel baseboard / corner trim
var _mat_hazard:   StandardMaterial3D   # faded hazard yellow paint


# ══════════════════════════════════════════════════════════════════════════════
func _ready() -> void:
	add_to_group("escape_chain")
	add_to_group("mini_game_manager")

	_setup_materials()
	_build_all_rooms()
	_add_all_lights()
	_add_props()
	_add_pipe_dressing()
	_add_ceiling_pipes()
	_add_landmarks()
	_add_light_fixtures()
	_spawn_items()
	_spawn_deposit_machine()
	_spawn_exit_door()
	_spawn_hide_spots()
	_apply_env_kit()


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
	# Floor — near-black concrete with a faint wet sheen
	_mat_floor = StandardMaterial3D.new()
	_mat_floor.albedo_color      = Color(0.09, 0.08, 0.07)
	_mat_floor.roughness         = 0.68
	_mat_floor.metallic          = 0.14
	_mat_floor.metallic_specular = 0.42

	# Walls — mid-dark concrete panel (lighter rooms)
	_mat_wall = StandardMaterial3D.new()
	_mat_wall.albedo_color = Color(0.19, 0.18, 0.16)
	_mat_wall.roughness    = 0.93

	# Darker wall — monster / music / exit rooms
	_mat_wall_dk = StandardMaterial3D.new()
	_mat_wall_dk.albedo_color = Color(0.10, 0.09, 0.08)
	_mat_wall_dk.roughness    = 0.95

	# Ceiling — near-black with faint metallic sheen
	_mat_ceiling = StandardMaterial3D.new()
	_mat_ceiling.albedo_color = Color(0.055, 0.050, 0.048)
	_mat_ceiling.roughness    = 0.90
	_mat_ceiling.metallic     = 0.30

	# Grimy old wood — dark, unsaturated
	_mat_wood = StandardMaterial3D.new()
	_mat_wood.albedo_color = Color(0.28, 0.16, 0.07)
	_mat_wood.roughness    = 0.94

	# Dark industrial metal — pipes, fixtures, machinery
	_mat_metal = StandardMaterial3D.new()
	_mat_metal.albedo_color = Color(0.20, 0.20, 0.22)
	_mat_metal.roughness    = 0.50
	_mat_metal.metallic     = 0.85

	# Deep rust — corroded iron
	_mat_rust = StandardMaterial3D.new()
	_mat_rust.albedo_color = Color(0.38, 0.15, 0.06)
	_mat_rust.roughness    = 0.93

	# Dark steel — baseboards, corner trim
	_mat_trim = StandardMaterial3D.new()
	_mat_trim.albedo_color = Color(0.13, 0.13, 0.15)
	_mat_trim.roughness    = 0.58
	_mat_trim.metallic     = 0.62

	# Faded hazard yellow — worn paint on metal
	_mat_hazard = StandardMaterial3D.new()
	_mat_hazard.albedo_color = Color(0.36, 0.30, 0.04)
	_mat_hazard.roughness    = 0.97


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


# ── Helper: kenney dressing with full rotation ────────────────────────────────

func _add_kenney_rot(scene: PackedScene, pos: Vector3, scale_v: Vector3,
                     mat: Material, rot: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation = rot
	var visual := scene.instantiate()
	visual.position = Vector3.ZERO
	visual.scale    = scale_v
	for mi: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = mat
	n.add_child(visual)
	add_child(n)


# ── Helper: decorative box mesh (no collision) ────────────────────────────────

func _add_deco_box(pos: Vector3, size: Vector3, mat: Material) -> void:
	var n    := Node3D.new()
	var mesh := MeshInstance3D.new()
	var bm   := BoxMesh.new()
	bm.size            = size
	mesh.mesh          = bm
	mesh.material_override = mat
	n.add_child(mesh)
	n.position = pos
	add_child(n)


# ── Ceiling pipe runs ─────────────────────────────────────────────────────────
# Horizontal pipe-large-long segments fill every corridor and room ceiling.
# rotation.x = PI/2  → pipe runs along world Z
# rotation.z = PI/2  → pipe runs along world X
# scale.y at that rotation controls the pipe's world-space length.
# Pipes float ~0.20 m below the ceiling underside (y = ROOM_H − 0.20 = 3.0).

func _add_ceiling_pipes() -> void:
	var yp := ROOM_H - 0.20  # 3.0

	# ── Corridor North (cx=0, cz=8, len≈8 along Z) ──────────────────────────
	_add_kenney_rot(_PipeLargeLongScene,
			Vector3( 0.55, yp, 8.0), Vector3(0.30, 4.0, 0.30), _mat_metal,
			Vector3(PI * 0.5, 0.0, 0.0))
	_add_kenney_rot(_PipeLargeLongScene,
			Vector3(-0.55, yp, 8.0), Vector3(0.26, 4.0, 0.26), _mat_rust,
			Vector3(PI * 0.5, 0.0, 0.0))

	# ── Junction (cx=0, cz=15, w=16 along X) ────────────────────────────────
	_add_kenney_rot(_PipeLargeLongScene,
			Vector3(0, yp, 14.4), Vector3(0.34, 8.0, 0.34), _mat_metal,
			Vector3(0.0, 0.0, PI * 0.5))
	_add_kenney_rot(_PipeLargeLongScene,
			Vector3(0, yp, 15.6), Vector3(0.28, 8.0, 0.28), _mat_rust,
			Vector3(0.0, 0.0, PI * 0.5))
	# Short cross-stubs at junction ends
	_add_kenney_rot(_PipeLargeLongScene,
			Vector3(-5.5, yp, 15.0), Vector3(0.26, 1.5, 0.26), _mat_rust,
			Vector3(PI * 0.5, 0.0, 0.0))
	_add_kenney_rot(_PipeLargeLongScene,
			Vector3( 5.5, yp, 15.0), Vector3(0.26, 1.5, 0.26), _mat_metal,
			Vector3(PI * 0.5, 0.0, 0.0))

	# ── Corridor West (cx=-11, cz=15, len≈6 along X) ────────────────────────
	_add_kenney_rot(_PipeLargeLongScene,
			Vector3(-11.0, yp, 14.5), Vector3(0.30, 3.0, 0.30), _mat_rust,
			Vector3(0.0, 0.0, PI * 0.5))
	_add_kenney_rot(_PipeLargeLongScene,
			Vector3(-11.0, yp, 15.5), Vector3(0.26, 3.0, 0.26), _mat_metal,
			Vector3(0.0, 0.0, PI * 0.5))

	# ── Music Room (cx=-18, cz=15, w=8 along X) ─────────────────────────────
	_add_kenney_rot(_PipeLargeLongScene,
			Vector3(-18.0, yp, 13.5), Vector3(0.32, 4.0, 0.32), _mat_rust,
			Vector3(0.0, 0.0, PI * 0.5))
	_add_kenney_rot(_PipeLargeLongScene,
			Vector3(-18.0, yp, 16.5), Vector3(0.28, 4.0, 0.28), _mat_metal,
			Vector3(0.0, 0.0, PI * 0.5))

	# ── Corridor East (cx=11, cz=15, len≈6 along X) ─────────────────────────
	_add_kenney_rot(_PipeLargeLongScene,
			Vector3(11.0, yp, 15.0), Vector3(0.30, 3.0, 0.30), _mat_rust,
			Vector3(0.0, 0.0, PI * 0.5))

	# ── Monster Room (cx=18, cz=15, w=8 along X) ────────────────────────────
	_add_kenney_rot(_PipeLargeLongScene,
			Vector3(18.0, yp, 14.0), Vector3(0.32, 4.0, 0.32), _mat_rust,
			Vector3(0.0, 0.0, PI * 0.5))
	_add_kenney_rot(_PipeLargeLongScene,
			Vector3(18.0, yp, 16.5), Vector3(0.28, 4.0, 0.28), _mat_metal,
			Vector3(0.0, 0.0, PI * 0.5))

	# ── Corridor South (cx=0, cz=21, len≈6 along Z) ─────────────────────────
	_add_kenney_rot(_PipeLargeLongScene,
			Vector3( 0.5, yp, 21.0), Vector3(0.30, 3.0, 0.30), _mat_metal,
			Vector3(PI * 0.5, 0.0, 0.0))

	# ── Deposit Room (cx=0, cz=29, w=12 along X, d=10 along Z) ─────────────
	_add_kenney_rot(_PipeLargeLongScene,
			Vector3(0, yp, 27.0), Vector3(0.34, 6.0, 0.34), _mat_metal,
			Vector3(0.0, 0.0, PI * 0.5))
	_add_kenney_rot(_PipeLargeLongScene,
			Vector3(0, yp, 31.0), Vector3(0.30, 6.0, 0.30), _mat_rust,
			Vector3(0.0, 0.0, PI * 0.5))
	_add_kenney_rot(_PipeLargeLongScene,
			Vector3( 4.0, yp, 29.0), Vector3(0.26, 5.0, 0.26), _mat_metal,
			Vector3(PI * 0.5, 0.0, 0.0))
	_add_kenney_rot(_PipeLargeLongScene,
			Vector3(-4.0, yp, 29.0), Vector3(0.26, 5.0, 0.26), _mat_rust,
			Vector3(PI * 0.5, 0.0, 0.0))

	# ── Corridor Exit (cx=0, cz=37, len≈6 along Z) ──────────────────────────
	_add_kenney_rot(_PipeLargeLongScene,
			Vector3( 0.5, yp, 37.0), Vector3(0.30, 3.0, 0.30), _mat_metal,
			Vector3(PI * 0.5, 0.0, 0.0))
	_add_kenney_rot(_PipeLargeLongScene,
			Vector3(-0.5, yp, 37.0), Vector3(0.26, 3.0, 0.26), _mat_rust,
			Vector3(PI * 0.5, 0.0, 0.0))

	# ── Start Room (cx=0, cz=0, w=8, d=8) ──────────────────────────────────
	_add_kenney_rot(_PipeLargeLongScene,
			Vector3(0, yp, -1.0), Vector3(0.32, 4.0, 0.32), _mat_metal,
			Vector3(0.0, 0.0, PI * 0.5))
	_add_kenney_rot(_PipeLargeLongScene,
			Vector3(-1.5, yp, 0.0), Vector3(0.28, 4.0, 0.28), _mat_rust,
			Vector3(PI * 0.5, 0.0, 0.0))

	# ── Exit Room (cx=0, cz=44, w=8, d=8) ──────────────────────────────────
	_add_kenney_rot(_PipeLargeLongScene,
			Vector3(0, yp, 44.0), Vector3(0.32, 4.0, 0.32), _mat_metal,
			Vector3(0.0, 0.0, PI * 0.5))


# ── Industrial landmark props ─────────────────────────────────────────────────
# Distinctive large props so players can name locations ("meet at the machine",
# "scanner room", etc.). Cleared of gameplay items — no collision needed.

func _add_landmarks() -> void:
	# Deposit room — machine stacked on machine-window (the "Machine Room")
	# Offset east so it doesn't block the deposit machine at (0,0,29).
	_add_static_kenney(_MachineScene,
			Vector3(5.2, 0.0, 27.5), Vector3(1.1, 1.1, 1.1), _mat_metal, PI * 0.5)
	_add_static_kenney(_MachineWinScene,
			Vector3(5.2, 1.1, 27.5), Vector3(1.0, 1.0, 1.0), _mat_trim,  PI * 0.5)

	# Monster room — fortified machine in the north corner (dark, hulking shape)
	# Heavy safe is at (20, 0, 17.5); machine is on the north side.
	_add_static_kenney(_MachineFortScene,
			Vector3(21.5, 0.0, 12.5), Vector3(1.0, 1.0, 1.0), _mat_rust, -PI * 0.5)

	# Junction — scanner tower so players say "meet at the scanner"
	# Golden Idol is at (-6.5, 1.1, 12.8); scanner goes against the south wall.
	_add_static_kenney(_ScannerHighScene,
			Vector3(-7.0, 0.0, 16.5), Vector3(0.85, 0.85, 0.85), _mat_metal, 0.0)

	# Music room — rusted machine against the west wall (eerie industrial altar)
	# Music box is at (-18, 0.9, 14.5); machine is on the far west side.
	_add_static_kenney(_MachineScene,
			Vector3(-21.0, 0.0, 17.5), Vector3(1.0, 1.0, 1.0), _mat_rust, 0.0)

	# Start room — hazard cones so players see Kenney visual style immediately
	_add_static_kenney(_WarningScene,
			Vector3( 2.8, 0.0, -2.2), Vector3(0.9, 0.9, 0.9), _mat_hazard,  PI * 0.25)
	_add_static_kenney(_WarningScene,
			Vector3(-2.8, 0.0, -2.8), Vector3(0.9, 0.9, 0.9), _mat_hazard, -PI * 0.5)

	# Exit room — scanner in the near-left corner, clear of exit door at (0,0,47.6)
	_add_static_kenney(_ScannerHighScene,
			Vector3(2.8, 0.0, 42.0), Vector3(0.85, 0.85, 0.85), _mat_metal, PI)


# ── Light fixtures ────────────────────────────────────────────────────────────
# Emissive flat panels placed at each OmniLight3D position give physical
# presence to lights so ceilings don't look like invisible point sources.

func _add_light_fixtures() -> void:
	var yf := ROOM_H - 0.14  # 3.06 — panel face just below ceiling underside

	_add_fixture(Vector3(0,   yf,  0.0), Color(1.00, 0.82, 0.55))  # start — amber
	_add_fixture(Vector3(0,   yf,  8.0), Color(0.75, 0.80, 1.00))  # corr_n — cold
	_add_fixture(Vector3(-4,  yf, 15.0), Color(0.90, 0.85, 0.75))  # junction 1
	_add_fixture(Vector3( 4,  yf, 15.0), Color(0.90, 0.85, 0.75))  # junction 2
	_add_fixture(Vector3(-11, yf, 15.0), Color(0.70, 0.75, 0.95))  # corr_w
	_add_fixture(Vector3(-18, yf, 15.0), Color(0.45, 0.40, 1.00))  # music — blue
	_add_fixture(Vector3( 11, yf, 15.0), Color(1.00, 0.55, 0.30))  # corr_e — orange
	_add_fixture(Vector3( 18, yf, 14.0), Color(1.00, 0.10, 0.05))  # monster 1 — red
	_add_fixture(Vector3( 18, yf, 17.0), Color(1.00, 0.08, 0.04))  # monster 2 — red
	_add_fixture(Vector3(0,   yf, 21.0), Color(0.80, 0.78, 0.70))  # corr_s
	_add_fixture(Vector3(-3,  yf, 29.0), Color(1.00, 0.78, 0.50))  # deposit 1
	_add_fixture(Vector3( 3,  yf, 29.0), Color(1.00, 0.78, 0.50))  # deposit 2
	_add_fixture(Vector3(0,   yf, 37.0), Color(0.65, 0.80, 1.00))  # corr_exit
	_add_fixture(Vector3(0,   yf, 44.0), Color(0.40, 1.00, 0.45))  # exit — green


func _add_fixture(pos: Vector3, color: Color) -> void:
	var mat_glow := StandardMaterial3D.new()
	mat_glow.albedo_color               = color * 0.20
	mat_glow.emission_enabled           = true
	mat_glow.emission                   = color
	mat_glow.emission_energy_multiplier = 0.40
	_add_deco_box(pos, Vector3(0.50, 0.04, 0.50), mat_glow)
	_add_deco_box(Vector3(pos.x, pos.y + 0.05, pos.z),
			Vector3(0.56, 0.06, 0.56), _mat_trim)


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


# ══════════════════════════════════════════════════════════════════════════════
# Custom environment kit overlay (decorative, no collision)
# ══════════════════════════════════════════════════════════════════════════════

func _apply_env_kit() -> void:
	_kit_wall_panels()
	_kit_landmark_walls()
	_kit_corner_trim()


func _add_kit_panel(scene: PackedScene, pos: Vector3, y_rot: float) -> void:
	var n := Node3D.new()
	n.position   = pos
	n.rotation.y = y_rot
	n.add_child(scene.instantiate())
	add_child(n)


func _tile_wall_panels(scene: PackedScene, wall_origin: Vector3, wall_len: float,
                       y_rot: float, spread_x: bool) -> void:
	var n_panels: int = maxi(1, roundi(wall_len / 4.0))
	var spacing  := wall_len / float(n_panels)
	for i in n_panels:
		var t   := (float(i) + 0.5) * spacing - wall_len * 0.5
		var pos := wall_origin
		if spread_x:
			pos.x += t
		else:
			pos.z += t
		_add_kit_panel(scene, pos, y_rot)


func _kit_wall_panels() -> void:
	var py  := ROOM_H * 0.5          # 1.6 m — panel vertical centre
	var off := WALL_T * 0.5 + 0.020  # 0.160 m — inset from wall interior face

	# ── Start room (cx=0, cz=0, w=8, d=8 — solid: N, W, E) ──────────────────
	_tile_wall_panels(_SceneWallIndustrial,
			Vector3(0,     py, -3.84), 8.0, 0.0,      true)
	_tile_wall_panels(_SceneWallPipes,
			Vector3(-3.84, py,  0.0),  8.0,  PI*0.5,  false)
	_tile_wall_panels(_SceneWallIndustrial,
			Vector3( 3.84, py,  0.0),  8.0, -PI*0.5,  false)

	# ── Music room (cx=-18, cz=15, w=8, d=8 — solid: N, S, W) ───────────────
	_tile_wall_panels(_SceneWallPipes,
			Vector3(-18.0, py, 11.16), 8.0, 0.0,     true)
	_tile_wall_panels(_SceneWallDamaged,
			Vector3(-18.0, py, 18.84), 8.0, PI,       true)
	_tile_wall_panels(_SceneWallDamaged,
			Vector3(-21.84, py, 15.0), 8.0,  PI*0.5, false)

	# ── Monster room (cx=18, cz=15, w=8, d=8 — solid: N, S, E) ──────────────
	_tile_wall_panels(_SceneWallIndustrial,
			Vector3(18.0, py, 11.16), 8.0, 0.0,      true)
	_tile_wall_panels(_SceneWallDamaged,
			Vector3(18.0, py, 18.84), 8.0, PI,        true)
	_tile_wall_panels(_SceneWallPipes,
			Vector3(21.84, py, 15.0), 8.0, -PI*0.5,  false)

	# ── Deposit room (cx=0, cz=29, w=12, d=10 — solid: W, E) ────────────────
	_tile_wall_panels(_SceneWallVent,
			Vector3(-5.84, py, 29.0), 10.0,  PI*0.5, false)
	_tile_wall_panels(_SceneWallIndustrial,
			Vector3( 5.84, py, 29.0), 10.0, -PI*0.5, false)

	# ── Exit room (cx=0, cz=44, w=8, d=8 — solid: S, W, E) ──────────────────
	_tile_wall_panels(_SceneWallDamaged,
			Vector3(0.0,   py, 47.84), 8.0, PI,       true)
	_tile_wall_panels(_SceneWallIndustrial,
			Vector3(-3.84, py, 44.0),  8.0,  PI*0.5, false)
	_tile_wall_panels(_SceneWallPipes,
			Vector3( 3.84, py, 44.0),  8.0, -PI*0.5, false)


func _kit_landmark_walls() -> void:
	var py := ROOM_H * 0.5  # 1.6

	# Deposit room west wall — green machine landmark
	# Offset 0.016 m further from wall than tile panels to avoid z-fight.
	_add_kit_panel(_SceneLandmarkGreen,
			Vector3(-5.824, py, 29.0), PI * 0.5)

	# Monster room north wall — red danger landmark
	_add_kit_panel(_SceneLandmarkRed,
			Vector3(18.0, py, 11.176), 0.0)

	# Corr_e south wall (cx=11, cz=15, d=3 → south at z=16.5) — yellow hazard
	_add_kit_panel(_SceneLandmarkYellow,
			Vector3(11.0, py, 16.34), PI)


func _kit_corner_trim() -> void:
	# Corner positions: interior corner = wall-centre ± (w/2 - WALL_T/2) = wall-centre ± (half - 0.14)
	# Start room (cx=0, cz=0, w=8, d=8)
	_add_kit_panel(_SceneCornerTrim, Vector3(-3.86, 0.0, -3.86), 0.0)
	_add_kit_panel(_SceneCornerTrim, Vector3( 3.86, 0.0, -3.86), PI * 0.5)
	_add_kit_panel(_SceneCornerTrim, Vector3( 3.86, 0.0,  3.86), PI)
	_add_kit_panel(_SceneCornerTrim, Vector3(-3.86, 0.0,  3.86), -PI * 0.5)

	# Deposit room (cx=0, cz=29, w=12, d=10)
	_add_kit_panel(_SceneCornerTrim, Vector3(-5.86, 0.0, 24.14), 0.0)
	_add_kit_panel(_SceneCornerTrim, Vector3( 5.86, 0.0, 24.14), PI * 0.5)
	_add_kit_panel(_SceneCornerTrim, Vector3( 5.86, 0.0, 33.86), PI)
	_add_kit_panel(_SceneCornerTrim, Vector3(-5.86, 0.0, 33.86), -PI * 0.5)
