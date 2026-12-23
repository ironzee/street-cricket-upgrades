extends Node
# EXTRAS SECTION (gameplay-flow branch): fielder variety and crowd/fielder reactions.
# Hooks live in main.gd (end_ball, _ready). Visual-only here, no scoring logic.

var m
const U = preload("res://scripts/ui_util.gd")
const SKINS = [Color(0.78, 0.55, 0.38), Color(0.62, 0.42, 0.28), Color(0.88, 0.68, 0.50), Color(0.50, 0.33, 0.22), Color(0.72, 0.50, 0.34), Color(0.93, 0.74, 0.58)]
const HAIRS = [Color(0.10, 0.07, 0.06), Color(0.25, 0.14, 0.08), Color(0.05, 0.04, 0.04), Color(0.35, 0.22, 0.10)]
const SIZES = [1.0, 0.9, 1.08, 0.95, 1.04, 0.88]

func setup(main_node):
	m = main_node

func _tint(node: Node, skin: Color, hair: Color, shirt_shift: float):
	for c in node.get_children():
		if c is MeshInstance3D and c.material_override is StandardMaterial3D:
			var col: Color = c.material_override.albedo_color
			if col.is_equal_approx(m.COL.skin):
				c.material_override.albedo_color = skin
			elif col.is_equal_approx(Color(0.10, 0.07, 0.06)):
				c.material_override.albedo_color = hair
			elif col.is_equal_approx(m.COL.rust) or col.is_equal_approx(m.COL.blue):
				c.material_override.albedo_color = col.lightened(shirt_shift) if shirt_shift >= 0 else col.darkened(-shirt_shift)
		_tint(c, skin, hair, shirt_shift)

func vary_fielders():
	for i in range(m.fielders.size()):
		var f: Node3D = m.fielders[i]
		f.scale *= SIZES[i % SIZES.size()]
		_tint(f, SKINS[(i * 2 + 1) % SKINS.size()], HAIRS[i % HAIRS.size()], [0.0, 0.12, -0.12][i % 3])
	_tint(m.keeper, SKINS[4], HAIRS[2], 0.0)
	print("[extras] fielder variety applied to %d fielders" % m.fielders.size())

var react_tweens: Array = []

func kill_react_tweens():
	for tw in react_tweens:
		if tw and tw.is_valid():
			tw.kill()
	react_tweens.clear()

