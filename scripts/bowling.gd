extends Node
# BOWLING SECTION (gameplay-screens): the user bowls. Bowler-end camera, a direction slider and a
# power bar that you lock with RELEASE (tap 1 locks direction, tap 2 locks power), then an AI
# batter answers. Input hook: bowl_release() (RELEASE button, Space, Enter all call it).
var m
var active = false
var phase = "none"      # dir, power, fly, hit, gap
var t = 0.0
var dir_v = 0.0
var pow_v = 0.0
var locked_dir = 0.0
var kind = "first"      # first innings or chase
var target = 0
var r_runs = 0
var r_wkts = 0
var r_balls = 0
var bot = false
var touch_test = false
var touched_phase = ""
var touch_types = ["swing", "spin", "yorker", "bouncer", "fast"]
var last_press_ms = -1000
var bot_dir = 0.3
var bot_pow = 0.8
var bot_timer = 0.0
var shots_dir = ""
var shot_n = 0
# delivery
var pos = Vector3.ZERO
var vel = Vector3.ZERO
var outcome = "dot"
# #169: bowling challenge - hit the stumps three times in twelve balls
var challenge := false
var ch_stumps := 0
const CH_BALLS = 12
const CH_NEED = 3
var out_runs = 0
var deliv_x = 0.0
var deliv_q = 0.0
var passed = false
var hit_dir = Vector3.ZERO
var hit_t = 0.0
var saved_cam_base = Vector3.ZERO
var hidden_nodes: Array = []
var field_home: Array = []
var field_default: Array = []
var pending_preset := ""
var pending_panel := false
const FIELD_ROLES = {
	"ATTACK": ["SLIP", "GULLY", "POINT", "COVER"],
	"BALANCED": ["POINT", "COVER", "LONG-ON", "LONG-OFF"],
	"DEFENSIVE": ["DEEP PT", "DEEP COV", "LONG-ON", "LONG-OFF"],
	"BOUNDARY": ["DEEP PT", "DEEP COV", "LONG-ON", "LONG-OFF"],
}
var cur_preset = "BALANCED"
const FIELD_PRESETS = {
	"ATTACK": [Vector2(-3.3, 8), Vector2(-6.4, 4.6), Vector2(8, 0.6), Vector2(6.9, -4.2)],
	"BALANCED": [Vector2(-8, -4), Vector2(8, -5), Vector2(-3, -14), Vector2(6, -13)],
	"DEFENSIVE": [Vector2(-13, -4), Vector2(13, -4), Vector2(-9, -12), Vector2(9, -12)],
	"BOUNDARY": [Vector2(-16, -2), Vector2(16, -2), Vector2(-6, -15), Vector2(6, -15)],
}
var move_tweens: Array = []
var ball_seq := 0
var trial_now := false
var bowl_bounces := 0
var card: RefCounted
var hit_bounce_at := 0.0
var no_ball := false
var bowl_free_hit := false
var arm_t = 0.0
var run_shot = false
var dd: Dictionary = {}
var launch_data := {}
var hit_roll := false
var sel_type = "fast"
var type_btns: Dictionary = {}
var bounced = false
var stump_checked = false
var is_miss = false
var note = ""
var ball_apex = 0.0
var hit_shot_n = 0
var keeper_play := {}
var pad_deflection := false
var running_extra := ""
var run_out_at := 0.0
var completed_extra_runs := 0
var attempt_extra_run := false
var live_clock := 0.0
const EXTRA_RUN_TIME := 2.10

func setup(main):
	m = main
	for a in OS.get_cmdline_user_args():
		if a == "--touch-test": touch_test = true
		if a == "--bowl-auto": bot = true
		elif a.begins_with("--bowl-shots="): shots_dir = a.get_slice("=", 1)
		elif a.begins_with("--field-preset="): pending_preset = a.get_slice("=", 1)
		elif a == "--field-panel": pending_panel = true
	# m.ui is created after this node, so the RELEASE signal is connected in start()

func interactive() -> bool:
	return (not m.auto_play) or bot or touch_test

func start(tgt: int, k: String, bat_names: Array = [], bowl_names: Array = []):
	if not m.ui.bowl_released.is_connected(bowl_release):
		m.ui.bowl_released.connect(bowl_release)
	kind = k
	target = tgt
	r_runs = 0
	r_wkts = 0
	r_balls = 0
	card = m.MatchCard.new(m.SQUAD_OPP if bat_names.is_empty() else bat_names, [m.SQUAD_YOU[0]] if bowl_names.is_empty() else bowl_names)
	active = true
	ball_seq = 0
	bowl_free_hit = false
	m.flow.set_free_hit(false)
	saved_cam_base = m.cam_base
	m.cam_base = Vector3(0.2, 4.4, -13.5)
	m.cam.position = m.cam_base
	m.cam.look_at(Vector3(0.0, 1.4, 8.0), Vector3.UP)
	m.cam.fov = 56
	field_home.clear()
	field_default.clear()
	for f in m.fielders:
		var home: Vector3 = m.legal_field_spot(f.get_meta("home", f.position))
		field_home.append(home)
		field_default.append(home)
	if pending_preset != "":
		set_field_preset(pending_preset)
	elif m.meta:
		var saved = m.meta.load_field()
		if saved.size() == field_home.size():
			for i in range(saved.size()):
				set_field_spot(i, saved[i])
	m.nonstriker.visible = false
	hide_bat_controls()
	build_selector()
	m.state = m.BOWLING
	m.chase_ticker.visible = true
	m.ball.visible = false
	update_ticker()
	m.ui.show_bowl_hud(true)
	m.show_callout("YOU BOWL", m.COL.gold)
	begin_ball()

