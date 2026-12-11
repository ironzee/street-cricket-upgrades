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

func test_shot_choice_reads_line_and_length_for_same_aim() -> void:
	var p = _make()
	var full := p.make_delivery("fast", "full", "off")
	var short := p.make_delivery("fast", "short", "off")
	assert_str(p.choose_shot(0.80, false, false, full, 0.55, 0.78)).is_equal("COVER DRIVE")
	assert_str(p.choose_shot(0.80, false, false, short, 1.34, 0.78)).is_equal("BACK-FOOT PUNCH")
	assert_str(p.choose_shot(0.80, false, false, full, 0.55, 0.35)).is_equal("OFF DRIVE")

func test_forward_defence_on_stumps_and_back_defence_on_rise() -> void:
	var p = _make()
	var good := p.make_delivery("fast", "good", "stumps")
	assert_str(p.choose_shot(0, false, true, good, 0.93, 0.10)).is_equal("FORWARD DEFENCE")
	assert_str(p.choose_shot(0, false, true, good, 1.29, 0.10)).is_equal("BACK-FOOT DEFENCE")
	var full := p.make_delivery("fast", "full", "stumps")
	assert_str(p.choose_shot(0, false, true, full, 0.58, 0.10)).is_equal("STRAIGHT DRIVE")

func test_timing_moves_finer_on_both_sides_without_leaving_sector() -> void:
	var p = _make()
	for name in ["COVER DRIVE", "ON DRIVE"]:
		var spec: Dictionary = Physics.SHOTS[name]
		var early := absf(p.shot_heading(spec, spec.ang, -0.09, 0.8))
		var late := absf(p.shot_heading(spec, spec.ang, 0.09, 0.8))
		assert_float(early).is_less(absf(spec.ang))
		assert_float(late).is_greater(absf(spec.ang))
		assert_float(absf(p.shot_heading(spec, -2.7, 1.0, 0.0) - spec.ang)).is_less_equal(float(spec.arc) + 0.00001)

func test_contact_uses_locked_shot_and_mirrors_velocity() -> void:
	var p = _make()
	var d := p.make_delivery("fast", "full", "off")
	var args := {"shot":"COVER DRIVE", "err": 0.0, "aim": 0.77, "loft": false, "tapped": false, "ball_pos":Vector3(0.68, 0.55, 6.2), "ball_vel":Vector3(0.0, 0.0, 13.0), "d":d, "window":1.0}
	var seed_state: int = p.rng.state
	var right := p.resolve_shot(args)
	p.rng.state = seed_state
	args.hand = -1.0
	args.ball_pos.x *= -1.0
	var left := p.resolve_shot(args)
	assert_str(right.name).is_equal("COVER DRIVE")
	assert_str(left.name).is_equal("COVER DRIVE")
	assert_float(left.vel.x + right.vel.x).is_equal_approx(0.0, 0.001)
	assert_float(left.vel.z - right.vel.z).is_equal_approx(0.0, 0.001)

func test_defences_deadening_and_straight_drive_release_differ() -> void:
	var p = _make()
	var d := p.make_delivery("fast", "full", "stumps")
	var args := {"shot":"FORWARD DEFENCE", "err": 0.0, "aim": 0.0, "loft": false, "tapped": true, "ball_pos":Vector3(0.10, 0.55, 6.2), "ball_vel":Vector3(0.0, 0.0, 13.0), "d":d, "window":1.0}
	var forward := p.resolve_shot(args)
	args.shot = "STRAIGHT DRIVE"
	var straight := p.resolve_shot(args)
	args.shot = "BACK-FOOT DEFENCE"
	args.ball_pos.y = 1.20
	var back := p.resolve_shot(args)
	assert_float(forward.vel.length()).is_less(2.0)
	assert_float(back.vel.y).is_less(0.0)
	assert_float(back.vel.x).is_greater(1.0)
	assert_float(straight.vel.z).is_less(-16.0)

func test_family_risk_changes_edges_with_identical_neutral_delivery() -> void:
	var p = _make()
	var d := p.make_delivery("fast", "short", "stumps")
	var ctx := {"shot":"HOOK SHOT", "err":0.105, "aim":-2.2, "loft":false, "tapped":false, "ball_pos":Vector3(0.15, 1.60, 6.2), "ball_vel":Vector3(0.0,0.0,13.0), "d":d, "window":1.0}
	var start: int = p.rng.state
	var hook_edges := 0
	for i in range(600):
		hook_edges += int(p.resolve_shot(ctx).type == "edge")
	p.rng.state = start
	ctx.shot = "PULL SHOT"
	var pull_edges := 0
	for i in range(600):
		pull_edges += int(p.resolve_shot(ctx).type == "edge")
	assert_int(hook_edges).is_greater(pull_edges + 20)

func test_every_shot_name_has_a_unique_authored_clip_and_spoken_call() -> void:
	var teen = preload("res://scripts/teen.gd")
	var anims: AnimationLibrary = teen.build_anims()
	var seen := {}
	assert_int(Physics.SHOTS.size()).is_equal(20)
	for spec in Physics.SHOTS.values():
		assert_bool(seen.has(spec.clip)).is_false()
		seen[spec.clip] = true
		assert_bool(anims.has_animation("bat_" + spec.clip)).is_true()
		assert_bool(ResourceLoader.exists("res://sounds/shot_calls/" + spec.clip + ".ogg")).is_true()

func test_drive_and_cut_matrix_matches_length_width_and_requested_sector() -> void:
	var p = _make()
	for row in [
		["COVER DRIVE", "full", 0.82, 0.64, 0.75, 0.53, 0.94],
		["OFF DRIVE", "full", 0.41, 0.59, 0.37, 0.23, 0.51],
		["ON DRIVE", "full", -0.27, 0.59, -0.45, -0.65, -0.26],
		["SQUARE DRIVE", "full", 1.08, 0.48, 1.38, 1.22, 1.57],
		["BACK-FOOT PUNCH", "short", 0.77, 1.31, 0.97, 0.80, 1.23],
		["SQUARE CUT", "short", 1.04, 1.43, 1.75, 1.60, 2.04],
		["LATE CUT", "short", 1.05, 1.24, 2.54, 2.20, 2.86],
	]:
		var d := p.make_delivery("fast", row[1], "off")
		var name: String = p.choose_shot(row[4], false, false, d, row[3], row[2])
		assert_str(name).is_equal(row[0])
		var h := p.shot_heading(Physics.SHOTS[name], row[4], 0.0, 1.0)
		assert_float(h).is_between(row[5], row[6])

func test_head_high_ball_does_not_get_low_late_cut() -> void:
	var p = _make()
	var d := p.make_delivery("fast", "bouncer", "off")
	assert_str(p.choose_shot(2.55, false, false, d, 2.15, 1.05)).is_equal("SQUARE CUT")