func _hop(f: Node3D, h: float, n: int, delay: float):
	var tw = create_tween()
	react_tweens.append(tw)
	tw.tween_interval(delay)
	for i in range(n):
		tw.tween_property(f, "position:y", h, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(f, "position:y", 0.0, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

func _slump(f: Node3D, delay: float):
	var tw = create_tween()
	react_tweens.append(tw)
	tw.tween_interval(delay)
	tw.tween_property(f, "rotation_degrees:x", 14.0, 0.25)
	tw.tween_interval(0.7)
	tw.tween_property(f, "rotation_degrees:x", 0.0, 0.3)

# kind: "six", "four", "wicket", "extra", "dot", "run"
func react(kind: String):
	match kind:
		"six":
			m.sfx("roar", -5.0)
			m.pigeon_flutter()
			for i in range(m.fielders.size()):
				_slump(m.fielders[i], 0.1 + 0.07 * i)
		"four":
			m.sfx("clap", -6.0)
			for i in range(m.fielders.size()):
				_slump(m.fielders[i], 0.15 + 0.05 * i)
		"wicket":
			m.sfx("groan", -7.0)
			for i in range(m.fielders.size()):
				_hop(m.fielders[i], 0.45, 2, 0.05 * i)
			_hop(m.keeper, 0.5, 2, 0.0)
		"extra":
			m.sfx("whistle", -10.0)
		"run":
			m.sfx("clap", -16.0, 1.2)
	print("[extras] reaction %s" % kind)

# ---------- difficulty ----------
const DIFFS = ["EASY", "NORMAL", "HARD"]
const WINDOW_MULT = [1.35, 1.0, 0.8]      # timing window scale
const CATCH_MULT = [0.7, 1.0, 1.2]        # fielders hold more catches on hard
const PACE_MULT = [1.12, 1.0, 0.9]        # delivery flight time scale (smaller = faster)
var diff_i = 1
var diff_btn: Button
var assist := false

func window_mult() -> float:
	return WINDOW_MULT[diff_i] * dyn_mult()

func shot_window(name: String, delivery: Dictionary) -> float:
	var base := window_mult()
	var spec: Dictionary = m.ph.SHOTS.get(name,{})
	var risk: float = float(spec.get("risk",1.0))
	var movement: float = clampf(float(delivery.get("moves",0.0)),0.0,2.0)
	if diff_i == 0: return base * (1.12 if risk < 1.3 else 1.05)
	if diff_i == 2: return base * clampf(1.05 - (risk-.8)*.10 - movement*.06,.78,1.07)
	return base * (1.05 if risk < .75 else 1.0)

func advanced_edges() -> float:
	return [.78,1.0,1.14][diff_i]

# ---------- dynamic difficulty (#38): reacts within the current level ----------
var dyn_hist: Array = []

func dyn_note(r: int, w: bool):
	dyn_hist.append({"r": r, "w": w})
	if dyn_hist.size() > 12:
		dyn_hist.pop_front()

func dyn_mult() -> float:
	if dyn_hist.size() < 6:
		return 1.0
	var outs = 0
	var bounds = 0
	for h in dyn_hist:
		if h.w: outs += 1
		if h.r >= 4: bounds += 1
	if outs >= 3 or (outs >= 2 and bounds == 0):
		return 1.15  # struggling: a friendlier window
	if bounds >= 4 and outs == 0:
		return 0.90  # cruising: tighten up
	return 1.0

func add_difficulty_button(parent: Control):
	diff_btn = Button.new()
	if m.font: diff_btn.add_theme_font_override("font", m.font)
	diff_btn.add_theme_font_size_override("font_size", 18)
	diff_btn.add_theme_color_override("font_color", Color.WHITE)
	diff_btn.position = Vector2(327, 430)
	diff_btn.size = Vector2(200, 40)
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.38, 0.22, 0.45)
	sb.set_corner_radius_all(10)
	sb.border_color = Color(0.97, 0.92, 0.80)
	sb.set_border_width_all(2)
	diff_btn.add_theme_stylebox_override("normal", sb)
	diff_btn.add_theme_stylebox_override("hover", sb)
	diff_btn.add_theme_stylebox_override("pressed", sb)
	diff_btn.pressed.connect(cycle_difficulty)
	parent.add_child(diff_btn)
	_refresh_diff()

func cycle_difficulty():
	diff_i = (diff_i + 1) % DIFFS.size()
	_refresh_diff()
	m.sfx("tap", -12.0)

func _refresh_diff():
	if diff_btn:
		diff_btn.text = "LEVEL: " + DIFFS[diff_i]

func set_difficulty(name: String):
	var i = DIFFS.find(name.to_upper())
	if i >= 0:
		diff_i = i
		_refresh_diff()

func catch_prob(base: float, ball_speed: float, reach := 0.0) -> float:
	# faster hits are harder to hold; a stretched fielder holds less (#30)
	return clamp(base * CATCH_MULT[diff_i] - 0.004 * max(ball_speed - 14.0, 0.0) - 0.30 * reach, 0.15, 0.97)

func on_drop():
	m.show_callout("DROPPED!", m.COL.gold)
	m.sfx("ooh", -8.0)
	print("[extras] catch dropped")

# ---------- pitch variety ----------
var pending_turn = 0.0

var last_delivery := ""

func pick_delivery() -> Dictionary:
	# practice stays plain. Hard difficulty mixes in more variation.
	if m.flow.mode == "practice":
		return {"name": "", "pace": PACE_MULT[1], "turn": 0.0}
	var r = m.rng.randf()
	var spin_p = [0.10, 0.18, 0.26][diff_i]
	var seam_p = [0.08, 0.14, 0.20][diff_i]
	var pace_p = [0.10, 0.14, 0.18][diff_i]
	# find weaknesses (#36): after a boundary, change the type up
	if dyn_hist.size() > 0 and dyn_hist[-1].r >= 4:
		r = m.rng.randf()  # fresh plan after being hit
	var d = {"name": "", "pace": PACE_MULT[diff_i], "turn": 0.0}
	var sgn = 1.0 if m.rng.randf() < 0.5 else -1.0
	if r < spin_p:
		d.name = "SPIN"
		d.pace = PACE_MULT[diff_i] * 1.18
		d.turn = sgn * m.rng.randf_range(2.0, 3.6)
		var vr = m.rng.randf()
		if vr < 0.18:
			d.name = "DOOSRA"
			d.turn = -sgn * m.rng.randf_range(2.0, 3.2)
		elif vr < 0.33:
			d.name = "CARROM"
			d.turn = sgn * m.rng.randf_range(2.6, 4.2)
	elif r < spin_p + seam_p:
		d.name = "SEAM"
		d.turn = sgn * m.rng.randf_range(0.9, 1.7)
	elif r < spin_p + seam_p + pace_p:
		d.name = "FAST"
		d.pace = PACE_MULT[diff_i] * 0.82
		if m.rng.randf() < 0.25:
			d.name = "KNUCKLE"
			d.pace = PACE_MULT[diff_i] * 1.3
	if dyn_hist.size() > 0 and dyn_hist[-1].r >= 4 and d.name == last_delivery and d.name != "":
		d.name = "SPIN" if last_delivery != "SPIN" else "FAST"
		d.pace = PACE_MULT[diff_i] * (1.18 if d.name == "SPIN" else 0.82)
		d.turn = m.rng.randf_range(2.0, 3.2) * (1.0 if m.rng.randf() < 0.5 else -1.0) if d.name == "SPIN" else 0.0
	last_delivery = d.name if d.name != "" else last_delivery
	pending_turn = d.turn
	if d.name != "":
		m.show_timing(d.name + " BALL")
	return d

func apply_bounce_turn():
	if pending_turn != 0.0:
		m.ball_vel.x += pending_turn
		pending_turn = 0.0

# ---------- scorecard ----------
var c_balls = 0
var c_dots = 0
var c_runs_bat = 0
var c_extras = 0
var c_wides = 0
var c_nb = 0
var c_byes = 0
var c_leg_byes = 0
var c_boundary_runs = 0

func reset_card():
	c_balls = 0
	c_dots = 0
	c_runs_bat = 0
	c_extras = 0
	c_wides = 0
	c_nb = 0
	c_byes = 0
	c_leg_byes = 0
	c_boundary_runs = 0
	pending_turn = 0.0

func record(r: int, legal: bool, extra: int, wicket: bool, wide: bool, noball: bool, run_extras := 0, kind := "", boundary := true):
	c_runs_bat += r
	c_extras += extra + run_extras
	if kind == "B": c_byes += run_extras
	if kind == "LB": c_leg_byes += run_extras
	if wide: c_wides += 1
	if noball: c_nb += 1
	if legal or noball:
		# batter faces legal balls and no-balls, not wides
		c_balls += 1
		if r + run_extras == 0 and not wicket:
			c_dots += 1
	if boundary and (r == 4 or r == 6):
		c_boundary_runs += r

# #166: one-line ball-by-ball ticker, overs separated by bars
func overs_ticker_text() -> String:
	var parts = []
	for ov in all_overs():
		parts.append(" ".join(ov))
	return "  |  ".join(parts) if parts.size() > 0 else "no balls yet"

# #168: runs per over, token values summed (extras count as 1)
func over_runs() -> Array:
	var out = []
	for ov in all_overs():
		var tot = 0
		for raw in ov:
			var tok: String = raw.trim_suffix("+W")
			if tok.begins_with("Wd+"):
				tot += 1 + tok.substr(3).to_int()
			elif tok == "W" or tok == ".":
				pass
			elif tok == "Wd":
				tot += 1
			elif tok.begins_with("Nb"):
				tot += 1 + (tok.substr(2).to_int() if tok.length() > 2 else 0)
			elif tok.begins_with("LB") or tok.begins_with("B"):
				tot += tok.trim_prefix("LB").trim_prefix("B").to_int()
			else:
				tot += tok.to_int()
		out.append(tot)
	return out

func scorecard_text() -> String:
	var sr = 0.0
	if c_balls > 0:
		sr = 100.0 * c_runs_bat / c_balls
	return "BALLS %d   DOTS %d   STRIKE RATE %d\nBOUNDARY RUNS %d   EXTRAS %d (W%d NB%d B%d LB%d)\nLEVEL: %s" % [c_balls, c_dots, int(sr), c_boundary_runs, c_extras, c_wides, c_nb, c_byes, c_leg_byes, DIFFS[diff_i]]

# ---------- fielding positions + smarter field (adapts to where the user hits) ----------
const EXTRA_SPOTS = [Vector3(-16, 0, -6), Vector3(16, 0, -7), Vector3(-9.5, 0, 3.5), Vector3(10, 0, 3.0)]
const FIELD_N = [0, 0, 0]               # extra fielders by difficulty
var base_f: Array = []
var extra_f: Array = []
var hit_hist: Array = []                # early post-contact vector samples, not ball-return positions
var last_field_zone := -1

func build_extra_fielders():
	base_f = m.fielders.duplicate()
	for i in range(EXTRA_SPOTS.size()):
		var f = m.build_kid(m.COL.rust if i % 2 == 0 else m.COL.blue, i % 2 == 1)
		f.position = EXTRA_SPOTS[i]
		f.set_meta("home", EXTRA_SPOTS[i])
		m.add_child(f)
		f.look_at(Vector3(0, 0, 6), Vector3.UP)
		f.rotate_y(PI)
		f.scale *= SIZES[(i + 3) % SIZES.size()]
		_tint(f, SKINS[(i * 3 + 2) % SKINS.size()], HAIRS[(i + 1) % HAIRS.size()], [0.1, -0.1][i % 2])
		f.visible = false
		if m.head_look:
			m.head_look.add_watcher(f)
		extra_f.append(f)

func apply_field():
	# called at the start of every innings: choose how many fielders by level
	var n = FIELD_N[diff_i]
	var active = base_f.duplicate()
	for i in range(extra_f.size()):
		var on = i < n
		extra_f[i].visible = on
		if on:
			active.append(extra_f[i])
			extra_f[i].set_meta("home", EXTRA_SPOTS[i])
	m.fielders = active
	m.fielder_home.clear()
	for f in active:
		m.fielder_home.append(f.get_meta("home") if f.has_meta("home") else f.position)
	hit_hist.clear()
	last_field_zone = -1
	print("[extras] field set: %d fielders (%s)" % [active.size(), DIFFS[diff_i]])

func strongest_zone() -> int:
	if hit_hist.size() < 3:
		return -1
	var tally := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0])
	for hit: Dictionary in hit_hist:
		var bin := posmod(roundi(float(hit.a) * 8.0 / TAU), 8)
		tally[bin] += 0.75 + float(hit.d) * 0.50
	var best := 0
	for i in range(1, 8):
		if tally[i] > tally[best]:
			best = i
	return best if tally[best] >= 1.72 else -1

