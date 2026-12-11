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
