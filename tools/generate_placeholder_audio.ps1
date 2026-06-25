# Generates placeholder audio for Escape With Friends (Milestone 1.3).
# Pure synthesis (no external assets) -> mono 16-bit PCM WAV @ 22050 Hz.
# Re-run to regenerate. These are deliberately simple, tension-building
# placeholders meant to be replaced with real sound design later.

$ErrorActionPreference = 'Stop'
$SR  = 22050
$dir = Join-Path $PSScriptRoot '..\assets\audio'
$dir = [System.IO.Path]::GetFullPath($dir)
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$rng = [System.Random]::new(20240601)
$TAU = 2.0 * [math]::PI

function Save-Wav([double[]]$samples, [string]$name) {
    $path = Join-Path $dir $name
    $ms = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter($ms)
    $n = $samples.Length
    $dataSize = $n * 2
    $bw.Write([System.Text.Encoding]::ASCII.GetBytes('RIFF'))
    $bw.Write([uint32](36 + $dataSize))
    $bw.Write([System.Text.Encoding]::ASCII.GetBytes('WAVE'))
    $bw.Write([System.Text.Encoding]::ASCII.GetBytes('fmt '))
    $bw.Write([uint32]16)
    $bw.Write([uint16]1)
    $bw.Write([uint16]1)
    $bw.Write([uint32]$SR)
    $bw.Write([uint32]($SR * 2))
    $bw.Write([uint16]2)
    $bw.Write([uint16]16)
    $bw.Write([System.Text.Encoding]::ASCII.GetBytes('data'))
    $bw.Write([uint32]$dataSize)
    for ($i = 0; $i -lt $n; $i++) {
        $v = $samples[$i]
        if ($v -gt 1.0) { $v = 1.0 } elseif ($v -lt -1.0) { $v = -1.0 }
        $bw.Write([int16][math]::Round($v * 32767.0))
    }
    $bw.Flush()
    [System.IO.File]::WriteAllBytes($path, $ms.ToArray())
    $bw.Dispose(); $ms.Dispose()
    Write-Host "wrote $name ($n samples)"
}

# --- Footsteps (walk / sprint / crouch) ----------------------------------------
function New-Step([double]$dur, [double]$amp, [double]$decay, [double]$lowmix, [double]$himix, [double]$lpA, [double]$thumpF, [double]$thumpAmp) {
    $n = [int]($dur * $SR)
    $out = [double[]]::new($n)
    $lp = 0.0
    for ($i = 0; $i -lt $n; $i++) {
        $t = $i / [double]$SR
        $env = [math]::Exp(-$t * $decay)
        $nz = $rng.NextDouble() * 2 - 1
        $lp += $lpA * ($nz - $lp)
        $crunch = ($lp * $lowmix + $nz * $himix)
        $thump = [math]::Sin($TAU * $thumpF * $t) * [math]::Exp(-$t * $decay * 1.6) * $thumpAmp
        $out[$i] = ($crunch * $env + $thump) * $amp
    }
    return $out
}
Save-Wav (New-Step 0.18 0.55 18 0.7 0.3 0.35 70 0.40) 'footstep_walk.wav'
Save-Wav (New-Step 0.20 0.90 14 0.5 0.5 0.50 60 0.50) 'footstep_sprint.wav'
Save-Wav (New-Step 0.16 0.22 22 0.9 0.1 0.20 80 0.15) 'footstep_crouch.wav'

# --- Jump landing thud ---------------------------------------------------------
$n = [int](0.4 * $SR); $out = [double[]]::new($n); $lp = 0.0
for ($i = 0; $i -lt $n; $i++) {
    $t = $i / [double]$SR
    $env = [math]::Exp(-$t * 9)
    $f = 90 - 60 * ($t / 0.4)
    $thump = [math]::Sin($TAU * $f * $t) * $env
    $nz = $rng.NextDouble() * 2 - 1
    $lp += 0.25 * ($nz - $lp)
    $body = $lp * [math]::Exp(-$t * 16) * 0.6
    $out[$i] = ($thump * 0.8 + $body) * 0.9
}
Save-Wav $out 'land.wav'

