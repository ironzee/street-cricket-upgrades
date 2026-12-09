extends GdUnitTestSuite
# Cricket rules regression tests. Run: see AGENTS.md (gdUnit4 section).

const Physics = preload("res://scripts/physics.gd")

func _make() -> Physics:
	var p = Physics.new()
	p.rng = RandomNumberGenerator.new()
	p.rng.seed = 12345
	return p

func test_phase_weights_easy_has_no_googly() -> void:
	var p = _make()
	for over_i in range(6):
		assert_bool(p.phase_weights(over_i, 6, 0).has("googly")).is_false()

func test_phase_weights_hard_adds_googly_and_yorker() -> void:
	var p = _make()
	var mid = p.phase_weights(3, 6, 2)
	assert_float(mid["googly"]).is_greater(0.1)
	assert_bool(p.phase_weights(5, 6, 2).has("yorker")).is_true()

func test_phase_weights_only_use_known_delivery_types() -> void:
	var p = _make()
	for diff_i in range(3):
		for over_i in range(6):
			for k in p.phase_weights(over_i, 6, diff_i):
				assert_bool(Physics.TYPES.has(k)).is_true()

func test_pick_weighted_returns_a_key() -> void:
	var p = _make()
	var w = {"fast": 0.5, "seam": 0.5}
	for i in range(50):
		assert_bool(w.has(p.pick_weighted(w))).is_true()

func test_game_speed_increases_with_real_speed() -> void:
	var p = _make()
	assert_float(p.game_speed(140.0)).is_greater(p.game_speed(80.0))

func test_every_delivery_type_stays_inside_its_speed_band() -> void:
	var p = _make()
	for key in Physics.TYPES:
		var d = p.make_delivery(key)
		var band = Physics.TYPES[key].kmh
		assert_float(d.kmh).is_between(band[0], band[1])
