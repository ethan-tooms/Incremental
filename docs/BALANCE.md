# Balance — how the numbers work

All tuning lives in `scripts/core/upgrades.gd`. This page explains it in plain language.

## Prices
- **Small nodes** cost `base_cost × cost_growth ^ level` (rounded up). Example: Bigger Pockets
  costs 8, then 13, 20, 30… (×1.55 each time). Lots of cheap steps = "spend now".
- **★ Keystones** have one flat price and are bought once. Each one changes *how you play*
  (Rake, Wheelbarrow, Turn the Heap, Worm Bin, Mystery Egg). These are the "save up" targets.

## Effects
- `mode "add"`: value = base + per_level × level (e.g. carry 5, 7, 9…).
- `mode "mul"`: value = base × per_level ^ level (e.g. rot time 2.00 s × 0.85 each level).
- Soil per leaf = Rich Soil value × Worm Bin (×2 once bought).
- Carry = Bigger Pockets value × Wheelbarrow (×2 once bought).

## Where the income limit is
Soil per second is capped by the slower of two things:
1. **Gathering** — how fast you can bring leaves to the bin (carry, reach, walk speed, Rake,
   how many leaves are falling).
2. **Rotting** — how fast the bin turns leaves into Soil (Hot Heap, Extra Bin Slot, Turn the Heap).

The tree alternates which one is the bottleneck, so both branches stay worth buying.

## The balance simulation
`scripts/core/balance_sim.gd` plays the Backyard (then the Meadow) like a sensible, focused player using the real
numbers above, and writes two spreadsheets (open them in Excel or Google Sheets):
- `docs/balance/backyard_purchases.csv` — every purchase: when, what, price, Soil/s at the time.
- `docs/balance/backyard_timeline.csv` — one row per minute: Soil, Soil/s, gathering vs rotting limits.

Run it after any price change:
```
tools/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://scripts/dev/run_balance.gd
```
The simulated player's habits (aim time per leaf, walking distance) are guesses. If real play
feels faster or slower, we adjust those constants first, then the prices.

## Critters
Live critters really walk around. Offline progress and the simulation use a simple model
with the same constants (`Upgrades.MULCHBUG_*`, `WIGGLER_*`):
- A Mulchbug trip: grab `carry` leaves (walk 3 m + 0.8 s each), then 18 m to the bin and back,
  at 1.8 m/s. Leaves per second = bugs × carry ÷ trip time.
- A Wiggler pulls one leaf every 5 s, and finds one in range about 75% of the time.
- Critters can never bring leaves faster than they fall from the trees.
If live critters turn out faster or slower than the model, we adjust the model constants.

## Pacing targets (DECISIONS D29, D35) and the current result
| Target | Simulated |
|---|---|
| First purchase under 30 s | 25 s |
| Something affordable every 1–2 min | longest wait 2m 07s |
| A keystone every ~8–10 min | Nest 5m · Rake 12m · Turn the Heap 21m · Wheelbarrow 27m · Worm Bin 37m |
| ~45 min to the Mystery Egg | 48m |
| Critters earn 25–35% of Soil by the Egg | 28% |

`tests/test_skill_tree.gd :: test_backyard_pacing_targets` fails if a change breaks these.

## Meadow (Bucket 5a, DECISIONS D45)
After the Egg, the simulated player saves for the Garden Gate (20K) and then, on each trip, picks
the Meadow when enough clippings have grown back to fill most of their hands, otherwise the
Backyard. Without the Compost Chute a Meadow trip to the bin is long (60 m round trip); with it, 8 m.
- A clipping is worth 3× a leaf (+0.5× per Sweet Clippings level), so a bin with clippings in it
  pays more per item. The bin remembers what share of it is clippings.
- Each grass patch regrows one clipping every 1.5 s (Garden Shears: ×0.85 per level), up to 10.
  You start with 3 patches; Wild Patches adds up to 3 more.

| Target | Simulated |
|---|---|
| The Meadow lasts a while: ~40–60 min from the gate to maxing every Meadow node | gate 1h 03m → maxed 2h 05m (62 min) |
| Something to buy every 1–3 min | longest wait 2m 47s |
| Compost Chute is a goal, not an instant buy | 8 min after the gate |

`tests/test_meadow.gd :: test_meadow_pacing_targets` guards these.

## Mossback (Bucket 5b, DECISIONS D46, D47)
The Egg hatches on the first Meadow trip. The simulated player hands the Mossback a load
whenever their hands are full and it is back (1 s), instead of walking to the bin. It is away for
its round trip (60 m from the Meadow, 18 m from the Backyard) at its level's speed.
- Fixed stats per level (`Creatures.SPECIES`): carries 30 / 40 / 55 / 70 / 90, speed 2.6–3.8 m/s.
- Levels from items delivered: 400 / 2,000 / 4,800 / 9,000.

| Target | Simulated |
|---|---|
| Level 2 within ~5–10 min of hatching | 8 min |
| Level 5 around the end of the Meadow | level 3 at 24 min, 4 at 40 min, 5 at 59 min after hatching |
| A real helper, not the main earner | 28% of all Soil (whole run) |

`tests/test_meadow.gd :: test_meadow_pacing_targets` also checks the Mossback's level and share.
