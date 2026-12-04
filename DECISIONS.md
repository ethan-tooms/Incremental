# Decision Log

Every key decision gets one entry. At each bucket checkpoint we compare the work against this file to catch drift.
Status: ✅ Confirmed by Ethan · 🟡 Proposed (needs sign-off) · 🔁 Revised

| # | Decision | Why | Status |
|---|---|---|---|
| D1 | **Goal:** test game dev as a hobby for semi-passive income | Ethan's stated goal; not a career move | ✅ 2026-12-04 |
| D2 | **Success:** shipped on Steam (minimum), earns back the $100 fee (target) | Ethan's stated bar | ✅ 2026-12-04 |
| D3 | **Discovery strategy:** quality bar high enough for genre streamers (DeadSquirrel-style) | Streamers bring players; no marketing budget | ✅ 2026-12-04 |
| D4 | ~~3–4 h~~ → **Length:** no upper cap; content-driven, comfortably over 2 h. Every hour must add new mechanics/creatures/zones, never padding | Ethan: "let's not limit ourselves to a few hours"; streamer audiences punish grind | 🔁 2026-12-04 |
| D5 | **Genre/control:** **3D, first-person.** Player gathers by hand; starts active, becomes semi-idle. Reference feel: Moonsweeper, Shred a Billion, Sip Fisher | Ethan does not want a menu-only or 2D game | 🔁 2026-12-04 (was unspecified 2D) |
| D6 | **Core player decision:** spend now vs save for a bigger upgrade, expressed in a skill tree | Ethan's stated core decision | ✅ 2026-12-04 |
| D7 | **Theme:** compost → expanding ecosystem with original, collectible creatures (not Earth-only) | Ethan picked "Compost"; creatures inspired by, not copied from, Pokemon/Palworld | ✅ 2026-12-04 |
| D8 | **Platform:** Steam (Windows) first | Ethan | ✅ 2026-12-04 |
| D9 | **Budget:** $100 Steam fee only; free/student tools and assets | Ethan is a student | ✅ 2026-12-04 |
| D10 | **Roles:** Ethan directs and reviews; Claude builds | Ethan wants to guide, not learn every skill | ✅ 2026-12-04 |
| D11 | ~~TypeScript + Phaser 4~~ (2D only, superseded by D5). **Godot 4.7.2 + GDScript**; GodotSteam for Steam features (Bucket 8) | Free and open source; real 3D engine (lighting, physics, many-object rendering); imports Blender files directly; proven Steam exports. Claude drives it from the command line (tests + screenshots) | ✅ 2026-12-04 |
| D12 | **Timeline:** no fixed deadline; quality first. (Steam rules to remember: release ≥30 days after paying the fee; Coming Soon page live ≥2 weeks before release) | Ethan: "let's focus on making a good game" | 🔁 2026-12-04 |
| D13 | **Art:** placeholder shapes (boxes, spheres) until the core loop is fun. Then a **stylized low-poly** look: Ethan models in Blender (free) with Claude's help, imported directly as 3D models; CC0 3D packs as fallback. Final style decided in Bucket 7 | $0 art budget; low-poly is the most achievable 3D look for a beginner; don't polish an unproven loop | 🔁 2026-12-04 (was 2D sprites) |
| D14 | **Price:** $3.99 baseline; revisit before launch since the game may be longer | Genre norm is $2–5; ~45 sales recoups the fee | ✅ 2026-12-04 (revisit at launch) |
| D15 | **Pickup:** click on individual leaves (crosshair) to start; upgrades to hands and/or tools increase pickup range/amount later | Ethan | ✅ 2026-12-04 |
| D16 | **Dumping:** press E at the bin to start (automation possible later). E is the general "use" key (bin, upgrade stand) | Ethan | ✅ 2026-12-04 |
| D17 | **Income:** leaves rot in the bin over a few seconds and become Soil; the bin visibly fills and has a queue | Ethan accepted recommendation | ✅ 2026-12-04 |
| D18 | **Currency name:** Soil (subject to change) | Ethan | ✅ 2026-12-04 (may change) |
| D19 | **Controls:** WASD and arrow keys both move | Ethan | ✅ 2026-12-04 |
| D20 | **Save location:** one auto-managed save at `%APPDATA%\Compost\save.json` (+ `.bak` backup); no slots or Save button for now. Dev/test runs use `save_dev.json` | Standard per-user folder, survives updates, ready for Steam Cloud (Bucket 8). Incrementals don't need slots | ✅ 2026-12-04 |
| D21 | **Save format:** versioned JSON (`version` field, step-by-step migrations kept forever), crash-safe write (temp file → keep `.bak` → rename). Saves every 30 s, after each purchase and on quit | Old saves must keep working after patches; a crash mid-save must never wipe progress | ✅ 2026-12-04 |
| D22 | **Offline progress:** only leaves already in the bin keep rotting; nothing is gathered while away (creatures can extend this later) | Pillar 1: automation is earned, so offline gathering becomes a creature unlock | ✅ 2026-12-04 |
| D23 | **Offline cap:** 8 h counted at full rate; clock moved backwards = 0 s. "While you were away" panel shows only after ≥ 60 s away with Soil earned | Covers a night's sleep; blocks negative time; avoids nagging on quick restarts | ✅ 2026-12-04 |
| D24 | **Numbers:** standard 64-bit floats (to ~1e308), saved at full precision, with INF/NaN guards. Revisit a big-number type only if the Bucket 4 balance sheet passes ~1e300 | Simple, fast, readable; all maths lives in `scripts/core/` so a switch stays contained | ✅ 2026-12-04 |
| D25 | **Upgrade tuning:** unchanged for now; Ethan may request changes later | Ethan wants a base to play first | ✅ 2026-12-04 |