# --- Exhausted breathing (loop) ------------------------------------------------
$L = [int](3.0 * $SR); $cf = [int](0.2 * $SR); $tot = $L + $cf
$raw = [double[]]::new($tot); $lp = 0.0
for ($i = 0; $i -lt $tot; $i++) {
    $t = $i / [double]$SR
    $ph = ($t % 1.5) / 1.5
    if ($ph -lt 0.4) { $e = [math]::Sin($ph / 0.4 * ([math]::PI / 2)) }
    elseif ($ph -lt 0.9) { $e = [math]::Cos(($ph - 0.4) / 0.5 * ([math]::PI / 2)) }
    else { $e = 0.0 }
    $e = $e * $e
    $nz = $rng.NextDouble() * 2 - 1
    $lp += 0.08 * ($nz - $lp)
    $voiced = [math]::Sin($TAU * 180 * $t) * 0.06
    $raw[$i] = ($lp * 0.5 + $voiced) * $e * 0.6
}
$out = [double[]]::new($L)
for ($i = 0; $i -lt $L; $i++) { $out[$i] = $raw[$i] }
for ($i = 0; $i -lt $cf; $i++) { $w = $i / [double]$cf; $out[$i] = $raw[$i] * $w + $raw[$L + $i] * (1.0 - $w) }
Save-Wav $out 'breathing.wav'

# --- Monster idle growl (loop) -------------------------------------------------
$L = [int](3.0 * $SR); $cf = [int](0.25 * $SR); $tot = $L + $cf
$raw = [double[]]::new($tot); $lp = 0.0
for ($i = 0; $i -lt $tot; $i++) {
    $t = $i / [double]$SR
    $f0 = 52 + 4 * [math]::Sin($TAU * 5.5 * $t)
    $swell = 0.55 + 0.45 * [math]::Sin($TAU * 0.25 * $t)
    $g = [math]::Sin($TAU * $f0 * $t) * 0.5 + [math]::Sin($TAU * $f0 * 2 * $t) * 0.18
    $nz = $rng.NextDouble() * 2 - 1
    $lp += 0.06 * ($nz - $lp)
    $raw[$i] = ($g + $lp * 0.35) * $swell * 0.55
}
$out = [double[]]::new($L)
for ($i = 0; $i -lt $L; $i++) { $out[$i] = $raw[$i] }
for ($i = 0; $i -lt $cf; $i++) { $w = $i / [double]$cf; $out[$i] = $raw[$i] * $w + $raw[$L + $i] * (1.0 - $w) }
Save-Wav $out 'monster_idle.wav'

# --- Monster footstep thud -----------------------------------------------------
$n = [int](0.3 * $SR); $out = [double[]]::new($n); $lp = 0.0
for ($i = 0; $i -lt $n; $i++) {
    $t = $i / [double]$SR
    $env = [math]::Exp(-$t * 11)
    $thump = [math]::Sin($TAU * 48 * $t) * $env
    $nz = $rng.NextDouble() * 2 - 1
    $lp += 0.3 * ($nz - $lp)
    $out[$i] = ($thump * 0.85 + $lp * [math]::Exp(-$t * 18) * 0.5) * 0.95
}
Save-Wav $out 'monster_step.wav'

# --- Monster chase stinger (one shot) ------------------------------------------
$n = [int](1.3 * $SR); $out = [double[]]::new($n); $lp = 0.0
for ($i = 0; $i -lt $n; $i++) {
    $t = $i / [double]$SR
    if ($t -lt 0.05) { $env = $t / 0.05 }
    elseif ($t -lt 0.8) { $env = 1.0 }
    else { $env = [math]::Max(0.0, 1.0 - ($t - 0.8) / 0.5) }
    $roar = ([math]::Sin($TAU * 70 * $t) + [math]::Sin($TAU * 99 * $t) + [math]::Sin($TAU * 140 * $t)) * 0.25
    $nz = $rng.NextDouble() * 2 - 1
    $lp += 0.4 * ($nz - $lp)
    $bright = ($nz - $lp) * 0.5
    $screechF = 400 + 500 * [math]::Min(1.0, $t / 0.4)
    $screech = [math]::Sin($TAU * $screechF * $t) * 0.18 * [math]::Exp(-$t * 1.2)
    $out[$i] = (($roar + $bright * 0.5) * 0.9 + $screech) * $env * 0.95
}
Save-Wav $out 'monster_chase.wav'