func begin_ball():
	if m.bowler_walk_tw and m.bowler_walk_tw.is_valid():
		m.bowler_walk_tw.kill()
	phase = "dir"
	t = 0.0
	ball_seq += 1
	trial_now = ball_seq == 1 and not challenge and not m.flow.super_over and m.meta.trial_ball
	no_ball = false
	bowl_bounces = 0
	hit_bounce_at = 0.0
	keeper_play.clear()
	pad_deflection = false
	running_extra = ""
	run_out_at = 0.0
	completed_extra_runs = 0
	attempt_extra_run = false
	m.clear_held_ball()
	m.nonstriker.hide()
	m.batter.position = Vector3(0.55, 0, m.Z_STUMPS - 1.0)
	m.batter.rotation.y = PI
	anim_reset()
	if trial_now:
		m.show_callout("TRIAL BALL • NO SCORE",m.COL.cream)
	dir_v = 0.0
	pow_v = 0.0
	passed = false
	m.ball.visible = false
	m.ui.show_bowl_hud(true)
	show_selector(true)
	note = ""
	m.ui.set_bowl_dir(0.0)
	m.ui.set_bowl_power(0.0)
	bot_timer = 0.0
	bot_dir = m.rng.randf_range(0.05, 0.55)
	bot_pow = m.rng.randf_range(0.6, 0.9)
	if bot:
		pick_type(["fast", "swing", "spin", "yorker", "bouncer"][m.rng.randi_range(0, 4)])
	if m.rng.randf() < 0.2:
		bot_dir = m.rng.randf_range(-1.0, 1.0)

func update_ticker():
	if challenge:
		m.chase_ticker.text = "BOWLING CHALLENGE  STUMPS %d/%d  BALL %d/%d" % [ch_stumps, CH_NEED, r_balls, CH_BALLS]
		return
	var tgt = "" if target <= 0 else "  (need %d off %d)" % [max(0, target - r_runs), m.TOTAL_BALLS - r_balls]
	m.chase_ticker.text = "%s %d/%d  %s%s" % ["CLOUD KESTRELS" if kind == "story_defend" else m.ui.match_team_name(true).to_upper(), r_runs, r_wkts, m.over_text(r_balls), tgt]

func _unhandled_input(e):
	if active and e is InputEventKey and e.pressed and not e.echo and (e.keycode == KEY_SPACE or e.keycode == KEY_ENTER):
		bowl_release()

# INPUT HOOK: called by the RELEASE button (ui.bowl_released), Space and Enter.
func bowl_release():
	if not active or m.state != m.BOWLING:
		return
	# touch + emulated mouse both fire for one tap: ignore a second press within 0.25s
	var now = Time.get_ticks_msec()
	if not bot and not touch_test and now - last_press_ms < 250:
		return
	last_press_ms = now
	if phase == "dir":
		locked_dir = dir_v
		phase = "power"
		t = 0.0
		m.sfx("tap", -10.0)
		if shots_dir != "" and r_balls == 2:
			m.save_shot("%s/aim.png" % shots_dir)
	elif phase == "power":
		m.ui.show_bowl_hud(false)
		show_selector(false)
		prepare_delivery()
		phase = "run"
		t = 0.0
		arm_t = 0.0

func _process(delta):
	if pending_panel and m.ui.field_panel != null and field_home.size() > 0 and (phase == "dir" or phase == "power") and not m.ui.field_panel.visible:
		m.ui.toggle_field_panel()
	if not active or m.state != m.BOWLING:
		return
	var d = minf(delta,.12) * (2.5 if m.fast else 1.0)
	t += d
	if touch_test:
		touch_step()
	match phase:
		"dir":
			dir_v = sin(t * 2.1)
			m.ui.set_bowl_dir(dir_v)
			m.set_bowl_mark(true, m.ph.aimed_bowling_line(dir_v), m.Z_STUMPS - mark_off(), t)
			if bot and t >= 0.5 + bot_timer and abs(dir_v - bot_dir) < 0.12:
				bowl_release()
		"power":
			pow_v = abs(fmod(t * 1.15, 2.0) - 1.0)
			m.ui.set_bowl_power(pow_v)
			m.set_bowl_mark(true, m.ph.aimed_bowling_line(locked_dir), m.Z_STUMPS - mark_off(), t * 2.0)
			if bot and abs(pow_v - bot_pow) < 0.06 and t > 0.3:
				bowl_release()
		"run":
			m.set_bowl_mark(false)
			anim_bowler_run(t)
			if shots_dir != "" and r_balls == 2 and t > 0.55 and not run_shot:
				run_shot = true
				m.save_shot("%s/run.png" % shots_dir)
			if t >= float(bstyle.dur):
				phase = "arm"
				arm_t = 0.0
				m.begin_bowler_arm(bstyle)
		"arm":
			arm_t = minf(arm_t + d, float(bstyle.release))
			m.animate_bowler_arm(bstyle,arm_t)
			if arm_t >= float(bstyle.release):
				deliver()
		"fly", "hit", "keeper":
			live_clock = minf(live_clock+d,.22)
			while live_clock + .0000001 >= m.LIVE_TICK and phase in ["fly","hit","keeper"]:
				live_clock = maxf(0.0,live_clock-m.LIVE_TICK)
				match phase:
					"fly": step_fly(m.LIVE_TICK)
					"hit": step_hit(m.LIVE_TICK)
					"keeper": step_keeper_play(m.LIVE_TICK)
			if phase not in ["fly","hit","keeper"]: live_clock = 0.0
		"catch_settle":
			if t >= .27: finish_ball()
		"gap":
			if t >= 0.9 and (not m.bowler_walk_tw or not m.bowler_walk_tw.is_running()):
				next_ball_or_end()

