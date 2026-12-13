extends SceneTree

# Fireball trigger-gate QA v4:
# - visible fire only on a CONFIRMED six (silent arm at contact)
# - armed shot that becomes a four: no fire ever, outcome unchanged
# - user-bowling path: perfect delivery + top-band execution burns; the same
#   delivery with ordinary execution does not
# - AI-bowling path: threat gate positive/negative

var m
var out := "user://fxgate/"
var t := 0.0
var phase := 0
var pt := 0.0
var results: Array = []

var armed_silent := false
var pre_six_burn := false
var pos_six_resolved := false
var burn_at_six := false
var plain_six_resolved := false
var plain_burned := false
var four_burned := false
var four_resolved := false
var four_disarmed := false
var prev_sixes := 0
var prev_fours := 0
var wk_mark := 0
var steered := false
var bowled_burned := false
var plain_bowled_burned := false
var pos_bowled_wk := false
var plain_bowled_wk := false
var shot_taken := {}

func _initialize():
	call_deferred("go")

func ok(name: String, cond: bool) -> void:
	results.append([name, cond])
	print(("PASS " if cond else "FAIL ") + name)

func shot(name: String) -> void:
	if shot_taken.has(name):
		return
	shot_taken[name] = true
	root.get_texture().get_image().save_png(out + name + ".png")
	print("saved ", name)

func go():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fx-out="):
			out = arg.trim_prefix("--fx-out=").trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.flow.mode = "match"
	m.ex.set_difficulty("NORMAL")
	m.meta.stats.matches = 1
	m.ui.goto("")
	m.begin_innings()
	m.ball_live = false
	m.ui.banner.hide()
	m.ui.toss_banner.hide()
	m.fielders.clear()
	call_deferred("unit_checks")

func unit_checks() -> void:
	var perfect = {"x_t": 0.15, "length": "good", "kmh": 150.0, "turn": 0.0, "moves": 2.2}
	var ordinary = {"x_t": 1.1, "length": "short", "kmh": 100.0, "turn": 0.0, "moves": 0.2}
	ok("threat perfect %.2f >= 0.85" % m.ph.delivery_threat(perfect), m.ph.delivery_threat(perfect) >= 0.85)
	ok("threat ordinary %.2f < 0.85" % m.ph.delivery_threat(ordinary), m.ph.delivery_threat(ordinary) < 0.85)
	prev_sixes = m.st_sixes
	prev_fours = m.st_fours
	phase = 1

func start_positive_six() -> void:
	m.fireball.extinguish()
	m.contact_fireball = false
	m.locked_shot = {"name": "LOFTED STRAIGHT DRIVE", "aim": 0.0, "hand": 1.0, "loft": true, "tapped": false, "clip": "bat_loft", "impact": 0.30, "pressed_z": m.ball_pos.z, "guide": Vector3.ZERO, "made_contact": false}
	m.locked_shot.timing = 0.0
	m.locked_shot.zone_z = m.Z_CONTACT
	var d0 = m.ph.make_delivery("fast")
	d0.x_t = 0.30
	d0.length = "full"
	d0.kmh = 112.0
	d0.turn = 0.0
	d0.moves = 0.0
	d0.swing = 0.0
	d0.seam = 0.0
	m.dd = d0
	m.state = m.FLIGHT
	m.resolved = false
	m.ball_live = true
	m.ball_pos = Vector3(0.2, 1.05, m.Z_CONTACT)
	m.ball_vel = Vector3(0.0, -1.0, 9.0)
	m.contact({"touch": true, "point": m.ball_pos})
	print("armed=", m.contact_fireball, " burning_at_contact=", m.fireball.burning)
	armed_silent = m.contact_fireball and not m.fireball.burning
	pt = 0.0
	phase = 2

func start_plain_six() -> void:
	m.demo_fireball_six()
	m.ball_live = true
	m.contact_fireball = false
	m.fireball.extinguish()
	wk_mark = m.st_sixes
	pt = 0.0
	phase = 4

func start_armed_four() -> void:
	# An armed super-perfect contact whose flight stays low: a four, not a six.
	m.demo_fireball_six()
	m.ball_live = true
	m.fireball.extinguish()
	m.contact_fireball = true  # as the contact gate would have armed it
	m.fireball_traj_mark = m.traj.size()
	m.ball_pos = Vector3(0.5, 1.2, -8.0)
	m.ball_vel = Vector3(16.0, 2.5, -3.0)
	prev_fours = m.st_fours
	pt = 0.0
	phase = 5

func steer_delivery(perfect_ball: bool) -> void:
	var d2 = m.ph.make_delivery("fast")
	if perfect_ball:
		d2.x_t = 0.15
		d2.length = "good"
		d2.kmh = 150.0
		d2.turn = 0.0
		d2.moves = 2.2
	else:
		d2.x_t = 1.1
		d2.length = "short"
		d2.kmh = 100.0
		d2.turn = 0.0
		d2.moves = 0.2
	m.dd = d2
	m.locked_shot = {}
	m.swing_missed = true
	m.ball_live = true
	m.ball_pos = Vector3(0.05, 0.6, m.Z_STUMPS - 1.2)
	m.ball_vel = Vector3(0.0, -0.3, 15.0)
	m.bounced = false
	m.ball_rolling = false
	m.resolved = false
	wk_mark = m.wickets
	steered = true

