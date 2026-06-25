# Prototype Plan — "The Monster Tension Slice"

> Supporting document for `docs/current_game_direction.md`.
> This is the smallest prototype that validates the **monster-primary** direction.
> Supersedes the earlier "Music Box Test" plan, which validated cursed loot as the core — loot is
> now a secondary layer, so the test subject is the monster, not the music box.

---

## The One Question to Answer

*Is sensing a monster, hiding, running, and getting separated from your friends in a dark maze —
tense and fun with real players — with cursed loot as the optional thing that gets someone killed?*

If yes, the direction is validated. If no, we learn why before building further.

---

## What Already Exists

The slice is built in `levels/cursed_loot_mini_game.tscn` (filename is legacy; it began as the loot
test and was re-pointed at monster tension). Current contents:

| Element | Status | Location |
|---------|--------|----------|
| Dark maze wing (procedural) | Built | `core/cursed_loot/mini_game_manager.gd` |
| Player movement / flashlight / noise / stamina | Built (reused) | `core/player/player.gd` |
| **The Stalker** (sight + sound monster) | Built (reused) | `core/monsters/chaser.gd` |
| **The Listener** (blind, sound-only monster) | Built | `core/monsters/listener.gd` |
| **Hiding** (hide spots; breaks sight, not sound) | Built | `core/hiding/hide_spot.gd` |
| Optional cursed loot (4 items) | Built | `core/cursed_loot/` |
| Deposit point + escalation + "oh no" final phase | Built | `core/cursed_loot/` |
| Panic HUD + vignette + HIDDEN indicator | Built | `core/cursed_loot/panic_overlay.gd` |

**Rule:** retarget and tune what exists. Do not rebuild these.

---

## The Core Interaction the Slice Proves

The two monsters are deliberate opposites, so hiding can't be spammed:

- **Stalker (sight):** hiding in a hide spot reliably defeats it.
- **Listener (sound):** hiding does nothing on its own — being still makes you silent, and *that*
  saves you. A screaming cursed item in your hands while you hide still brings it to your door.

This is the whole thesis in one encounter: **survival is the stakes (monster), discipline is the
skill (sound/sight/light), and loot is the optional temptation that breaks your discipline.**

---

## What Is Explicitly Out of Scope (Resist Creep)

- The third monster (The Watcher / light-based) — design exists; build after this slice validates.
- Light-attracts-monster behavior on the Stalker — deferred.
- Full panic-creature art and state set — placeholder bodies are fine for this test.
- Full cosmetic physics system, emote wheel, customization UI.
- Multiple biomes; multiplayer/Steam integration polish; shop/economy/progression.
- More cursed items beyond the four already built.

---

## Success Criteria

These cannot be validated headless. Test with real friends. Watch for three moments:

1. **The Whisper** — players naturally drop to whispering and stop moving when they hear a monster.
   *(Proves sound tension works.)*
2. **The Split** — the team gets separated and has to talk their way back together.
   *(Proves communication and separation are the fun.)*
3. **The Greed Death** — someone grabs a cursed item, it makes noise, a monster comes, and the table
   *reacts.* *(Proves loot belongs as optional spice, not the main course.)*

All three must land. If two land, examine what's missing. If none land, the monster-tension core
needs reconsidering before further investment.

---

## Manual Playtest Focus (cannot be checked headless)

- **Hiding feel** — is the enter/leave (empty-handed, aim, E) gate intuitive? Does being locked in a
  hide spot read as safe-but-tense rather than confusing?
- **The Listener** — is "go still / stop the noise" discoverable, or does it feel like it cheats?
  Tune `TIER_HEAR` (its hearing range) if it's too keen or too deaf.
- **Two-monster pacing** in the deposit room during the final frenzy — may be brutal; tune spawns
  and waypoints.
- **The intended laugh** — hide with a Crying Doll or Music Box in hand and confirm the Listener
  still finds you.
- **Flashlight discipline** — does the dark genuinely pressure players to risk the light? (Full
  light-as-bait payoff arrives with the Watcher.)

---

## Build Sequence From Here

Smallest coherent change each step; do not proceed past a step that reveals a design problem.

1. **Playtest the current slice** against the three success criteria above. Tune monster speeds,
   hearing ranges, safe-phase timing, and hide-spot placement first.
2. Make the objective explicitly **survival/extraction-driven** (retrieve key item → extract), with
   the loot quota demoted to optional bonus score. *(Deferred in the current build by request.)*
3. Add **The Watcher** (light/gaze monster) and light-as-bait behavior.
4. Add the first **panic-creature body states** (eyes-wide flinch, terror tremble, burdened slump) —
   driven primarily by monster proximity, secondarily by loot. See `docs/panic_creature_players.md`.
5. Expand the escalation ratchet and add the next cursed items only as the monster sandbox demands.
6. Only then consider biome expansion (cornfield or subway).

---

## What Stays Untouched

- `levels/test_level_1.tscn` — generated file; change `tools/generate_maze_level.ps1`, never the .tscn.
- `core/subway/` + `levels/subway_beat_zero.tscn` — preserved as experiments; do not expand yet.
- All cornfield-specific narrative/setpiece work — paused until the core is proven.
