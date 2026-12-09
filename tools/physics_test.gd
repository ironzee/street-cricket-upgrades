# Upgrades #194 and #195: standalone ball-physics harness and regression checks.
# Run: godot --headless --path . -s tools/physics_test.gd   (exit 1 = FAIL)
extends SceneTree

class Stub:
	var rng := RandomNumberGenerator.new()

var fails := 0

func check(ok: bool, label: String):
	print(("PASS  " if ok else "FAIL  ") + label)
	if not ok:
		fails += 1

func _init():
	var stub = Stub.new()
	stub.rng.seed = 12345
	var ph = load("res://scripts/physics.gd").new()
	ph.setup(stub)

	# deliveries: types produce sane pace and lengths
	var d = ph.make_delivery("fast")
	check(d.kmh >= 138.0 and d.kmh <= 148.0, "fast ball pace in range (%d)" % int(d.kmh))
	check(["yorker", "full", "good", "short", "bouncer"].has(d.length), "fast ball length valid (%s)" % d.length)
	var dy = ph.make_delivery("fast", "yorker")
	check(abs(dy.z_t - 5.95) < 0.3, "yorker pitches at the toes (z_t=%.2f)" % dy.z_t)

	# gravity and bounce
	check(ph.gravity_for(d, false, true) > 0.0, "gravity positive in flight")
	var v0 = Vector3(0.0, -3.0, 12.0)
	var v1 = ph.on_bounce(d, v0)
	check(v1.y > 0.0, "bounce kicks the ball up (y=%.2f)" % v1.y)
	check(v1.z < v0.z, "bounce grips, ball slows (z %.1f -> %.1f)" % [v0.z, v1.z])

	# shot resolution: perfect timing on a well-suited ball almost never misses
	var ctx = {"err": 0.0, "aim": 0.0, "loft": false, "tapped": false,
		"ball_pos": Vector3(0.55, 0.55, 6.2), "ball_vel": Vector3(0, 0, 10), "d": ph.make_delivery("fast", "full"), "window": 1.0}
	var hits = 0
	for i in range(50):
		if ph.resolve_shot(ctx).type == "hit": hits += 1
	check(hits >= 45, "perfect timing hits (%d/50)" % hits)

	# dreadful timing mostly misses or edges
	ctx.err = 0.6
	var bad = 0
	for i in range(50):
		if ph.resolve_shot(ctx).type != "hit": bad += 1
	check(bad >= 40, "terrible timing misses or edges (%d/50)" % bad)

	# slower ball is slower than the fast ball
	var ds = ph.make_delivery("slower")
	check(ds.kmh < 120.0, "slower ball is slow (%d km/h)" % int(ds.kmh))

	print("--- ALL PASS ---" if fails == 0 else "--- %d FAILURES ---" % fails)
	quit(0 if fails == 0 else 1)