func adapt_field():
	if diff_i == 0 or m.fielders.size() < 4:
		return
	var zone := strongest_zone()
	last_field_zone = -1
	if zone < 0:
		return
	var angle := float(zone) * TAU / 8.0
	var ray := Vector2(sin(angle), -cos(angle))
	var pivot := Vector2(0, m.Z_CONTACT)
	var profile := 0.0
	var n := 0
	for hit: Dictionary in hit_hist:
		if posmod(roundi(float(hit.a) * 8.0 / TAU), 8) == zone:
			profile += float(hit.d)
			n += 1
	profile /= maxf(1.0, n)
	var target := (pivot + ray * lerpf(6.2, 17.0, profile)).clamp(Vector2(-17.0, -17.0), Vector2(17.0, 17.0))
	var candidate := -1
	var distance := INF
	for i in range(min(m.fielders.size(), m.fielder_home.size())):
		var f: Node3D = m.fielders[i]
		if not f.visible or i == 0:
			continue
		var base: Vector3 = m.fielder_home[i]
		var meters := Vector2(base.x, base.z).distance_to(target)
		if meters < distance:
			candidate = i
			distance = meters
	if candidate >= 0:
		var prior: Vector3 = m.fielder_home[candidate]
		var from := Vector2(prior.x, prior.z)
		var set_at := from + (target - from).limit_length(5.4 if diff_i == 1 else 7.0)
		m.fielder_home[candidate] = m.legal_field_spot(Vector3(set_at.x, 0, set_at.y), prior)
		last_field_zone = zone

