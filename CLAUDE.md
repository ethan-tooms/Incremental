# Compost — project guide for Claude

A **3D first-person incremental game** for Steam, built in **Godot 4.7.2 (GDScript)**. Ethan directs and reviews; Claude builds.
Read `DECISIONS.md` (the source of truth), `docs/DESIGN_BRIEF.md` and `docs/ROADMAP.md` before planning any work.

## How we work (Ethan's rules — follow exactly)
1. Work in **small buckets** (see `docs/ROADMAP.md`). For each bucket: **present a plan → build → checkpoint** where Ethan reviews the result. Don't start the next bucket until Ethan approves.
2. **Verify key decisions explicitly** as we go. At every checkpoint, check the work against `DECISIONS.md` and call out any drift. When Ethan decides or changes something, add or revise an entry there (✅ confirmed / 🟡 proposed / 🔁 revised, with date and reason).
3. Ethan is a student with a **$0 budget beyond the $100 Steam fee**, about 5 h/week, and no fixed deadline. Quality comes first.
4. Push to `origin main` (github.com/ethan-tooms/Incremental) after each bucket. Ethan has allowed this.
5. Explain things in plain language. Ethan is new to game dev.

## Running, testing and checking
- Engine: `tools/godot/Godot_v4.7.2-stable_win64.exe` (git-ignored; see README for download).
- Unit tests (headless): `tools/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/run_tests.gd`
- Smoke test (real game window, plays the core loop): `... _console.exe --path . -- --smoke` → prints `SMOKE PASS`
- Screenshot: `... _console.exe --path . -- --screenshot=<abs path>.png`, then view the PNG. Use this to check visuals yourself before every checkpoint.
- Saves: real save is `%APPDATA%\Compost\save.json`. Any dev flag (`--smoke`, `--screenshot=`, `--fresh`) and the test runner use `save_dev.json` instead; `--fresh`/`--smoke` wipe it first. Bump `SaveGame.VERSION` and add a migration step whenever the save shape changes.
- Balance sim: `... _console.exe --headless --path . --script res://scripts/dev/run_balance.gd` → rewrites `docs/balance/*.csv` and prints pacing. Rerun after any price change (see `docs/BALANCE.md`).
- After adding or renaming scripts with `class_name`, run `... --headless --path . --import` once.
- Add tests (`tests/test_*.gd`, extending `res://tests/test_case.gd`) for all pure logic. Extend `--smoke` in `scripts/main.gd` for new gameplay flows.

## Code layout
- `scripts/core/`: pure logic, no scene dependencies (Economy, Upgrades = skill-tree nodes + tuning, Creatures = species stats + levels, Garden = ground grid of 9 sectors, seeds, water, growth, Finds = Collection Book sets and bonuses, YardEvents = random event timing and rewards, NumberFormat, SaveGame: save format + offline maths, BalanceSim). Keep gameplay math here so it stays testable.
- `scripts/world/`: yard objects (Leaf, LeafSpawner, Interactable base, CompostBin, UpgradeStand, Critters manager, Mulchbug, WigglerBurrow, Meadow (fences, Garden Gate, Meadow ground), GrassPatch, CompostChute, Mossback creature, garden_world (painted ground, sector signs, landmarks, Potting Bench, rain barrel), garden_tool (seed bag / watering can), held_tool (first-person tool model), yard_events_world (golden leaf, gust, hedgehog visitor)).
- `scripts/ui/`: HUD, Tab menu (skill_tree.gd + stats_page.gd + creatures_page.gd + map_page.gd + book_page.gd, Q cycles pages), hotbar.gd (tool slots), away panel (all built in code). The tree is a pannable, zoomable canvas: node positions come from `Upgrades.DEFS[id].grid`; drag/WASD pans, wheel zooms, Home fits all, "Jump to" buttons centre a branch.
- `scripts/game.gd`: autoload `Game` (holds `economy`, `ui_open`; loads on start, autosaves, saves on quit).
- Input actions in `project.godot`: move_* (WASD and arrow keys), jump, pick_up (left mouse: uses the hotbar tool), tool_1/2/3 (hotbar keys), tool_next/prev (mouse wheel), interact (E), open_tree (Tab), release_mouse (Esc).

## Skills
Game-dev skills are installed in `.claude/skills/` (from gamedev-skills/awesome-gamedev-agent-skills; see `SOURCE.md` there). **Use them**: before working in an area, load the matching skill. Examples: `save-systems` for saving and offline progress, `godot-3d-essentials`/`godot-physics` for world work, `game-feel` for feel and polish, `game-ui-ux`/`godot-ui-control` for menus, `godot-gdscript-headless-testing` for tests, `steam-publish`/`godot-export` for shipping, `create-game-assets` for the Blender pipeline. Where a skill conflicts with `DECISIONS.md` or Ethan's rules above, those win.

## Known environment notes
- Ethan plays on a laptop with an ELAN touchpad. Windows "palm check" can block mouse look while keys are held (fix: Touchpad sensitivity → Most sensitive). This is not a game bug.
