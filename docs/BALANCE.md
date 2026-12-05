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

## Meadow (Bucket 5a, DECISIONS D45; opens at 100% Backyard growth since 5c, D48)
Once the Backyard is fully grown, on each trip the simulated player picks
the Meadow when enough clippings have grown back to fill most of their hands, otherwise the
Backyard. Without the Compost Chute a Meadow trip to the bin is long (60 m round trip); with it, 8 m.
- A clipping is worth 3× a leaf (+0.5× per Sweet Clippings level), so a bin with clippings in it
  pays more per item. The bin remembers what share of it is clippings.
- Each grass patch regrows one clipping every 1.5 s (Garden Shears: ×0.85 per level), up to 10.
  You start with 3 patches; Wild Patches adds up to 3 more.

| Target | Simulated |
|---|---|
| The Meadow lasts a while: ~40–60 min from opening to maxing every Meadow node | opens 1h 02m → maxed 1h 58m (56 min; Meadow prices raised ~15% in 5d because finds add Soil) |
| Something to buy every 1–3 min | longest wait 2m 16s |
| Compost Chute is a goal, not an instant buy | 17 min after it opens |

`tests/test_meadow.gd :: test_meadow_pacing_targets` guards these.

## Mossback (Bucket 5b, DECISIONS D46, D47)
The Egg hatches on the first Meadow trip. The simulated player hands the Mossback a load
whenever their hands are full and it is back (1 s), instead of walking to the bin. It is away for
its round trip (60 m from the Meadow, 18 m from the Backyard) at its level's speed.
- Fixed stats per level (`Creatures.SPECIES`): carries 30 / 40 / 55 / 70 / 90, speed 2.6–3.8 m/s.
- Levels from items delivered: 400 / 2,000 / 4,800 / 7,500 (level 5 lowered from 9,000 in 5d, when the Meadow got shorter).

| Target | Simulated |
|---|---|
| Level 2 within ~5–10 min of hatching | 8 min |
| Level 5 around the end of the Meadow | level 5 by the end of the Meadow (7,825 hauled) |
| A real helper, not the main earner | 16% of all Soil (whole run) |

`tests/test_meadow.gd :: test_meadow_pacing_targets` also checks the Mossback's level and share.

## Garden (Bucket 5c, DECISIONS D48, D50, D54)
The Backyard's ground is a 36 × 36 grid of 1 m squares in 9 sectors of 12 × 12, all open from
the start. A square is sown with one seed, then watered with one can-load unit, then grows for
30 s (Green Thumb: ×1.15 faster per level). Seed bags hold 20 seeds and cost 100 Soil, ×1.07 per
bag bought (Seed Bundles: ×0.92 per level; Bin Yard perk: ×0.9). The can holds 30 squares of
water (+20 per Bigger Watering Can level). The brush is a 1 m circle (+0.2 m per Wider Spread
level) and covers 3 squares per second per m² of circle.

Rewards: 2 Soil per grown square; finishing a sector (98% grown fills the rest) pays 400 Soil,
×1.45 for each sector already finished, plus its perk.

The simulated player treats a seed bag like a skill-tree node, but counts it at 60% of its
price (`SEED_PREFERENCE`), because growing is the goal. Each time it dumps at the bin it does a
garden round: walks to the sector it is growing (24 m there and back), sows its seeds in
`SECTOR_PLAN` order, then waters everything sown (18 m per refill at the barrel, half that once
the Pond Side gives a pond). Painting time comes from the brush's squares per second.

| Target | Simulated |
|---|---|
| Backyard 100% around 60–70 min (where the Garden Gate was) | 1h 04m (Flower Patch 28m · Herb Corner 34m · Veggie Patch 40m · Bin Yard 44m · Lawn 49m · Hedge Line 52m · Old Oak Corner 57m · Bramble Edge 1h 01m · Pond Side 1h 04m) |
| Gardening is part of the loop, not a chore | 5m 50s spent sowing and watering |
| Mystery Egg ~45–55 min | 53m |
| Meadow still lasts ~60 min | maxed at 1h 59m (55 min after 100%) |

`tests/test_skill_tree.gd :: test_backyard_pacing_targets` and `tests/test_meadow.gd` guard these.

## Streaks, finds and yard events (Bucket 5d, DECISIONS D49, D57, D58, D59)
**Rule (Ethan, D58):** when a new bonus makes things too fast, raise prices or rescale income;
don't shrink the bonus. Bonus systems can start locked behind a skill-tree node with upgrades.

- **Streaks** need the ★ Gathering Streak keystone (600 Soil). Then a pickup within 2.5 s of the
  last one adds 1 to the streak (Steady Rhythm: +0.5 s per level, up to 5 s). From the second
  pickup on, newly picked-up items are worth up to +50% more (full at a streak of 21; Hot Streak
  +10% per level, up to +100%). Dumping at the bin or handing a load to the Mossback pays the
  bonus and starts the streak again.
- **Finds:** 1 in 120 pickups turns up a find from the zone you're in (8 per zone). Each new one
  adds +1% Soil from leaves and clippings, a finished set +10%. A duplicate gives 5 seeds.
- **Yard events:** one every 2–4 min while playing (the first after 100 s). A golden leaf is
  worth 60 s of Soil (at least 50); a hedgehog's Soil gift 45 s; a gust adds 20 leaves. The
  simulated player catches 80% of golden leaves and visitors, walking 16 m out of its way.
- **Prices that absorb these bonuses:** seed bags 60 → 100 Soil; Meadow nodes ×1.3.

| Target | Simulated |
|---|---|
| Streaks reward quick gathering once unlocked (keystone at ~28 min) | 8% of all Soil |
| Yard events are a nice surprise, not the main income | 13 golden leaves, 17% of all Soil |
| Finds keep turning up through the first two hours | 16 of 16 by 1h 59m |
