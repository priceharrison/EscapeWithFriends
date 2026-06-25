# One-time offline LEVEL LAYOUT tool for Escape With Friends (M1.5 polish).
# Produces a single FIXED maze baked into levels/test_level_1.tscn.
# The game has NO runtime procedural generation — every playthrough is identical.
# Re-run only to author a new fixed layout (deterministic via the seed).
# NOTE: PowerShell variables are case-insensitive, so parameter names avoid
# single letters that collide with loop counters ($r, $c, ...).

[System.Threading.Thread]::CurrentThread.CurrentCulture = [System.Globalization.CultureInfo]::InvariantCulture
$ErrorActionPreference = 'Stop'
$proj = 'C:\Users\benja\OneDrive\Documents\escape-with-friends-updated'

# ── Maze parameters ────────────────────────────────────────────────────────────
$NW = 8; $NH = 11          # rooms wide / tall (bushier, more route choices)
$CORR = 3.0; $WALLT = 0.6  # corridor width / wall thickness (metres)
$HGT = 2.4                 # wall height
$seed = 20240714
$rng = [System.Random]::new($seed)
$cols = 2 * $NW + 1; $rows = 2 * $NH + 1

# ── Grid geometry: rooms at ODD indices (size CORR), walls at EVEN (size WALLT) ─
$xsz = New-Object 'double[]' $cols; $zsz = New-Object 'double[]' $rows
for ($i = 0; $i -lt $cols; $i++) { $xsz[$i] = ($i % 2 -eq 1) ? $CORR : $WALLT }
for ($i = 0; $i -lt $rows; $i++) { $zsz[$i] = ($i % 2 -eq 1) ? $CORR : $WALLT }
$xs = New-Object 'double[]' $cols; $zs = New-Object 'double[]' $rows
$acc = 0.0; for ($i = 0; $i -lt $cols; $i++) { $xs[$i] = $acc + $xsz[$i] / 2; $acc += $xsz[$i] }
$totW = $acc; for ($i = 0; $i -lt $cols; $i++) { $xs[$i] -= $totW / 2 }
$accz = 0.0; $southZ = -4.0
for ($i = 0; $i -lt $rows; $i++) { $zs[$i] = $southZ - ($accz + $zsz[$i] / 2); $accz += $zsz[$i] }

function RoomCol($rc) { return 2 * $rc + 1 }
function RoomRow($rr) { return 2 * $rr + 1 }
function WallKey($rc1, $rr1, $rc2, $rr2) { return "$($rc1 + $rc2 + 1),$($rr1 + $rr2 + 1)" }

# ── Room degree (defined early; used by the braid below) ───────────────────────
function RoomDegree($rc, $rr) {
    $deg = 0
    foreach ($d in @(@(1, 0), @(-1, 0), @(0, 1), @(0, -1))) {
        $nc = $rc + $d[0]; $nr = $rr + $d[1]
        if ($nc -ge 0 -and $nc -lt $NW -and $nr -ge 0 -and $nr -lt $NH) {
            if ($opened.ContainsKey((WallKey $rc $rr $nc $nr))) { $deg++ }
        }
    }
    return $deg
}

# ── Randomized Kruskal carve (bushier base than backtracker) ────────────────────
$opened = @{}
$parent = @{}
for ($cc = 0; $cc -lt $NW; $cc++) { for ($rr = 0; $rr -lt $NH; $rr++) { $parent["$cc,$rr"] = "$cc,$rr" } }
function FindRoot([string]$x) { while ($parent[$x] -ne $x) { $x = $parent[$x] }; return $x }
$edges = New-Object 'System.Collections.Generic.List[int[]]'
for ($cc = 0; $cc -lt $NW; $cc++) {
    for ($rr = 0; $rr -lt $NH; $rr++) {
        if ($cc + 1 -lt $NW) { $edges.Add(@($cc, $rr, ($cc + 1), $rr)) }   # NOTE: ($cc+1) parens are load-bearing
        if ($rr + 1 -lt $NH) { $edges.Add(@($cc, $rr, $cc, ($rr + 1))) }
    }
}
for ($i = $edges.Count - 1; $i -gt 0; $i--) { $j = $rng.Next($i + 1); $t = $edges[$i]; $edges[$i] = $edges[$j]; $edges[$j] = $t }
foreach ($e in $edges) {
    $ra = FindRoot "$($e[0]),$($e[1])"; $rb = FindRoot "$($e[2]),$($e[3])"
    if ($ra -ne $rb) { $parent[$ra] = $rb; $opened[(WallKey $e[0] $e[1] $e[2] $e[3])] = $true }
}

# ── Extra loops: open ~22% of still-closed inner walls → MANY junctions/forks ───
# (Kruskal + braid alone leaves long deg-2 corridors; this is what kills linearity.)
for ($cc = 0; $cc -lt $NW; $cc++) {
    for ($rr = 0; $rr -lt $NH; $rr++) {
        foreach ($d in @(@(1, 0), @(0, 1))) {
            $nc = $cc + $d[0]; $nr = $rr + $d[1]
            if ($nc -lt $NW -and $nr -lt $NH) {
                $wk = WallKey $cc $rr $nc $nr
                if (-not $opened.ContainsKey($wk) -and $rng.NextDouble() -lt 0.22) { $opened[$wk] = $true }
            }
        }
    }
}

