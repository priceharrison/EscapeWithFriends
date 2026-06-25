# Cursed Valuables — Design Document

> Supporting document for `docs/current_game_direction.md`.
> **Cursed loot is a SECONDARY, optional chaos layer — not the core of the game.** The core is
> monster tension (hiding, running, sound/light discipline, separation, communication). Loot exists
> to *tempt players into breaking that discipline*. This system is rich, but it is the spice, not
> the meal. Keep that hierarchy in mind throughout this document.

---

## The Core Idea

Every valuable is a physics object with two properties: **value** and **curse**.

The curse is *inactive while the item sits untouched*. The moment a player picks it up, the
contract begins. The curse does not punish the player for finding the item — it punishes them
for keeping it. Greed is the trigger.

**Loot is always optional.** The level's objective is survival/extraction; a cautious team can win
clean with zero cursed items. Cursed valuables are opt-in bonus score and self-inflicted risk —
the reason a disciplined run turns into a panicked one.

---

## Anatomy of a Cursed Item

Every item has four components:

| Component | What it is | Example (Music Box) |
|-----------|-----------|---------------------|
| **Value** | Quota credit when deposited | High |
| **Trigger** | What activates the curse | Being carried (timer) |
| **Effect** | The mechanical problem created | Emits escalating noise; draws monsters |
| **Tell** | Honest warning the player can observe | Audible melody, rising in volume |

**The Tell is non-negotiable.** Players are never blindsided by hidden math. The music box audibly
gets louder — you *know* you're ringing the dinner bell. The gap between "I know this is bad"
and "I'm doing it anyway" is where both comedy and dread live.

---

## Curse Archetypes

These are the building blocks. Each item uses one or more:

| Archetype | What it does | Mitigation approach |
|-----------|-------------|---------------------|
| **Escalating noise** | Grows louder / wider-radius the longer carried | Set it down to reset; relay between players |
| **Monster magnet** | Passively increases monster aggression and draw radius | Move fast; avoid lingering |
| **Random burst** | Fires a loud noise at unpredictable intervals | Accept the risk; watch the pattern |
| **Encumbrance** | Slows the carrier; may require two players | Coordinate; hand off; route |
| **Light sabotage** | Flickers / dims the carrier's flashlight | Pair with a teammate who holds light |
| **Misdirection audio** | Plays fake monster sounds to the carrier | Learn to distrust what you hear |
| **Honest-but-loud tradeoff** | Warns of real danger but is itself the noise | Choose: information or silence |
| **Visual fake scare** | Spawns harmless visual events near the party | Distinguish real vs. fake by other senses |
| **Mimic** | Disguises itself as loot; hostile on grab or deposit | No mitigation — pure risk |
| **Co-op lock** | Cannot be moved by one person | Requires coordination; locks two players |

---

## Loot Rarity Tiers

Five tiers. Value scales *faster* than curse severity — the curve must always tempt.

| Tier | Name | Value | Curse Load | Design intent |
|------|------|-------|-----------|---------------|
| **Junk** | Trash | Trivial | None | Control group. Shows players what zero-curse feels like. Boring by design. |
| **Common** | Trinkets | Low | One mild effect | Bread and butter; teaches the basics. |
| **Rare** | Oddities | Medium-High | One real curse | The everyday gamble. |
| **Epic** | Relics | High | Two stacked curses | "Should we?" moments. Run-defining. |
| **Cursed/Mythic** | Abominations | Massive | Multiple curses + escalation | "We're either rich or dead." One per level, advertised. |

**Key tuning notes:**
- Junk exists to make players feel silly for grabbing it. It's the baseline.
- The value jump between tiers should feel irresponsible to ignore.
- One Abomination per level, known to all players from early in the run. It anchors greed.
- Tiers should be visually readable instantly (glow, particles, ornamentation).

---

## Mitigation Rules

Most curses can be *managed*, never fully removed:

- **Set it down** — resets or pauses escalating curses. But now it isn't progressing toward quota,
  and something might be coming.