# ---------- wagon wheel + over summary ----------
var shots: Array = []        # {a: angle, d: dist 0..1, r: runs, w: wicket}
var over_tokens: Array = []  # one array of strings per over
var cur_over: Array = []
var legal_in_over = 0
func reset_summary():
	shots.clear()
	over_tokens.clear()
	cur_over = []
	legal_in_over = 0
	hit_hist.clear()

func record_ball_token(r: int, legal: bool, wicket: bool, wide: bool, noball: bool, run_extra := ""):
	var tok = "."
	if wide: tok = "Wd" + ("+" + str(r) if r > 0 else "")
	elif noball: tok = "Nb" + (str(r) + run_extra if r > 0 else "")
	elif r > 0: tok = run_extra + str(r)
	if wicket: tok = "W" if tok == "." else tok + "+W"
	cur_over.append(tok)
	if legal:
		legal_in_over += 1
		if legal_in_over >= 6:
			over_tokens.append(cur_over)
			# #165: quick card between overs so the last over reads at a glance
			if m != null and m.ui != null and m.ui.has_method("over_card"):
				var offset := int(m.story.level.start.overs_completed) if m.story != null and m.story.is_active() else 0
				m.ui.over_card(offset + over_tokens.size(), cur_over.duplicate())
			cur_over = []
			legal_in_over = 0

func record_shot(r: int, wicket: bool, pos: Vector3):
	var dx = pos.x
	var dz = pos.z - m.Z_CONTACT
	var ang = atan2(dx, -dz)
	var dist = clamp(Vector2(dx, dz).length() / 20.0, 0.1, 1.0)
	if r >= 4:
		dist = 1.0
	shots.append({"a": ang, "d": dist, "r": r, "w": wicket})
	if not wicket:
		hit_hist.append({"a": ang, "d": dist})
		if hit_hist.size() > 8:
			hit_hist.pop_front()

func all_overs() -> Array:
	var a = over_tokens.duplicate()
	if cur_over.size() > 0:
		a.append(cur_over)
	return a

# ---------- AI scaling ----------
const AI_MULT = [0.8, 1.0, 1.22]       # batting skill of the computer innings by level
func ai_mult() -> float:
	return AI_MULT[diff_i]
