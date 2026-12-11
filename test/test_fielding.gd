extends GdUnitTestSuite

const Physics = preload("res://scripts/physics.gd")

func test_chase_reach_model_reacts_to_distance_and_effort():
	assert_float(Physics.field_reach_seconds(0.62, 1.0)).is_equal_approx(0.12, 0.001)
	assert_float(Physics.field_reach_seconds(6.62, 1.0)).is_equal_approx(2.115, 0.008)
	assert_float(Physics.field_reach_seconds(9.0, 0.78)).is_greater(Physics.field_reach_seconds(9.0, 1.0))

func test_reachable_pickup_precedes_ground_boundary():
	var ph = Physics.new()
	var p := Vector3(11.0, Physics.BALL_RADIUS, 4.0)
	var v := Vector3(11.2, 0, 0)
	var t := 0.0
	var found := false
	var cut := Vector3.ZERO
	while t < 2.0 and p.x < 20.0:
		var frame: Dictionary = ph.field_step(p, v, true, 0, 0.008, "concrete")
		p = frame.p
		v = frame.v
		t += 0.008
		if not found and Physics.field_reach_seconds(Vector2(p.x-16.0,p.z-4.15).length(), 1.0) <= t:
			found = true
			cut = p
	assert_bool(found).is_true()
	assert_float(cut.x).is_between(14.5, 16.0)
	assert_float(cut.y).is_equal_approx(Physics.BALL_RADIUS, 0.001)
	assert_float(p.x).is_greater(20.0)

func test_no_intercept_for_a_far_fielder_on_a_ball_about_to_cross():
	var ph = Physics.new()
	var p := Vector3(18.6, Physics.BALL_RADIUS, 5.0)
	var v := Vector3(13.0, 0, 0)
	var t := 0.0
	var reachable := false
	while t < 1.0 and p.x < 20.0:
		var frame: Dictionary = ph.field_step(p, v, true, 0, 0.008, "concrete")
		p = frame.p
		v = frame.v
		t += 0.008
		reachable = reachable or Physics.field_reach_seconds(Vector2(p.x - 6.0, p.z - 1.6).length(), 1.0) <= t
	assert_bool(reachable).is_false()
	assert_float(t).is_less(0.15)

func test_bowling_actions_have_unique_run_and_release_clips_for_every_type():
	var library: AnimationLibrary = preload("res://scripts/teen.gd").build_anims()
	var runs := {}
	var actions := {}
	for key in Physics.TYPES:
		var style := preload("res://scripts/teen.gd").bowl_style(key)
		assert_bool(library.has_animation(style.run)).is_true()
		assert_bool(library.has_animation(style.bowl)).is_true()
		runs[style.run] = true
		actions[style.bowl] = true
		assert_float(float(style.release)).is_between(0.25, 0.41)
	assert_int(runs.size()).is_equal(Physics.TYPES.size())
	assert_int(actions.size()).is_equal(Physics.TYPES.size())

func test_pace_and_spin_over_weights_avoid_streaks_and_reach_rare_types():
	var ph = Physics.new()
	ph.rng = RandomNumberGenerator.new()
	ph.rng.seed = 12
	var pace := {}
	var flips := {}
	for i in range(30):
		var prior: Array = []
		for b in range(6):
			var t: String = ph.roll_over_delivery(0, 4, 1, false, prior).type
			assert_bool(b < 2 or not (prior[-1] == t and prior[-2] == t)).is_true()
			prior.append(t)
			pace[t] = true
			var spin: String = ph.roll_over_delivery(2, 4, 1, true).type
			flips[spin] = true
	assert_bool(pace.has("swing_out") and pace.has("knuckle") and pace.has("seam")).is_true()
	assert_bool(flips.has("legspin") and flips.has("carrom") and flips.has("doosra")).is_true()

func test_tape_ball_penalty_is_one_and_requires_rebowling():
	var wide := Physics.delivery_penalty(true,false,false)
	var no_ball := Physics.delivery_penalty(true,true,false)
	assert_int(wide.runs).is_equal(1)
	assert_bool(wide.wide and not wide.legal).is_true()
	assert_int(no_ball.runs).is_equal(1)
	assert_bool(no_ball.no_ball and not no_ball.legal and not no_ball.wide).is_true()
	assert_bool(Physics.delivery_penalty(true,false,true).legal).is_true()