- **Hand it off** — curse transfers to the new carrier. Blame also transfers. Comedy is included.
- **Relay staging** — carry to a safe waypoint, hand off, move forward. Slows the run; reduces risk.
- **Two-player carry** — splits burden but locks two players to one task.

Skill expression is **curse logistics**: routing, relaying, and timing your cargo through a
level that is actively hunting the noise you are making.

---

## Monster Relationship to Loot

Monsters are the **primary game**; cursed loot is one of several things that feeds them. A monster
hunts the player's gait noise, deposit events, and light long before any cursed item is involved —
loot simply turns the player into a much louder, brighter, slower target. The same Tell that warns
the player also feeds the monster. Honest, symmetrical, fair.

The interesting inversion is that cursed items make the player *carry their own danger* into the
monster's path — but the danger is the monster, not the item. Loot escalates an encounter; it does
not create the threat.

Concrete example from the built slice: **the blind Listener** (`core/monsters/listener.gd`) cannot
see, so a still, silent player is safe even in the open — but a screaming Music Box or Crying Doll
in hand pulls it straight to you. That is the whole role of cursed loot in one interaction.

See `docs/current_game_direction.md` for the full monster roster (Stalker, Listener, Watcher).

---

## The First 10 Cursed Valuables to Prototype

Sequenced by **archetype coverage** — each proves a distinct curse type.

| # | Item | Tier | Archetype | Effect | Tell |
|---|------|------|-----------|--------|------|
| 1 | **Music Box** | Abomination | Escalating noise | Volume and draw radius rise while carried; reset on set-down | Audible melody, rising |
| 2 | **Golden Idol** | Epic | Monster magnet | Constantly increases nearby monster aggression | Low ominous hum, golden glow |
| 3 | **Crying Doll** | Rare | Random burst | Wails at random intervals | Occasional whimper between bursts |
| 4 | **Heavy Safe** | Epic | Encumbrance | Slows carrier dramatically; may need two players | Visible strain; slow waddle |
| 5 | **Flicker Gem** | Rare | Light sabotage | Flickers and dims the carrier's flashlight | Gem pulses in sync with flicker |
| 6 | **Whispering Mask** | Epic | Misdirection audio | Plays fake monster sounds to the carrier | Faint whispering when held |
| 7 | **Static Radio** | Rare | Honest-but-loud | Warns of real monster proximity; emits loud static | Static volume = monster distance |
| 8 | **Trick Mirror** | Epic | Visual fake scare | Spawns harmless visual jump-scares near the party | Reflective shimmer |
| 9 | **The Mimic** | Cursed/Mythic | Mimic | Looks like top loot; turns hostile on grab or deposit | Subtly *too* perfect; slight wrongness |
| 10 | **The Twin Relic** | Cursed/Mythic | Co-op lock | Requires two players to carry; massive value | Two handles, won't budge solo |

This set covers every archetype. If all ten feel distinct, the curse system is rich enough to
build many more cheaply.

---

## How Cursed Loot Creates Comedy and Horror

**The inversion:** In most horror games, danger comes *at* you. Here, you *carry* the danger.

**Horror comes from:**
- Loss of control (item acts on its own)
- Forced bad choices (keep it and get hunted, or drop it and lose the run)
- Dread with a countdown (visible escalation toward a known consequence)

**Comedy comes from:**
- Friends as the punchline (the doll cries; four panic-creatures scatter)
- Blame and betrayal ("Who picked up the idol?!")
- Physical slapstick (panic-creature bodies + awkward physics objects = pratfalls)

**The golden loop of one cursed item:**
> Temptation → Commitment → Escalation → Panic → Slapstick resolution → Story

The tone ratio (50% horror/tension, 40% funny, 10% chaos — see `docs/current_game_direction.md`) is
achieved by alternation: quiet tense exploration (horror) → grab the prize → chaotic scramble
(comedy) → near-death (horror) → ridiculous escape (chaos). The survival layer stays scary; the
loot is where the slapstick enters.