func prepare_delivery():
	var p = pow_v
	var key = sel_type
	match sel_type:
		"fast": key = "knuckle" if m.rng.randf() < 0.25 else "fast"
		"swing": key = "swing_in" if m.rng.randf() < 0.5 else "swing_out"
		"spin": key = ["offspin", "legspin", "googly", "doosra", "carrom"][m.rng.randi_range(0, 4)]
	dd = m.ph.make_delivery(key)
	# power sets pace inside the type's own range; direction sets the line
	var tk = m.ph.TYPES[key]
	var lo = tk.kmh[0] - 10.0
	var hi = tk.kmh[1] + 4.0
	dd.kmh = lerp(lo, hi, clamp(p, 0.0, 1.0))
	dd.x_t = m.ph.aimed_bowling_line(locked_dir) + m.rng.randf_range(-m.ph.USER_BOWL_LINE_JITTER, m.ph.USER_BOWL_LINE_JITTER)
	# Overstepping is possible when the player pushes the pace meter to the top.
	no_ball = not challenge and not trial_now and p > 0.96 and sel_type in ["fast","bouncer","yorker"]
	m.set_keeper_depth(sel_type == "spin")
	bstyle = m.style_for_delivery(dd, ball_seq)
	m.claim_bowler_for_return()
	m.bowler.position = Vector3(0,0,bstyle.z0)
	m.bowler.rotation = Vector3.ZERO
	m.hold_ball_with(m.bowler)
	m.Chars.play_controlled(m.bowler,bstyle.run)

func deliver():
	var p = pow_v
	pos = m.bowler_release_point()
	m.clear_held_ball()
	launch_data = m.ph.launch(dd, pos, m.ball_kind)
	vel = launch_data.vel
	bounced = false
	stump_checked = false
	is_miss = false
	m.continue_bowler_action(bstyle,true)
	outcome = "dot"
	out_runs = 0
	if no_ball:
		m.show_callout("NO BALL +1", m.COL.rust)
		m.umpire_ruling("no_ball")
	if m.ph.is_wide_line(dd.x_t) and not no_ball:
		var call: Dictionary = m.ph.delivery_penalty(true,false,false)
		outcome = "wide"
		out_runs = call.runs
	m.ball.visible = true
	m.ball.position = pos
	# No added whoosh while the ball is in flight. Let the pitch impact define it.
	phase = "fly"
	t = 0.0
	passed = false
	if m.qa_log: print("[bowl %d] %s %dkmh %s x=%.2f dir=%.2f power=%.2f" % [r_balls + 1, dd.type, int(dd.kmh), dd.length, dd.x_t, locked_dir, p])

func pick3() -> int:
	var r = m.rng.randf()
	return 0 if r < 0.4 else (1 if r < 0.8 else 2)

# ---- delivery type selector (FAST / SWING / SPIN / YORKER / BOUNCER) ----
func build_selector():
	if not type_btns.is_empty():
		return
	var names = [["fast", "FAST"], ["swing", "SWING"], ["spin", "SPIN"], ["yorker", "YORKER"], ["bouncer", "BOUNCER"]]
	var x = 96.0
	for n in names:
		var b = Button.new()
		b.text = n[1]
		b.position = Vector2(x, 380)
		b.size = Vector2(112, 32)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 15)
		var sb = StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.25, 0.28, 0.9)
		sb.set_corner_radius_all(8)
		sb.border_color = Color(1, 0.93, 0.75)
		sb.set_border_width_all(2)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.add_theme_stylebox_override("pressed", sb)
		var key = n[0]
		b.pressed.connect(func(): pick_type(key))
		# Keep delivery types inside the bowling-only HUD, outside the batting restore list.
		m.ui.bowl_group.add_child(b)
		type_btns[key] = b
		x += 118.0
	pick_type("fast")
	show_selector(false)

func pick_type(k: String):
	sel_type = k
	for key in type_btns:
		var b: Button = type_btns[key]
		b.modulate = Color(1, 0.85, 0.2) if key == k else Color(1, 1, 1, 0.75)

func show_selector(on: bool):
	for key in type_btns:
		type_btns[key].visible = on

func step_fly(d: float):
	var steps = max(1, int(ceil(d / 0.008)))
	var sd = d / steps
	for i in range(steps):
		vel = m.ph.integrate_air(pos, vel, dd, launch_data, m.ball_kind, sd, true, not bounced)
		pos += vel * sd
		if pos.y <= 0.16 and vel.y < 0:
			pos.y = 0.16
			if not bounced:
				vel = m.ph.bounce(dd, launch_data, vel, m.surface_at(pos), m.ball_kind, true)
				bounced = true
				m.pitch_spots.append(Vector2(pos.x, pos.z))
				m.dust_puff(pos)
				m.sfx("bounce", -12.0, m.rng.randf_range(0.9, 1.1))
			else:
				vel = m.ph.bounce(dd, launch_data, vel, m.surface_at(pos), m.ball_kind, false)
		if not passed and pos.z >= m.Z_CONTACT - 0.3:
			passed = true
			arrive()
			if phase != "fly":
				break
		if is_miss and not pad_deflection and pos.z >= 6.4 and pos.z < m.Z_STUMPS and pos.y <= 1.02 and absf(pos.x) < 1.45 and m.Chars.pad_touch(m.batter,pos,0.16):
			pad_deflection = true
			m.meta.play_contact("pad",0.0)
			vel *= Vector3(.63,.50,.45)
			vel.x += (1.3 + absf(vel.z)*.47) * (1.0 if pos.x >= m.batter.position.x else -1.0)
			vel.y = maxf(vel.y,.90)
			if m.meta.rules_preset == 2 and not trial_now and not no_ball and not bowl_free_hit and bounced and absf(dd.x_t) <= .48 and absf(pos.x) < .38 and pos.y < .72:
				outcome = "lbw"
				finish_ball()
				return
			start_keeper_play(false)
			return
		if passed and not stump_checked and pos.z >= m.Z_STUMPS:
			stump_checked = true
			if is_miss and abs(pos.x) < 0.42 and pos.y < 1.05:
				outcome = "bowled"
				note = ""
				m.sfx("stumps", -5.0)
				m.break_stumps(m.Z_STUMPS,Vector3(0,0,1))
		if phase == "fly" and passed and (outcome == "wide" or is_miss) and outcome != "bowled":
			var k: Node3D = m.keeper
			if pos.z >= k.position.z - 2.0:
				k.position.x = move_toward(k.position.x,clampf(pos.x,-2.4,2.4),sd*6.2)
			if pos.z >= k.position.z - .40 and pos.z <= k.position.z + .75 and absf(pos.x-k.position.x) < .77 and pos.y <= 2.65:
				start_keeper_play(true)
				return
			if pos.z >= k.position.z + .75 or t > 2.5:
				start_keeper_play(false)
				return
	m.show_flying_ball(pos)
	if phase == "fly" and passed and (pos.z >= m.keeper.position.z + .75 or t > 2.5):
		finish_ball()

