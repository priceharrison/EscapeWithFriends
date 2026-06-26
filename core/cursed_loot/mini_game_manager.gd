@tool
extends Node
## Mini-game coordinator for the Cursed Loot vertical slice.
##
## Responsibilities:
##   - Adds itself to "escape_chain" and "mini_game_manager" groups.
##   - Provides the EscapeChain API subset that chaser.gd calls each frame.
##   - Procedurally builds all level geometry, Quaternius visual shell,
##     lighting, props, items, deposit machine, and exit door at _ready().
##   - Manages run state: total deposited, required value, final phase.
##
## Level layout (overhead, +Z = south, +X = east):
##
##   [UTILITY]─[START]─CorrN─[JUNCTION]─CorrW─[MUSIC ROOM]─[DARK SIDE]
##                                │
##                             CorrE─[MONSTER ROOM]
##                                │
##                             CorrS
##                                │
##                           [DEPOSIT]
##                                │
##                            CorrExit
##                                │
##                           [EXIT ROOM]

const DepositMachineScript := preload("res://core/cursed_loot/deposit_machine.gd")
const ExitDoorScript       := preload("res://core/cursed_loot/exit_door.gd")
const MusicBoxScript       := preload("res://core/cursed_loot/music_box.gd")
const GoldenIdolScript     := preload("res://core/cursed_loot/golden_idol.gd")
const CryingDollScript     := preload("res://core/cursed_loot/crying_doll.gd")
const HeavySafeScript      := preload("res://core/cursed_loot/heavy_safe.gd")
const HideSpotScript       := preload("res://core/hiding/hide_spot.gd")

# Kenney factory prop scenes
const _BoxLargeScene      := preload("uid://bj1mdmnmf7vwg")
const _BoxSmallScene      := preload("uid://ddxx54alwmdya")
const _PipeLargeScene     := preload("uid://dikb8a2d8s4pv")
const _PipeLargeLongScene := preload("uid://bqalv4lwhmk14")
const _MachineScene       := preload("uid://dga6rj5gnkcva")
const _MachineFortScene   := preload("uid://cdajmvrt6nf5n")
const _MachineWinScene    := preload("uid://bk6046x4bi81t")
const _ScannerHighScene   := preload("uid://cjirkx32qi56l")
const _WarningScene       := preload("uid://e8kkckfqlx5n")

# Quaternius Ultimate Modular Sci-Fi — wall panels
const _QWallEmpty  := preload("uid://d0oeiajf568or")
const _QWall1      := preload("uid://gtudrvw8gdcb")
const _QWall2      := preload("uid://3q47bvkfnj84")
const _QWall3      := preload("uid://6w0owto70jfg")
const _QWall4      := preload("uid://l4ihof0n8b8s")
# Quaternius — floor tiles
const _QFloorBasic := preload("uid://da6gem0mtqu58")
const _QFloorBasic2:= preload("uid://c6ousvx250bav")
# Quaternius — ceiling / roof tiles
const _QRoofEmpty  := preload("uid://jinf86id8qkq")
const _QRoofPipes1 := preload("uid://b6uk123xycaro")
const _QRoofPipes2 := preload("uid://ny4ifvits8cb")
const _QRoofVents  := preload("uid://b27nsrskeyuqf")
const _QRoofSV     := preload("uid://bl4rjy6ayptau")   # SmallVents
# Quaternius — structural / props
const _QColumn1    := preload("uid://bp8vdobhe8piw")
const _QPropCrate  := preload("uid://bkios5a88jmwp")

const ROOM_H  := 4.0    # ceiling height — matches Quaternius wall panel height
const WALL_T  := 0.28   # wall thickness (collision)
const FLOOR_T := 0.22   # floor/ceiling slab thickness

# Room definitions: [cx, cz, width_x, depth_z, n_gap, s_gap, w_gap, e_gap]
# Gaps are the width of the opening in each wall face (0 = solid).
# N/S gap is centred on X=cx; E/W gap is centred on Z=cz.
const ROOM_DEFS := [
	# Zone 1 — Entry
	[  0.0,   0.0,  8.0,  8.0,  0.0,  4.0,  0.0,  4.0],  # 0: start
	[  0.0,   9.0,  4.0, 10.0,  4.0,  4.0,  0.0,  0.0],  # 1: corr_n
	[  0.0,  18.0, 20.0,  8.0,  4.0,  4.0,  4.0,  4.0],  # 2: junction
	# Zone 2 — Main Facility
	[-12.0,  18.0,  4.0,  4.0,  0.0,  0.0,  4.0,  4.0],  # 3: corr_w
	[-18.0,  18.0,  8.0, 12.0,  0.0,  4.0,  0.0,  4.0],  # 4: music_room
	[ 12.0,  18.0,  4.0,  4.0,  0.0,  0.0,  4.0,  4.0],  # 5: corr_e
	[ 18.0,  18.0,  8.0, 12.0,  0.0,  0.0,  4.0,  0.0],  # 6: monster_room
	# Zone 3 — Deep Facility
	[  0.0,  26.0,  4.0,  8.0,  4.0,  4.0,  0.0,  0.0],  # 7: corr_s
	[  0.0,  36.0, 16.0, 12.0,  4.0,  4.0,  0.0,  0.0],  # 8: deposit_room
	[  0.0,  46.0,  4.0,  8.0,  4.0,  4.0,  0.0,  0.0],  # 9: corr_exit
	[  0.0,  54.0, 12.0,  8.0,  4.0,  0.0,  0.0,  0.0],  # 10: exit_room
	# New rooms
	[  8.0,   0.0,  8.0,  8.0,  0.0,  0.0,  4.0,  0.0],  # 11: utility (dead-end E of start)
	[-18.0,  26.0,  8.0,  4.0,  4.0,  0.0,  0.0,  0.0],  # 12: dark_side (dead-end S of music)
]

# ── Game state ────────────────────────────────────────────────────────────────
var total_deposited: int = 0
var required_value:  int = 2000
var final_phase:     bool = false
var _awareness: int = 0
var _carried_item_name: String = ""
var _carried_warning:   String = ""
var _room_lights: Array = []
var _flicker_lights: Array = []
var _flicker_t: float = 0.0

