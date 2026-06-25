# Panic-Creature Players — Design Document

> Supporting document for `docs/current_game_direction.md`.
> The panic-creature body is the character identity that makes the **monster tension** read as
> comedy. Its states are driven *primarily by the monster* (fear, hiding, fleeing) and only
> *secondarily by cursed loot*. Keep that ordering when reading the loot references below.

---

## The Identity Statement

Player characters are goofy, non-human, bean/gnome/toy-like creatures with big expressive eyes,
physics-reactive cosmetics, and bodies that visually broadcast emotional state at all times.

**The contrast that defines the tone:**
A creepy, grimy world — populated by stupid little squishy creatures panicking inside it.
The creature looks like it does not belong in this world, and that is the joke.

Comedy comes from the *game*, not just from player voice chat. The bodies emote as the monster
looms, the team scatters, and the loot misbehaves — and it reads as funny even with quiet players
or strangers in the lobby. The body turns genuine monster-driven fear into the joke.

---

## Visual Design

**Silhouette:**
- Bean/gnome/toy body shape. Rounded, soft, squishy. No realistic anatomy.
- Big expressive eyes as the primary emotional anchor. Eyes carry ~80% of readability.
- Stubby limbs, oversized head-to-body ratio.
- No faces beyond eyes and an optional tiny mouth. Minimalism is funnier.

**Customization:**
- Body color (full palette)
- Body proportions (height/roundness sliders — tall/round/stubby)
- Eye style
- Cosmetics (hats, glasses, backpacks, accessories)

**Art direction:** The creature should be visually bright and toylike against the dark, grimy
level environment. The contrast itself communicates tone without any UI.

---

## Body States (Panic States)

The body is a live readout of emotional and physical state. The player is **never visually
neutral** — idle reads as nervous, movement reads as panicked. States layer and blend.

States are **involuntary and visible to all players**. You cannot hide your panic. That
involuntary visibility is the social comedy engine.

| State | Trigger | Body expression | Tone |
|-------|---------|-----------------|------|
| **Calm** | Default / safe | Gentle nervous idle sway, eyes normal | Baseline |
| **Spooked** | Sudden noise or scare event | Full-body flinch, eyes pop wide, brief freeze | Comedy + horror |
| **Sprinting/Flailing** | Fast movement | Arms windmill, body overshoots turns, leans hard | Comedy |
| **Exhausted** | Stamina depleted | Hunched, wobbling, droopy half-lidded eyes, slow | Comedy + vulnerability |
| **Burdened** | Carrying heavy or cursed loot | Bent forward, straining posture, slow waddle, strained eyes | Comedy + tension |
| **Terror** | Monster within close range | Whole body trembles, tiny rapid steps, eyes at maximum | Horror |
| **Hit / Downed** | Taking damage | Comedic ragdoll pratfall, dazed spiral eyes | Chaos |

**Design rules for states:**
- States blend and stack (exhausted + terror should read as both simultaneously).
- States are driven by real game data. **Monster proximity and detection are the primary drivers**
  (Spooked, Terror, eyes-track-monster); stamina and damage are secondary; cursed-loot weight and
  curse events are a third, optional amplifier.
- Cursed loot triggers or amplifies states, but the monster is what the body is most afraid of.

---

## Physics Cosmetics

Physics-jointed accessories that wobble, swing, flop, and fly off in response to movement and
panic states.

**Examples:**
- Hats that bounce and tip; fall over the eyes on a pratfall
- Glasses that go askew when hit
- Backpacks and capes that swing and drag during movement
- Floppy ears, antennae, scarves — anything on a spring joint

**Design rules:**
- Cosmetics are **purely visual** — never affect hitbox, stats, or gameplay advantage.
- They **exaggerate** body states rather than fight them. The physics cosmetic is an amplifier.
- Build the spring/jiggle system once; every new cosmetic is cheap incremental content.
- Cosmetics are the "make your guy" hook that drives co-op buy-in and attachment.

---

## The First 10 Character Reactions to Prototype

Sequenced by comedy-per-effort. Eyes first — cheapest, highest return.

| # | Reaction | Driven by | What it does |
|---|----------|-----------|--------------|
| 1 | **Eyes-wide flinch** | Spooked state | Eyes pop huge on any sudden noise or scare. The single most important reaction — build first. |
| 2 | **Burdened slump** | Carrying heavy/cursed loot | Body bends forward, waddle slows, eyes strain. |
| 3 | **Terror tremble** | Monster within close proximity | Whole body shakes, tiny rapid steps, eyes at maximum. |
| 4 | **Sprint flail** | Fast movement input | Arms windmill, body overshoots direction changes. |
| 5 | **Exhausted droop** | Stamina empty | Hunched, wobbling, droopy half-lidded eyes. |
| 6 | **Pratfall** | Taking a hit | Comedic ragdoll faceplant, dazed spiral eyes. |
| 7 | **Eyes-track-monster** | Monster in line-of-sight or proximity | Eyes auto-lock onto the nearest threat, even mid-task. Involuntary. |
| 8 | **Squeak voice** | Panic states active | Non-verbal gibberish/squeak voice pitched to body size, rising with fear level. |
| 9 | **Hat-flop physics** | Movement + flinch events | One placeholder physics hat that bounces, tips, and flies off on a pratfall. |
| 10 | **Show-off emote** | Voluntary, holding loot | "Look at this!" — raise the valuable proudly. Usually immediately regrettable. |

**Why this order:** Reactions 1–3 establish the core panic-creature identity with almost no art
investment. Reaction 7 (auto-tracking eyes) is the secret weapon — involuntary expression is
funnier than any scripted emote. Reactions 8–10 prove sound, cosmetics, and voluntary comedy.

---

## Emotes and Expression

Emotes are the **voluntary** comedy layer. Panic states are involuntary; emotes are deliberate.

**Categories:**
- **Reactions:** Point, wave, panic-flail, cower, celebrate, cry.
- **Social:** Dance, laugh, "hurry up" gesture, shrug.
- **Loot-related:** "Look at this!" (show off a valuable), "DROP IT" gesture, blame-point.

**Design rules:**
- Fast and spammable. Quick radial or hotkeys, usable mid-panic.
- Non-verbal squeak/gibberish voice per creature (no VO cost; readability from proximity).
- Pitch and tone tied to body size and fear level.
- The involuntary eye reactions matter more than any emote. Invest there first.

---

## Relationship to Monster Tension and Loot

The body's job is to broadcast fear of the monster first, and the trouble the loot is causing second.

**Primary — monster-driven (the bulk of expression):**

| Monster event | Body reaction |
|---------------|---------------|
| Hears something / sudden noise | Spooked flinch; eyes pop wide |
| Monster in proximity or sight | Terror tremble; eyes auto-lock onto the threat |
| Fleeing at sprint | Sprint flail; body overshoots turns |
| Hiding in a hide spot | Frozen, wide-eyed, holding still |
| Caught / hit | Pratfall |

**Secondary — loot-driven (amplifiers):**

| Loot event | Body reaction |
|------------|---------------|
| Picking up a heavy/cursed item | Burdened slump activates |
| Curse escalates (e.g., music box gets loud) | Spooked flinch; eyes widen — *because it summons the monster* |
| Depositing successfully | Brief celebrate before the lights dim |

The body is always telling the story of **how scared of the monster the player is** — and cursed
loot is one of the loudest reasons to be scared. This is what makes the character identity and the
monster tension feel like one game.