func start_keeper_play(clean: bool):
	phase = "keeper"
	keeper_play = {"beat":"chase", "age":0.0, "run_clock":0.0, "start":pos, "roll":false, "end":0.0, "runner":false}
	if clean:
		begin_keeper_pickup(true)
	else:
		m.show_field_bark(true)

func begin_keeper_pickup(clean: bool):
	keeper_play.beat = "gather"
	keeper_play.age = 0.0
	keeper_play.start = pos
	m.Chars.play_controlled(m.keeper,"keeper_take" if clean else "field_scoop")

func step_extra_runners(d: float):
	if not keeper_play.runner:
		return
	var prev: float = keeper_play.run_clock
	keeper_play.run_clock = minf(prev+d,EXTRA_RUN_TIME*2.0)
	if prev < EXTRA_RUN_TIME and keeper_play.run_clock >= EXTRA_RUN_TIME:
		completed_extra_runs = 1
	if not attempt_extra_run and completed_extra_runs == 1:
		keeper_play.run_clock = EXTRA_RUN_TIME
	elif keeper_play.run_clock >= EXTRA_RUN_TIME*2.0:
		completed_extra_runs = 2
	var u := float(keeper_play.run_clock) / EXTRA_RUN_TIME
	var cross := u if u <= 1.0 else 2.0-u
	var stride := smoothstep(0.0,1.0,clampf(cross,0.0,1.0))
	m.batter.position.z = lerpf(m.Z_STUMPS-1.0,m.Z_BOWL_STUMPS+1.0,stride)
	m.nonstriker.position.z = lerpf(m.Z_BOWL_STUMPS+1.0,m.Z_STUMPS-1.0,stride)
	if completed_extra_runs == 2 or (completed_extra_runs == 1 and not attempt_extra_run):
		m.Chars.play(m.batter,"idle")
		m.Chars.play(m.nonstriker,"idle")
	elif completed_extra_runs == 1 and prev < EXTRA_RUN_TIME:
		m.batter.rotate_y(PI)
		m.nonstriker.rotate_y(PI)

func step_keeper_play(d: float):
	var k: Node3D = m.keeper
	var ap: AnimationPlayer = k.get_meta("anim")
	keeper_play.age += d
	step_extra_runners(d)
	var a: float = keeper_play.age
	match keeper_play.beat:
		"chase":
			var steps: int = maxi(1,ceili(d/m.ph.MAX_STEP))
			var sd := d / steps
			for i in range(steps):
				var sub: Dictionary = m.ph.field_step(pos,vel,keeper_play.roll,m.ball_kind,sd,m.surface_at(pos+vel*sd))
				pos = sub.p
				vel = sub.v
				keeper_play.roll = sub.rolling
			m.show_flying_ball(pos)
			var gap := Vector2(pos.x-k.position.x,pos.z-k.position.z)
			var lead := gap + Vector2(vel.x,vel.z).limit_length(7.7)*.22
			m.go_to_ball(k,lead,d)
			if not keeper_play.runner and not trial_now and not challenge and not (card and card.solo) and (lead.length_squared() > 7.0 or pos.y > 2.1):
				keeper_play.runner = true
				m.nonstriker.show()
				m.nonstriker.position = Vector3(-.73,0,m.Z_BOWL_STUMPS+1.0)
				m.batter.rotation.y = PI
				m.nonstriker.rotation.y = 0.0
				m.Chars.play(m.batter,"run",1.0)
				m.Chars.play(m.nonstriker,"run",1.0)
			if completed_extra_runs == 1 and lead.length_squared() > 4.0 and not attempt_extra_run:
				attempt_extra_run = true
				m.batter.rotate_y(PI)
				m.nonstriker.rotate_y(PI)
				m.Chars.play(m.batter,"run",1.0)
				m.Chars.play(m.nonstriker,"run",1.0)
			if m.boundary_extent(pos) >= m.ROOF_HALF:
				completed_extra_runs = 4
				finalize_keeper_play()
			elif Vector2(pos.x-k.position.x,pos.z-k.position.z).length_squared() < .65 and pos.y <= 1.52:
				begin_keeper_pickup(false)
			elif a > 6.4:
				finalize_keeper_play()
		"gather":
			ap.seek(minf(a*2.3,.24),true)
			m.show_flying_ball((keeper_play.start as Vector3).lerp(m.hand_point(k),clampf(a/.13,0.0,1.0)))
			if a >= .13:
				m.hold_ball_with(k)
				keeper_play.beat = "release"
				keeper_play.age = 0.0
				var mid_run: bool = keeper_play.runner and float(keeper_play.run_clock) > .0 and (completed_extra_runs == 0 or (attempt_extra_run and completed_extra_runs == 1))
				keeper_play.end = m.Z_STUMPS if mid_run else m.Z_BOWL_STUMPS
				m.claim_bowler_for_return()
				if keeper_play.end < 0.0: m.bowler_back_for_return(.24)
				k.look_at(Vector3(0.0,k.position.y,keeper_play.end),Vector3.UP,true)
				m.Chars.play_controlled(k,"throw")
		"release":
			if keeper_play.end < 0.0: m.bowler_back_for_return(d)
			ap.seek(minf(a*1.65,.38),true)
			if a >= .23:
				keeper_play.start = m.hand_point(k)
				m.clear_held_ball()
				m.Chars.play(k,"throw",1.1,.38)
				if keeper_play.end < 0.0:
					m.Chars.play_controlled(m.bowler,"keeper_take")
				keeper_play.beat = "return"
				keeper_play.age = 0.0
		"return":
			var near_end: bool = keeper_play.end > 0.0
			var dest: Vector3 = Vector3(0.0,.64,keeper_play.end) if near_end else m.hand_point(m.bowler)
			var origin: Vector3 = keeper_play.start
			var u := clampf(a / clampf(origin.distance_to(dest)/20.0,.23,1.18),0.0,1.0)
			m.show_flying_ball(origin.lerp(dest,u) + Vector3.UP*sin(u*PI)*(.32 if near_end else .80))
			if u >= 1.0:
				if near_end:
					var runner: Node3D = m.nonstriker if completed_extra_runs == 0 else m.batter
					var short: bool = runner.position.z + .28 < m.CREASE_NEAR
					if short and (completed_extra_runs == 0 or (attempt_extra_run and completed_extra_runs == 1)):
						run_out_at = keeper_play.end
						m.break_stumps(run_out_at,Vector3(0,0,-1))
						m.sfx("stumps",-5.0)
				else:
					m.hold_ball_with(m.bowler)
				finalize_keeper_play()