func drive_user_bowled(pow_band: float) -> String:
	# Player path: run the real bowling.gd flight into the stumps.
	var b = m.bowl
	m.fireball.extinguish()
	m.fireball.unchar_all()
	var d2 = m.ph.make_delivery("fast")
	d2.x_t = 0.15
	d2.length = "good"
	d2.kmh = 150.0
	d2.turn = 0.0
	d2.moves = 2.2
	b.dd = d2
	b.phase = "fly"
	b.pos = Vector3(0.05, 0.6, m.Z_STUMPS - 1.2)
	b.launch_data = m.ph.launch(d2, b.pos, m.ball_kind)
	b.vel = Vector3(0.0, -0.3, 15.0)
	b.bounced = false
	b.passed = true
	b.stump_checked = false
	b.is_miss = true
	b.outcome = ""
	b.no_ball = false
	b.pow_v = pow_band
	for i in range(60):
		b.step_fly(0.02)
		if b.stump_checked:
			break
	return b.outcome

func _process(delta: float) -> bool:
	t += delta
	pt += delta
	if phase == 2 and m.contact_fireball and m.fireball.burning:
		pre_six_burn = true
	if phase == 2 and m.st_sixes > prev_sixes:
		pos_six_resolved = true
		burn_at_six = m.fireball.burning
		shot("fx-gate-six-fire")
	if phase == 4 and m.st_sixes > wk_mark:
		plain_six_resolved = true
		plain_burned = m.fireball.burning
		shot("fx-gate-six-plain")
	if phase == 5 and m.fireball.burning:
		four_burned = true
	if phase == 5 and m.st_fours > prev_fours:
		four_resolved = true
		four_disarmed = not m.contact_fireball and not m.fireball.burning
		shot("fx-gate-four-armed")
	if phase in [6, 7] and not pos_bowled_wk and m.state == m.FLIGHT and m.ball_pos.z < m.Z_STUMPS - 2.0:
		steer_delivery(true)
	if phase in [6, 7] and steered and m.wickets > wk_mark:
		pos_bowled_wk = true
		shot("fx-gate-bowled-fire")
	if phase in [6, 7] and (m.fireball.burning or m.fireball.charred.size() > 0):
		bowled_burned = true
	if phase == 8 and not plain_bowled_wk and m.state == m.FLIGHT and m.ball_pos.z < m.Z_STUMPS - 2.0:
		steer_delivery(false)
	if phase == 8 and steered and m.wickets > wk_mark:
		plain_bowled_wk = true
		shot("fx-gate-bowled-plain")
	if phase == 8 and steered and (m.fireball.burning or m.fireball.charred.size() > 0):
		plain_bowled_burned = true

	if phase == 1 and t > 1.5:
		start_positive_six()
	elif phase == 2 and (pos_six_resolved or pt > 6.0):
		ok("POS six: armed silently at contact (no pre-outcome fire)", armed_silent)
		ok("POS six: no fire before confirmation", not pre_six_burn)
		ok("POS six: six resolved and burning at confirmation", pos_six_resolved and burn_at_six)
		phase = 3
	elif phase == 3:
		start_plain_six()
	elif phase == 4 and (plain_six_resolved or pt > 5.0):
		ok("NEG six: ordinary six scored", plain_six_resolved)
		ok("NEG six: no fire on ordinary six", not plain_burned)
		phase = 45
	elif phase == 45:
		start_armed_four()
	elif phase == 5 and (four_resolved or pt > 5.0):
		ok("NEG four: armed shot became a four", four_resolved)
		ok("NEG four: no fire on the non-six", not four_burned)
		ok("NEG four: disarmed after outcome", four_disarmed)
		wk_mark = m.wickets
		phase = 6
	elif phase == 6 and (pos_bowled_wk or pt > 12.0):
		phase = 7
	elif phase == 7 and pt > 0.3:
		ok("POS bowled (AI path): wicket taken", pos_bowled_wk)
		ok("POS bowled (AI path): stumps burn and char", bowled_burned)
		wk_mark = m.wickets
		steered = false
		pt = 0.0
		phase = 8
	elif phase == 8 and (plain_bowled_wk or pt > 12.0):
		ok("NEG bowled (AI path): wicket taken", plain_bowled_wk)
		ok("NEG bowled (AI path): no burn on ordinary delivery", not plain_bowled_burned)
		phase = 9
	elif phase == 9:
		var out1 = drive_user_bowled(0.92)
		var burned1 = m.fireball.charred.size() > 0
		ok("POS bowled (player path): bowled outcome", out1 == "bowled")
		ok("POS bowled (player path): top-band execution burns", burned1)
		if burned1:
			shot("fx-gate-bowled-player")
		var out2 = drive_user_bowled(0.50)
		var burned2 = m.fireball.charred.size() > 0
		ok("NEG bowled (player path): bowled outcome unchanged", out2 == "bowled")
		ok("NEG bowled (player path): ordinary execution does not burn", not burned2)
		phase = 10
	elif phase == 10:
		var fails := 0
		for r in results:
			if not r[1]:
				fails += 1
		print("FX GATE QA DONE fails=", fails)
		quit(1 if fails > 0 else 0)
	return false
