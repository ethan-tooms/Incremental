# Compost (working title)

An active-to-idle incremental game: gather scraps, feed the heap, hatch strange creatures, and grow a backyard compost bin into a living ecosystem. Target: Steam.

- Design brief: [docs/DESIGN_BRIEF.md](docs/DESIGN_BRIEF.md)
- Decision log: [DECISIONS.md](DECISIONS.md)
- Roadmap: [docs/ROADMAP.md](docs/ROADMAP.md)

## Running it

Engine: **Godot 4.7.2** (free). The Windows build lives in `tools/godot/`, which Git ignores. To set it up on a new machine, download `Godot_v4.7.2-stable_win64.exe.zip` from https://godotengine.org/download/archive/4.7.2-stable/ and unzip it there.

- **Open in the editor:** run `tools/godot/Godot_v4.7.2-stable_win64.exe`, choose Import, and pick this folder's `project.godot`. Press F5 to play.
- **Play without the editor:**
  ```powershell
  tools/godot/Godot_v4.7.2-stable_win64.exe --path .
  ```
- **Run tests:**
  ```powershell
  tools/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/run_tests.gd
  ```

- **Automated play-through (smoke test):** plays the core loop by itself and prints `SMOKE PASS` or `SMOKE FAIL`:
  ```powershell
  tools/godot/Godot_v4.7.2-stable_win64_console.exe --path . -- --smoke
  ```

Controls: WASD or the arrow keys to move, mouse to look, Space to jump, 1/2/3 or the mouse wheel to pick a tool (Hands, Seed bag, Watering can), left-click to use it (pick up a leaf, sow, water), E to use the bin or the upgrade stand, Esc to free the mouse.

## Layout

| Folder | What's in it |
|---|---|
| `scenes/` | Godot scenes (`.tscn`) |
| `scripts/` | Game code (GDScript). `core/` is pure logic (economy, upgrade tuning), `world/` is objects in the yard, `ui/` is screens |
| `tests/` | Headless tests (`test_*.gd`) |
| `docs/` | Design brief, roadmap |
