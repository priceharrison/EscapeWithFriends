# Cornfield Escape Chain — Creative Director Polish Checklist (Vertical Slice)

> **Status:** Documentation only. Nothing in this file changes gameplay, scenes, scripts, or systems.
> It is creative direction for a future polish pass on the Cornfield Escape Chain vertical slice.

> **CD framing:** The systems are *shipped* — three-tier monster awareness, the safe-phase→frenzy arc,
> noise propagation, loot banking, the full power→fuel→gate→extract chain. This is not a "make it work"
> pass. It's a **"make it FELT"** pass. Almost every gap below is presentation: sensory feedback,
> grounding, and escalation.

## North Star

This slice is a Midwestern cornfield at midnight where a deliberate, blind dread-build (~75s of a
near-silent patrolling threat) snaps into a frenzied power→fuel→gate→extract scramble, and the comedy is
supposed to live in the physics-flailing panic, not in the monster or the menu. Today the build has the
right **bones** — a coherent cold-blue grade, good procedural dirt/wood, a competent AI capsule,
gait-aware footsteps, real pushable RigidBodies — but it **presents like an asset viewer**: everything
floats shadowless, the whole world is mute on every loud action (stations, crates, gate, death,
extraction), and the atmosphere sets one constant mood instead of breathing or escalating, so the
slice's single best beat — dread snapping into frenzy — barely registers. The biggest gap is **sensory
feedback and grounding**: the game is LOUD and SCARY on paper and quiet, flat, and un-physical in the
eyes and ears.

**Measure every polish decision against one question:** *does this make the player FEEL the noise they're
making and the night closing in — without ever letting the monster or the UI crack the joke the physics
is supposed to tell?*

## Do-First Punch List (cross-category, ranked by quality-gained-per-effort)

> A tracked, checkbox version of this list lives in [do_first_punch_list.md](do_first_punch_list.md).

1. **Velocity-gated impact/throw audio on the 7 crates (wood-thunk + clatter), plus spin on throws/drops.** `[Physics]` — the entire "funny physics" pillar is currently silent; highest feel-per-effort move in the build, and the identity hook is mute without it.
2. **Audible station/cage/extraction work-loops + a per-second "clank" on every noise pulse.** `[Station]` — the core LOUD-objective mechanic that summons the monster makes zero sound today; the central tension of the loop is invisible.
3. **A death beat: eye-flare + omni spike + last-metre lunge + one bass-drop sting, THEN the overlay.** `[Monster/Audio]` — the instant kill currently reads as a network timeout; converts the weakest dramatic moment into the most memorable, no new systems.
4. **Cheap contact/blob shadows under the Chaser, scarecrows, tractor, and crates.** `[Graphics]` — nothing is grounded; this one fix flips every screenshot and foggy approach from "asset viewer" to "shipped scene."
5. **Anchor the entire HUD to a corner container instead of fixed pixel offsets.** `[UI]` — the debug-grade layout breaks on any non-dev resolution; near-zero cost, the difference between "ships" and "runs only here."
6. **Scatter the existing 15 corn_cluster props onto/along the maze_wall boxes.** `[Graphics]` — highest identity-per-effort move available; reuses existing assets, stops the maze reading as green drywall instead of CORN.
7. **Tween the phase-change swaps (pulse, intensify, gate-release) over ~1.5–2.5s, synced to one shared beat.** `[Lighting/Extraction]` — same values, but the night *creeping in* vs. blinking sells the dread-to-frenzy snap, for almost nothing.
8. **Give the gate release + tractor startup a real finale: gate clank/sub-swell on the rise; a cranking engine that almost-catches + headlight snap-on during the 10s hold.** `[Extraction/Audio]` — the literal climax is currently the quietest moment in the game.
9. **Bottom-center HUD prompt mirroring active hold-E progress, plus a pulsing "you are loud" noise tell.** `[UI]` — reuses existing strings; closes the "can't watch the % and the monster at once" gap.
10. **Real audio buses (Master → Music/Monster/SFX/Ambience/Player) and duck Ambience/Wind on chase-acquire.** `[Audio]` — near-free plumbing that unlocks every dynamic-mix win above and lets the monster actually get LOUD on frenzy.

---

## 1. Graphics / visual identity
**Current read:** The night palette, fog, and procedural dirt/wood materials punch above their weight, but the cornfield reads as a corn-COLORED box maze with everything floating shadowless — atmosphere is there, the "field" and physical grounding are not.