func finalize_keeper_play():
	if completed_extra_runs > 0:
		running_extra = "W" if outcome == "wide" else ("LB" if pad_deflection else "B")
	out_runs = completed_extra_runs
	if run_out_at != 0.0:
		if outcome == "wide": running_extra = "W"
		outcome = "run_out"
	elif outcome != "wide" and out_runs > 0:
		outcome = "extra"
	finish_ball()

func arrive():
	if outcome == "wide":
		return
	# AI batter: timing error grows with movement and threat, shrinks with skill
	var skill = [1.0, 0.88, 0.72, 0.55, 0.45][min(r_wkts, 4)]
	var sigma = 0.085 + 0.05 * dd.moves + 0.08 * (1.0 - skill)
	# attack or defend from the required run rate (#35)
	var aggro = 0.0
	if kind == "chase" and target > 0:
		var left = max(1, m.TOTAL_BALLS - r_balls)
		var need = float(max(0, target - r_runs)) / left
		aggro = clamp((need - 1.0) / 1.5, -0.5, 1.0)
	if aggro > 0.0:
		sigma *= 1.0 - 0.2 * aggro
	else:
		sigma *= 1.0 - 0.3 * aggro  # negative aggro: defend, tighter
	var err = m.rng.randfn(0.0, sigma)
	var aim = 0.0
	if dd.x_t > 0.4: aim = m.rng.randf_range(0.2, 0.95)
	elif dd.x_t < -0.4: aim = m.rng.randf_range(-0.95, -0.2)
	else: aim = m.rng.randf_range(-0.5, 0.5)
	var loft = m.rng.randf() < clamp((0.12 + 0.2 * skill) * (1.0 + 1.3 * aggro), 0.02, 0.75) * (0.5 if dd.length == "yorker" else 1.0)
	var res = m.ph.resolve_shot({"err": err, "aim": aim, "loft": loft, "tapped": false, "ball_pos": pos, "ball_vel": vel, "d": dd, "window": 1.0, "bounced": bounced})
	if m.qa_log: print("  shot %s %s err=%dms Q=%.2f" % [res.name, res.type, int(err * 1000), res.quality])
	if res.type == "miss":
		m.sfx("ooh",-14.0,.93)
		is_miss = true
		note = "PLAY AND MISS"
		anim_bat_swing(res.name)
		return
	# Reuse the same recorded contact palette as player batting, without
	# consuming the gameplay RNG just to vary a sound.
	var key := "edge_tick" if res.type == "edge" else ("bat_crack" if res.quality >= 0.90 else ("bat_thwack" if res.quality > 0.5 else "bat_thud"))
	m.sfx(key, -4.0 if key != "edge_tick" else -7.0, lerpf(0.96, 1.03, float(res.quality)))
	vel = res.vel
	var sp = Vector2(vel.x, vel.z).length()
	hit_dir = Vector3(vel.x, 0.0, vel.z).normalized()
	var pr = predict_hit(pos, vel)
	out_runs = pr.runs
	outcome = pr.outcome
	note = ""
	if res.type == "edge":
		m.sfx("ooh",-10.5,1.08)
		note = res.label
		if outcome != "four" and outcome != "six":
			var pc = 0.5 if res.edge_side > 0 else 0.2
			if vel.y > 2.0 and m.rng.randf() < pc + 0.15:
				outcome = "caught"
				out_runs = 0
				note = "CAUGHT BEHIND!"
	elif outcome == "caught":
		note = "CAUGHT!"
	elif res.label != "":
		note = res.label
	anim_bat_swing(res.name)
	anim_fielders(pr.dest)
	phase = "hit"
	hit_t = 0.0
	hit_roll = false

