# Escape With Friends — Current Game Direction

> **Status:** Direction corrected 2026-06-25. **Monster tension is the primary game.**
> This document supersedes all prior direction documents, including the earlier 2026-06-25
> draft that treated cursed loot as a core pillar. Cursed loot is now a *secondary, optional
> chaos layer*, not the center of the game.

---

## One-Line Pitch

*A co-op horror extraction game where the main fun is monster awareness, hiding, running, and
panicked communication with your friends — and the valuables you grab are optional cursed chaos
that makes surviving harder and funnier.*

The monster is the star. The loot is the thing that makes you do something stupid near the star.

---

## The Two Pillars

### Pillar 1 — Monster Tension (the primary gameplay)

The core fantasy is **surviving monsters with your friends**. Every core system serves the
moments below:

- "Where is the monster?" / "Did you see it?"
- "Hide, hide, hide." / "RUN."
- "Where are you?" / "I lost you." / "Don't come this way."
- "It's near me." / "I hear something." / "Turn your flashlight off." / "I'm trapped."

This is built from five interlocking mechanics:

1. **Hiding & line-of-sight** — break sight, use cover and hide spots; the counter-verb to running.
2. **Running & stamina** — short, loud, expensive bursts that end in breaking contact, not marathons.
3. **Flashlight discipline** — light lets you see *and* be seen; off is safe but blind.
4. **Sound & noise** — what you hear is your primary sensor; what you emit is what hunts you.
5. **Proximity communication & separation** — getting split up and talking your way back together.

The default state of play is **quiet, creeping tension** punctuated by **spikes of panic** — not
constant action. If players are sprinting all the time, the design has failed.

### Pillar 2 — Panic-Creature Players (the character identity)

Playable characters are goofy, non-human, bean/gnome/toy-like creatures with big expressive eyes,
physics-reactive cosmetics, and bodies that broadcast emotional state. Their job is to make the
fear *funny*: the body involuntarily emotes terror, exhaustion, and panic, so the horror reads as
comedy even with quiet players. See `docs/panic_creature_players.md`.

**The contrast:** a creepy, grimy world — populated by stupid little squishy creatures panicking
inside it.

> **Cursed loot is NOT a pillar.** It is a secondary, opt-in system (see below) that exists to
> tempt players into breaking their own monster discipline.

---

## Core Loop

```
INFILTRATE → SENSE → DECIDE → SURVIVE → (optional GREED) → OBJECTIVE → "OH NO" → EXTRACT
```

- **Infiltrate** — the team enters a dark maze with a shared objective and a known extraction point.
- **Sense** — read the environment: footsteps, growls, flickers, doors. *"Where is it?"*
- **Decide** — hide / run / split / regroup. The heartbeat. Group decisions under bad information.
- **Survive** — execute: break line of sight, go quiet, reach a hide spot, lose the monster.
- **Greed (optional)** — cursed valuables are detours that raise the payout but make noise/light/panic.
- **Objective** — complete the level's task (e.g. retrieve key items, reach the exit). Loot is never
  the objective — it's a bonus.
- **"Oh no" phase** — completing the objective wakes the level up: monsters frenzy, lights dim, the
  map you crept through is now hunting you.
- **Extract** — fight back to the exit through a now-hostile level, often separated, often panicking.

**Emotional shape:** calm dread → spike of terror → ragged relief → bigger spike. Not a steady grind.

**Round structure (target: ~8–12 min):**
- The objective is survival/extraction-driven, not loot-quota-driven.
- Optional cursed loot adds bonus score and self-inflicted risk.
- Objective complete → extraction opens → escalation pushes the team out.
- Wipe = lose un-banked progress. Escape = bank it.

No shop economy mid-run. No vehicle. No body-recovery as the central hook.

---

## Monster Design — Fear Without Unfairness

The cardinal rule: **the monster is dangerous but legible.** A death should always leave the player
able to say *"I should have done X."* It must never feel random.

- **Always telegraphed** — every monster announces itself (sound, light flicker, silhouette) before
  it can kill. No silent ambush kills.
- **Escapable by default** — base chase speed is always *below* a sprinting player. Getting caught
  means a navigation mistake, a dead end, or panic — not an unwinnable spawn.
- **Sightline/sound-honest** — break sight and stay quiet and it loses you. No wall-hacking.
- **Readable states** — patrol vs. alerted vs. hunting are audibly and visually distinct.
- **Recoverable mistakes** — one wrong move opens a window to correct, not an instant wipe.

### Monster Roster (first three)

Each teaches a different core skill. Build and tune these before adding more.

| Monster | Sense | Teaches | Status |
|---------|-------|---------|--------|
| **The Stalker** | Sight (cone + line-of-sight) + hearing | Breaking line of sight; running and hiding | Built — `core/monsters/chaser.gd` |
| **The Listener** | Sound only (blind) | Noise discipline; staying still/silent | Built — `core/monsters/listener.gd` |
| **The Watcher** | Light / gaze | Flashlight discipline; moving in the dark | Planned |

- **The Stalker** patrols, acquires by sight-cone + sound, chases below sprint speed, and gives up
  when it loses you. The baseline teacher of "break sight and go quiet." **Hiding defeats its sight.**