# ── Braid: remove most dead-ends → loops/junctions everywhere ───────────────────
$keepDeadEnds = 6
$reservedRooms = @{ "3,0" = $true; "3,1" = $true; "1,3" = $true; "6,3" = $true; "3,6" = $true; "3,9" = $true; "3,10" = $true }   # spawn/tractor/power/fuel/barn/cage/gate
$deList = New-Object 'System.Collections.Generic.List[int[]]'
for ($cc = 0; $cc -lt $NW; $cc++) {
    for ($rr = 0; $rr -lt $NH; $rr++) {
        if ((RoomDegree $cc $rr) -le 1 -and -not $reservedRooms.ContainsKey("$cc,$rr")) { $deList.Add(@($cc, $rr)) }
    }
}
for ($i = $deList.Count - 1; $i -gt 0; $i--) { $j = $rng.Next($i + 1); $t = $deList[$i]; $deList[$i] = $deList[$j]; $deList[$j] = $t }
$keptDeadEnds = @{}
$kept = 0
foreach ($cell in $deList) {
    $rc = $cell[0]; $rr = $cell[1]
    if ((RoomDegree $rc $rr) -gt 1) { continue }                       # already opened by a neighbour's braid
    if ($kept -lt $keepDeadEnds) { $keptDeadEnds["$rc,$rr"] = $true; $kept++; continue }
    $cand = New-Object 'System.Collections.Generic.List[int[]]'
    foreach ($d in @(@(1, 0), @(-1, 0), @(0, 1), @(0, -1))) {
        $nc = $rc + $d[0]; $nr = $rr + $d[1]
        if ($nc -ge 0 -and $nc -lt $NW -and $nr -ge 0 -and $nr -lt $NH -and -not $opened.ContainsKey((WallKey $rc $rr $nc $nr))) { $cand.Add(@($nc, $nr)) }
    }
    if ($cand.Count -gt 0) { $n = $cand[$rng.Next($cand.Count)]; $opened[(WallKey $rc $rr $n[0] $n[1])] = $true }
}

# ── Force-open two central return-corridor passages for the closeable gates ─────
$opened[(WallKey 3 2 3 3)] = $true
$opened[(WallKey 3 7 3 8)] = $true

# ── Degree histogram (verify the maze is bushy, not linear) ────────────────────
$hist = @{ 1 = 0; 2 = 0; 3 = 0; 4 = 0 }
for ($cc = 0; $cc -lt $NW; $cc++) { for ($rr = 0; $rr -lt $NH; $rr++) { $hd = RoomDegree $cc $rr; if ($hist.ContainsKey($hd)) { $hist[$hd]++ } } }
$junc = $hist[3] + $hist[4]
Write-Host "Degree hist: deg1=$($hist[1]) deg2=$($hist[2]) deg3=$($hist[3]) deg4=$($hist[4])  junctions(deg>=3)=$junc / $($NW * $NH)"

# ── Carve clearings (open every grid cell inside a room block) ──────────────────
$cleared = @{}
function CarveBlock($a, $b, $cc, $dd) {
    for ($gc = (RoomCol $a); $gc -le (RoomCol $b); $gc++) {
        for ($gr = (RoomRow $cc); $gr -le (RoomRow $dd); $gr++) { $cleared["$gc,$gr"] = $true }
    }
}
CarveBlock 2 4 0 1      # tractor yard (spawn + tractor + extraction)
CarveBlock 0 2 3 4      # Power station clearing (west)
CarveBlock 5 7 3 4      # Fuel station clearing (east)
CarveBlock 2 4 5 6      # barn clearing (mid loot landmark)
CarveBlock 2 4 9 10     # Exit Gate yard (deepest, north)

# ── BFS for monster patrol route + connectivity check ──────────────────────────
# (RoomDegree is defined earlier, before the braid.)
function Neighbors($rc, $rr) {
    $out = New-Object 'System.Collections.Generic.List[int[]]'
    foreach ($d in @(@(1, 0), @(-1, 0), @(0, 1), @(0, -1))) {
        $nc = $rc + $d[0]; $nr = $rr + $d[1]
        if ($nc -ge 0 -and $nc -lt $NW -and $nr -ge 0 -and $nr -lt $NH -and $opened.ContainsKey((WallKey $rc $rr $nc $nr))) { $out.Add(@($nc, $nr)) }
    }
    return $out
}
function BFSPath($sc, $sr, $tc, $tr) {
    $prev = @{}; $q = New-Object 'System.Collections.Generic.Queue[int[]]'
    $q.Enqueue(@($sc, $sr)); $prev["$sc,$sr"] = "ROOT"
    while ($q.Count -gt 0) {
        $u = $q.Dequeue()
        if ($u[0] -eq $tc -and $u[1] -eq $tr) { break }
        foreach ($n in (Neighbors $u[0] $u[1])) {
            $kk = "$($n[0]),$($n[1])"
            if (-not $prev.ContainsKey($kk)) { $prev[$kk] = "$($u[0]),$($u[1])"; $q.Enqueue($n) }
        }
    }
    $path = New-Object 'System.Collections.Generic.List[int[]]'
    $ck = "$tc,$tr"
    if (-not $prev.ContainsKey($ck)) { return $path }
    while ($ck -ne "ROOT") { $p = $ck.Split(','); $path.Insert(0, @([int]$p[0], [int]$p[1])); $ck = $prev[$ck] }
    return $path
}
$reach = @{}; $q = New-Object 'System.Collections.Generic.Queue[int[]]'
$q.Enqueue(@(3, 0)); $reach["3,0"] = $true
while ($q.Count -gt 0) { $u = $q.Dequeue(); foreach ($n in (Neighbors $u[0] $u[1])) { $kk = "$($n[0]),$($n[1])"; if (-not $reach.ContainsKey($kk)) { $reach[$kk] = $true; $q.Enqueue($n) } } }
$reachCount = $reach.Count
Write-Host "Rooms reachable from spawn: $reachCount / $($NW * $NH)"
Write-Host ("Power (1,3) reachable:  " + $(if ($reach.ContainsKey('1,3')) { 'YES' } else { 'NO !!!' }))
Write-Host ("Fuel (6,3) reachable:   " + $(if ($reach.ContainsKey('6,3')) { 'YES' } else { 'NO !!!' }))
Write-Host ("Gate (3,10) reachable:  " + $(if ($reach.ContainsKey('3,10')) { 'YES' } else { 'NO !!!' }))
Write-Host ("Tractor (3,1) reachable:" + $(if ($reach.ContainsKey('3,1')) { 'YES' } else { 'NO !!!' }))