signal state_changed


# ── Materials ─────────────────────────────────────────────────────────────────
# Graybox collision geometry materials
var _mat_floor:    StandardMaterial3D
var _mat_wall:     StandardMaterial3D
var _mat_wall_dk:  StandardMaterial3D
var _mat_ceiling:  StandardMaterial3D
var _mat_wood:     StandardMaterial3D
var _mat_metal:    StandardMaterial3D
var _mat_rust:     StandardMaterial3D
var _mat_trim:     StandardMaterial3D
var _mat_hazard:   StandardMaterial3D

# Quaternius surface materials (dark horror palette)
var _qMain:       StandardMaterial3D
var _qAccent:     StandardMaterial3D
var _qLight:      StandardMaterial3D
var _qDarkGrey:   StandardMaterial3D
var _qBlack:      StandardMaterial3D
var _qDarkAccent: StandardMaterial3D
var _qFloor:      StandardMaterial3D
var _qHazard:     StandardMaterial3D

# Quaternius per-surface-layout material arrays (index matches usemtl order in OBJ)
var _qwall_mats:         Array  # Wall_*:          [Main, Accent, Light, DarkGrey]
var _qfloor_basic_mats:  Array  # FloorTile_Basic:  [Main, DarkGrey]
var _qfloor_basic2_mats: Array  # FloorTile_Basic2: [Accent, DarkAccent, Main, DarkGrey]
var _qroof_empty_mats:   Array  # RoofTile_Empty:   [Main, DarkGrey]
var _qroof_pipes_mats:   Array  # RoofTile_Pipes1/2:[Accent, Black, Main, DarkGrey]
var _qroof_sv_mats:      Array  # RoofTile_SmallVents:[Accent,DarkAccent,Black,Main,DarkGrey]
var _qcol_mats:          Array  # Column_1:         [Main, DarkGrey]
var _qcrate_mats:        Array  # Props_Crate:      [Main, Accent, DarkGrey, DarkAccent, Black]


# ══════════════════════════════════════════════════════════════════════════════
func _ready() -> void:
	if Engine.is_editor_hint():
		# Clear any geometry left from a previous run (safe on script hot-reload).
		for ch in get_children():
			remove_child(ch)
			ch.free()
	else:
		add_to_group("escape_chain")
		add_to_group("mini_game_manager")

	_setup_materials()
	_build_all_rooms()
	_add_quaternius_shell()
	_add_all_lights()
	_add_props()
	_add_pipe_dressing()
	_add_ceiling_pipes()
	_add_landmarks()
	_add_light_fixtures()
	_add_hazard_markings()

	if not Engine.is_editor_hint():
		_spawn_items()
		_spawn_deposit_machine()
		_spawn_exit_door()
		_spawn_hide_spots()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _flicker_lights.is_empty():
		return
	_flicker_t += delta
	if _flicker_t < 0.07:
		return
	_flicker_t = 0.0
	for fl in _flicker_lights:
		if not is_instance_valid(fl):
			continue
		var base: float = fl.get_meta("base_e")
		if randf() < 0.06:
			fl.light_energy = 0.0
		else:
			fl.light_energy = base * randf_range(0.80, 1.0)


# ── EscapeChain interface ─────────────────────────────────────────────────────
func get_awareness() -> int:
	return _awareness

func lose_carried() -> void:
	pass

func get_secured() -> int:
	return total_deposited


# ── Public API ────────────────────────────────────────────────────────────────
func emit_noise(world_pos: Vector3, _radius: float = 0.0) -> void:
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
	for m in get_tree().get_nodes_in_group("monster"):
		if is_instance_valid(m) and m.has_method("enter_frenzy"):
			m.enter_frenzy()
	for light in _room_lights:
		if is_instance_valid(light):
			var tw := create_tween()
			tw.tween_property(light, "light_energy",
				(light as OmniLight3D).light_energy * 0.25, 2.5)
	for fl in _flicker_lights:
		if is_instance_valid(fl):
			fl.set_meta("base_e", fl.get_meta("base_e") * 0.25)
	state_changed.emit()


# ══════════════════════════════════════════════════════════════════════════════
# Level building — collision geometry
# ══════════════════════════════════════════════════════════════════════════════