# where does a hit go? returns {outcome, runs, dest}
func predict_hit(p0: Vector3, v0: Vector3) -> Dictionary:
	var half = m.ROOF_HALF
	var p = p0
	var v = v0
	var apex = p.y
	var dt = 0.01
	var landed = false
	for i in range(400):
		v.y -= m.GRAV * dt
		p += v * dt
		apex = max(apex, p.y)
		if p.y <= 0.16 and v.y < 0:
			landed = true
			break
	var land = Vector3(p.x, 0.0, p.z)
	var in_air_out = abs(land.x) > half - 1.0 or abs(land.z) > half - 1.0
	if in_air_out and apex > 2.5:
		return {"outcome": "six", "runs": 6, "dest": land}
	var vh = Vector2(v.x, v.z)
	var end = Vector2(land.x, land.z) + vh * 0.14 * 7.5 * 0.0 + vh.normalized() * vh.length() * 0.85
	var dest = Vector3(end.x, 0.0, end.y)
	# a fielder on the line of a ground ball stops it short
	var stop_R = 999.0
	if apex < 1.6:
		var a2 = Vector2(p0.x, p0.z)
		var seg = end - a2
		for f in m.fielders:
			var fp = Vector2(f.position.x, f.position.z)
			var tt = clamp((fp - a2).dot(seg) / max(seg.length_squared(), 0.001), 0.0, 1.0)
			var dist = (a2 + seg * tt).distance_to(fp)
			if dist < 2.4:
				stop_R = min(stop_R, (a2 + seg * tt).distance_to(a2))
		if stop_R < 900.0:
			dest = Vector3(a2.x + seg.x * (stop_R / max(seg.length(), 0.001)), 0.0, a2.y + seg.y * (stop_R / max(seg.length(), 0.001)))
	if stop_R > 900.0 and (abs(end.x) > half - 2.0 or abs(end.y) > half - 2.0):
		return {"outcome": "four", "runs": 4, "dest": dest}
	if apex > 2.2:
		var near = 99.0
		for f in m.fielders:
			near = min(near, Vector2(f.position.x - land.x, f.position.z - land.z).length())
		if near < 3.2 and m.rng.randf() < 0.62:
			return {"outcome": "caught", "runs": 0, "dest": land}
	var R = min(Vector2(end.x - p0.x, end.y - p0.z).length(), stop_R)
	if R < 8.0:
		return {"outcome": "dot", "runs": 0, "dest": dest}
	if R < 14.0:
		return {"outcome": "run", "runs": 1, "dest": dest}
	if R < 19.0:
		return {"outcome": "run", "runs": 2, "dest": dest}
	return {"outcome": "run", "runs": 3, "dest": dest}

func step_hit(d: float):
	hit_t += d
	if shots_dir != "" and hit_t > 0.5 and hit_t - d <= 0.5 and hit_shot_n < 4:
		hit_shot_n += 1
		m.save_shot("%s/hit%d.png" % [shots_dir, hit_shot_n])
	var steps := maxi(1, ceili(d / m.ph.MAX_STEP))
	var sd := d / steps
	for i in range(steps):
		var sub: Dictionary = m.ph.field_step(pos, vel, hit_roll, m.ball_kind, sd, m.surface_at(pos + vel * sd))
		pos = sub.p
		vel = sub.v
		hit_roll = sub.rolling
		if sub.bounce and not hit_roll:
			bowl_bounces += 1
			hit_bounce_at = hit_t
		if bowl_bounces == 1 and not hit_roll and hit_t - hit_bounce_at < 0.46 and pos.y > 0.36 and pos.y < 1.58 and m.meta.bounce_rule > 0 and try_house_catch():
			return
	m.ball.position = pos
	if hit_t >= 1.0:
		finish_ball()

func try_house_catch() -> bool:
	if outcome in ["six","four","wide","no_ball"] or trial_now or no_ball or bowl_free_hit:
		return false
	var one_hand: bool = m.meta.bounce_rule == 1
	var best := 0.87 if one_hand else 1.13
	var chosen: Node3D = null
	for f: Node3D in m.fielders:
		var gap := Vector2(f.position.x-pos.x,f.position.z-pos.z).length()
		if f.visible and gap < best:
			best = gap
			chosen = f
	if not chosen:
		return false
	var facing: Vector3 = pos - chosen.position
	chosen.rotation.y = atan2(facing.x,facing.z)
	m.Chars.play_controlled(chosen,"field_tip_one" if one_hand else "field_scoop")
	(chosen.get_meta("anim") as AnimationPlayer).seek(0.19,true)
	m.Chars.field_hand_to(chosen,pos,0.75)
	m.hold_ball_with(chosen)
	outcome = "caught"
	note = "ONE TIP, ONE HAND!" if one_hand else "ONE-BOUNCE CATCH!"
	out_runs = 0
	phase = "catch_settle"
	t = 0.0
	return true

func finish_ball():
	ball_result()

