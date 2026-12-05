extends "res://tests/test_case.gd"
## Bucket 5c (D54): the Backyard's ground grid, 9 open sectors, sowing and watering, growth,
## sector completion at 98%, perks, upgrades and saving.


func _rich() -> Economy:
	var e := Economy.new()
	e.add_soil(1e9)
	return e


## Sows, waters and grows every square of a sector up to `share` of it.
func _grow_share(e: Economy, sector: String, share: float) -> void:
	var g := e.garden
	var cells := Garden.sector_cells(sector)
	var n := int(cells.size() * share)
	g.seeds += n
	g.sow(cells, n)
	g.water_capacity_value = 100000
	g.refill()
	g.water_cells(cells, n)
	e.tick(Garden.GROW_TIME / g.growth_speed + 1.0, true)
	e._sync_garden()  # back to the real can size
	g.water = mini(g.water, g.water_capacity())


## A square centre near the middle of a sector (so a 1 m circle covers 5 squares).
func _mid(sector: String) -> Vector3:
	return Garden.sector_center(sector) + Vector3(0.5, 0, 0.5)


func test_grid_and_sectors() -> void:
	assert_eq(Garden.cell_count(), 36 * 36, "36 x 36 squares")
	assert_eq(Garden.sector_ids().size(), 9, "nine sectors")
	assert_eq(Garden.sector_cells("lawn").size(), Garden.sector_size(), "every sector is 12 x 12")
	assert_eq(Garden.sector_at(Vector3(-12, 0, -12)), "flower", "back-left is the Flower Patch")
	assert_eq(Garden.sector_at(Vector3(0, 0, 0)), "bin_yard", "the middle is the Bin Yard")
	assert_eq(Garden.sector_at(Vector3(12, 0, 12)), "pond", "front-right is Pond Side")
	assert_eq(Garden.cell_at(Vector3(18.5, 0, 0)), -1, "off the grid past the fence")
	var i := Garden.cell_at(Vector3(3.2, 0, -4.7))
	assert_true(Garden.cell_center(i).distance_to(Vector3(3.5, 0, -4.5)) < 0.001, "square centres")
	var circle := Garden.cells_in_circle(Vector3(0.5, 0, 0.5), 1.0)
	assert_eq(circle.size(), 5, "a 1 m circle on a square centre covers it and its 4 neighbours")


func test_seed_bags() -> void:
	var e := _rich()
	var first := e.bag_cost()
	assert_true(e.buy_bag(), "buy a bag")
	assert_eq(e.garden.seeds, Garden.BAG_SIZE, "a bag holds seeds")
	assert_true(e.bag_cost() > first, "the next bag costs more")
	assert_true(not Economy.new().buy_bag(), "can't buy without Soil")


func test_two_passes_sow_then_water() -> void:
	var e := _rich()
	var g := e.garden
	var at := _mid("hedge")
	assert_eq(e.sow_at(at, 100), 0, "no seed, no sowing")
	e.buy_bag()
	var sown := e.sow_at(at, 100)
	assert_true(sown > 0, "sows the squares under the circle")
	assert_eq(g.seeds, Garden.BAG_SIZE - sown, "a seed per square")
	assert_eq(e.sow_at(at, 100), 0, "sown squares aren't sown twice")
	e.tick(1000.0, true)
	assert_eq(g.count(Garden.Cell.GROWN), 0, "sown ground waits for water")
	assert_eq(e.water_at(at, 100), 0, "an empty can waters nothing")
	g.refill()
	assert_eq(e.water_at(at, 2), 2, "the limit caps how many squares one step waters")
	e.water_at(at, 100)
	assert_eq(g.water, g.water_capacity() - sown, "one water per square")
	assert_eq(g.count(Garden.Cell.GROWING), sown, "watered squares start growing")
	e.tick(Garden.GROW_TIME * 0.5, true)
	assert_eq(g.count(Garden.Cell.GROWN), 0, "still growing at half time")
	var soil := e.soil
	e.tick(Garden.GROW_TIME * 0.6, true)
	assert_eq(g.count(Garden.Cell.GROWN), sown, "grown after the grow time")
	assert_true(absf(e.soil - soil - sown * Garden.SQUARE_BONUS) < 0.01, "grown squares pay a bonus")
	assert_true(g.growth("backyard") > 0.0, "Growth % goes up")


func test_all_sectors_are_open() -> void:
	var e := _rich()
	e.garden.seeds = 1000
	for sector in Garden.sector_ids():
		assert_true(e.sow_at(_mid(sector), 3) > 0, "%s can be sown straight away" % sector)


func test_sector_completes_at_98_percent() -> void:
	var e := _rich()
	var g := e.garden
	_grow_share(e, "veggie", 0.97)
	assert_true(not g.is_complete("veggie"), "97% isn't complete")
	var soil := e.soil
	var first_bonus := g.next_sector_bonus()
	_grow_share(e, "veggie", 0.985)
	assert_true(g.is_complete("veggie"), "98% completes the sector")
	assert_eq(g.sector_counts("veggie").x, Garden.sector_size(), "the last squares fill in")
	assert_true(e.soil - soil >= first_bonus, "the sector pays its bonus")
	assert_true(g.next_sector_bonus() > first_bonus, "each later sector pays more")
	assert_true(absf(g.growth("backyard") - 1.0 / 9.0) < 0.001, "one sector is a ninth of the yard")


func test_growth_and_meadow() -> void:
	var e := _rich()
	assert_true(not e.meadow_open(), "bare yard: Meadow shut")
	for sector in Garden.sector_ids():
		_grow_share(e, sector, 1.0)
	assert_true(absf(e.garden.growth("backyard") - 1.0) < 0.0001, "every sector grown is 100%")
	assert_true(e.meadow_open(), "100% opens the Meadow")