# --- Monster distant moan (loop) -----------------------------------------------
$L = [int](4.0 * $SR); $cf = [int](0.3 * $SR); $tot = $L + $cf
$raw = [double[]]::new($tot); $lp = 0.0
for ($i = 0; $i -lt $tot; $i++) {
    $t = $i / [double]$SR
    $f = 78 + 6 * [math]::Sin($TAU * 0.1 * $t)
    $moan = [math]::Sin($TAU * $f * $t) * 0.5 + [math]::Sin($TAU * $f * 0.5 * $t) * 0.2
    $nz = $rng.NextDouble() * 2 - 1
    $lp += 0.05 * ($nz - $lp)
    $swell = 0.4 + 0.35 * [math]::Sin($TAU * 0.18 * $t + 1.0)
    $raw[$i] = ($moan + $lp * 0.2) * $swell * 0.45
}
$out = [double[]]::new($L)
for ($i = 0; $i -lt $L; $i++) { $out[$i] = $raw[$i] }
for ($i = 0; $i -lt $cf; $i++) { $w = $i / [double]$cf; $out[$i] = $raw[$i] * $w + $raw[$L + $i] * (1.0 - $w) }
Save-Wav $out 'monster_distant.wav'

# --- Wind through corn (loop) --------------------------------------------------
$L = [int](4.0 * $SR); $cf = [int](0.3 * $SR); $tot = $L + $cf
$raw = [double[]]::new($tot); $lp = 0.0
for ($i = 0; $i -lt $tot; $i++) {
    $t = $i / [double]$SR
    $nz = $rng.NextDouble() * 2 - 1
    $lp += 0.08 * ($nz - $lp)
    $gust = 0.5 + 0.5 * (0.6 * [math]::Sin($TAU * 0.13 * $t) + 0.4 * [math]::Sin($TAU * 0.061 * $t + 1.7))
    if ($gust -lt 0) { $gust = 0 }
    $raw[$i] = $lp * $gust * 0.7
}
$out = [double[]]::new($L)
for ($i = 0; $i -lt $L; $i++) { $out[$i] = $raw[$i] }
for ($i = 0; $i -lt $cf; $i++) { $w = $i / [double]$cf; $out[$i] = $raw[$i] * $w + $raw[$L + $i] * (1.0 - $w) }
Save-Wav $out 'wind.wav'

# --- Corn rustle (one shot) ----------------------------------------------------
$n = [int](0.5 * $SR); $out = [double[]]::new($n); $lp = 0.0
for ($i = 0; $i -lt $n; $i++) {
    $t = $i / [double]$SR
    $env = [math]::Exp(-$t * 7) * (1 + 0.5 * [math]::Sin($TAU * 20 * $t))
    $nz = $rng.NextDouble() * 2 - 1
    $lp += 0.5 * ($nz - $lp)
    $out[$i] = ($nz - $lp) * $env * 0.5
}
Save-Wav $out 'rustle.wav'

# --- Night farm ambience (loop) ------------------------------------------------
$L = [int](5.0 * $SR); $cf = [int](0.3 * $SR); $tot = $L + $cf
$raw = [double[]]::new($tot); $lp = 0.0
for ($i = 0; $i -lt $tot; $i++) {
    $t = $i / [double]$SR
    $drone = [math]::Sin($TAU * 50 * $t) * 0.12 + [math]::Sin($TAU * 75 * $t) * 0.05
    $nz = $rng.NextDouble() * 2 - 1
    $lp += 0.04 * ($nz - $lp)
    $tick = 0.0
    if ($rng.NextDouble() -lt 0.0006) { $tick = ($rng.NextDouble() * 2 - 1) * 0.2 }
    $raw[$i] = $drone + $lp * 0.12 + $tick
}
$out = [double[]]::new($L)
for ($i = 0; $i -lt $L; $i++) { $out[$i] = $raw[$i] }
for ($i = 0; $i -lt $cf; $i++) { $w = $i / [double]$cf; $out[$i] = $raw[$i] * $w + $raw[$L + $i] * (1.0 - $w) }
Save-Wav $out 'farm_ambience.wav'

Write-Host "DONE -> $dir"