func ball_result():
	for tw in move_tweens:
		if tw and tw.is_valid():
			tw.kill()
	move_tweens.clear()
	m.schedule_bowler_walkback(true, float(bstyle.get("z0", -13.5)))
	if trial_now:
		trial_now = false
		m.show_callout("TRIAL BALL • NOT COUNTED",m.COL.cream)
		if m.qa_log: print("  -> trial ball (not counted)")
		phase = "gap"
		t = 0.0
		return
	var rule: Dictionary = m.ph.delivery_penalty(outcome == "wide" or running_extra == "W",no_ball,false)
	var protected_delivery := no_ball or bowl_free_hit
	if protected_delivery and outcome in ["bowled","caught","lbw"]:
		outcome = "dot"
		note = "FREE HIT: NOT OUT" if bowl_free_hit and not no_ball else "NO BALL: NOT OUT"
	if rule.legal:
		r_balls += 1
		bowl_free_hit = false
	if no_ball:
		bowl_free_hit = true
	m.flow.set_free_hit(bowl_free_hit)
	var credited: int = rule.runs + (out_runs if not rule.wide or running_extra == "W" else 0)
	var wicket: bool = outcome in ["bowled","caught","run_out","lbw"]
	if card:
		var is_bat: bool = running_extra.is_empty() and not rule.wide
		card.record_bat(card.striker,out_runs if is_bat else 0,not rule.wide,out_runs if is_bat and outcome in ["four","six"] else 0)
		card.record_bowl(0,credited - (out_runs if running_extra in ["B","LB"] else 0),rule.legal,wicket and outcome != "run_out")
		if running_extra in ["B","LB","W"]:
			card.extras[running_extra] += out_runs
		if rule.wide: card.extras.W += rule.runs
		if no_ball: card.extras.NB += rule.runs
		if outcome in ["four","six","run"] and out_runs > 0 and is_bat:
			var delta: Vector2 = Vector2(pos.x,pos.z-m.Z_CONTACT)
			card.shots.append({"a":atan2(delta.x,-delta.y),"d":clampf(delta.length()/24.0,.1,1.0),"r":out_runs,"w":false})
		if wicket:
			if outcome == "run_out" and out_runs % 2 == 1:
				card.swap()
			var dismissed: int = card.partner if outcome == "run_out" and not card.solo else card.striker
			card.replace_out(dismissed,m.meta.last_man_allowed())
		elif out_runs % 2 == 1 and (not rule.wide or running_extra == "W"):
			card.swap()
		if rule.legal and r_balls % 6 == 0: card.swap()
	r_runs += credited
	var txt = ""
	var col = m.COL.teal
	match outcome:
		"wide":
			m.umpire_ruling("wide")
			txt = "WIDE +%d" % credited
			col = m.COL.rust
		"dot":
			txt = note if note in ["PLAY AND MISS", "FREE HIT: NOT OUT"] else "DOT BALL"
		"extra":
			txt = "%d LEG-BYE%s" % [out_runs, "" if out_runs == 1 else "S"] if running_extra == "LB" else "%d BYE%s" % [out_runs, "" if out_runs == 1 else "S"]
			if running_extra == "LB": m.umpire_ruling("leg_bye")
		"run_out":
			txt = "RUN OUT!" if out_runs == 0 else "RUN OUT! · %d %s" % [out_runs, "LB" if running_extra == "LB" else ("BYE" if running_extra == "B" else "WIDE")]
			col = m.COL.red
			r_wkts += 1
			m.Chars.play_oneshot_then_idle(m.sq_umpire,"signal_out","idle")
		"lbw":
			txt = "LBW!"
			col = m.COL.red
			r_wkts += 1
			m._umpire_signal()
		"run":
			txt = "%d RUN%s" % [out_runs, "" if out_runs == 1 else "S"]
		"four":
			txt = "FOUR"
			col = m.COL.gold
			m.sfx("cheer", -10.0)
		"six":
			txt = "SIX"
			col = m.COL.gold
			m.sfx("cheer", -8.0)
		"bowled":
			txt = "BOWLED!"
			col = m.COL.red
			r_wkts += 1
			if challenge:
				ch_stumps += 1
			m.sfx("stumps", -5.0)
			m.sfx("cheer", -6.0)
		"caught":
			txt = note if not note.is_empty() else "CAUGHT!"
			col = m.COL.red
			r_wkts += 1
			m.sfx("cheer", -6.0)
	if no_ball:
		txt = "NO BALL +1" if out_runs == 0 else "NO BALL +1 · " + txt
		col = m.COL.rust
	if m.qa_log: print("  -> %s (%d) %s" % ["no ball" if no_ball else outcome, credited, note])
	m.show_callout(txt, col)
	update_ticker()
	if shots_dir != "":
		save_frame()
	phase = "gap"
	t = 0.0

func save_frame():
	shot_n += 1
	await m.save_shot("%s/b%d.png" % [shots_dir, shot_n])

func next_ball_or_end():
	if challenge:
		if ch_stumps >= CH_NEED or r_balls >= CH_BALLS:
			end_challenge()
		else:
			begin_ball()
		return
	if r_balls >= m.TOTAL_BALLS or r_wkts >= m.TOTAL_WICKETS or (target > 0 and r_runs >= target):
		end_innings()
	else:
		begin_ball()

func end_challenge():
	# #169: challenge over - clean up like an innings end, then back to the title
	var won = ch_stumps >= CH_NEED
	challenge = false
	active = false
	phase = "none"
	m.ui.show_bowl_hud(false)
	show_selector(false)
	m.ball.visible = false
	m.bowler.visible = true
	m.nonstriker.visible = true
	restore_controls()
	m.cam_base = saved_cam_base
	m.cam.position = m.cam_base
	m.cam.fov = m.BAT_FOV
	m.cam.look_at(m.BAT_LOOK, Vector3.UP)
	m.chase_ticker.visible = false
	m.state = m.TITLE
	m.ui.goto("title")
	m.show_callout("CHALLENGE WON - %d STUMPS!" % ch_stumps if won else "ONLY %d/%d STUMPS - TRY AGAIN" % [ch_stumps, CH_NEED], m.COL.gold if won else m.COL.red)

func abort_if_stuck():
	# safety: if a bowling session was left half way (quit from pause, new match, challenge exit),
	# put the batting camera, controls and HUD back before batting starts
	var stuck = active or challenge or m.ui.bowl_group.visible or m.ui.bowl_release.visible or not hidden_nodes.is_empty()
	if not stuck:
		return
	print("[bowl] stale bowling state cleared before batting")
	active = false
	challenge = false
	phase = "none"
	m.ui.show_bowl_hud(false)
	show_selector(false)
	m.ball.visible = false
	m.bowler.visible = true
	m.nonstriker.visible = true
	restore_controls()
	m.cam_base = Vector3(-2.15, 4.64, 16.6)
	m.cam.position = m.cam_base
	m.cam.fov = m.BAT_FOV
	m.cam.look_at(m.BAT_LOOK, Vector3.UP)
	m.chase_ticker.visible = false

func end_innings():
	active = false
	phase = "none"
	m.ui.show_bowl_hud(false)
	show_selector(false)
	m.ball.visible = false
	m.bowler.visible = true
	m.nonstriker.visible = true
	restore_controls()
	m.cam_base = saved_cam_base
	m.cam.position = m.cam_base
	m.cam.fov = m.BAT_FOV
	m.cam.look_at(m.BAT_LOOK, Vector3.UP)
	m.ai_runs = r_runs
	m.ai_wickets = r_wkts
	m.ai_balls = r_balls
	print("[bowl] innings over %d/%d off %d" % [r_runs, r_wkts, r_balls])
	if kind == "story_defend":
		m.story.finish_defend()
	elif kind == "first":
		m.chase_ticker.visible = false
		m.flow.after_user_bowled(r_runs, r_wkts, r_balls, card)
	else:
		m.first_card = card
		m.finish_match()