**What it likely needs**
- The 172 maze_wall segments are solid noise-textured boxes; only 15 actual corn_cluster props have real stalks/tufts/ears. Break the silhouette — cap wall tops with a ragged tuft strip or scatter corn_clusters along wall faces so walls read as DENSE CORN, not green drywall. **Biggest identity gap.**
- Nothing casts a grounding shadow — MoonLight shadows off, the monster's omni and every glow omni are shadowless, even corn_clusters are `cast_shadow = 0`. The Chaser, scarecrows, and tractor all hover. Add cheap blob/contact shadows on hero objects so they feel planted in the dirt.
- The floor is one flat box. The triplanar dirt material is genuinely good, but a billiard-table-flat field at night looks synthetic — add low scattered debris (tire ruts, fallen corn, a furrow pattern in the normal map) to break the perfect plane without touching collision.
- The Chaser is a near-black capsule with two emissive eyes — great as two red dots dissolving into fog at distance, but on approach it reads as "capsule," killing the scare. Give it a more horror-readable silhouette (scarecrow-adjacent tatters, a hat) while keeping it shadeless-dark so it still vanishes into fog.
- The 4 scarecrows are identical at fixed poses. Vary rotation/lean/scale and let the Chaser visually *rhyme* with them so "which silhouette is the monster" becomes a real maze moment.

**Improve first (cheap, high-impact)**
- Contact/blob shadows under the Chaser, scarecrows, tractor, crates — fixes the "everything floats" read that undercuts every other good material choice.
- Heavily scatter the existing corn_cluster props along/on top of the maze boxes (reuse, no new assets).
- Randomize scarecrow yaw/lean/scale; turn a couple to face the path — instantly more menacing, only transform edits in the generator.
- Add one or two more motivated warm emissive sources (downed lantern, wider barn spill) so the eye has somewhere to travel between stations.

**Can wait until later**
- A true corn-stalk MultiMesh system replacing box walls — correct long-term, expensive; the "corn-on-box" trick buys most of the read now.
- Real ground height variation with matching collision — the flat box plays fine for a slice.
- Distinct per-region corn materials for navigation — premature for one baked test map.
- A bespoke sky/moon treatment beyond the emissive sphere — reads fine through fog.

**Makes it feel more professional**
- Fix the floating — shadows/contact are the difference between "asset viewer" and "shipped scene." The credibility fix.
- Give all station/cage indicators one consistent emissive language (shared bloom threshold, shared red→amber→green semantics) instead of per-prop materials.
- Unify emission energy: barn window 3.0, headlight 6.0, scarecrow eye 0.9, station marker 0.4 all bloom inconsistently against the 1.1 HDR threshold — map "how bright it glows" to "how important it is."

**Makes it feel more fun**
- Lean into two-red-eyes-in-fog: tune the body to vanish completely so a far scarecrow's amber eyes are genuinely indistinguishable from the monster's red ones until it moves.
- On the return-phase flip, shift the grade hotter/redder and pop the tractor beacon/headlights as a "home base" lighthouse through fog — a literal light to sprint toward.
- Add slight size/tint variance to crates and a precarious stack or two, so they *advertise* the physics comedy before you touch them.
- A faint emissive rustle/displacement on corn the player brushes through — a visible wake that makes the panicked return run feel physical.

## 2. Lighting / atmosphere
**Current read:** A coherent, genuinely moody cold-blue night grade is in place and the bones are right, but the atmosphere is static and uniform — it sets one constant mood instead of breathing, guiding the eye, or escalating, so dread is present but never tightens.

**What it likely needs**
- The two phase-change moments (safe-phase wake, return-phase intensify) are one-shot value swaps that snap instead of tween — a 0.25s ambient dip and a single fog/ambient multiply. Both should ramp so the night visibly closes in rather than blinking.
- With MoonLight shadows disabled, the moon contributes zero shape — the cold key is pure flat fill and the flashlight does 100% of the dramatic work. Let the moon earn its energy by raking the corn-wall silhouettes and barn roofline so there's a readable backdrop to escape *into*.
- Baseline visibility is uniform in every direction — no "deep maze dark" vs. "near a station lighter" contrast, so nothing pulls the eye toward objectives. Lean on the emissive station indicators as the navigation grammar of the night.
- The volumetric fog is tuned well but completely even — no drift, no density pockets, no thicker fog deep in the maze. Flat fog reads as a graphics setting, not a mechanic.
- The frenzy currently *darkens* ambient AND thickens fog — two directions at once muddies rather than intensifies. Pick one dominant read for the hunt (thicken + desaturate, keep the ambient floor) so the flip is legible at a glance.