- **The Listener** is blind and navigates purely by sound. Stand still and it's harmless; sprint,
  talk loud, or set off a cursed item and it's on you. **Hiding does not fool it — only silence does.**
- **The Watcher** (next) punishes *light*: shining your flashlight on it, or being lit in its
  sightline, triggers it. Forces lights-off navigation and makes "turn your flashlight off" literal.

Together they force mastery of sight, sound, *and* light, and combine into hard problems (a Listener
+ Watcher in one wing: stay dark for one, stay quiet for the other).

Later (not yet): a fast short-range ambusher (teaches hide spots), a herding roamer, and a mimic
that imitates teammate voices over proximity chat.

---

## Cursed Loot — The Secondary Chaos Layer

Cursed loot's entire job is to **manufacture the bad decisions that create monster encounters.**
It is a temptation engine, not a content pillar. Every cursed item is *a reason to break your own
discipline*:

- **Makes noise** → breaks your silence → draws the monster (especially the blind Listener).
- **Affects light** → flickers/kills your flashlight → blinds you at the worst time.
- **Encumbers** → you can't sprint or fit in a hide spot while carrying it → drop-or-die choices.
- **Tempts the group apart** → the shiny thing is in the dangerous wing → separation → "where are you?"
- **Always optional** → the objective never requires it. A cautious team wins clean with zero loot;
  a greedy team scores big or dies funny.

The comedy lives *here* — the Crying Doll going off while three people hide in silence is funny
precisely *because* the monster threat is real. **Loot is the chaos; the monster is the stakes.**
Full system design in `docs/cursed_valuables_design.md`.

---

## Tone

| % | Tone | Source |
|---|------|--------|
| 50% | Horror / tension | Dark maze + monsters + hiding/running/separation |
| 40% | Funny | Panic-creature bodies + cursed-loot slapstick |
| 10% | Chaos | The "oh no" phase and both layers colliding at once |

The survival layer is played **straight and scary**; the comedy enters through the creatures and the
loot. Tone is achieved by **alternation**, not blending: quiet tense exploration → a glimpse or a
sound → panicked scramble → near-death → ridiculous escape. Ride the wave.

---

## How This Differs From Competitors

### vs. REPO
- REPO's tension is mostly *handling* (don't drop the fragile thing). Ours is *survival* — monster
  awareness, hiding, and communication come first; loot is optional risk layered on top.
- REPO's characters are spindly bots; ours are expressive panic-creatures with physics cosmetics.

### vs. Lethal Company
- LC is loot-collection with danger interrupting it. We invert the weighting: the *monster* is the
  game, and loot is the optional chaos you bring on yourself.
- LC comedy = player voice + ragdoll. Ours = the game itself (bodies emote, monsters loom, loot
  misbehaves) — funny even with quiet players.
- LC danger comes *at* you; our cursed loot is danger you *chose to carry* into a monster's path.

---

## What Is Kept From the Prototypes

| System | Origin | Role Going Forward |
|--------|--------|--------------------|
| Movement + flashlight | Cornfield | Core traversal; flashlight discipline is a primary survival mechanic |
| Chaser AI (`core/monsters/chaser.gd`) | Cornfield | **The Stalker** — the primary sight/sound monster; kept as the foundation |
| Player noise radius + gait | Cornfield | Promoted to the core stealth spine (still/crouch/walk/sprint) |
| Hiding (`core/hiding/hide_spot.gd`) | New (2026-06-25) | Hide spots break monster sight; counter-verb to running |
| The Listener (`core/monsters/listener.gd`) | New (2026-06-25) | Blind, sound-driven second monster; countered by silence, not hiding |
| Loot pickup + physics carry | Cornfield | Now the *secondary* cursed-loot layer, not the center |
| Deposit/station system | Cornfield | Optional deposit point + escalation ratchet (bonus score) |
| Return phase + extraction | Cornfield | The "oh no" exodus; preserved as the run climax |
| Maze level generator (`tools/generate_maze_level.ps1`) | Cornfield | Reuse for horror maze generation; edit the generator, never the baked .tscn |
| Lighting/ambient escalation levers | Cornfield | The escalation dial — repoint at objective completion |
| Subway tileset + scene | Subway Beat Zero | Keep as a future biome asset; not a priority now |

The pivot is mostly **recontextualizing** existing systems around monster tension, with cursed loot
demoted to a supporting role.

---

## What Is Paused

| System | Reason |
|--------|--------|
| Cursed loot as a *primary* focus | Demoted to optional chaos layer; keep the system, drop the emphasis |
| Deposit-quota as the win condition | Objective is survival/extraction; quota becomes optional score |
| Recovery cages / body-recovery | Not the unique hook; parked, not deleted |
| Cornfield / subway as final settings | One biome each, not the whole game; pause expansion |
| Any getaway-vehicle concept | Permanently out of scope |
| RPG/shop/economy between runs | Explicitly out of scope |

---

## Next Step

The monster-tension vertical slice exists: `levels/cursed_loot_mini_game.tscn` (name is legacy from
its loot-prototype origin). It now runs two monsters (Stalker + Listener), hide spots, optional
cursed loot, and an "oh no" final phase. See `docs/prototype_pivot_plan.md`.

Prove one question: *Is sensing a monster, hiding, running, and getting separated from your friends
in a dark maze — tense and fun with real players — with cursed loot as the optional thing that gets
someone killed?*