# ── Emit ───────────────────────────────────────────────────────────────────────
$sb = New-Object System.Text.StringBuilder
function L($s) { [void]$sb.AppendLine($s) }
function Tf($sx, $sy, $sz, $ox, $oy, $oz) { return "Transform3D($sx, 0, 0, 0, $sy, 0, 0, 0, $sz, $ox, $oy, $oz)" }

$floorMidZ = ($zs[0] + $zs[$rows - 1]) / 2
$floorDepth = ($zs[0] - $zs[$rows - 1]) + 8
$floorWidth = $totW + 8

L '[gd_scene load_steps=33 format=3 uid="uid://dk00muipxai51"]'
L ''
L '[ext_resource type="PackedScene" uid="uid://player" path="res://core/player/player.tscn" id="1_player"]'
L '[ext_resource type="Script" path="res://core/extraction/extraction_zone.gd" id="2_extract"]'
L '[ext_resource type="PackedScene" uid="uid://chaser001" path="res://core/monsters/chaser.tscn" id="3_chaser"]'
L '[ext_resource type="PackedScene" uid="uid://corncluster01" path="res://core/props/corn_cluster.tscn" id="4_corn"]'
L '[ext_resource type="PackedScene" uid="uid://scarecrow01" path="res://core/props/scarecrow.tscn" id="5_scare"]'
L '[ext_resource type="PackedScene" uid="uid://tractor01" path="res://core/props/tractor.tscn" id="6_tractor"]'
L '[ext_resource type="PackedScene" uid="uid://mazewall01" path="res://core/props/maze_wall.tscn" id="7_wall"]'
L '[ext_resource type="PackedScene" uid="uid://windmill01" path="res://core/props/windmill.tscn" id="8_mill"]'
L '[ext_resource type="PackedScene" uid="uid://barn01" path="res://core/props/barn.tscn" id="9_barn"]'
L '[ext_resource type="PackedScene" uid="uid://moneypickup01" path="res://core/loot/money_pickup.tscn" id="10_money"]'
L '[ext_resource type="PackedScene" uid="uid://gamehud01" path="res://core/ui/game_hud.tscn" id="11_hud"]'
L '[ext_resource type="PackedScene" uid="uid://ambientaudio01" path="res://core/audio/ambient_audio.tscn" id="12_amb"]'
L '[ext_resource type="PackedScene" uid="uid://batterypickup01" path="res://core/loot/battery_pickup.tscn" id="13_battery"]'
L '[ext_resource type="Script" path="res://core/escape/escape_chain.gd" id="14_chain"]'
L '[ext_resource type="PackedScene" uid="uid://station01" path="res://core/stations/station.tscn" id="15_station"]'
L '[ext_resource type="PackedScene" uid="uid://recoverycage01" path="res://core/stations/recovery_cage.tscn" id="16_cage"]'
L '[ext_resource type="PackedScene" uid="uid://closeablegate01" path="res://core/props/closeable_gate.tscn" id="17_gate"]'
L ''
L '[sub_resource type="FastNoiseLite" id="FNL_GroundAlbedo"]'
L 'noise_type = 3'
L 'frequency = 0.018'
L 'fractal_type = 1'
L 'fractal_octaves = 5'
L 'cellular_distance_function = 1'
L 'cellular_return_type = 1'
L 'cellular_jitter = 1.0'
L 'domain_warp_enabled = true'
L 'domain_warp_amplitude = 35.0'
L 'domain_warp_frequency = 0.03'
L ''
L '[sub_resource type="FastNoiseLite" id="FNL_GroundDetail"]'
L 'noise_type = 2'
L 'frequency = 0.12'
L 'fractal_type = 1'
L 'fractal_octaves = 4'
L 'fractal_gain = 0.55'
L ''
L '[sub_resource type="NoiseTexture2D" id="NT_GroundAlbedo"]'
L 'width = 512'
L 'height = 512'
L 'generate_mipmaps = true'
L 'seamless = true'
L 'seamless_blend_skirt = 0.25'
L 'noise = SubResource("FNL_GroundAlbedo")'
L ''
L '[sub_resource type="NoiseTexture2D" id="NT_GroundNormal"]'
L 'width = 512'
L 'height = 512'
L 'generate_mipmaps = true'
L 'seamless = true'
L 'seamless_blend_skirt = 0.25'
L 'as_normal_map = true'
L 'bump_strength = 6.0'
L 'noise = SubResource("FNL_GroundDetail")'
L ''
L '[sub_resource type="NoiseTexture2D" id="NT_GroundRough"]'
L 'width = 256'
L 'height = 256'
L 'generate_mipmaps = true'
L 'seamless = true'
L 'noise = SubResource("FNL_GroundDetail")'
L ''
L '[sub_resource type="StandardMaterial3D" id="Mat_Dirt"]'
L 'albedo_color = Color(0.30, 0.25, 0.18, 1)'
L 'albedo_texture = SubResource("NT_GroundAlbedo")'
L 'roughness = 1.0'
L 'roughness_texture = SubResource("NT_GroundRough")'
L 'roughness_texture_channel = 0'
L 'normal_enabled = true'
L 'normal_scale = 1.4'
L 'normal_texture = SubResource("NT_GroundNormal")'
L 'ao_enabled = true'
L 'ao_texture = SubResource("NT_GroundRough")'
L 'ao_texture_channel = 0'
L 'ao_light_affect = 0.4'
L 'uv1_triplanar = true'
L 'uv1_world_triplanar = true'
L 'uv1_scale = Vector3(0.35, 0.35, 0.35)'
L 'uv1_triplanar_sharpness = 1.0'
L 'texture_filter = 3'
L 'texture_repeat = true'
L ''
L '[sub_resource type="StandardMaterial3D" id="Mat_CrateWood"]'
L 'albedo_color = Color(0.34, 0.24, 0.14, 1)'
L 'albedo_texture = SubResource("NT_GroundAlbedo")'
L 'roughness = 0.85'
L 'normal_enabled = true'
L 'normal_scale = 0.8'
L 'normal_texture = SubResource("NT_GroundNormal")'
L 'uv1_triplanar = true'
L 'uv1_world_triplanar = true'
L 'uv1_scale = Vector3(0.9, 0.9, 0.9)'
L 'texture_filter = 3'
L 'texture_repeat = true'
L ''
L '[sub_resource type="StandardMaterial3D" id="Mat_ZoneMarker"]'
L 'albedo_color = Color(0.05, 0.7, 0.2, 1)'
L 'emission_enabled = true'
L 'emission = Color(0.05, 0.55, 0.15, 1)'
L 'emission_energy_multiplier = 0.9'
L 'roughness = 0.5'
L ''
L '[sub_resource type="StandardMaterial3D" id="Mat_Moon"]'
L 'shading_mode = 0'
L 'albedo_color = Color(0.85, 0.88, 1.0, 1)'
L 'emission_enabled = true'
L 'emission = Color(0.8, 0.85, 1.0, 1)'
L 'emission_energy_multiplier = 3.2'
L ''
L '[sub_resource type="BoxMesh" id="BoxMesh_unit"]'
L 'size = Vector3(1, 1, 1)'
L ''
L '[sub_resource type="BoxShape3D" id="BoxShape_unit"]'
L 'size = Vector3(1, 1, 1)'
L ''
L '[sub_resource type="BoxShape3D" id="BoxShape_trigger"]'
L 'size = Vector3(6, 3, 6)'
L ''
L '[sub_resource type="BoxMesh" id="BoxMesh_marker"]'
L 'size = Vector3(6, 0.02, 6)'
L ''
L '[sub_resource type="SphereMesh" id="SphereMesh_moon"]'
L 'radius = 4.0'
L 'height = 8.0'
L ''
L '[sub_resource type="Environment" id="Env_Night"]'
L 'background_mode = 1'
L 'background_color = Color(0.008, 0.012, 0.024, 1)'
L 'ambient_light_source = 2'
L 'ambient_light_color = Color(0.04, 0.055, 0.1, 1)'
L 'ambient_light_energy = 0.225'
L 'tonemap_mode = 4'
L 'tonemap_exposure = 1.25'
L 'tonemap_white = 5.0'
L 'ssao_enabled = true'
L 'ssao_radius = 0.5'
L 'ssao_intensity = 1.0'
L 'ssao_power = 1.2'
L 'ssao_detail = 0.5'
L 'ssao_horizon = 0.06'
L 'ssao_sharpness = 0.98'
L 'ssil_enabled = false'
L 'glow_enabled = true'
L 'glow_normalized = false'
L 'glow_intensity = 0.7'
L 'glow_strength = 1.0'
L 'glow_bloom = 0.1'
L 'glow_blend_mode = 1'
L 'glow_hdr_threshold = 1.0'
L 'glow_hdr_scale = 2.0'
L 'glow_hdr_luminance_cap = 12.0'
L 'fog_enabled = true'
L 'fog_mode = 0'
L 'fog_light_color = Color(0.045, 0.06, 0.085, 1)'
L 'fog_light_energy = 0.3'
L 'fog_sun_scatter = 0.0'
L 'fog_density = 0.045'
L 'fog_aerial_perspective = 0.5'
L 'fog_sky_affect = 0.7'
L 'volumetric_fog_enabled = true'
L 'volumetric_fog_density = 0.028'
L 'volumetric_fog_albedo = Color(0.5, 0.58, 0.72, 1)'
L 'volumetric_fog_emission = Color(0.01, 0.015, 0.03, 1)'
L 'volumetric_fog_emission_energy = 0.0'
L 'volumetric_fog_gi_inject = 0.1'
L 'volumetric_fog_anisotropy = 0.55'
L 'volumetric_fog_length = 32.0'
L 'volumetric_fog_detail_spread = 2.0'
L 'volumetric_fog_ambient_inject = 0.08'
L 'volumetric_fog_sky_affect = 0.4'
L 'volumetric_fog_temporal_reprojection_enabled = true'
L 'volumetric_fog_temporal_reprojection_amount = 0.9'
L 'adjustment_enabled = true'
L 'adjustment_brightness = 1.12'
L 'adjustment_contrast = 1.18'
L 'adjustment_saturation = 0.8'
L ''
L '[node name="Test Level 1" type="Node3D"]'
L ''
L '[node name="WorldEnvironment" type="WorldEnvironment" parent="."]'
L 'environment = SubResource("Env_Night")'
L ''
L '[node name="MoonLight" type="DirectionalLight3D" parent="."]'
L 'transform = Transform3D(1, 0, 0, 0, 0.574, 0.819, 0, -0.819, 0.574, 0, 14, -16)'
L 'light_color = Color(0.4, 0.5, 0.82, 1)'
L 'light_energy = 0.38'
L 'light_indirect_energy = 0.12'
L 'light_volumetric_fog_energy = 0.35'
L 'shadow_enabled = false'
L ''
L "[node name=`"Moon`" type=`"MeshInstance3D`" parent=`".`"]"
L "transform = $(Tf 1 1 1 12 18 ($floorMidZ - 26))"
L 'mesh = SubResource("SphereMesh_moon")'
L 'surface_material_override/0 = SubResource("Mat_Moon")'
L ''
L '[node name="Floor" type="MeshInstance3D" parent="."]'
L "transform = $(Tf $floorWidth 0.1 $floorDepth 0 -0.05 $floorMidZ)"
L 'mesh = SubResource("BoxMesh_unit")'
L 'surface_material_override/0 = SubResource("Mat_Dirt")'
L ''
L '[node name="StaticBody3D" type="StaticBody3D" parent="Floor"]'
L ''
L '[node name="CollisionShape3D" type="CollisionShape3D" parent="Floor/StaticBody3D"]'
L 'shape = SubResource("BoxShape_unit")'
L ''