func test_sector_perks() -> void:
	var e := _rich()
	var leaf := e.leaf_value()
	var carry := e.carry_capacity()
	var walk := e.walk_speed()
	var rot := e.rot_time()
	var bag := e.bag_cost()
	for sector in ["flower", "veggie", "bramble", "herbs", "bin_yard", "lawn", "hedge", "oak"]:
		_grow_share(e, sector, 1.0)
	assert_true(e.leaf_value() > leaf, "Flower Patch: leaves worth more")
	assert_eq(e.carry_capacity(), carry + 5, "Veggie Patch: +5 carry")
	assert_true(e.walk_speed() > walk, "Bramble Edge: faster walking")
	assert_true(e.rot_time() < rot, "Herb Corner: faster rotting")
	assert_true(e.bag_cost() < bag, "Bin Yard: cheaper bags")
	assert_eq(e.lawn_patches(), Economy.LAWN_PATCHES, "Lawn: grass patches")
	assert_true(e.mulchbug_speed() > Upgrades.MULCHBUG_SPEED, "Hedge Line: faster Mulchbugs")
	assert_true(e.spawn_interval() < Upgrades.value("shake", 0), "Old Oak: more leaves")


func test_garden_upgrades() -> void:
	var e := _rich()
	var g := e.garden
	var cap := g.water_capacity()
	var rate := g.paint_rate()
	var bag := e.bag_cost()
	e.buy("can")
	e.buy("spread")
	e.buy("thumb")
	e.buy("bundles")
	assert_eq(g.water_capacity(), cap + 20, "Bigger Watering Can")
	assert_true(g.paint_rate() > rate, "Wider Spread covers more per second")
	assert_true(g.growth_speed > 1.0, "Green Thumb")
	assert_true(e.bag_cost() < bag, "Seed Bundles")
	assert_true(e.buy("sprinkler"), "Sprinkler keystone")


func test_sprinkler_waters_sown_ground() -> void:
	var e := _rich()
	var g := e.garden
	e.buy("can")
	e.buy("thumb")
	e.buy("sprinkler")
	g.seeds = 10
	var n := e.sow_at(_mid("pond"), 10)
	e.tick(Garden.SPRINKLER_DELAY * 0.5, true)
	assert_eq(g.count(Garden.Cell.SOWN), n, "waits a few seconds first")
	e.tick(Garden.SPRINKLER_DELAY * 0.6, true)
	assert_eq(g.count(Garden.Cell.GROWING), n, "then waters it")
	g.seeds = 10
	e.sow_at(_mid("oak"), 10)
	e.tick(3600.0, true)  # one big offline step: sown → watered → grown
	assert_eq(g.count(Garden.Cell.SOWN) + g.count(Garden.Cell.GROWING), 0, "everything grew offline")


func test_offline_growth_without_sprinkler() -> void:
	var e := _rich()
	var g := e.garden
	g.seeds = 20
	var at := _mid("lawn")
	e.sow_at(at, 6)
	g.refill()
	e.water_at(at, 3)
	e.tick(8 * 3600.0, true)
	assert_eq(g.count(Garden.Cell.GROWN), 3, "watered squares grow while away")
	assert_eq(g.count(Garden.Cell.SOWN), 2, "dry ones wait (5 sown, 3 watered)")


func test_garden_survives_save() -> void:
	var e := _rich()
	var g := e.garden
	e.buy_bag()
	_grow_share(e, "lawn", 1.0)
	g.seeds = 10
	e.sow_at(_mid("herbs"), 4)
	g.refill()
	e.water_at(_mid("herbs"), 2)
	e.tick(5.0, true)
	var e2 := Economy.new()
	e2.from_dict(JSON.parse_string(JSON.stringify(e.to_dict())))
	var g2 := e2.garden
	assert_eq(g2.stage, g.stage, "every square's stage")
	assert_eq(g2.seeds, g.seeds, "seeds")
	assert_eq(g2.water, g.water, "water")
	assert_eq(g2.bags_bought, g.bags_bought, "bags bought")
	assert_true(g2.is_complete("lawn"), "finished sectors")
	var i := g.stage.find(Garden.Cell.GROWING)
	assert_true(absf(g2.timer[i] - g.timer[i]) < 0.002, "growing progress")
	e2.tick(Garden.GROW_TIME, true)
	assert_eq(g2.count(Garden.Cell.GROWING), 0, "loaded squares keep growing")


func test_bad_garden_data_is_cleaned() -> void:
	var e := Economy.new()
	e.from_dict({"garden": {"cells": "not base64!", "timer": "x", "seeds": -5, "water": 999, "bags_bought": "a"}})
	var g := e.garden
	assert_eq(g.count(Garden.Cell.BARE), Garden.cell_count(), "bad cells: a bare yard")
	assert_eq(g.seeds, 0, "no negative seeds")
	assert_eq(g.water, g.water_capacity(), "water capped")
	var bad := PackedByteArray()
	bad.resize(Garden.cell_count())
	bad.fill(9)
	e.from_dict({"garden": {"cells": Marshalls.raw_to_base64(bad)}})
	assert_eq(e.garden.count(Garden.Cell.BARE), Garden.cell_count(), "unknown stages become bare")
	e.from_dict({"garden": {"plots": [{"stage": 3}], "seeds": 2}})  # a plot save from checkpoint 2
	assert_eq(e.garden.count(Garden.Cell.BARE), Garden.cell_count(), "old plot saves start bare")