# Batting UI (including the timing bar) is hidden while the user bowls.
func hide_bat_controls():
	hidden_nodes.clear()
	for host in [m.ui.hud_l, m.ui.hud_r, m.ui.hud_c]:
		for c in host.get_children():
			if c == m.ui.bowl_release or c == m.ui.bowl_group:
				continue
			if c is CanvasItem and c.visible:
				hidden_nodes.append(c)
				c.visible = false

func restore_controls():
	for c in hidden_nodes:
		if is_instance_valid(c):
			c.visible = true
	hidden_nodes.clear()

# ---- ANIMATION CALLS (small functions so the 3D rig can replace the capsule kids) ----
func set_field_spot(i: int, w: Vector2):
	if i < 0 or i >= field_home.size():
		return
	w.x = clamp(w.x, -18.0, 18.0)
	w.y = clamp(w.y, -18.0, 8.0)
	field_home[i] = m.legal_field_spot(Vector3(w.x, 0.0, w.y), field_home[i])
	if i < m.fielders.size():
		m.fielders[i].position = field_home[i]

func field_role(i: int) -> String:
	var rr = FIELD_ROLES.get(cur_preset, [])
	return rr[i] if i >= 0 and i < rr.size() else ""

func set_field_preset(name: String):
	if not FIELD_PRESETS.has(name):
		return
	cur_preset = name
	var spots = FIELD_PRESETS[name]
	for i in range(min(spots.size(), field_home.size())):
		set_field_spot(i, spots[i])

func reset_field_default():
	for i in range(min(field_default.size(), field_home.size())):
		set_field_spot(i, Vector2(field_default[i].x, field_default[i].z))

func field_coverage() -> Dictionary:
	var close = 0
	var deep = 0
	for h in field_home:
		var d = Vector2(h.x, h.z + 2.0).length()
		if d < 8.0:
			close += 1
		elif d > 12.0:
			deep += 1
	return {"close": close, "deep": deep}

func anim_reset():
	for tw in move_tweens:
		if tw and tw.is_valid():
			tw.kill()
	move_tweens.clear()
	m.Chars.play(m.bowler, "idle")
	m.Chars.play(m.batter, "idle")
	m.set_keeper_depth(sel_type == "spin")
	m.bowler.position = Vector3(0, 0, -13.5)
	m.restore_stumps()
	m.arm_pivot.rotation = Vector3.ZERO
	for i in range(min(m.fielders.size(), field_home.size())):
		m.fielders[i].position = field_home[i]
		m.fielders[i].rotation = Vector3.ZERO
		m.fielders[i].look_at(Vector3(0, 0, 6), Vector3.UP)
		m.fielders[i].rotate_y(PI)
		m.Chars.play(m.fielders[i], "keeper_ready", 0.6, m.rng.randf() * 0.5)

var bstyle: Dictionary = {}

func anim_bowler_run(rt: float):
	m.animate_bowler_approach(bstyle,rt)

func anim_bat_swing(shot: String):
	var spec: Dictionary = m.ph.SHOTS.get(shot, m.ph.SHOTS["COVER DRIVE"])
	m.shot_kind = spec.clip
	m.swing_age = 0.0
	m.Chars.play(m.batter, "bat_" + spec.clip, 2.2)

# nearest two fielders run to where the ball will land; crowd reacts to big results
func anim_fielders(dest: Vector3):
	dest.x = clamp(dest.x, -m.ROOF_HALF + 1.5, m.ROOF_HALF - 1.5)
	dest.z = clamp(dest.z, -m.ROOF_HALF + 1.5, m.ROOF_HALF - 1.5)
	var order = range(m.fielders.size())
	order.sort_custom(func(a, b): return Vector2(m.fielders[a].position.x - dest.x, m.fielders[a].position.z - dest.z).length() < Vector2(m.fielders[b].position.x - dest.x, m.fielders[b].position.z - dest.z).length())
	var n = 1 if outcome == "six" else 2
	for k in range(min(n, order.size())):
		var f = m.fielders[order[k]]
		m.Chars.play(f, "run", 1.3)
		var seq = ball_seq
		get_tree().create_timer(1.0).timeout.connect(func(): if seq == ball_seq: m.Chars.play(f, "catch", 1.3))
		var tw = create_tween()
		m.tween_outfielder(tw, f, dest, 1.0).set_trans(Tween.TRANS_SINE)
		move_tweens.append(tw)
	if outcome == "six" or outcome == "four":
		m.ex.react(outcome)
	elif outcome == "caught":
		m.ex.react("wicket")

# ---- TEST: taps the on-screen controls with injected touch events (--touch-test) ----
func tap_control(c: Control):
	var pt = m.get_viewport().get_final_transform() * c.get_global_rect().get_center()
	for pressed in [true, false]:
		var ev = InputEventScreenTouch.new()
		ev.index = 0
		ev.position = pt
		ev.pressed = pressed
		Input.parse_input_event(ev)

func touch_step():
	if phase in ["dir", "power"] and touched_phase != phase and t > (0.8 if phase == "dir" else 0.6):
		if phase == "dir":
			tap_control(type_btns[touch_types[r_balls % touch_types.size()]])
		touched_phase = phase
		tap_control(m.ui.bowl_release)
	if phase == "fly":
		touched_phase = ""

# estimated bounce spot for the landing marker (#48), by chosen delivery type
func mark_off() -> float:
	match sel_type:
		"yorker": return 2.6 # same neutral aim marker as pace; no hidden length telegraph
		"bouncer": return 4.5
		"fast": return 2.6
		"swing": return 2.4
		"spin": return 2.2
	return 2.4
