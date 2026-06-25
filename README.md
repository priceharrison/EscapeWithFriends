# Escape With Friends — Project Scaffold

This is the starting Godot 4 project for **Escape With Friends**, scaffolded
to match the Technical Design Document and ready for **Roadmap Milestone
M0 — Pre-Production / Technical Prototyping**. It's intentionally mostly
empty: folders with a `README.md` pointing back to the relevant design doc
section are where systems will go as they're built, not features that exist
yet.

Read this alongside the six design documents (Design Review, GDD, TDD,
Networking Architecture, Roadmap, Steam Strategy) — comments throughout the
code reference specific sections of those docs.

---

## 1. Setup

1. **Install Godot 4.3 or newer** (the non-.NET / GDScript build) from
   [godotengine.org](https://godotengine.org/download).
2. **Install GodotSteam.** Follow the instructions in
   `addons/godotsteam/README.md` — you need to download the GDExtension
   build separately; it's not bundled here.
3. **Make sure the Steam client is running and you're logged in** before
   testing anything in this project. GodotSteam needs a live Steam client
   to talk to, even during local testing.
4. Open `project.godot` in Godot. The default scene
   (`core/network_test/steam_p2p_test.tscn`) is the M0 networking smoke
   test described below.

This project ships with `steam_appid.txt` containing `480` — Valve's public
**Spacewar** test App ID, meant exactly for this kind of early testing
before you've registered your own Steamworks app. **Delete this file before
shipping** (Valve's own recommendation) once you swap in a real App ID
ahead of the Roadmap M7 store page milestone.

---

## 2. Testing the M0 Steam P2P Smoke Test

This is Roadmap M0, test #1: confirm two players can find each other over
Steam and exchange a packet, before anything else gets built on top of it.

**Important constraint:** Steam only allows one logged-in session per
account on a given machine, and both instances would otherwise report the
*same* Steam ID — which doesn't actually test two distinct peers. To test
this for real you need **two different Steam accounts**, on either:
- two separate machines (e.g., you and a friend), or
- one machine with a second (even a free/throwaway) Steam account logged
  into a second Steam client session, if your OS/Steam setup supports that.

Asking a friend to run this with you on their machine is the simplest path
and also doubles as your first real-world latency test.

**Steps:**
1. Run the project on machine/account A. Once the status label shows
   "Steam ready as...", click **Create Lobby (Host)**.
2. Note the Lobby ID printed in the log.
3. Run the project on machine/account B. Paste that Lobby ID into the
   "Lobby ID to join" field and click **Join Lobby**.
4. Once both show "In lobby... ", click **Send Test Packet To Lobby** on
   either instance. You should see a green "Received from..." line appear
   in the other instance's log.

If that works, M0 test #1 is done — move on to test #2 (movement + Tier 1
prop physics, no networking yet) per the Roadmap.

---

## 3. Project Structure

```
autoload/              Singletons from TDD section 2.1 (GameManager,
                        NetworkManager, SaveManager, EconomyManager,
                        AudioManager) — wired up in project.godot already.
core/
  network_test/          The M0 smoke test scene (this milestone).
  player/                 Player controller — Roadmap M1.
  interaction/            Tier 1 prop physics + noise system — Roadmap M1.
  monsters/
    archetypes/             Chaser/Stalker/Ambusher/Swarm base behavior — M3/M5.
    themes/                 Per-theme reskins of the above — M5.
  level_generation/       Room-graph generator — M0 (standalone), M1+ (real).
  extraction/              Timed extraction sequence — M3.
  escalation/              Hidden phase clock — M3.
data/                   Resource definitions (rooms, props, items, monsters)
                        — data-driven content, see TDD section 2.3.
ui/                     hud/, minimap/, shop/, lobby/, results/ — M1-M4.
levels/                 Theme kits (Backrooms, Cornfield Maze for v1) — M1+.
home_base/              The bunker — M4.
addons/godotsteam/      You install this — see its own README.
```

Each folder's `README.md` names the GDD/TDD section it implements and which
Roadmap milestone it belongs to — useful both for you and for any AI
assistant picking up a folder cold.

---

## 4. Known Gaps in This Scaffold (By Design)

- **No real player controller, props, or level generation yet.** Those are
  Roadmap M0 (continued)/M1, not part of this initial scaffold — this
  commit only covers the networking smoke test and the autoload skeleton.
- **EconomyManager and SaveManager are not yet networked/host-authoritative.**
  Both have `TODO` comments pointing at the Roadmap milestone and Networking
  Architecture document section where that gets built (M3).
- **No real lobby UI.** `core/network_test/` is throwaway test code, not the
  production lobby flow described in the Networking Architecture document
  section 3 — that's a Roadmap M2 task (`ui/lobby/`).

None of this is an oversight — see the Roadmap doc for the intended build
order and reasoning.
