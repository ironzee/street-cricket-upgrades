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

func test_specialty_shots_use_line_height_spin_and_aim() -> void:
	var p = _make()
	for r in [
		["PULL SHOT", "fast", "short", -0.17, 1.40, -1.39, false, -1.72, -1.06],
		["HOOK SHOT", "bouncer", "bouncer", -0.51, 1.95, -2.32, false, -2.63, -1.97],
		["LEG GLANCE", "fast", "good", -0.42, 0.68, -2.39, false, -2.69, -2.09],
		["WRISTY FLICK", "fast", "full", -0.39, 0.66, -0.94, false, -1.20, -0.68],
		["SWEEP", "offspin", "full", -0.12, 0.46, -1.58, false, -1.83, -1.32],
		["REVERSE SWEEP", "legspin", "full", 0.53, 0.52, 2.32, false, 1.96, 2.60],
		["PADDLE SWEEP", "offspin", "full", -0.49, 0.44, -2.78, false, -3.01, -2.55],
		["LOFTED STRAIGHT DRIVE", "fast", "full", 0.18, 0.63, 0.1, true, -0.38, 0.38],
	]:
		var d := p.make_delivery(r[1], r[2], "stumps")
		var shot := p.choose_shot(r[5], r[6], false, d, r[4], r[3])
		assert_str(shot).is_equal(r[0])
		assert_float(p.shot_heading(Physics.SHOTS[shot], r[5], 0.08, 0.8)).is_between(r[7], r[8])
	var leg := p.make_delivery("legspin", "full", "off")
	assert_str(p.choose_shot(1.66, false, false, leg, 0.5, 0.6, false, true)).is_equal("REVERSE SWEEP")
	assert_str(p.choose_shot(1.66, false, false, leg, 0.5, 0.6, false, false)).is_not_equal("REVERSE SWEEP")
	var fast := p.make_delivery("fast", "full", "stumps")
	assert_str(p.choose_shot(-1.6, false, false, fast, 0.5, -0.18)).is_not_equal("SWEEP")
	assert_str(p.choose_shot(0.1, true, false, fast, 0.5, 0.95)).is_not_equal("LOFTED STRAIGHT DRIVE")
	assert_str(p.choose_shot(0.1, false, false, fast, 0.5, 0.15)).is_equal("STRAIGHT DRIVE")

func test_glance_and_paddle_are_soft_contact_at_full_timing() -> void:
	var p = _make()
	var d := p.make_delivery("legspin", "full", "leg")
	var ctx := {"shot":"LEG GLANCE", "err":0.0, "aim":-2.39, "loft":false, "tapped":false, "ball_pos":Vector3(-0.45, 0.58, 6.2), "ball_vel":Vector3(0.0, 0.0, 10.0), "d":d, "window":1.0}
	var glance := p.resolve_shot(ctx)
	ctx.shot = "PADDLE SWEEP"
	ctx.aim = -2.78
	var paddle := p.resolve_shot(ctx)
	ctx.shot = "WRISTY FLICK"
	ctx.aim = -0.94
	var flick := p.resolve_shot(ctx)
	assert_float(glance.vel.length()).is_less(10.3)
	assert_float(glance.vel.y).is_less(0.4)
	assert_float(paddle.vel.length()).is_less(glance.vel.length())
	assert_float(flick.vel.length()).is_greater(glance.vel.length() + 4.0)

func test_fast_hook_is_more_prone_to_edges_than_slow_hook() -> void:
	var p = _make()
	var d := p.make_delivery("fast", "bouncer", "stumps")
	var ctx := {"shot":"HOOK SHOT", "err":0.11, "aim":-2.30, "loft":false, "tapped":false, "ball_pos":Vector3(-0.13, 1.92, 6.2), "ball_vel":Vector3(0.0, 0.0, 13.0), "d":d, "window":1.0}
	var start: int = p.rng.state
	d.kmh = 103.0
	var slow := 0
	for i in range(300):
		slow += int(p.resolve_shot(ctx).type == "edge")
	p.rng.state = start
	d.kmh = 147.0
	var fast := 0
	for i in range(300):
		fast += int(p.resolve_shot(ctx).type == "edge")
	assert_int(fast).is_greater(slow + 30)