**Improve first (cheap, high-impact)**
- Tween the intensify/pulse swaps over ~1.5–2.5s instead of instant — same values, the night *creeping* in is dramatically more felt for near-zero cost.
- Add slow volumetric-fog drift + a few-percent ambient "breathing" oscillation during the safe phase so dormant dread feels alive while nothing happens.
- On the return flip, briefly desaturate harder and cool the grade for a second — a quick grade "lurch" sells "the rules just changed" better than the fog multiply alone.

**Can wait until later**
- Re-enabling MoonLight shadows for a full light-direction pass — highest fidelity, most expensive (perf + re-tuning the whole grade); the flashlight carries tension and blob shadows cover grounding.
- Spatially-authored fog volumes / density pockets — a real upgrade but real authoring work.
- Per-station warm light pools — beautiful eye-guidance, but content-pass polish.

**Makes it feel more professional**
- Make the flashlight the *only* warm thing in the world, consistently — green money emission and amber/green indicators currently compete with the warm cone. Lock the palette: warm = your light/safety, cold blue = the night.
- Align the moon billboard's screen position with the MoonLight direction so backdrop and lighting agree — disconnected it's a sticker, connected it sells the whole authored night.
- Give the low-battery flicker a colored falloff — tint the dying cone cooler/sicklier rather than just dropping energy, so battery anxiety has an atmospheric tell, not just a number.

**Makes it feel more fun**
- Sell a visible "the night is holding its breath" calm in the safe phase so the return-phase flip lands as a gut-punch contrast — currently both phases look nearly identical, wasting the slice's best beat.
- Tie a brief fog/ambient lurch to each station noise pulse so the world visibly *flinches* every time you're loud — danger in the picture, not just the audio.
- During the 10s tractor startup, tighten fog and ambient toward the player like a closing iris — a wordless "it's coming" pressure curve that turns the hold into the scariest 10 seconds of the run.

## 3. UI / HUD readability
**Current read:** Functionally complete and legible on the dev's monitor, but it's a debug-grade overlay — fixed-pixel default-font labels that won't survive a resolution change, zero panic feedback, and prompts split between a top-left checklist and world-space Label3Ds with nothing tying them together.

**What it likely needs**
- The entire HUD is laid out in raw pixel offsets with no anchors, so on any other aspect ratio it floats wrong and at 4K it shrinks into the corner. Anchor everything to a top-left margin container. **Biggest readability liability.**
- No screen-space interaction feedback at all — the `[E]` prompts and `STARTING TRACTOR... 45%` only exist as world Label3Ds. Mid-panic, eyes on the monster, the player loses hold-E progress entirely. A small bottom/centered HUD prompt mirroring the active progress fixes the worst clarity gap.
- The "you are emitting noise" state — the thing that gets you killed — has no HUD tell during the 15s holds or the 10s startup. A pulsing noise indicator synced to the 1s pulse is the missing readout for the core risk.
- The return-phase flip only swaps the title to orange and hides the checklist — a weak signal for the single most important state change in the game. It needs an unmistakable shift, not one recolored word.
- Battery reads well, but at <25% it just turns red — no peripheral "you're about to go dark" warning, throwing away a tension beat.

**Improve first (cheap, high-impact)**
- Anchor the top-left cluster to a margin/VBox pinned to the corner — removes resolution fragility, instantly makes the build feel like it ships.
- Add a single bottom-center prompt mirroring the active station/tractor progress (reuse the existing strings).
- Give the return-phase swap real weight: a brief full-width banner ("THE HUNT BEGINS — RETURN TO THE TRACTOR") that flashes on gate release, then settles to the orange title.
- Pulse the <25% battery label (alpha throb) so the dimming flashlight and the HUD agree you're running out.

**Can wait until later**
- A crosshair/reticle — no aiming, pickups use spring-follow; low value now.
- Stamina UI — the exhausted-breathing audio communicates it adequately for a slice.
- A custom display font — legible default is fine; ride it along with a later theming pass.

**Makes it feel more professional**
- Unify the two code-built overlays (YOU DIED, ESCAPED) and the HUD under one shared palette/spacing — right now they're three separately hand-placed blocks with hardcoded offsets.
- Fade the death/escaped overlays in over ~0.3s instead of popping a full-opacity rect on the kill frame — a hard cut reads as a bug, a fast fade reads as authored.
- Replace the ASCII `[ ]`/`[X]` checkboxes with a drawn tick/dot once anchored — the most "programmer placeholder" tell in the whole UI.