func _setup_materials() -> void:
	_mat_floor = StandardMaterial3D.new()
	_mat_floor.albedo_color      = Color(0.06, 0.05, 0.05)
	_mat_floor.roughness         = 0.75
	_mat_floor.metallic          = 0.10
	_mat_floor.metallic_specular = 0.35

	_mat_wall = StandardMaterial3D.new()
	_mat_wall.albedo_color = Color(0.10, 0.09, 0.10)
	_mat_wall.roughness    = 0.95

	_mat_wall_dk = StandardMaterial3D.new()
	_mat_wall_dk.albedo_color = Color(0.06, 0.05, 0.06)
	_mat_wall_dk.roughness    = 0.97

	_mat_ceiling = StandardMaterial3D.new()
	_mat_ceiling.albedo_color = Color(0.04, 0.04, 0.05)
	_mat_ceiling.roughness    = 0.92
	_mat_ceiling.metallic     = 0.25

	_mat_wood = StandardMaterial3D.new()
	_mat_wood.albedo_color = Color(0.28, 0.16, 0.07)
	_mat_wood.roughness    = 0.94

	_mat_metal = StandardMaterial3D.new()
	_mat_metal.albedo_color = Color(0.20, 0.20, 0.22)
	_mat_metal.roughness    = 0.50
	_mat_metal.metallic     = 0.85

	_mat_rust = StandardMaterial3D.new()
	_mat_rust.albedo_color = Color(0.38, 0.15, 0.06)
	_mat_rust.roughness    = 0.93

	_mat_trim = StandardMaterial3D.new()
	_mat_trim.albedo_color = Color(0.13, 0.13, 0.15)
	_mat_trim.roughness    = 0.58
	_mat_trim.metallic     = 0.62

	_mat_hazard = StandardMaterial3D.new()
	_mat_hazard.albedo_color = Color(0.36, 0.30, 0.04)
	_mat_hazard.roughness    = 0.97

	# Quaternius surface materials — visible dark facility palette.
	# Albedos are kept moderate (0.15-0.40) so they read clearly under OmniLights
	# while still feeling dark. They were previously near-black (0.07-0.12), which
	# made them visually identical to the BoxMesh graybox geometry.
	_qMain = StandardMaterial3D.new()
	_qMain.albedo_color = Color(0.22, 0.24, 0.32)   # dark blue-gray concrete
	_qMain.roughness    = 0.93

	_qAccent = StandardMaterial3D.new()
	_qAccent.albedo_color = Color(0.40, 0.18, 0.07)  # rust-orange accent
	_qAccent.roughness    = 0.88
	_qAccent.metallic     = 0.15

	_qLight = StandardMaterial3D.new()
	_qLight.albedo_color             = Color(0.10, 0.08, 0.05)
	_qLight.emission_enabled         = true
	_qLight.emission                 = Color(0.9, 0.72, 0.35)
	_qLight.emission_energy_multiplier = 0.35

	_qDarkGrey = StandardMaterial3D.new()
	_qDarkGrey.albedo_color = Color(0.15, 0.16, 0.24)  # dark blue-steel trim
	_qDarkGrey.roughness    = 0.55
	_qDarkGrey.metallic     = 0.75

	_qBlack = StandardMaterial3D.new()
	_qBlack.albedo_color = Color(0.04, 0.04, 0.05)
	_qBlack.roughness    = 0.80
	_qBlack.metallic     = 0.50

	_qDarkAccent = StandardMaterial3D.new()
	_qDarkAccent.albedo_color = Color(0.14, 0.14, 0.18)  # dark steel panel
	_qDarkAccent.roughness    = 0.58
	_qDarkAccent.metallic     = 0.60

	_qFloor = StandardMaterial3D.new()
	_qFloor.albedo_color      = Color(0.20, 0.17, 0.14)  # grimy dark floor
	_qFloor.roughness         = 0.82
	_qFloor.metallic          = 0.10
	_qFloor.metallic_specular = 0.35

	_qHazard = StandardMaterial3D.new()
	_qHazard.albedo_color               = Color(0.70, 0.56, 0.02)  # worn hazard yellow
	_qHazard.roughness                  = 0.97
	_qHazard.emission_enabled           = true
	_qHazard.emission                   = Color(0.85, 0.68, 0.02)
	_qHazard.emission_energy_multiplier = 0.12

	# Material arrays indexed by surface slot (usemtl order in each OBJ)
	_qwall_mats         = [_qMain, _qAccent, _qLight, _qDarkGrey]
	_qfloor_basic_mats  = [_qFloor, _qDarkGrey]
	_qfloor_basic2_mats = [_qAccent, _qDarkAccent, _qFloor, _qDarkGrey]
	_qroof_empty_mats   = [_qMain, _qDarkGrey]
	_qroof_pipes_mats   = [_qAccent, _qBlack, _qMain, _qDarkGrey]
	_qroof_sv_mats      = [_qAccent, _qDarkAccent, _qBlack, _qMain, _qDarkGrey]
	_qcol_mats          = [_qMain, _qDarkGrey]
	_qcrate_mats        = [_qMain, _qAccent, _qDarkGrey, _qDarkAccent, _qBlack]


func _build_all_rooms() -> void:
	var dark_rooms := [4, 6, 10, 12]
	for i in ROOM_DEFS.size():
		var r: Array = ROOM_DEFS[i]
		var wmat := _mat_wall_dk if i in dark_rooms else _mat_wall
		_build_room(r[0], r[1], r[2], r[3], r[4], r[5], r[6], r[7], wmat)


func _build_room(cx: float, cz: float, w: float, d: float,
				 n_gap: float, s_gap: float, w_gap: float, e_gap: float,
				 wall_mat: Material) -> void:
	var yw  := ROOM_H / 2.0
	var yf  := -FLOOR_T / 2.0
	var yc  := ROOM_H + FLOOR_T / 2.0
	_add_static_box(Vector3(cx, yf, cz), Vector3(w + WALL_T * 2.0, FLOOR_T, d + WALL_T * 2.0), _mat_floor)
	_add_static_box(Vector3(cx, yc, cz), Vector3(w + WALL_T * 2.0, FLOOR_T, d + WALL_T * 2.0), _mat_ceiling)
	_build_wall_ns(cx, cz - d * 0.5, w, yw, n_gap, wall_mat)
	_build_wall_ns(cx, cz + d * 0.5, w, yw, s_gap, wall_mat)
	_build_wall_ew(cx - w * 0.5, cz, d, yw, w_gap, wall_mat)
	_build_wall_ew(cx + w * 0.5, cz, d, yw, e_gap, wall_mat)


func _build_wall_ns(wx: float, wz: float, face_w: float,
					yw: float, gap: float, mat: Material) -> void:
	if gap >= face_w:
		return
	if gap <= 0.0:
		_add_static_box(Vector3(wx, yw, wz), Vector3(face_w, ROOM_H, WALL_T), mat)
		return
	var seg := (face_w - gap) * 0.5
	var off := (face_w + gap) * 0.25
	_add_static_box(Vector3(wx - off, yw, wz), Vector3(seg, ROOM_H, WALL_T), mat)
	_add_static_box(Vector3(wx + off, yw, wz), Vector3(seg, ROOM_H, WALL_T), mat)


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


func _add_static_box(pos: Vector3, size: Vector3, _mat: Material) -> void:
	var body  := StaticBody3D.new()
	var mesh  := MeshInstance3D.new()
	var bm    := BoxMesh.new()
	bm.size   = size
	mesh.mesh    = bm
	mesh.visible = false   # Quaternius shell provides all visuals; keep only collision
	var col   := CollisionShape3D.new()
	var cs    := BoxShape3D.new()
	cs.size   = size
	col.shape = cs
	body.add_child(mesh)
	body.add_child(col)
	body.position = pos
	add_child(body)


# ══════════════════════════════════════════════════════════════════════════════
# Quaternius visual shell — walls, floors, ceilings
# ══════════════════════════════════════════════════════════════════════════════