func test_the_twenty_reference_selections_are_all_reachable() -> void:
	var p = _make()
	var seen := {}
	var rows := [["FORWARD DEFENCE", "fast", "good", 0.10, 0.85, 0.0, false], ["BACK-FOOT DEFENCE", "fast", "short", 0.10, 1.28, 0.0, false], ["STRAIGHT DRIVE", "fast", "full", 0.17, 0.60, 0.10, false], ["OFF DRIVE", "fast", "full", 0.41, 0.59, 0.37, false], ["COVER DRIVE", "fast", "full", 0.82, 0.64, 0.75, false], ["ON DRIVE", "fast", "full", -0.27, 0.59, -0.45, false], ["SQUARE DRIVE", "fast", "full", 1.08, 0.48, 1.38, false], ["BACK-FOOT PUNCH", "fast", "short", 0.77, 1.31, 0.97, false], ["SQUARE CUT", "fast", "short", 1.04, 1.43, 1.75, false], ["LATE CUT", "fast", "short", 1.05, 1.24, 2.54, false], ["PULL SHOT", "fast", "short", -0.2, 1.52, -1.35, false], ["HOOK SHOT", "fast", "bouncer", -0.52, 1.93, -2.33, false], ["LEG GLANCE", "fast", "good", -0.42, 0.67, -2.36, false], ["WRISTY FLICK", "fast", "full", -0.42, 0.68, -0.98, false], ["SWEEP", "offspin", "full", -0.13, 0.45, -1.58, false], ["REVERSE SWEEP", "legspin", "full", 0.52, 0.53, 2.32, false], ["PADDLE SWEEP", "legspin", "full", -0.47, 0.46, -2.77, false], ["LOFTED STRAIGHT DRIVE", "fast", "full", 0.18, 0.63, 0.1, true], ["SLOG SWEEP", "legspin", "full", -0.25, 0.58, -1.14, true], ["RAMP SHOT", "fast", "full", 0.41, 0.57, -3.02, true]]
	for r in rows:
		var d := p.make_delivery(r[1], r[2], "stumps")
		var picked := p.choose_shot(r[5], r[6], r[5] == 0.0, d, r[4], r[3])
		assert_str(picked).is_equal(r[0])
		seen[picked] = true
	assert_int(seen.size()).is_equal(20)

func test_edge_types_launch_behind_away_or_down() -> void:
	var p = _make()
	var ball := Vector3(0.2, 0.85, 6.5)
	var coming := Vector3(0.0, 0.0, 12.5)
	var outside := p.edge_result("outside", "SQUARE CUT", 1.0, ball, coming, {})
	var top := p.edge_result("top", "HOOK SHOT", 1.0, ball, coming, {})
	var bottom := p.edge_result("bottom", "STRAIGHT DRIVE", 1.0, ball, coming, {})
	assert_float(outside.vel.x).is_greater(3.0)
	assert_float(outside.vel.z).is_greater(0.0)
	assert_float(top.vel.y).is_greater(7.0)
	assert_float(top.vel.z).is_greater(0.0)
	assert_float(bottom.vel.y).is_less(-2.5)
	var stump := false
	var pad := false
	var square_leg := false
	for i in range(90):
		var inside := p.edge_result("inside", "OFF DRIVE", 1.0, ball, coming, {})
		stump = stump or (inside.vel.x < 0.0 and inside.vel.z > 7.0)
		pad = pad or (inside.vel.x > 0.0 and inside.vel.y < -1.0)
		square_leg = square_leg or (inside.vel.x < -6.0 and inside.vel.y >= 0.0)
	assert_bool(stump and pad and square_leg).is_true()