**Makes it feel more fun**
- Pulse the noise indicator red on every emission — turns the station holds into a visible dread meter the player sweats over.
- Count the secured-loot number up on the ESCAPED screen instead of showing it instantly — a payoff punctuation the static label denies.
- Flash each checklist line green for a beat on completion — a small HUD reward that feeds the "almost had it, one more run" pull.

## 4. Sound / audio design
**Current read:** The synthesized placeholder bed is more competent than it has any right to be (gait-aware footsteps, looped growl/moan with swell, 3D falloffs), but it's a flat, un-mixed wash on a single Master bus with no music, no station/extraction/death SFX, and zero dynamic response to the awareness tiers — so the loud, scary, escalating game on paper sounds quiet and same-y in the ears.

**What it likely needs**
- Real buses behind the AudioManager stub — at minimum Master → Music / Monster / SFX / Ambience / Player, so the ducking and tier-mix hooks the TDD already promises have somewhere to live.
- Audible station/cage/extraction sound. All three `emit_noise()` to summon the monster but emit no SFX — the "this is LOUD" justification is silent. They need a looping work-loop (generator whine / fuel pump / gate winch) plus the per-second pulse landing as an audible "clank."
- A dynamic mix tied to the tier 0–3 and PATROL/CHASE state — today only pitch nudges exist. The bed should tighten on chase (duck wind/farm, swell Monster, layer a low pulse) and relax on give-up.
- The safe-phase wake cue is one moan pitched to 1.7 — thin for "the dread just broke." It wants its own stinger (distant boom / farm ambience cutting to near-silence for a beat).
- The return-phase frenzy is an audio non-event beyond the chase cue and a 1.25 idle pitch — the biggest moment in the slice needs a dedicated gear-shift, not a reused acquire stinger.
- Death is fully silent by design — at minimum a single hard impact/bass-drop sting on contact-kill.

**Improve first (cheap, high-impact)**
- Add the bus layout and route every existing player to it — near-free, unlocks ducking, per-category volume, and a master mixdown (right now a -3 dB sprint step and a -22 dB rustle fight on one bus with no headroom plan).
- Make the station/cage work-loop and noise-pulse audible by reusing existing synthesis (a filtered monster_step thud as the "pulse").
- On chase acquire, duck Ambience/Wind ~6–8 dB and lift the Monster bus; reverse on give-up — a two-line bus tween that makes the flat mix breathe with the AI.
- Add one death-impact one-shot before the overlay.

