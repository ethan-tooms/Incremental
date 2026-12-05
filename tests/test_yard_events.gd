extends "res://tests/test_case.gd"
## Bucket 5d checkpoint 2: random yard events (golden leaf, gust, hedgehog visitor).


func test_first_event_waits_then_gaps() -> void:
	var ev := YardEvents.new()
	ev.rng.seed = 7
	assert_eq(ev.tick(YardEvents.FIRST_EVENT - 1.0), "", "nothing before the first event")
	var kind := ev.tick(2.0)
	assert_true(kind in YardEvents.KINDS, "an event starts on time (got '%s')" % kind)
	assert_true(ev.next_in >= YardEvents.MIN_GAP and ev.next_in <= YardEvents.MAX_GAP, "next one 2-4 min later")


func test_event_signal_fires() -> void:
	var ev := YardEvents.new()
	var got := []
	ev.event_started.connect(func(k): got.append(k))
	ev.start("gust")
	assert_eq(got, ["gust"], "start() announces the event")


func test_all_kinds_turn_up() -> void:
	var ev := YardEvents.new()
	ev.rng.seed = 3
	var seen := {}
	for i in 60:
		seen[ev.tick(1000.0)] = true
	for k in YardEvents.KINDS:
		assert_true(seen.has(k), "%s happens" % k)


func test_golden_value_has_a_floor() -> void:
	assert_eq(YardEvents.golden_value(0.0), YardEvents.GOLDEN_MIN, "early on it's worth the minimum")
	assert_eq(YardEvents.golden_value(10.0), 10.0 * YardEvents.GOLDEN_SECONDS, "later a minute of Soil")


func test_claim_golden_pays_and_counts() -> void:
	var e := Economy.new()
	var got := e.claim_golden()
	assert_eq(e.soil, got, "golden leaf pays Soil")
	assert_eq(e.stats.golden_leaves, 1, "and is counted")
	assert_true(e.events_bonus_total > 0.0, "event Soil tracked")


func test_gift_rolls_follow_weights() -> void:
	var ev := YardEvents.new()
	ev.rng.seed = 11
	var n := {}
	for i in 4000:
		var g := ev.roll_gift()
		n[g] = n.get(g, 0) + 1
	for g in YardEvents.GIFTS:
		var share: float = n.get(g, 0) / 4000.0
		assert_true(absf(share - YardEvents.GIFTS[g]) < 0.04, "%s about %s (got %s)" % [g, YardEvents.GIFTS[g], share])


func test_gifts_never_wasted() -> void:
	var e := Economy.new()
	e.events.rng.seed = 5
	e.rng.seed = 5
	for i in 40:
		var before_soil := e.soil
		var g := e.claim_gift()
		match g.kind:
			"seeds": assert_true(g.amount > 0, "seeds given")
			"water": assert_true(g.amount > 0, "water only when the can had room")
			"find": assert_true(g.id != "", "a find")
			"soil": assert_true(e.soil > before_soil, "Soil paid")
		e.garden.water = e.garden.water_capacity()  # a full can: water gifts turn into Soil