func test_forecast_does_not_mutate_delivery_or_consume_randomness() -> void:
	var p = _make()
	var d := p.make_delivery("swing_out", "good", "stumps")
	p.wx_swing = 1.8
	p.wx_turn = 1.3
	p.wear = 0.5
	var release := Vector3(0.34, 1.55, -8.4)
	var before := d.duplicate(true)
	var state: int = p.rng.state
	var launch := p.launch(d, release, 2)
	var forecast := p.predict_at_stumps(d, release, 2)
	assert_bool(d == before).is_true()
	assert_int(p.rng.state).is_equal(state)
	assert_bool(forecast.is_equal_approx(p.predict_at_stumps(d, release, 2))).is_true()
	assert_float(absf(p.air_accel_x(launch, lerpf(release.z, d.z_t, 0.82), d.z_t))).is_greater(3.5 * absf(p.air_accel_x(launch, lerpf(release.z, d.z_t, 0.2), d.z_t)))

func test_surface_rebound_and_roll_order() -> void:
	var p = _make()
	var incoming := Vector3(12.0, -5.0, 1.0)
	var mat := p.bounce({}, {}, incoming, "mat", 0, false)
	var concrete := p.bounce({}, {}, incoming, "concrete", 0, false)
	var grass := p.bounce({}, {}, incoming, "grass", 0, false)
	assert_float(mat.y).is_greater(concrete.y)
	assert_float(concrete.y).is_greater(grass.y)
	assert_float(concrete.x).is_greater(mat.x)
	assert_float(mat.x).is_greater(grass.x)
	assert_float(p.roll(incoming, "concrete", 0, 0.55).length()).is_greater(p.roll(incoming, "grass", 0, 0.55).length())

func test_tape_tennis_and_leather_do_not_share_one_flight_profile() -> void:
	var p = _make()
	var pos := Vector3(0.0, 2.4, 0.0)
	var v := Vector3(12.0, -5.0, 1.0)
	var speeds: Array[float] = []
	var rebounds: Array[float] = []
	for kind in range(3):
		speeds.append(p.integrate_air(pos, v, {}, {}, kind, 0.5, false, false).length())
		rebounds.append(p.bounce({}, {}, v, "concrete", kind, false).y)
	assert_float(speeds[2]).is_greater(speeds[0])
	assert_float(speeds[0]).is_greater(speeds[1])
	assert_float(rebounds[1]).is_greater(rebounds[0])
	assert_float(rebounds[0]).is_greater(rebounds[2])

func test_mistimed_straight_loft_travels_more_up_than_forward() -> void:
	var p = _make()
	var d := p.make_delivery("fast", "full", "stumps")
	var sig := {"shot":"LOFTED STRAIGHT DRIVE", "err":0.0, "aim":0.1, "loft":true, "tapped":false, "ball_pos":Vector3(0.16,0.63,6.2), "ball_vel":Vector3(0,0,13), "d":d, "window":1.0}
	var strong := p.resolve_shot(sig)
	sig.err = 0.12
	var seen := false
	for i in range(75):
		var mistimed := p.resolve_shot(sig)
		if mistimed.label == "MISTIMED LOFT":
			assert_float(absf(mistimed.vel.z)).is_less(absf(strong.vel.z) * 0.5)
			assert_float(mistimed.vel.y).is_greater(absf(mistimed.vel.z))
			seen = true
			break
	assert_bool(seen).is_true()

func test_bowling_aim_is_symmetric_and_keeps_near_edge_taps_legal() -> void:
	for dir: float in [0.0, 0.2, 0.5, 0.75, 0.95, 0.98]:
		var x := Physics.aimed_bowling_line(dir)
		assert_float(Physics.aimed_bowling_line(-dir)).is_equal_approx(-x, 0.00001)
		assert_bool(Physics.is_wide_line(x + Physics.USER_BOWL_LINE_JITTER)).is_false()
		assert_bool(Physics.is_wide_line(-x - Physics.USER_BOWL_LINE_JITTER)).is_false()

func test_genuine_wides_are_still_possible_at_the_meter_end() -> void:
	assert_bool(Physics.is_wide_line(Physics.aimed_bowling_line(1.0) - Physics.USER_BOWL_LINE_JITTER)).is_true()
	assert_bool(Physics.is_wide_line(Physics.aimed_bowling_line(-1.0) + Physics.USER_BOWL_LINE_JITTER)).is_true()