func _add_quaternius_shell() -> void:
	for i in ROOM_DEFS.size():
		var r: Array = ROOM_DEFS[i]
		var cx: float = r[0]; var cz: float = r[1]
		var w: float  = r[2]; var d: float  = r[3]
		var n_g: float = r[4]; var s_g: float = r[5]
		var w_g: float = r[6]; var e_g: float = r[7]

		_qshell_floor(cx, cz, w, d)
		_qshell_ceiling(cx, cz, w, d, i)
		# North wall: y_rot=0 (faces south, into room)
		_qshell_wall_gap(cx,        cz - d*0.5, w, n_g, 0.0,       i, true)
		# South wall: y_rot=PI (faces north)
		_qshell_wall_gap(cx,        cz + d*0.5, w, s_g, PI,        i, true)
		# West wall:  y_rot=PI/2 (faces east)
		_qshell_wall_gap(cx - w*0.5, cz,        d, w_g, PI*0.5,    i, false)
		# East wall:  y_rot=-PI/2 (faces west)
		_qshell_wall_gap(cx + w*0.5, cz,        d, e_g, -PI*0.5,   i, false)

	# Structural columns at key room corners
	_add_qmesh(_QColumn1, Vector3(-9.0, 0.0, 14.2), 0.0, _qcol_mats)  # junction NW
	_add_qmesh(_QColumn1, Vector3( 9.0, 0.0, 14.2), 0.0, _qcol_mats)  # junction NE
	_add_qmesh(_QColumn1, Vector3(-9.0, 0.0, 21.8), 0.0, _qcol_mats)  # junction SW
	_add_qmesh(_QColumn1, Vector3( 9.0, 0.0, 21.8), 0.0, _qcol_mats)  # junction SE
	_add_qmesh(_QColumn1, Vector3(-7.0, 0.0, 30.2), 0.0, _qcol_mats)  # deposit NW
	_add_qmesh(_QColumn1, Vector3( 7.0, 0.0, 30.2), 0.0, _qcol_mats)  # deposit NE
	_add_qmesh(_QColumn1, Vector3(-7.0, 0.0, 41.8), 0.0, _qcol_mats)  # deposit SW
	_add_qmesh(_QColumn1, Vector3( 7.0, 0.0, 41.8), 0.0, _qcol_mats)  # deposit SE


func _add_qmesh(mesh: Mesh, pos: Vector3, y_rot: float, mats: Array) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh       = mesh
	mi.position   = pos
	mi.rotation.y = y_rot
	mi.cast_shadow = 0
	var n_surf := mesh.get_surface_count()
	for i in mini(mats.size(), n_surf):
		mi.set_surface_override_material(i, mats[i])
	add_child(mi)


func _qshell_floor(cx: float, cz: float, w: float, d: float) -> void:
	var nx := maxi(1, roundi(w / 2.0))
	var nz := maxi(1, roundi(d / 2.0))
	var sx  := w / float(nx)
	var sz  := d / float(nz)
	for i in nx:
		for j in nz:
			var px := cx + (float(i) + 0.5) * sx - w * 0.5
			var pz := cz + (float(j) + 0.5) * sz - d * 0.5
			if (i + j) % 3 == 0:
				_add_qmesh(_QFloorBasic2, Vector3(px, 0.0, pz), 0.0, _qfloor_basic2_mats)
			else:
				_add_qmesh(_QFloorBasic,  Vector3(px, 0.0, pz), 0.0, _qfloor_basic_mats)


func _qshell_ceiling(cx: float, cz: float, w: float, d: float, room_idx: int) -> void:
	const DARK_ROOMS := [4, 6, 10, 12]
	var nx := maxi(1, roundi(w / 2.0))
	var nz := maxi(1, roundi(d / 2.0))
	var sx  := w / float(nx)
	var sz  := d / float(nz)
	var cy  := ROOM_H - 0.005   # 5 mm below ceiling slab face — avoids z-fighting
	for i in nx:
		for j in nz:
			var px := cx + (float(i) + 0.5) * sx - w * 0.5
			var pz := cz + (float(j) + 0.5) * sz - d * 0.5
			var mesh: Mesh
			var mats: Array
			var sum := i + j
			if room_idx in DARK_ROOMS:
				match sum % 3:
					0:
						mesh = _QRoofPipes2
						mats = _qroof_pipes_mats
					1:
						mesh = _QRoofVents
						mats = _qroof_pipes_mats
					_:
						mesh = _QRoofSV
						mats = _qroof_sv_mats
			else:
				match sum % 4:
					0:
						mesh = _QRoofEmpty
						mats = _qroof_empty_mats
					1:
						mesh = _QRoofPipes1
						mats = _qroof_pipes_mats
					2:
						mesh = _QRoofSV
						mats = _qroof_sv_mats
					_:
						mesh = _QRoofEmpty
						mats = _qroof_empty_mats
			_add_qmesh(mesh, Vector3(px, cy, pz), 0.0, mats)


func _pick_wall_mesh(idx: int, room_idx: int) -> Mesh:
	const DARK_ROOMS := [4, 6, 10, 12]
	if room_idx in DARK_ROOMS:
		match idx % 3:
			0: return _QWall2
			1: return _QWall4
			_: return _QWall3
	else:
		match idx % 4:
			0: return _QWallEmpty
			1: return _QWall1
			2: return _QWall2
			_: return _QWall3


func _qshell_wall_gap(wall_cx: float, wall_cz: float, wall_w: float,
					   gap: float, y_rot: float, room_idx: int,
					   along_x: bool) -> void:
	if gap >= wall_w:
		return
	if gap <= 0.0:
		_qshell_strip(wall_cx, wall_cz, wall_w, y_rot, room_idx, along_x)
		return
	var seg := (wall_w - gap) * 0.5
	var off := (wall_w + gap) * 0.25
	if along_x:
		_qshell_strip(wall_cx - off, wall_cz, seg, y_rot, room_idx, true)
		_qshell_strip(wall_cx + off, wall_cz, seg, y_rot, room_idx, true)
	else:
		_qshell_strip(wall_cx, wall_cz - off, seg, y_rot, room_idx, false)
		_qshell_strip(wall_cx, wall_cz + off, seg, y_rot, room_idx, false)