**Can wait until later**
- True ambience-stem crossfading via an escalation controller (the TDD's M3/M6 work) — the simpler per-bus duck/swell covers the slice.
- Reverb/space differentiation (field vs. barn vs. deep corn) — real polish, expensive to author, not load-bearing.
- Replacing the synthesized WAVs with designed assets — placeholders are good enough; mix and dynamics matter more now.
- Footstep surface variation — low priority while there's no mix or music at all.

**Makes it feel more professional**
- A deliberate loudness/headroom plan so the monster can get LOUD on frenzy without the bed already pinned near 0 dBFS.
- Proximity voice ducking on the monster — as it closes, pull ambience and even player footsteps down so its growl dominates. Sells the "it's right behind you" the 1m kill demands.
- A low evolving sub/drone keyed to awareness tier so the world audibly hardens from tier 0 to tier 3 — coherent escalation, not four pitch nudges.
- Sidechain the per-second station pulse so each broadcast momentarily ducks the bed — the loud objective physically punching a hole in the soundscape.

**Makes it feel more fun**
- Let the crates talk: wood-knock/clatter on hard collisions, a satisfying thud-on-throw. A crate thrown at 14 m/s into the dark currently makes no sound — a free Lethal-grade laugh.
- A scarecrow false-positive: a sharp rustle/creak when you brush one, so the silent monster isn't the only thing that can spike your heart.
- An engine-crank gag on the tractor hold — a couple of failed coughs before it resolves, turning the silent 10s into a "come ON" panic beat.
- Make crouch-silence audible — a muffled "held breath" low-pass while crouched-and-still, so the player can *hear* themselves going quiet.

## 5. Monster presentation
**Current read:** The Chaser reads as a competent AI capsule with good 3D audio, but visually it is an un-lit, un-grounded black pill with two static eyes — it telegraphs *position* via sound far better than it telegraphs *threat, intent, or arrival* via the image, and the kill is an anticlimax.

**What it likely needs**
- A grounding tell — with moon shadows off and the red omni casting none, the capsule floats and never feels present. One cheap contact-shadow blob pinned under it so the eye believes it touches the dirt and you can read its distance along the ground in fog.
- A kill beat — the kill freezes velocity and instantly slaps up "YOU DIED," no lunge, no flare, no audio. A ~0.25s pre-death snap: eyes flare, omni spikes, capsule surges the last metre into camera, one low stinger — THEN the overlay. Right now death feels like a network timeout, not a predator. **Highest-value monster change.**
- Eyes that emote — the two spheres are frozen and do nothing across patrol/chase/frenzy. Make them the whole face: dim and slow-blinking dormant, locked-open and brightening on acquire, blown-out red in frenzy. The readable silhouette doing emotional work for free.
- Frenzy must *look* different, not just move faster — it only bumps tier and idle pitch; the silhouette is identical to a tier-0 patrol. Give it a distinct signature (bigger/brighter omni, angrier eyes, a faint red rim) so players FEEL the hunt switch on.
- A "looking at you" tell in the safe phase — the dormant monster is the dread engine, but it only points down its velocity vector. A rare, slow turn toward a noisy player (without acquiring) makes the capsule feel alive and watching.

**Improve first (cheap, high-impact)**
- Wire the death lunge + eye-flare + stinger before the overlay — pure feel, no new systems, converts the weakest moment into the most memorable.
- Add the contact-shadow blob — one unlit quad fixes the floating-ghost problem in every foggy approach.
- Drive eye/omni energy off state — a handful of value lerps turns a static prop into a creature that visibly notices you.

**Can wait until later**
- Any rigged model, limbs, or walk cycle — the sliding black capsule is on-identity and a janky walk cycle would look *worse*. Defer rigging entirely.
- Distinct per-tier audio beds — the pitch nudges are serviceable.
- A varied death-pose or ragdoll — the freeze-into-overlay is acceptable once the lunge sells the moment.

**Makes it feel more professional**
- Telegraph acquisition on the monster itself, not just via audio — an eye-flare + omni pop the instant a player enters the cone reads even with sound off.
- Smooth the `look_at` snap with a fast slerp so turns are predatory, not glitchy — the detail that separates "asset" from "creature."
- Make the wake cue visible — pair the audio with a distant eye-glow flicker lighting the fog, so the wake is a moment you can SEE coming.

**Makes it feel more fun**
- Lean into the red omni as a fog beacon — tune range/energy so the glow blooms through volumetric fog before the silhouette resolves: the "two red dots in the corn" REPO-panic read.
- Comedy through *contrast*, never the monster clowning — keep it deadly-serious; the funny is the player flailing crates at a thing that calmly slides through them. The capsule unbothered as a thrown crate bounces off it is the signature laugh.
- Sell the "always escapable" promise visually — since chase speed is hard-capped below sprint, let the eyes/omni dim and shrink as the gap opens so escape feels *earned*, making the next "one more run" irresistible.

## 6. Prop and physics feel
**Current read:** The physics *math* is honestly decent — contact-point impulses can tip and roll props, crates are real RigidBodies — but the pillar is mute and weightless: a thrown crate sails at a flat 14 m/s with no spin and lands, bounces, and shatters against the barn in total silence, so the "funny physics" promise never actually lands.

**What it likely needs**
- The single most damaging gap: zero collision/impact/throw/drop audio anywhere. The 7 crates need a velocity-scaled wood-thunk on hard contacts and a softer scuff on light slides — without it the comedy engine is a silent prop.
- The throw is dead-flat — it sets linear velocity straight down the camera with **no angular velocity**, so crates fly like guided missiles, not tumbling junk. The comedy is in the *tumble*.
- Held objects don't rotate at all — only position lerps, so a carried crate stays bolted to one orientation and feels like a UI element glued in front of the camera.
- Only 7 crates exist across the whole maze, one per room — too sparse to ever cluster into a satisfying pile-up or a panic-throw barricade. The field reads as empty of loose junk.
- Crates use the default physics material — no bounce tuning, generic friction. Mass-5 wood should land with a dead thud; right now they slide too cleanly and stack too neatly for slapstick.

**Improve first (cheap, high-impact)**
- Wood-impact SFX with velocity-gated volume/pitch — highest perceived-quality-per-effort in the department; converts the existing good physics from silent to satisfying in one stroke.
- Add spin (random angular velocity) to throws and drops — a tumbling crate instantly looks funnier and more physical than the current rigid dart, costs no new systems.
- Add 2–3 more cheap loose primitives (buckets/barrels/hay-bale boxes) clustered near the tractor and stations, to knock through during the panic return.
- Tune crate friction/bounce via a physics material so a hard throw skids and a drop dies flat.

**Can wait until later**
- Breakable/splintering crates with debris — fun but a new VFX+spawn system; a good thunk gets 80% of the payoff.
- Per-surface impact variants (dirt vs. barn vs. metal tractor) — one solid wood-thunk covers the slice.
- Interactive/collidable windmill blades — explicitly a free-spinning visual; getting clipped is scope creep.
- Throwable-crate-as-weapon monster interactions (stagger/distract) — a new monster-reaction system; don't build it just to polish it.

**Makes it feel more professional**
- Enable contact monitoring and drive impact audio off real collision velocity — graded response (gentle nudge quiet, full throw loud) is the difference between a toy and a physics object.
- Add soft pickup/release cues so grabbing/dropping the spring-held crate has a tactile "clunk" — reinforces that the grab is intentional, not a glitch.
- A subtle held-object orientation follow (slow rotational lerp) so carried crates settle into your facing — the position-only lerp is the most "demo-grade" tell in first-person handling.
- Tie crate noise into the existing monster-hearing system — a loud crash near the patrolling Chaser should register as a noise event, matching the world's own rules.

**Makes it feel more fun**
- A velocity-pitched thunk + tumble turns panic-throwing a crate during frenzy into a genuine comedy beat — chucking junk over your shoulder while the capsule slides after you is exactly the REPO/Lethal moment the slice is missing.
- Let a hard throw stagger/nudge the monster on contact — gives the comedy a *purpose*; a desperate "buy myself one second" throw is the emergent gag that drives "one more run."
- Cluster crates where the player must barge through (a station doorway, the tractor approach) so bodies scatter loudly right at a tension peak.
- Make the crash audible to the Chaser so a clumsy throw can backfire and *attract* it — risk/reward turns the toy into a real decision.

## 7. Station interaction feel
**Current read:** Functionally complete and readable, but every activation is silent, instant-committing, and feedback-starved — a tiny sphere swaps color and a billboard label counts up a percentage, which reads as a debug placeholder rather than a tense hold under a hunting monster.

**What it likely needs**
- The most-felt gap: stations emit a noise pulse every 1s with NO audio and NO visual tell, so the core "this is LOUD and drawing the monster" mechanic is invisible. The consoles need a diegetic loud-loop (generator chug / fuel pump / gate motor) that grows more frantic as you hold, plus a synced pulse on each emit — that pulse *is* the tension, and it's mute.
- "Hold E" is a lie — one press latches activation and the player just stands there while progress ticks; releasing E does nothing. Either make it a true held drain (releasing stops, re-pressing resumes) so the player physically commits, or rebrand the prompt to "Press E to start." The current mismatch undercuts the panic of a long commit.
- The tiny emissive indicator sphere is doing ALL the work and is too small/abstract on a dark console. The missing progress ring/bar lives here — the percentage is buried in a billboard line, so there's no at-a-glance "how close am I" you can read while spinning to check for the monster.
- The gate's power-gate + no-fuel confirm ("OPENING THE GATE STARTS THE FINAL HUNT") is the scariest decision in the run, delivered as flat amber text — no danger-red shift, no warning drone, no held-breath pause. It should feel like arming a bomb.
- Cage deposits resolve in one frame with a text flash and a noise emit — no thunk, no value visibly dropping in, no count-up. The >1x gate-side cage (the deliberately dangerous bank) reads identically to a safe one; the multiplier should announce itself.

**Improve first (cheap, high-impact)**
- ONE looping activation SFX per station kind + a per-second noise "clank" — converts the invisible noise mechanic into felt tension for three audio hooks. **Highest feel-per-effort in the category.**
- Pulse the indicator's brightness in time with each noise emit (a hard flash that decays) — reuses the material you already drive, gives the missing "I am loud" visual tell for free.
- Make the gate confirm state visually distinct — pulsing danger-red indicator, bumped prompt outline/scale during the confirm window, so the "final hunt" warning intrudes rather than reading as another status line.
- Give cage deposit a satisfying resolve — coin/chunk SFX, a flash to amber-gold, and let the "+$N" linger.

**Can wait until later**
- A real progress RING / world-space arc bar — nicer than text %, but an indicator brightness pulse buys most of the benefit cheaper.
- Lever/handle/valve animation (breaker pull, pumped handle, cranked wheel) — high-fidelity and on-theme, but new prop+anim work that doesn't change whether the slice plays well.
- Spark/welding/particle VFX — on-brand, but audio + emissive pulse deliver the "working and loud" read far cheaper.

**Makes it feel more professional**
- Unify prompt language and timing — flash durations differ arbitrarily (station 3s, cage 2s) and the tractor's gate-check has no indicator equivalent. One prompt grammar and flash cadence across all four interactables reads as authored.
- The "DONE" state is a static green sphere + text suffix — give it a short settle (indicator easing to green, activation loop spooling down, a single confirm-chunk) so interactions *finish* instead of just stopping.
- The gate prop slides up 3m in 1.2s like an elevator door — even a motor-whine SFX + a tiny positional shake would make it read as heavy machinery.

**Makes it feel more fun**
- Lean into dread-of-commitment — once activation starts you're loud for ~15s and can't take it back; a rising-intensity bed makes the player feel the monster being summoned by their own progress. "I started the gate and now I'm trapped at the console watching the bar" is the best moment you have; silence wastes it.
- Make the per-second pulse a heartbeat the player can use — if they can HEAR each clank, they'll instinctively glance for the monster on every one, turning a hold into an active fear loop.
- Punctuate the no-fuel confirm with a committal sound (heavy switch-throw) + an immediate environmental jolt, so pulling that trigger is the funniest/scariest decision in the run, not a double-click.
- Let the high-multiplier gate-side cage taunt — a brighter, greedier indicator and a fatter payout SFX so players are tempted to bank there during the dangerous window. The "one more deposit" hook.

## 8. Extraction / return-run intensity
**Current read:** Mechanically the return run exists, but it lands as a quiet HUD-color swap and a fog-density bump — the gate rises in silence, the 10s tractor startup is the least dramatic moment in the slice, and "ESCAPED" arrives with no exhale; the climax currently has no climax.

**What it likely needs**
- The gate release is the most important beat and it's mute — the prop tweens up in silence, no shake, no light change. It must announce the hunt: metallic groan/clank on the rise, a low sub swell, a hard ambient/fog snap timed to the tween.
- The intensify fires once and is done — fog ×1.6, ambient ×0.7, then nothing for the entire sprint back. The return phase needs a *sustained, escalating* pressure curve (fog/desaturation/ambient creeping further hostile over ~20–30s) so the world keeps tightening as the player runs.
- The 10s tractor startup is just a text percent and a 1s noise ping — no cranking audio, no headlight snap, no rising build. The player stands still for 10 loud seconds with no felt sense the monster is closing. The spot that most needs a closing-pressure curve.
- Frenzy chase (6.2 vs 8.0 sprint) is correctly escapable, but the player has no *readout* of how close the monster is — the black capsule has no shadow and the omni casts none, so the near-miss terror is invisible. The chase needs a proximity-driven audio/screen cue.
- The whole return run has no music or sustained stinger — it relies entirely on the looped growl. The climax wants its own frenzy bed that ducks in on gate-release and out on extraction.

**Improve first (cheap, high-impact)**
- A gate-release one-shot (heavy clank + sub swell) + a sharp downward ambient stab on the *same* 1.2s tween — biggest perceived-quality jump for the least work; converts the dead-silent gate into the hunt's starting gun.
- An engine-cranking loop on the tractor that gets healthier as progress climbs (chug… chug-chug… turning over) + a headlight snap-on near ~80% — turns a silent text bar into a tangible "come ON, start" using assets already at the tractor.
- Layer a rising tone/heartbeat tied to progress during the hold so the 10 seconds *feel* like the walls closing in; punctuate hard at 100% before the overlay.
- Make "ESCAPED" arrive with a beat — a half-second hard cut to black + engine-roar before the green card, instead of an instant pop.

**Can wait until later**
- A drivable tractor / vehicle physics — the scripted hold-and-overlay is slice-appropriate; don't build the truck to polish a 10-second hold.
- A bespoke adaptive music score with stems — a single ducked frenzy bed is enough; adaptive layers are later-game scope.
- The "shut the door on the monster" closeable-gate tactic — a separate system; don't gate the climax on it.
- A cinematic extraction camera (pull-back to headlights driving off) — high value eventually, expensive vs. the audio/light wins.

**Makes it feel more professional**
- Time every return-phase change to a shared beat — gate clank, fog snap, frenzy growl, and HUD swap should hit on one frame, not scatter across separate functions. Synchronization is what reads as AAA.
- Replace the one-shot intensify math with a tween so the transition *moves* (fog/ambient lerping over ~1.5s) — a hard jump reads as a value change, a ramp reads as the night turning on you.
- Give the tractor finale an audio "button" — engine catches, a beat of held breath, then the overlay; professional climaxes resolve tension deliberately rather than cutting mid-noise-ping.
- Verify the frenzy bed and fog escalation tear down cleanly on extraction and restart — the env values are mutated in place, so confirm a replay starts from a true clean baseline.

**Makes it feel more fun**
- The clank + sudden frenzy growl right as the player has to turn and run is the slice's signature "oh no, here we go" laugh-scream — lean into the abruptness of the snap.
- Turn the tractor hold into a panic-comedy set piece — the engine that *almost* catches, footsteps audibly closing, headlights popping at the last second: the REPO/Lethal "we're gonna make it… ARE we?" peak.
- Reward the near-miss — a proximity whoosh/heartbeat spike when the chaser gets within a couple metres makes barely-escaping the most replayable moment in the run.
- Punctuate "ESCAPED" with a triumphant engine-roar-and-tires sting — survival feeling celebratory and loud, against the dread build, is what pulls "one more run."

---

## Hold The Line (do NOT polish yet)

- **Drivable tractor / vehicle physics + cinematic drive-off camera** — the scripted hold-and-overlay is slice-appropriate; building a truck to polish a 10-second hold is pure scope creep.
- **Skeletal-rigged monster with limbs/walk cycle** — the sliding black capsule is ON-identity; a janky walk cycle would look strictly worse. Defer rigging entirely.
- **A real corn-stalk MultiMesh replacing the box walls** — correct long-term, but expensive; the "corn-on-box" scatter trick buys most of the read for the slice.
- **Co-op / networked presentation art** — the slice plays single-player and no co-op systems exist; building multiplayer-facing art now polishes something that isn't there.
- **Re-enabling MoonLight shadows for a full light-direction pass** — highest-fidelity but most expensive (perf + grade re-tune); the disabled-shadow choice is defensible and the flashlight carries tension. Cheap blob shadows cover grounding.
- **Breakable crates, per-surface impact variants, reverb zones, custom font** — real polish, but one good wood-thunk, one anchored HUD, and one ducked frenzy bed get 80% of the payoff at a fraction of the cost. Content/fidelity passes, not slice-critical.
- **Adaptive multi-stem music + crate-as-weapon monster-stagger system** — both are new systems (escalation controller, monster-reaction logic); a single ducked bed and an audible-to-the-AI crash deliver the slice's needs without the build.

## Identity Guardrails (keep it from becoming a generic clone)

- **The comedy lives in the physics and the panic — NEVER in the monster or the UI.** The Chaser stays deadly-serious and calmly slides through the crates you flail at it; that contrast IS the joke. No clowning, no quips, no winking HUD.
- **Keep the monster a near-black silhouette that dissolves to two red eyes in fog.** The dread is "is that a scarecrow's amber eyes or the monster's red ones?" — protect that read; never over-model it into a creature you can fully see.
- **Fog is a MECHANIC, not decoration — it must hide things and breathe.** Warm = your flashlight/safety, cold blue = the hostile night; let nothing else compete for warm, and the frame always reads at a glance.
- **Preserve the dread-build → frenzy SNAP as the centerpiece.** The ~75s blind safe phase must feel like the night holding its breath so the gate-release flip lands as a gut-punch; never flatten the two phases into one mood.
- **Keep the escape a CHAIN, and keep being loud genuinely dangerous.** Power→fuel→gate→extract with each station broadcasting your position is the spine; every loud action must be felt as a risk, never a free button-press.
- **Never break the "always escapable" promise.** Chase speed stays hard-capped below sprint; a committed runner WILL pull away, and the eyes/omni should visibly dim as the gap opens so escape feels earned — that's what fuels "one more run."
- **This is a Midwestern cornfield at night, not a facility or a moon.** Scarecrows, barn, windmill, tractor, dirt, and corn are the bespoke identity — lean on them; never let it drift into the generic industrial-sci-fi look of its REPO / Lethal Company cousins.

---

**The one-line takeaway:** the slice's systems are done; its **feedback** isn't. Make the player *hear and
see* every loud thing they do and every metre the night closes — sound on the crates, sound on the
stations, a death that lunges, shadows under everything, and a return run that escalates instead of
snapping once. That single theme covers ~80% of the punch list and is what will make it stop looking like
a prototype.
