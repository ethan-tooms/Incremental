# Design Brief — *Compost* (working title)

> Status: **Approved 2026-12-04** (with revisions: no length cap, no deadline)
> Last updated: 2026-12-04

## 1. Why this project exists

| | |
|---|---|
| **Project goal** | Test whether game development is a viable *hobby* for semi-passive extra income (not a career). |
| **Strategy** | Make a short, polished incremental game good enough that genre streamers (e.g. DeadSquirrel) pick it up, so their viewers find it. |
| **Minimum success** | A working, complete game released on Steam. |
| **Target success** | Earns back the $100 Steam Direct fee (~40–50 sales at $3.99 after Steam's 30% cut, refunds and regional pricing). Valve also refunds the $100 once a game passes $1,000 in adjusted gross revenue. |
| **Decision it drives for you** | After launch: "Is this worth doing again?" We'll judge on sales, reviews, and how many of your hours it took. |

## 2. Elevator pitch

A **3D, first-person** incremental game. You start out as a gardener with a compost bin. You pick up fallen leaves and scraps by hand and dump them in the bin. The rotting heap makes rich soil, which is your money. Soil buys upgrades, and rich compost starts **hatching strange creatures** that help you out. A single backyard heap grows into a living, otherworldly ecosystem.

## 3. Pillars (the test for every feature)

1. **Hands-on first, idle later.** The player controls a character who physically does the work. Automation is *earned*, and it takes over the boring parts, never the fun ones.
2. **Spend now or save up?** At every stage the player chooses between cheap, small upgrades now and an expensive upgrade that changes the game.
3. **Every unlock changes what you see.** New creatures, new zones, a bigger heap. Progress should *look* like progress, which matters for streams.
4. **Complete, never padded.** Comfortably over 2 hours with no upper cap, but every hour must bring something new. There's a real ending, and no grind walls.

## 4. Core loop

**The goal is to grow the world** (D48, D50). Composting is the engine that pays for it.

```
Pick up leaves & clippings → Dump in the compost bin → Compost rots into Soil (currency)
        ↑                                                         ↓
Plants drop more matter ← Ground grows green ← Buy seed, sow the ground, then water it
                                    ↓
           Sectors complete → Soil bonus + wildlife → 100% Growth opens the next ring
```

The world is **one place that grows outward in rings**: the Backyard is in the middle, and
when it reaches 100% Growth the fence comes down and the bare land around it (the Meadow,
then the Woodland…) becomes the next ring to restore. Old rings keep living and producing.

- **Active part:** walk around in first person, **click leaves to pick them up** (upgrades to hands and tools come later), and **press a key to dump** at the bin. Also carry capacity and timing your bin runs. You may also turn or stir the heap to speed it up.
- **Semi-idle part:** creatures that hatch take over tasks such as gathering, carrying or stirring. The player's job shifts to managing, expanding and making choices.

## 5. Progression sketch (to be refined during buckets)

Each ring's ground is split into **sectors** that are all open from the start (D54), like the
map in Moon Sweepers. You turn bare ground green square by square (sow, then water), so each
sector shows a percentage. Finishing a sector pays a Soil bonus, gives a lasting perk, raises a
landmark (an oak, a hedge, a pond) and later brings wildlife. Where those games give you
vehicles to cover more ground, Compost gives you **creatures** (Bucket 5e and later).

| Stage | Ring | New things | Feel |
|---|---|---|---|
| 1 | Backyard | Leaves, rake, bigger bin, small helpers (Mulchbugs, Wigglers), a Mystery Egg | Mostly active, plus small helpers |
| 2 | Meadow | First creatures hatch (gatherers) | Active plus first helpers |
| 3 | Woodland | Logs and fungi, digger creatures, several bins | Managing helpers |
| 4+ | Strange biome(s), as many as stay fun | Bioluminescent or alien matter, rare creatures | Mostly managing, big choices |
| End | — | The ecosystem becomes self-sustaining (e.g. a "World Tree" finale) | Satisfying ending |

**Skill tree:** three branches.
- **Hands** (player speed, carry, tools)
- **Heap** (rot speed, soil yield, bins)
- **Critters** (hatch rate, creature abilities)

Prices are tuned so that saving up for a big unlock is a real trade-off against several small ones.

**Prestige or reset layer:** *optional, to decide in a later bucket.* One option is a "Season" cycle, where winter resets the garden but permanent perennials stay.

## 6. Creatures

These are original creatures made for this game, collectible like Pokemon or Palworld but not copied from them. Each one has a clear job (gather, carry, stir, guard, find rare matter) and a look that grows from its biome (mossy, fungal, glowing). Each creature is both a gameplay upgrade and a "new thing to show on stream."

## 7. Scope guardrails

- Length: **no upper cap**, comfortably over 2 hours (Steam refunds anyone under 2 hours of play). Length comes from new content, never from slowing the player down.
- Platform: **Steam (Windows)** first.
- Budget: **$100 Steam fee only.** Use free or student tools and assets (Blender, GitHub Student Developer Pack, CC0 asset packs).
- Roles: **You** direct, design, test and sign off. **Claude** writes the code, the docs and the balance math.

## 8. Out of scope (for v1)

Multiplayer, mobile, a story with voice acting, endless mode, mod support.