func _qshell_strip(strip_cx: float, strip_cz: float, strip_len: float,
				   y_rot: float, room_idx: int, along_x: bool) -> void:
	# Use floor-division so panel spacing >= 4 m (no z-fighting from overlap).
	# start_offset centres the block of panels within the strip.
	var n       : int   = maxi(1, int(strip_len / 4.0))
	var spacing : float = 4.0 if strip_len >= 4.0 else strip_len
	var start_t : float = (strip_len - float(n) * spacing) * 0.5
	for i in n:
		var t  := start_t + (float(i) + 0.5) * spacing - strip_len * 0.5
		var pos: Vector3
		if along_x:
			pos = Vector3(strip_cx + t, 0.0, strip_cz)
		else:
			pos = Vector3(strip_cx, 0.0, strip_cz + t)
		_add_qmesh(_pick_wall_mesh(i, room_idx), pos, y_rot, _qwall_mats)


# ══════════════════════════════════════════════════════════════════════════════
# Lighting
# ══════════════════════════════════════════════════════════════════════════════

func _add_all_lights() -> void:
	var ly := ROOM_H - 0.30   # 3.70 m

	# Zone 1 — Entry
	_add_room_light(Vector3(  0, ly,   0), 2.4, Color(1.00, 0.82, 0.55), 8.0)          # start — warm amber
	_add_room_light(Vector3(  8, ly,   0), 1.1, Color(1.00, 0.78, 0.45), 6.0, true)    # utility — amber
	_add_flicker_light(Vector3(  0, ly,   9), 0.90, Color(0.70, 0.78, 1.00), 6.5)      # corr_n — cold flicker

	# Zone 2 — Junction / Wings
	_add_room_light(Vector3( -6, ly,  18), 1.7, Color(0.90, 0.85, 0.75), 8.5)          # junction W
	_add_room_light(Vector3(  6, ly,  18), 1.7, Color(0.90, 0.85, 0.75), 8.5)          # junction E
	_add_room_light(Vector3(-12, ly,  18), 0.70, Color(0.70, 0.75, 0.95), 6.0, true)   # corr_w
	_add_room_light(Vector3(-18, ly,  16), 1.10, Color(0.45, 0.40, 1.00), 7.0, true)   # music N — eerie blue
	_add_room_light(Vector3(-18, ly,  22), 0.85, Color(0.40, 0.36, 1.00), 6.5, true)   # music S — eerie blue
	_add_flicker_light(Vector3(-18, ly,  26), 0.45, Color(0.70, 0.10, 0.05), 5.0)      # dark_side — red flicker
	_add_room_light(Vector3( 12, ly,  18), 0.65, Color(1.00, 0.55, 0.30), 6.0, true)   # corr_e — orange
	_add_room_light(Vector3( 18, ly,  15), 0.75, Color(1.00, 0.10, 0.05), 6.5, true)   # monster N — red
	_add_flicker_light(Vector3( 18, ly,  21), 0.55, Color(1.00, 0.08, 0.04), 5.5)      # monster S — red flicker

	# Zone 3 — Deep Facility
	_add_room_light(Vector3(  0, ly,  26), 0.70, Color(0.80, 0.78, 0.70), 6.0, true)   # corr_s
	_add_room_light(Vector3( -4, ly,  36), 1.80, Color(1.00, 0.78, 0.50), 8.0)         # deposit W
	_add_room_light(Vector3(  4, ly,  36), 1.80, Color(1.00, 0.78, 0.50), 8.0)         # deposit E
	_add_room_light(Vector3(  0, ly,  36), 0.90, Color(1.00, 0.82, 0.55), 6.0)         # deposit center
	_add_room_light(Vector3(  0, ly,  46), 0.75, Color(0.65, 0.80, 1.00), 6.0, true)   # corr_exit
	_add_room_light(Vector3(  0, ly,  54), 2.20, Color(0.40, 1.00, 0.45), 9.0)         # exit — safety green


func _add_room_light(pos: Vector3, energy: float, color: Color,
					 range_m: float, track: bool = false) -> void:
	var light := OmniLight3D.new()
	light.light_color    = color
	light.light_energy   = energy
	light.omni_range     = range_m
	light.shadow_enabled = false
	light.position       = pos
	add_child(light)
	if track:
		_room_lights.append(light)


func _add_flicker_light(pos: Vector3, base_e: float, color: Color, range_m: float) -> void:
	var light := OmniLight3D.new()
	light.light_color    = color
	light.light_energy   = base_e
	light.omni_range     = range_m
	light.shadow_enabled = false
	light.position       = pos
	light.set_meta("base_e", base_e)
	add_child(light)
	_flicker_lights.append(light)


# ══════════════════════════════════════════════════════════════════════════════
# Props
# ══════════════════════════════════════════════════════════════════════════════

func _add_props() -> void:
	# Start room
	_add_crate(Vector3(-2.5, 0.25, -2.5))
	_add_crate(Vector3(-2.8, 0.75, -2.5))

	# Utility room (dead-end east of start)
	_add_crate(Vector3(9.0,  0.25, -1.5))
	_add_crate(Vector3(9.3,  0.75, -1.5))
	_add_small_box(Vector3(11.0, 0.15,  1.5))

	# Corridor N
	_add_barrel(Vector3(0.8, 0.3, 7.5))

	# Junction
	_add_small_box(Vector3(-7.0, 0.15, 16.5))
	_add_small_box(Vector3( 8.0, 0.15, 19.5))
	_add_crate(Vector3(-9.0, 0.25, 20.0))

	# Music room
	_add_barrel(Vector3(-20.5, 0.3, 14.5))
	_add_crate(Vector3(-15.5, 0.25, 20.0))
	_add_small_box(Vector3(-16.0, 0.15, 14.2))

	# Dark side room (dead-end south of music)
	_add_small_box(Vector3(-17.0, 0.15, 27.0))
	_add_barrel(Vector3(-20.0, 0.3, 26.5))

	# Monster room
	_add_crate(Vector3(15.5, 0.25, 14.5))
	_add_crate(Vector3(15.8, 0.75, 14.5))
	_add_barrel(Vector3(20.5, 0.3, 21.0))

	# Deposit room
	_add_crate(Vector3(-5.0, 0.25, 33.0))
	_add_crate(Vector3( 5.0, 0.25, 33.0))
	_add_barrel(Vector3(-6.0, 0.3, 39.0))
	_add_small_box(Vector3( 4.0, 0.15, 41.0))
	_add_small_box(Vector3( 4.4, 0.15, 40.3))

	# Exit corridor
	_add_small_box(Vector3(0.6, 0.15, 45.0))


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
	var body   := RigidBody3D.new()
	body.mass  = mass_kg
	var scene  := _BoxLargeScene if mass_kg >= 5.0 else _BoxSmallScene
	var visual := scene.instantiate()
	visual.position = Vector3.ZERO
	visual.scale    = size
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


