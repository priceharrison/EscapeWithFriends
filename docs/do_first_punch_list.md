# Cornfield Escape Chain — Do-First Punch List (Tracked)

> Documentation only. This is the prioritized "first pass" pulled from
> [polish_checklist_cornfield_slice.md](polish_checklist_cornfield_slice.md), ranked by
> perceived-quality-gained per unit of effort. Checking a box here does **not** change gameplay,
> scenes, scripts, or systems — it tracks future work.
>
> **Priority** = rank in the do-first list (1 = highest leverage). **Model recommendation** is a
> suggestion for which model to hand the eventual implementation to: *Sonnet* for well-scoped,
> mechanical changes; *Opus* for feel-critical sequencing, cross-system timing, or architectural work.

* [ ] **Add velocity-gated impact/throw audio to the 7 crates (wood-thunk + clatter), and add spin to throws/drops**

  * Priority: 1 (highest)
  * Category: Prop and physics feel
  * Notes: The "funny physics" pillar is currently silent. Velocity-scaled wood-thunk on hard contacts, softer scuff on light slides; add random angular velocity so thrown/dropped crates tumble instead of flying like guided missiles. Highest feel-per-effort move in the build.
  * Model recommendation: Sonnet — well-scoped, mechanical (contact monitoring + audio hook + angular velocity); only the impact-volume curve needs light tuning.

* [ ] **Add audible station/cage/extraction work-loops plus a per-second "clank" on every noise pulse**

  * Priority: 2
  * Category: Station interaction feel
  * Notes: Stations/cages/extraction already emit a gameplay noise pulse every 1s but make zero sound, so the central "this is LOUD and draws the monster" tension is invisible. Add a looping work-loop per kind (generator chug / fuel pump / gate winch) plus a synced audible pulse on each emit.
  * Model recommendation: Sonnet — repeating an existing pattern across three interactables; straightforward once one is done.

* [ ] **Wire a death beat into the kill — eye-flare + omni spike + last-metre lunge + one bass-drop sting, THEN the overlay**

  * Priority: 3
  * Category: Monster presentation / Sound
  * Notes: The instant kill currently reads as a network timeout. Insert a ~0.25s pre-death snap (eyes flare, omni energy spikes, capsule surges the last metre into camera, one low stinger) before raising the "YOU DIED" overlay. Converts the weakest dramatic moment into the most memorable. No new systems.
  * Model recommendation: Opus — timing/feel-critical sequencing inside the kill path; the difference between "scary" and "janky" is in the easing and ordering.

* [ ] **Add cheap contact/blob shadows under the Chaser, scarecrows, tractor, and crates**

  * Priority: 4
  * Category: Graphics / visual identity
  * Notes: Nothing in the scene is grounded (moon shadows off, monster omni casts none, corn_clusters cast_shadow = 0), so the whole cast hovers. A dark soft unlit decal/quad blob under hero objects fixes the "asset viewer" read in every foggy approach and screenshot. The core credibility fix.
  * Model recommendation: Sonnet — asset/scene-dressing pattern repeated across a handful of objects; low ambiguity.

* [ ] **Anchor the entire HUD to a corner MarginContainer/VBox instead of fixed pixel offsets**

  * Priority: 5
  * Category: UI / HUD readability
  * Notes: The HUD is laid out in raw pixel offsets with no anchors, so it floats wrong on any non-dev aspect ratio and shrinks into the corner at 4K. Pin the cluster to a top-left margin/VBox container. Near-zero cost; the difference between "ships" and "runs only here."
  * Model recommendation: Sonnet — standard Godot Control-layout refactor with a clear, verifiable outcome.

* [ ] **Scatter the existing 15 corn_cluster props onto/along the maze_wall boxes**

  * Priority: 6
  * Category: Graphics / visual identity
  * Notes: The ~172 maze walls are solid noise-textured boxes; only 15 props have real stalks. Reuse those clusters densely along and atop the wall faces so the maze reads as CORN, not green drywall. Highest identity-per-effort move; reuses existing assets. Do this in the level generator, not the baked .tscn.
  * Model recommendation: Sonnet — placement/scatter logic in the existing generator; mechanical, though it must edit the generator rather than the generated level.

* [ ] **Tween the phase-change swaps (pulse, intensify, gate-release) over ~1.5–2.5s, synced to one shared beat**

  * Priority: 7
  * Category: Lighting / atmosphere / Extraction
  * Notes: The safe-phase wake and return-phase intensify are one-frame value jumps. Ramp the same fog/ambient values over time and align them to a single shared "phase change" beat so the night visibly creeps in rather than blinking. Same values, far more felt — sells the dread-to-frenzy snap.
  * Model recommendation: Opus — cross-system timing (escape_chain + environment + gate) that must stay in sync; coordination, not just a value change.

* [ ] **Give the gate release + tractor startup their finale (gate clank/sub-swell on the rise; cranking engine that almost-catches + headlight snap-on during the 10s hold)**

  * Priority: 8
  * Category: Extraction / return-run intensity / Sound
  * Notes: The literal climax is the quietest moment in the game. Score the 1.2s gate rise (metallic clank + sub swell + a shake), and turn the silent 10s tractor startup into a "come ON, start" beat — a cranking loop that gets healthier as progress climbs, plus a headlight snap-on near ~80%, resolving before the ESCAPED card.
  * Model recommendation: Opus — multi-system climax sequencing where pacing and payoff are the whole point; benefits from careful authored timing.

* [ ] **Add a bottom-center HUD prompt mirroring active station/tractor hold-E progress, plus a pulsing "you are loud" noise tell**

  * Priority: 9
  * Category: UI / HUD readability
  * Notes: Hold-E progress currently only exists as a world-space Label3D, so a panicked player watching the monster loses it. Mirror the active progress in a screen-space prompt (reuse existing strings) and add a noise indicator that pulses on each 1s emission, making the core risk a felt, visible beat.
  * Model recommendation: Sonnet — additive HUD elements reusing existing state; well-scoped.

* [ ] **Add real audio buses (Master → Music/Monster/SFX/Ambience/Player) and duck Ambience/Wind on chase-acquire**

  * Priority: 10
  * Category: Sound / audio design
  * Notes: Everything currently plays on a single Master bus with no headroom plan, no ducking, and no music. Add the bus layout behind the AudioManager stub, route existing players to it, and duck Ambience/Wind while lifting Monster on chase-acquire (reverse on give-up). Near-free plumbing that unlocks most other audio wins and lets the monster get LOUD on frenzy.
  * Model recommendation: Opus — foundational audio architecture + dynamic mix tied to AI state; routing and ducking decisions that many later items depend on.