# Walls
$wallIdx = 0; $cornCells = New-Object 'System.Collections.Generic.List[string]'
for ($c = 0; $c -lt $cols; $c++) {
    for ($r = 0; $r -lt $rows; $r++) {
        if (($c % 2 -eq 1) -and ($r % 2 -eq 1)) { continue }   # room cell
        $k = "$c,$r"
        if ($opened.ContainsKey($k) -or $cleared.ContainsKey($k)) { continue }
        L "[node name=`"W$wallIdx`" parent=`".`" instance=ExtResource(`"7_wall`")]"
        L "transform = $(Tf $xsz[$c] $HGT $zsz[$r] $xs[$c] ($HGT / 2) $zs[$r])"
        L ''
        $wallIdx++
        if (($c % 2 -eq 0) -ne ($r % 2 -eq 0)) { $cornCells.Add("$c,$r") }
    }
}
Write-Host "Emitted $wallIdx wall segments."

# Helper: a uniformly-scaled corn transform with a 90°-stepped Y-rotation chosen by
# $rotIdx (0..3), positioned at ($px,0,$pz). Pure math — emits NO $rng draws.
function CornTf($scl, $rotIdx, $px, $pz) {
    $n = -$scl
    switch ($rotIdx % 4) {
        0 { return "Transform3D($scl, 0, 0, 0, $scl, 0, 0, 0, $scl, $px, 0, $pz)" }
        1 { return "Transform3D(0, 0, $n, 0, $scl, 0, $scl, 0, 0, $px, 0, $pz)" }
        2 { return "Transform3D($n, 0, 0, 0, $scl, 0, 0, 0, $n, $px, 0, $pz)" }
        3 { return "Transform3D(0, 0, $scl, 0, $scl, 0, $n, 0, 0, $px, 0, $pz)" }
    }
}

# Corn decoration on ~30% of corridor-facing wall cells. The 0.3 KEEP threshold and the
# two $rng draws per cell ($rng.NextDouble() gate + $s) are UNCHANGED, so the downstream
# loot/battery $rng sequence stays byte-identical. To make corn read as TALL DEAD ROWS
# (concept hero shot) instead of lone stalks, every KEPT cell now also emits two extra
# clump siblings — offset ALONG the cell's corridor axis (never into the path centre) at
# fixed position-derived distances, with deterministic Y-rotation and height taper. All
# extra geometry derives only from $s (already drawn) and (c,r) — NO new $rng calls.
$cornIdx = 0
foreach ($cell in $cornCells) {
    if ($rng.NextDouble() -gt 0.3) { continue }
    $p = $cell.Split(','); $c = [int]$p[0]; $r = [int]$p[1]
    $s = 1.0 + $rng.NextDouble() * 0.2
    $cx = $xs[$c]; $cz = $zs[$r]

    # Primary stalk (unchanged placement: cell centre, rotation by (c+r)%4).
    L "[node name=`"Corn$cornIdx`" parent=`".`" instance=ExtResource(`"4_corn`")]"
    L "transform = $(CornTf $s (($c + $r) % 4) $cx $cz)"
    L ''
    $cornIdx++

    # Two clump siblings forming a short row PARALLEL to the path edge. Offset axis is the
    # cell's corridor axis: c odd -> corridor runs in X (offset X); else corridor runs in Z.
    # Distances 0.85 m keep each ~0.4 m-radius cluster inside the 1.5 m corridor half-extent
    # and clear of the perpendicular walkway. Heights taper from $s for silhouette variety.
    $cornFacingX = ($c % 2 -eq 1)
    $sTall = $s * 1.18                                  # one taller stalk for a ragged skyline
    $sLow = $s * 0.86                                  # one shorter, all from the drawn $s
    if ($cornFacingX) {
        $axL = CornTf $sTall (($c + $r + 1) % 4) ($cx - 0.85) $cz
        $axR = CornTf $sLow  (($c + $r + 3) % 4) ($cx + 0.85) $cz
    }
    else {
        $axL = CornTf $sTall (($c + $r + 1) % 4) $cx ($cz - 0.85)
        $axR = CornTf $sLow  (($c + $r + 3) % 4) $cx ($cz + 0.85)
    }
    L "[node name=`"Corn$cornIdx`" parent=`".`" instance=ExtResource(`"4_corn`")]"
    L "transform = $axL"
    L ''
    $cornIdx++
    L "[node name=`"Corn$cornIdx`" parent=`".`" instance=ExtResource(`"4_corn`")]"
    L "transform = $axR"
    L ''
    $cornIdx++
}

# Landmarks
$barnX = $xs[(RoomCol 3)]; $barnZ = $zs[(RoomRow 6)]
L "[node name=`"Barn`" parent=`".`" instance=ExtResource(`"9_barn`")]"
L "transform = $(Tf 1 1 1 $barnX 0 $barnZ)"
L ''
L "[node name=`"Windmill`" parent=`".`" instance=ExtResource(`"8_mill`")]"
L "transform = $(Tf 1 1 1 ($xs[0] - 4) 0 $zs[(RoomRow 2)])"
L ''
$scareRooms = @(@(1, 1), @(6, 4), @(1, 7), @(6, 9))
# Each scarecrow faces a different cardinal direction ($si selects a 90°-stepped Y-rotation,
# reusing CornTf — which emits the SAME basis form the old hand-written $scareBasis did).
# Per-scarecrow uniform scale breaks the "four identical posts" read so the player must
# second-guess which silhouette is the monster. Deterministic by index — draws NO $rng,
# so the downstream loot/battery sequence stays byte-identical (gameplay placement unchanged).
$scareScale = @(0.92, 1.08, 1.0, 1.12)
for ($si = 0; $si -lt $scareRooms.Count; $si++) {
    $sr = $scareRooms[$si]
    $sx = $xs[(RoomCol $sr[0])]; $sz = $zs[(RoomRow $sr[1])]
    L "[node name=`"Scarecrow$si`" parent=`".`" instance=ExtResource(`"5_scare`")]"
    L "transform = $(CornTf $scareScale[$si] $si $sx $sz)"
    L ''
}

# Reactive crates
$crateRooms = @(@(2, 1), @(4, 2), @(1, 4), @(5, 3), @(2, 7), @(6, 8), @(4, 9)); $ci = 0
foreach ($cr in $crateRooms) {
    $cx = $xs[(RoomCol $cr[0])]; $cz = $zs[(RoomRow $cr[1])]
    L "[node name=`"Crate$ci`" type=`"RigidBody3D`" parent=`".`"]"
    L "transform = $(Tf 0.6 0.6 0.6 $cx 0.31 $cz)"
    L 'mass = 5.0'
    L ''
    L "[node name=`"MeshInstance3D`" type=`"MeshInstance3D`" parent=`"Crate$ci`"]"
    L 'mesh = SubResource("BoxMesh_unit")'
    L 'surface_material_override/0 = SubResource("Mat_CrateWood")'
    L ''
    L "[node name=`"CollisionShape3D`" type=`"CollisionShape3D`" parent=`"Crate$ci`"]"
    L 'shape = SubResource("BoxShape_unit")'
    L ''
    $ci++
}

# Loot: dead-ends + barn + extraction yard
$mi = 0; $total = 0
function Money($x, $z, $v) {
    L "[node name=`"Money$script:mi`" parent=`".`" instance=ExtResource(`"10_money`")]"
    L "transform = $(Tf 1 1 1 $x 0.0 $z)"
    L "value = $v"
    L ''
    $script:mi++; $script:total += $v
}
$reserved = @{ "3,0" = $true; "3,1" = $true; "1,3" = $true; "1,4" = $true; "6,3" = $true; "3,6" = $true; "3,9" = $true; "3,10" = $true }   # spawn/tractor/stations/cages/barn/gate
$lootCells = @{ "3,6" = $true; "2,9" = $true; "4,9" = $true }    # cells with explicit stashes (avoid double-placing)

# BFS distance-from-spawn over the braided graph (drives "far" jackpots)
$dist = @{}; $dq = New-Object 'System.Collections.Generic.Queue[int[]]'
$dq.Enqueue(@(3, 0)); $dist["3,0"] = 0
while ($dq.Count -gt 0) {
    $u = $dq.Dequeue(); $du = $dist["$($u[0]),$($u[1])"]
    foreach ($n in (Neighbors $u[0] $u[1])) {
        $kk = "$($n[0]),$($n[1])"
        if (-not $dist.ContainsKey($kk)) { $dist[$kk] = $du + 1; $dq.Enqueue($n) }
    }
}

# 1) Jackpots in the kept dead-ends.
# Sort the keys: .NET randomizes string hash codes per process launch, so raw
# [hashtable].Keys order varies run-to-run, which permuted which dead-end got which
# random jackpot value (total/positions/multiset stayed identical, but the level was
# not byte-reproducible). Sorting restores the generator's deterministic contract.
foreach ($k in ($keptDeadEnds.Keys | Sort-Object)) {
    if ($reserved.ContainsKey($k)) { continue }
    $p = $k.Split(','); $rc = [int]$p[0]; $rr = [int]$p[1]
    Money $xs[(RoomCol $rc)] $zs[(RoomRow $rr)] (800 + $rng.Next(7) * 100)   # dead-end jackpot
    $lootCells["$rc,$rr"] = $true
}

# 2) Extra jackpots in the farthest deg<=2 rooms (rewards deep exploration)
$farRooms = New-Object 'System.Collections.Generic.List[object]'
for ($rc = 0; $rc -lt $NW; $rc++) {
    for ($rr = 0; $rr -lt $NH; $rr++) {
        $key = "$rc,$rr"
        if ($reserved.ContainsKey($key) -or $keptDeadEnds.ContainsKey($key)) { continue }
        if (-not $dist.ContainsKey($key)) { continue }
        if ((RoomDegree $rc $rr) -le 2) { $farRooms.Add([pscustomobject]@{ C = $rc; R = $rr; D = $dist[$key] }) }
    }
}
$farRooms = $farRooms | Sort-Object -Property D -Descending
$jackTaken = 0
foreach ($fr in $farRooms) {
    if ($jackTaken -ge 5) { break }
    if ($lootCells.ContainsKey("$($fr.C),$($fr.R)")) { continue }
    Money $xs[(RoomCol $fr.C)] $zs[(RoomRow $fr.R)] (700 + $rng.Next(6) * 100)   # far-room jackpot
    $lootCells["$($fr.C),$($fr.R)"] = $true
    $jackTaken++
}

# 3) Scattered cash on a random sample of mid-graph rooms
for ($rc = 0; $rc -lt $NW; $rc++) {
    for ($rr = 0; $rr -lt $NH; $rr++) {
        $key = "$rc,$rr"
        if ($reserved.ContainsKey($key) -or $lootCells.ContainsKey($key)) { continue }
        if ((RoomDegree $rc $rr) -ge 2 -and $rng.NextDouble() -lt 0.28) {
            Money $xs[(RoomCol $rc)] $zs[(RoomRow $rr)] (300 + $rng.Next(4) * 100)
            $lootCells[$key] = $true
        }
    }
}

Money $barnX $barnZ 2000                                       # barn stash (central, exposed)
Money $xs[(RoomCol 2)] $zs[(RoomRow 9)] 1000                   # extraction-yard risk loot
Money $xs[(RoomCol 4)] $zs[(RoomRow 9)] 1000
Write-Host "Loot pieces: $mi  total: `$$total"

# ── Battery pickups: ~8 spread through the maze (mid-degree rooms) ─────────────
$bi = 0; $batteryTarget = 5
function Battery($x, $z, $c) {
    L "[node name=`"Battery$script:bi`" parent=`".`" instance=ExtResource(`"13_battery`")]"
    L "transform = $(Tf 1 1 1 $x 0.0 $z)"
    L "charge = $c"
    L ''
    $script:bi++
}
$batCandidates = New-Object 'System.Collections.Generic.List[int[]]'
for ($rc = 0; $rc -lt $NW; $rc++) {
    for ($rr = 0; $rr -lt $NH; $rr++) {
        if ($reserved.ContainsKey("$rc,$rr") -or $lootCells.ContainsKey("$rc,$rr")) { continue }
        if ((RoomDegree $rc $rr) -ge 2) { $batCandidates.Add(@($rc, $rr)) }
    }
}
for ($i = $batCandidates.Count - 1; $i -ge 1; $i--) {
    $j = $rng.Next($i + 1)
    $tmp = $batCandidates[$i]; $batCandidates[$i] = $batCandidates[$j]; $batCandidates[$j] = $tmp
}
$placeN = [Math]::Min($batteryTarget, $batCandidates.Count)
for ($i = 0; $i -lt $placeN; $i++) {
    $rm = $batCandidates[$i]
    Battery $xs[(RoomCol $rm[0])] $zs[(RoomRow $rm[1])] (30 + $rng.Next(3) * 5)   # 30..40% per cell
}
Write-Host "Battery pickups: $bi"

# ── Perimeter corn backdrop (DETERMINISTIC, runs AFTER all loot/battery emission) ──
# "Lost in a cursed cornfield": ring the maze with TALL DEAD CORN pushed just OUTSIDE the
# outer wall boundary so it reads as an endless field behind the 2.4 m walls (corn ~3.1 m
# tall, so its tops are visible over the wall line for background depth and a boxed-in feel).
# This loop draws ZERO $rng — it cannot affect the byte-identical loot/battery sequence above.
# It never enters a corridor (everything sits beyond the field edge), so path centres stay clear.
$edgeCornIdx = 0
$xMin = $xs[0] - $xsz[0] / 2; $xMax = $xs[$cols - 1] + $xsz[$cols - 1] / 2
$zMin = $zs[$rows - 1] - $zsz[$rows - 1] / 2; $zMax = $zs[0] + $zsz[0] / 2
# Two staggered rows of corn outside each edge (depth via near/far offsets) for parallax.
foreach ($band in @(1.1, 2.6)) {
    # North & south edges: march across X at this band's |Z| offset beyond the boundary.
    for ($c = 1; $c -lt $cols; $c += 2) {
        if ((($c + [int]$band) % 2) -ne 0) { continue }   # deterministic thinning, ~half the columns per band
        $px = $xs[$c]
        $sEdge = 1.15 + (($c % 3) * 0.12)                 # 1.15..1.39 height variance from column index only
        L "[node name=`"EdgeCorn$edgeCornIdx`" parent=`".`" instance=ExtResource(`"4_corn`")]"
        L "transform = $(CornTf $sEdge ($c % 4) $px ($zMax + $band))"
        L ''
        $edgeCornIdx++
        L "[node name=`"EdgeCorn$edgeCornIdx`" parent=`".`" instance=ExtResource(`"4_corn`")]"
        L "transform = $(CornTf $sEdge (($c + 2) % 4) $px ($zMin - $band))"
        L ''
        $edgeCornIdx++
    }
    # West & east edges: march down Z at this band's X offset beyond the boundary.
    for ($r = 1; $r -lt $rows; $r += 2) {
        if ((($r + [int]$band) % 2) -ne 0) { continue }
        $pz = $zs[$r]
        $sEdge = 1.15 + (($r % 3) * 0.12)
        L "[node name=`"EdgeCorn$edgeCornIdx`" parent=`".`" instance=ExtResource(`"4_corn`")]"
        L "transform = $(CornTf $sEdge ($r % 4) ($xMin - $band) $pz)"
        L ''
        $edgeCornIdx++
        L "[node name=`"EdgeCorn$edgeCornIdx`" parent=`".`" instance=ExtResource(`"4_corn`")]"
        L "transform = $(CornTf $sEdge (($r + 2) % 4) ($xMax + $band) $pz)"
        L ''
        $edgeCornIdx++
    }
}
Write-Host "Perimeter backdrop corn: $edgeCornIdx"

# Monster patrol route — confined to the deep section (rows 7-9) so the monster
# starts and stays far from the player spawn yard (row 0) during the safe opening.
$path = BFSPath 1 7 6 9
if ($path.Count -lt 2) { $path = BFSPath 2 7 5 9 }   # fallback within deep section
$wp = New-Object 'System.Collections.Generic.List[string]'
foreach ($rm in $path) { $wp.Add("$($xs[(RoomCol $rm[0])]), 0, $($zs[(RoomRow $rm[1])])") }
for ($i = $path.Count - 2; $i -ge 1; $i--) { $rm = $path[$i]; $wp.Add("$($xs[(RoomCol $rm[0])]), 0, $($zs[(RoomRow $rm[1])])") }
$wpStr = ($wp -join ", ")
# Spawn at the far end of the path so the monster is maximally distant from spawn.
$mrm = $path[$path.Count - 1]
$monX = $xs[(RoomCol $mrm[0])]; $monZ = $zs[(RoomRow $mrm[1])]
$monBFSDist = if ($dist.ContainsKey("$($mrm[0]),$($mrm[1])")) { $dist["$($mrm[0]),$($mrm[1])"] } else { -1 }
Write-Host "Monster spawn: room ($($mrm[0]),$($mrm[1]))  BFS rooms from player spawn: $monBFSDist"
if ($monBFSDist -ge 0 -and $monBFSDist -lt 10) { Write-Warning "Monster spawn BFS dist $monBFSDist is too low — review patrol route." }

# ── Tractor + extraction (south yard, room 3,1) — the start AND escape vehicle ──
$exX = $xs[(RoomCol 3)]; $exZ = $zs[(RoomRow 1)]
L "[node name=`"Tractor`" parent=`".`" instance=ExtResource(`"6_tractor`")]"
L "transform = Transform3D(-1, 0, 0, 0, 1, 0, 0, 0, -1, $exX, 0, $exZ)"
L ''
L "[node name=`"ZoneMarker`" type=`"MeshInstance3D`" parent=`".`"]"
L "transform = $(Tf 1 1 1 $exX 0.02 $exZ)"
L 'mesh = SubResource("BoxMesh_marker")'
L 'surface_material_override/0 = SubResource("Mat_ZoneMarker")'
L ''
L "[node name=`"ExtractionZone`" type=`"Area3D`" parent=`".`"]"
L "transform = $(Tf 1 1 1 $exX 1.5 $exZ)"
L 'script = ExtResource("2_extract")'
L ''
L '[node name="CollisionShape3D" type="CollisionShape3D" parent="ExtractionZone"]'
L 'shape = SubResource("BoxShape_trigger")'
L ''

# ── Escape Chain: coordinator + stations + recovery cages ──────────────────────
L '[node name="EscapeChain" type="Node" parent="."]'
L 'script = ExtResource("14_chain")'
L ''
$pwX = $xs[(RoomCol 1)]; $pwZ = $zs[(RoomRow 3)]
L "[node name=`"PowerStation`" parent=`".`" instance=ExtResource(`"15_station`")]"
L "transform = $(Tf 1 1 1 $pwX 0 $pwZ)"
L 'kind = "power"'
L 'duration = 14.0'
L ''
$fuX = $xs[(RoomCol 6)]; $fuZ = $zs[(RoomRow 3)]
L "[node name=`"FuelStation`" parent=`".`" instance=ExtResource(`"15_station`")]"
L "transform = $(Tf 1 1 1 $fuX 0 $fuZ)"
L 'kind = "fuel"'
L 'duration = 14.0'
L ''
$gtX = $xs[(RoomCol 3)]; $gtZ = $zs[(RoomRow 10)]
L "[node name=`"GateStation`" parent=`".`" instance=ExtResource(`"15_station`")]"
L "transform = $(Tf 1 1 1 $gtX 0 $gtZ)"
L 'kind = "gate"'
L 'duration = 18.0'
L ''
$cpX = $xs[(RoomCol 1)]; $cpZ = $zs[(RoomRow 4)]
L "[node name=`"CagePower`" parent=`".`" instance=ExtResource(`"16_cage`")]"
L "transform = $(Tf 1 1 1 $cpX 0 $cpZ)"
L 'capacity = 2000'
L 'multiplier = 1.0'
L ''
$cgX = $xs[(RoomCol 3)]; $cgZ = $zs[(RoomRow 9)]
L "[node name=`"CageGate`" parent=`".`" instance=ExtResource(`"16_cage`")]"
L "transform = $(Tf 1 1 1 $cgX 0 $cgZ)"
L 'capacity = 2500'
L 'multiplier = 1.5'
L ''
# Closeable gates on the central return corridor (start OPEN; close to block the monster)
$g1X = $xs[(RoomCol 3)]; $g1Z = (($zs[(RoomRow 2)] + $zs[(RoomRow 3)]) / 2)
L "[node name=`"CloseGate1`" parent=`".`" instance=ExtResource(`"17_gate`")]"
L "transform = $(Tf 1 1 1 $g1X 0 $g1Z)"
L ''
$g2X = $xs[(RoomCol 3)]; $g2Z = (($zs[(RoomRow 7)] + $zs[(RoomRow 8)]) / 2)
L "[node name=`"CloseGate2`" parent=`".`" instance=ExtResource(`"17_gate`")]"
L "transform = $(Tf 1 1 1 $g2X 0 $g2Z)"
L ''

# Player + monster + audio + hud
$spawnX = $xs[(RoomCol 3)]; $spawnZ = $zs[(RoomRow 0)]
L "[node name=`"Player`" parent=`".`" instance=ExtResource(`"1_player`")]"
L "transform = $(Tf 1 1 1 $spawnX 0.05 $spawnZ)"
L ''
L "[node name=`"Chaser`" parent=`".`" instance=ExtResource(`"3_chaser`")]"
L "transform = $(Tf 1 1 1 $monX 0.05 $monZ)"
L "waypoints = PackedVector3Array($wpStr)"
L ''
L '[node name="GameHUD" parent="." instance=ExtResource("11_hud")]'
L ''
L '[node name="AmbientAudio" parent="." instance=ExtResource("12_amb")]'
L ''

$outPath = Join-Path $proj 'levels\test_level_1.tscn'
[System.IO.File]::WriteAllText($outPath, $sb.ToString())
Write-Host "WROTE $outPath"
