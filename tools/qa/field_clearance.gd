extends SceneTree
# Check actual runtime placements and movement, not just the preset numbers.
var m
var failures := 0
var checks := 0

func _initialize(): call_deferred("go")

func check(ok: bool, label: String):
	checks += 1
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ", label)

func clear_outfield() -> bool:
	for f in m.fielders:
		var at: Vector3 = f.position
		if Vector2(at.x,at.z-0.2).length() < 6.65 + 0.6096: return false
		if absf(at.x) < 1.55 + 0.6096 and at.z > -9.0 and at.z < 9.4: return false
		for z: float in [6.15, 7.0, 7.46, -8.0]:
			for x: float in [-1.2, -0.55, 0.55, 1.2]:
				if Vector2(at.x-x,at.z-z).length() + .0001 < m.FIELD_BATTER_CLEARANCE_FEET * 0.3048: return false
	return true

func go():
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.set_process(false)
	m.bowl.set_process(false)
	m.cam_rig.set_process(false)
	m.ui.goto("")
	m.flow.mode = "match"
	m.bowl.start(0,"first")
	for preset in m.bowl.FIELD_PRESETS:
		m.bowl.set_field_preset(preset)
		check(clear_outfield(), "%s bowling field leaves two feet around the ring" % preset)
	m.bowl.set_field_spot(0,Vector2(0,0.2))
	check(clear_outfield(), "A drag onto ring center is kept outside")
	m.bowl.set_field_spot(0,Vector2(0,8))
	check(clear_outfield(), "A drag onto the far end of the strip is kept outside")
	for home: Vector2 in [Vector2(2.58,6.9),Vector2(-2.58,6.9),Vector2(-2.58,-8.0)]:
		m.bowl.set_field_spot(0,home)
		check(clear_outfield(), "A nearby drag gives the batter room on either side")
	m.bowl.set_field_preset("ATTACK")
	m.bowl.anim_fielders(Vector3(0.7,0,2.5))
	var all_frames := true
	for i in range(30):
		for t in m.bowl.move_tweens: t.custom_step(1.0/30.0)
		all_frames = all_frames and clear_outfield()
	check(all_frames, "Bowling-side fielders stay clear all the way through a chase")
	m.bowl.active = false
	m.state = m.HITBALL
	m.ball_live = true
	m.ball_rolling = true
	m.ball_vel = Vector3.ZERO
	m.bowler.position = Vector3.ZERO
	m.ball_pos = Vector3(0.3,.16,.2)
	m.move_fielders(.017)
	check(m.pickup.get("f") == m.bowler, "Bowler can collect a ball stopped inside the ring")
	print("FIELD CLEARANCE %d/%d" % [checks-failures,checks])
	quit(1 if failures else 0)