# ── Kenney environment helpers ────────────────────────────────────────────────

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

func _add_deco_box(pos: Vector3, size: Vector3, mat: Material) -> void:
	var n    := Node3D.new()
	var mesh := MeshInstance3D.new()
	var bm   := BoxMesh.new()
	bm.size              = size
	mesh.mesh            = bm
	mesh.material_override = mat
	n.add_child(mesh)
	n.position = pos
	add_child(n)


# ── Pipe wall dressing ────────────────────────────────────────────────────────

func _add_pipe_dressing() -> void:
	# Deposit room west wall  (x = -8)
	_add_static_kenney(_PipeLargeScene, Vector3(-7.6, 1.5, 34.0),
			Vector3(0.4, 2.8, 0.4), _mat_metal)
	_add_static_kenney(_PipeLargeScene, Vector3(-7.6, 1.5, 39.0),
			Vector3(0.4, 2.8, 0.4), _mat_rust)

	# Music room east wall  (x = -14)
	_add_static_kenney(_PipeLargeScene, Vector3(-14.3, 1.5, 16.0),
			Vector3(0.4, 2.8, 0.4), _mat_rust)

	# Monster room west wall  (x = 14)
	_add_static_kenney(_PipeLargeScene, Vector3(14.3, 1.5, 19.0),
			Vector3(0.4, 2.8, 0.4), _mat_metal)

	# Junction south wall  (z = 22)
	_add_static_kenney(_PipeLargeScene, Vector3(-8.0, 1.5, 21.9),
			Vector3(0.4, 2.8, 0.4), _mat_rust)


# ── Ceiling pipe runs ─────────────────────────────────────────────────────────

func _add_ceiling_pipes() -> void:
	var yp := ROOM_H - 0.20   # 3.80 m — just below ceiling

	# Corridor N  (along Z, cz=9)
	_add_kenney_rot(_PipeLargeLongScene, Vector3( 0.55, yp,  9.0),
			Vector3(0.30, 5.0, 0.30), _mat_metal, Vector3(PI*0.5, 0.0, 0.0))
	_add_kenney_rot(_PipeLargeLongScene, Vector3(-0.55, yp,  9.0),
			Vector3(0.26, 5.0, 0.26), _mat_rust,  Vector3(PI*0.5, 0.0, 0.0))

	# Junction  (along X, cz=18, w=20)
	_add_kenney_rot(_PipeLargeLongScene, Vector3(0, yp, 17.3),
			Vector3(0.34, 10.0, 0.34), _mat_metal, Vector3(0.0, 0.0, PI*0.5))
	_add_kenney_rot(_PipeLargeLongScene, Vector3(0, yp, 18.7),
			Vector3(0.28, 10.0, 0.28), _mat_rust,  Vector3(0.0, 0.0, PI*0.5))
	_add_kenney_rot(_PipeLargeLongScene, Vector3(-8.0, yp, 18.0),
			Vector3(0.26, 2.0, 0.26), _mat_rust,  Vector3(PI*0.5, 0.0, 0.0))
	_add_kenney_rot(_PipeLargeLongScene, Vector3( 8.0, yp, 18.0),
			Vector3(0.26, 2.0, 0.26), _mat_metal, Vector3(PI*0.5, 0.0, 0.0))

	# Corridor W  (along X, cx=-12)
	_add_kenney_rot(_PipeLargeLongScene, Vector3(-12.0, yp, 17.5),
			Vector3(0.30, 2.0, 0.30), _mat_rust,  Vector3(0.0, 0.0, PI*0.5))
	_add_kenney_rot(_PipeLargeLongScene, Vector3(-12.0, yp, 18.5),
			Vector3(0.26, 2.0, 0.26), _mat_metal, Vector3(0.0, 0.0, PI*0.5))

	# Music Room  (along X, cx=-18)
	_add_kenney_rot(_PipeLargeLongScene, Vector3(-18.0, yp, 14.5),
			Vector3(0.32, 4.0, 0.32), _mat_rust,  Vector3(0.0, 0.0, PI*0.5))
	_add_kenney_rot(_PipeLargeLongScene, Vector3(-18.0, yp, 21.5),
			Vector3(0.28, 4.0, 0.28), _mat_metal, Vector3(0.0, 0.0, PI*0.5))

	# Corridor E  (along X, cx=12)
	_add_kenney_rot(_PipeLargeLongScene, Vector3(12.0, yp, 18.0),
			Vector3(0.30, 2.0, 0.30), _mat_rust,  Vector3(0.0, 0.0, PI*0.5))

	# Monster Room  (along X, cx=18)
	_add_kenney_rot(_PipeLargeLongScene, Vector3(18.0, yp, 15.0),
			Vector3(0.32, 4.0, 0.32), _mat_rust,  Vector3(0.0, 0.0, PI*0.5))
	_add_kenney_rot(_PipeLargeLongScene, Vector3(18.0, yp, 21.0),
			Vector3(0.28, 4.0, 0.28), _mat_metal, Vector3(0.0, 0.0, PI*0.5))

	# Corridor S  (along Z, cz=26)
	_add_kenney_rot(_PipeLargeLongScene, Vector3( 0.5, yp, 26.0),
			Vector3(0.30, 4.0, 0.30), _mat_metal, Vector3(PI*0.5, 0.0, 0.0))
	_add_kenney_rot(_PipeLargeLongScene, Vector3(-0.5, yp, 26.0),
			Vector3(0.26, 4.0, 0.26), _mat_rust,  Vector3(PI*0.5, 0.0, 0.0))

	# Deposit Room  (w=16 along X, d=12 along Z)
	_add_kenney_rot(_PipeLargeLongScene, Vector3(0, yp, 33.0),
			Vector3(0.34, 8.0, 0.34), _mat_metal, Vector3(0.0, 0.0, PI*0.5))
	_add_kenney_rot(_PipeLargeLongScene, Vector3(0, yp, 39.0),
			Vector3(0.30, 8.0, 0.30), _mat_rust,  Vector3(0.0, 0.0, PI*0.5))
	_add_kenney_rot(_PipeLargeLongScene, Vector3( 5.0, yp, 36.0),
			Vector3(0.26, 6.0, 0.26), _mat_metal, Vector3(PI*0.5, 0.0, 0.0))
	_add_kenney_rot(_PipeLargeLongScene, Vector3(-5.0, yp, 36.0),
			Vector3(0.26, 6.0, 0.26), _mat_rust,  Vector3(PI*0.5, 0.0, 0.0))

	# Corridor Exit  (along Z, cz=46)
	_add_kenney_rot(_PipeLargeLongScene, Vector3( 0.5, yp, 46.0),
			Vector3(0.30, 4.0, 0.30), _mat_metal, Vector3(PI*0.5, 0.0, 0.0))
	_add_kenney_rot(_PipeLargeLongScene, Vector3(-0.5, yp, 46.0),
			Vector3(0.26, 4.0, 0.26), _mat_rust,  Vector3(PI*0.5, 0.0, 0.0))

	# Start Room  (along X / Z)
	_add_kenney_rot(_PipeLargeLongScene, Vector3(  0, yp, -1.5),
			Vector3(0.32, 4.0, 0.32), _mat_metal, Vector3(0.0, 0.0, PI*0.5))
	_add_kenney_rot(_PipeLargeLongScene, Vector3(-1.5, yp,  0.0),
			Vector3(0.28, 4.0, 0.28), _mat_rust,  Vector3(PI*0.5, 0.0, 0.0))

	# Exit Room  (cx=0, cz=54, w=12)
	_add_kenney_rot(_PipeLargeLongScene, Vector3(0, yp, 54.0),
			Vector3(0.32, 6.0, 0.32), _mat_metal, Vector3(0.0, 0.0, PI*0.5))


