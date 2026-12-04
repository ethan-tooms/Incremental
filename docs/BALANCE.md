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
`scripts/core/balance_sim.gd` plays the Backyard like a sensible, focused player using the real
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