# ── Landmark props ────────────────────────────────────────────────────────────

func _add_landmarks() -> void:
	# Deposit room — machine stack east of deposit machine (which is at 0,0,36)
	_add_static_kenney(_MachineScene,
			Vector3(6.0, 0.0, 33.0), Vector3(1.1, 1.1, 1.1), _mat_metal, PI*0.5)
	_add_static_kenney(_MachineWinScene,
			Vector3(6.0, 1.1, 33.0), Vector3(1.0, 1.0, 1.0), _mat_trim,  PI*0.5)

	# Monster room — fortified machine in north corner
	_add_static_kenney(_MachineFortScene,
			Vector3(21.5, 0.0, 14.5), Vector3(1.0, 1.0, 1.0), _mat_rust, -PI*0.5)

	# Junction — scanner tower at south-west ("meet at the scanner")
	_add_static_kenney(_ScannerHighScene,
			Vector3(-9.0, 0.0, 21.0), Vector3(0.85, 0.85, 0.85), _mat_metal, 0.0)

	# Music room — rusted machine on west wall
	_add_static_kenney(_MachineScene,
			Vector3(-21.0, 0.0, 21.0), Vector3(1.0, 1.0, 1.0), _mat_rust, 0.0)

	# Start room — hazard cones (visible immediately on spawn)
	_add_static_kenney(_WarningScene,
			Vector3( 2.8, 0.0, -2.2), Vector3(0.9, 0.9, 0.9), _mat_hazard,  PI*0.25)
	_add_static_kenney(_WarningScene,
			Vector3(-2.8, 0.0, -2.8), Vector3(0.9, 0.9, 0.9), _mat_hazard, -PI*0.5)

	# Exit room — scanner near north wall
	_add_static_kenney(_ScannerHighScene,
			Vector3(3.5, 0.0, 50.5), Vector3(0.85, 0.85, 0.85), _mat_metal, PI)


# ── Light fixtures ────────────────────────────────────────────────────────────

func _add_light_fixtures() -> void:
	var yf := ROOM_H - 0.14   # 3.86 m — fixture face just below ceiling underside

	_add_fixture(Vector3(  0, yf,   0), Color(1.00, 0.82, 0.55))  # start — amber
	_add_fixture(Vector3(  8, yf,   0), Color(1.00, 0.78, 0.45))  # utility — amber
	_add_fixture(Vector3(  0, yf,   9), Color(0.75, 0.80, 1.00))  # corr_n — cold
	_add_fixture(Vector3( -6, yf,  18), Color(0.90, 0.85, 0.75))  # junction W
	_add_fixture(Vector3(  6, yf,  18), Color(0.90, 0.85, 0.75))  # junction E
	_add_fixture(Vector3(-12, yf,  18), Color(0.70, 0.75, 0.95))  # corr_w
	_add_fixture(Vector3(-18, yf,  16), Color(0.45, 0.40, 1.00))  # music N — blue
	_add_fixture(Vector3(-18, yf,  22), Color(0.40, 0.36, 1.00))  # music S — blue
	_add_fixture(Vector3(-18, yf,  26), Color(0.70, 0.10, 0.05))  # dark_side — red
	_add_fixture(Vector3( 12, yf,  18), Color(1.00, 0.55, 0.30))  # corr_e — orange
	_add_fixture(Vector3( 18, yf,  15), Color(1.00, 0.10, 0.05))  # monster N — red
	_add_fixture(Vector3( 18, yf,  21), Color(1.00, 0.08, 0.04))  # monster S — red
	_add_fixture(Vector3(  0, yf,  26), Color(0.80, 0.78, 0.70))  # corr_s
	_add_fixture(Vector3( -4, yf,  36), Color(1.00, 0.78, 0.50))  # deposit W
	_add_fixture(Vector3(  4, yf,  36), Color(1.00, 0.78, 0.50))  # deposit E
	_add_fixture(Vector3(  0, yf,  36), Color(1.00, 0.82, 0.55))  # deposit center
	_add_fixture(Vector3(  0, yf,  46), Color(0.65, 0.80, 1.00))  # corr_exit
	_add_fixture(Vector3(  0, yf,  54), Color(0.40, 1.00, 0.45))  # exit — green


func _add_fixture(pos: Vector3, color: Color) -> void:
	var mat_glow := StandardMaterial3D.new()
	mat_glow.albedo_color               = color * 0.20
	mat_glow.emission_enabled           = true
	mat_glow.emission                   = color
	mat_glow.emission_energy_multiplier = 0.40
	_add_deco_box(pos, Vector3(0.50, 0.04, 0.50), mat_glow)
	_add_deco_box(Vector3(pos.x, pos.y + 0.05, pos.z),
			Vector3(0.56, 0.06, 0.56), _mat_trim)


# ══════════════════════════════════════════════════════════════════════════════
# Gameplay objects
# ══════════════════════════════════════════════════════════════════════════════

func _spawn_items() -> void:
	# Music Box — center of music room (cx=-18, cz=18, d=12 → spans z:12–24)
	var mb := MusicBoxScript.new()
	mb.position = Vector3(-18.0, 0.9, 16.0)
	add_child(mb)

	# Crying Doll — mid corridor N (cz=9, spans z:4–14)
	var cd := CryingDollScript.new()
	cd.position = Vector3(0.0, 0.5, 9.0)
	add_child(cd)

	# Golden Idol — junction NW, against north wall
	var gi := GoldenIdolScript.new()
	gi.position = Vector3(-8.0, 1.1, 15.5)
	add_child(gi)

	# Heavy Safe — south-east of monster room (cx=18, cz=18, d=12 → east x=22)
	var hs := HeavySafeScript.new()
	hs.position = Vector3(21.0, 0.5, 21.0)
	add_child(hs)


func _spawn_deposit_machine() -> void:
	var dm := DepositMachineScript.new()
	dm.position = Vector3(0.0, 0.0, 36.0)
	add_child(dm)


func _spawn_exit_door() -> void:
	var door := ExitDoorScript.new()
	# South wall of exit room: cz=54, d=8 → south face at z=58. Door just inside.
	door.position = Vector3(0.0, 0.0, 57.6)
	add_child(door)


func _spawn_hide_spots() -> void:
	# [position, yaw_radians] — opening faces local -Z after rotation,
	# so yaw aims the alcove mouth into the room.
	var spots := [
		[Vector3( -4.0, 0.0, 14.6),  PI],          # junction N wall → opens south
		[Vector3(  7.4, 0.0, 36.5),  PI * 0.5],    # deposit E wall → opens west
		[Vector3( -7.4, 0.0, 38.5), -PI * 0.5],    # deposit W wall → opens east
		[Vector3(-20.0, 0.0, 12.7),  PI],           # music N wall → opens south
		[Vector3( -5.3, 0.0, 54.0), -PI * 0.5],    # exit W wall → opens east
		[Vector3(  4.7, 0.0,  0.0), -PI * 0.5],    # utility W wall → opens east
		[Vector3(-21.3, 0.0, 26.0),  PI * 0.5],    # dark_side W wall → opens east
	]
	for s in spots:
		var spot := HideSpotScript.new()
		spot.position   = s[0]
		spot.rotation.y = s[1]
		add_child(spot)


# ── Hazard floor markings ─────────────────────────────────────────────────────

func _add_hazard_markings() -> void:
	var y := 0.012   # 12 mm proud of floor surface

	# Start room — warning border at north door threshold
	_add_deco_box(Vector3( 0.0, y, -3.5), Vector3(6.0, 0.01, 0.18), _qHazard)

	# Corridor N — twin direction stripes (south toward junction)
	_add_deco_box(Vector3( 0.6, y,  9.0), Vector3(0.18, 0.01, 3.5), _qHazard)
	_add_deco_box(Vector3(-0.6, y,  9.0), Vector3(0.18, 0.01, 3.5), _qHazard)

	# Junction — cross marking at centre
	_add_deco_box(Vector3( 0.0, y, 18.0), Vector3(8.0, 0.01, 0.18), _qHazard)
	_add_deco_box(Vector3( 0.0, y, 18.0), Vector3(0.18, 0.01, 6.0), _qHazard)

	# Corridor W — stripe leading to music room
	_add_deco_box(Vector3(-12.0, y, 18.0), Vector3(3.5, 0.01, 0.18), _qHazard)

	# Corridor E — stripe leading to monster room
	_add_deco_box(Vector3( 12.0, y, 18.0), Vector3(3.5, 0.01, 0.18), _qHazard)

	# Corridor S — twin direction stripes (south toward deposit)
	_add_deco_box(Vector3( 0.6, y, 26.0), Vector3(0.18, 0.01, 3.5), _qHazard)
	_add_deco_box(Vector3(-0.6, y, 26.0), Vector3(0.18, 0.01, 3.5), _qHazard)

	# Deposit room — approach lane to machine (machine at z=36)
	_add_deco_box(Vector3( 0.0, y, 33.5), Vector3(1.20, 0.01, 4.0), _qHazard)
	_add_deco_box(Vector3(-2.2, y, 33.5), Vector3(0.18, 0.01, 4.0), _qHazard)
	_add_deco_box(Vector3( 2.2, y, 33.5), Vector3(0.18, 0.01, 4.0), _qHazard)

	# Corridor Exit — twin direction stripes (south toward exit)
	_add_deco_box(Vector3( 0.6, y, 46.0), Vector3(0.18, 0.01, 3.5), _qHazard)
	_add_deco_box(Vector3(-0.6, y, 46.0), Vector3(0.18, 0.01, 3.5), _qHazard)
