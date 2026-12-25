extends RefCounted
# PHYSICS SECTION (gameplay-flow): cricket-informed ball flight, bounce, spin/swing/seam, shot choice
# and shot outcomes. Sources for the model are listed in README-physics.md.
#
# World scale: 1 unit is about 1.2 m. Real pace is slowed about 2.7x so a touch player can time it
# (time dilation), while swing, seam, spin, bounce height and shot results follow cricket logic.
#   - SWING   = sideways drift in the air that grows late (lateral accel, ends at the bounce).
#   - SEAM    = sideways kick at the bounce on a grippy pitch.
#   - SPIN    = sideways kick at the bounce, bigger and with a slower, looping flight.
#   - LENGTH  = where the ball pitches; the bounce is set so the ball is at the height that length
#               really gives at the bat (yorker at the toes, full on the half-volley, good length at
#               stump height, short at the chest, bouncer at the head).
#   - SHOTS   = chosen from swipe direction and the ball (length, line, spin), outcome from timing
#               and how well the shot suits the ball; poor combinations give edges and mis-hits.

var m
var rng: RandomNumberGenerator

const Z_CONTACT = 6.2
const Z_STUMPS = 8.0
const GRAV = 18.0
const BAT_X = 0.55

# length -> [pitch z, height of the ball at the bat plane]
const LENGTHS = {
	"yorker": [5.95, 0.22],
	"full": [5.0, 0.55],
	"good": [3.6, 0.95],
	"short": [2.1, 1.55],
	"bouncer": [0.7, 2.15],
}
const LENGTH_NAMES = {"yorker": "YORKER", "full": "FULL", "good": "GOOD LENGTH", "short": "SHORT", "bouncer": "BOUNCER"}

# delivery types: speed range km/h, flight gravity (arc), forward grip at the bounce,
# swing (units of late sideways drift, + = toward off), seam kick, turn (+ = away from a right-hander)
const TYPES = {
	"fast": {"label": "FAST", "kmh": [138, 148], "g": 6.0, "grip": 0.88, "swing": 0.0, "seam": 0.0, "turn": 0.0,
		"len": {"good": 0.42, "full": 0.2, "short": 0.25, "yorker": 0.06, "bouncer": 0.07}, "line": {"stumps": 0.3, "off": 0.5, "leg": 0.12, "wide": 0.08}},
	"swing_in": {"label": "INSWINGER", "kmh": [126, 134], "g": 7.0, "grip": 0.88, "swing": -0.55, "seam": 0.0, "turn": 0.0,
		"len": {"full": 0.5, "good": 0.4, "yorker": 0.1}, "line": {"off": 0.6, "stumps": 0.3, "wide": 0.1}},
	"swing_out": {"label": "OUTSWINGER", "kmh": [126, 134], "g": 7.0, "grip": 0.88, "swing": 0.55, "seam": 0.0, "turn": 0.0,
		"len": {"full": 0.5, "good": 0.4, "yorker": 0.1}, "line": {"stumps": 0.5, "off": 0.4, "wide": 0.1}},
	"seam": {"label": "SEAM", "kmh": [128, 136], "g": 6.5, "grip": 0.9, "swing": 0.0, "seam": 1.5, "turn": 0.0,
		"len": {"good": 0.7, "full": 0.15, "short": 0.15}, "line": {"off": 0.6, "stumps": 0.3, "leg": 0.1}},
	"yorker": {"label": "YORKER", "kmh": [136, 146], "g": 6.0, "grip": 0.9, "swing": 0.0, "seam": 0.0, "turn": 0.0,
		"len": {"yorker": 1.0}, "line": {"stumps": 0.55, "off": 0.25, "leg": 0.2}},
	"bouncer": {"label": "BOUNCER", "kmh": [138, 148], "g": 6.0, "grip": 0.86, "swing": 0.0, "seam": 0.0, "turn": 0.0,
		"len": {"bouncer": 1.0}, "line": {"stumps": 0.4, "off": 0.25, "leg": 0.35}},
	"slower": {"label": "SLOWER BALL", "kmh": [102, 112], "g": 9.0, "grip": 0.85, "swing": 0.0, "seam": 0.0, "turn": 0.0,
		"len": {"good": 0.45, "full": 0.35, "short": 0.2}, "line": {"stumps": 0.35, "off": 0.45, "leg": 0.2}},
	"offspin": {"label": "OFF SPIN", "kmh": [76, 88], "g": 10.0, "grip": 0.78, "swing": 0.0, "seam": 0.0, "turn": -1.5,
		"len": {"full": 0.35, "good": 0.45, "short": 0.2}, "line": {"stumps": 0.4, "off": 0.3, "leg": 0.3}},
	"legspin": {"label": "LEG SPIN", "kmh": [78, 90], "g": 10.5, "grip": 0.78, "swing": 0.0, "seam": 0.0, "turn": 1.6,
		"len": {"full": 0.35, "good": 0.45, "short": 0.2}, "line": {"stumps": 0.3, "leg": 0.4, "off": 0.3}},
	"googly": {"label": "GOOGLY", "kmh": [80, 90], "g": 10.5, "grip": 0.78, "swing": 0.0, "seam": 0.0, "turn": -1.7,
		"len": {"full": 0.3, "good": 0.5, "short": 0.2}, "line": {"stumps": 0.35, "off": 0.45, "leg": 0.2}},
	"knuckle": {"label": "KNUCKLE", "kmh": [96, 106], "g": 9.5, "grip": 0.84, "swing": 0.0, "seam": 0.0, "turn": 0.0,
		"len": {"good": 0.4, "full": 0.4, "short": 0.2}, "line": {"stumps": 0.35, "off": 0.45, "leg": 0.2}},
	"doosra": {"label": "DOOSRA", "kmh": [78, 88], "g": 10.0, "grip": 0.78, "swing": 0.0, "seam": 0.0, "turn": 1.5,
		"len": {"full": 0.35, "good": 0.45, "short": 0.2}, "line": {"stumps": 0.4, "off": 0.35, "leg": 0.25}},
	"carrom": {"label": "CARROM", "kmh": [84, 94], "g": 10.5, "grip": 0.76, "swing": 0.0, "seam": 0.0, "turn": -1.9,
		"len": {"full": 0.3, "good": 0.5, "short": 0.2}, "line": {"stumps": 0.35, "off": 0.45, "leg": 0.2}},
}

# which types a bowling phase uses: first third = pace/swing/seam, middle = spin, last = death
func phase_weights(over_i: int, total_overs: int, diff_i: int) -> Dictionary:
	var f = float(over_i) / float(max(total_overs, 1))
	var w: Dictionary
	if total_overs <= 1:
		w = {"fast": 0.25, "swing_in": 0.12, "swing_out": 0.12, "seam": 0.1, "yorker": 0.12, "bouncer": 0.08, "slower": 0.11, "offspin": 0.04, "legspin": 0.04, "googly": 0.02}
	elif f < 0.34:
		w = {"fast": 0.28, "swing_in": 0.2, "swing_out": 0.2, "seam": 0.2, "bouncer": 0.07, "yorker": 0.03, "slower": 0.02}
	elif f < 0.67:
		w = {"offspin": 0.28, "legspin": 0.28, "googly": 0.1, "seam": 0.1, "slower": 0.1, "fast": 0.14}
	else:
		w = {"yorker": 0.26, "slower": 0.22, "bouncer": 0.14, "fast": 0.2, "swing_in": 0.06, "swing_out": 0.06, "legspin": 0.03, "offspin": 0.03}
	# hard level mixes in more movement and trickery
	if diff_i == 2:
		w["googly"] = w.get("googly", 0.0) + 0.05
		w["yorker"] = w.get("yorker", 0.0) + 0.05
	if diff_i == 0:
		w["fast"] = w.get("fast", 0.0) + 0.1
		w.erase("googly")
	return w

func pick_weighted(w: Dictionary) -> String:
	var tot = 0.0
	for k in w:
		tot += w[k]
	var r = rng.randf() * tot
	var acc = 0.0
	for k in w:
		acc += w[k]
		if r <= acc:
			return k
	return w.keys()[0]

func pick_line_x(line: String) -> float:
	match line:
		"stumps": return rng.randf_range(-0.22, 0.28)
		"off": return rng.randf_range(0.4, 0.95)
		"leg": return rng.randf_range(-0.95, -0.4)
		_: return rng.randf_range(1.0, 1.35) * (1.0 if rng.randf() < 0.8 else -1.0)

# game-time speed in units per second for a real speed in km/h (compressed so pace still reads)
func game_speed(kmh: float) -> float:
	return 11.6 * pow(kmh / 125.0, 0.6)

func setup(main_node):
	m = main_node
	rng = m.rng

# ---------- creating a delivery ----------
# weather and pitch-wear modifiers (#15, #16): set by main at match/innings start
var wx_grip := 1.0
var wx_swing := 1.0
var wx_turn := 1.0
var wear := 0.0
var batting_bouncer_in := 0

func make_delivery(type_key: String, length_key := "", line_key := "") -> Dictionary:
	var t = TYPES[type_key]
	var d = {}
	d.type = type_key
	d.label = t.label
	d.kmh = rng.randf_range(t.kmh[0], t.kmh[1])
	d.length = length_key if length_key != "" else pick_weighted(t.len)
	d.line = line_key if line_key != "" else pick_weighted(t.line)
	d.x_t = pick_line_x(d.line)
	var L = LENGTHS[d.length]
	d.z_t = L[0] + rng.randf_range(-0.25, 0.25) * (0.0 if d.length == "yorker" else 1.0)
	# faster ball gets a touch more bounce; uneven pitch adds a little noise
	var pace_bonus = 1.0 + (d.kmh - 128.0) / 400.0
	d.h_c = L[1] * pace_bonus * rng.randf_range(0.92, 1.08)
	d.g_pre = t.g
	d.grip = t.grip
	d.swing = t.swing * rng.randf_range(0.8, 1.2)
	d.seam = t.seam * rng.randf_range(0.6, 1.2) * (1.0 if rng.randf() < 0.5 else -1.0) if t.seam != 0.0 else 0.0
	d.turn = t.turn * rng.randf_range(0.8, 1.2)
	d.moves = abs(d.swing) + abs(d.seam) * 0.4 + abs(d.turn) * 0.45
	return d

func roll_delivery(over_i: int, total_overs: int, diff_i: int) -> Dictionary:
	var key = pick_weighted(phase_weights(over_i, total_overs, diff_i))
	return make_delivery(key)

func roll_over_delivery(over: int, overs: int, difficulty: int, spin: bool, prior: Array = [], for_player := false) -> Dictionary:
	var weights := phase_weights(over, overs, difficulty)
	for k in weights.keys():
		if (k in ["offspin", "legspin", "googly", "doosra", "carrom"]) != spin:
			weights.erase(k)
	if spin:
		weights["doosra"] = 0.16
		weights["carrom"] = 0.13
	else:
		weights["knuckle"] = 0.11
		weights["seam"] = maxf(0.09, weights.get("seam", 0.0))
		weights["swing_out"] = maxf(0.08, weights.get("swing_out", 0.0))
	var mult := 0.49 if not spin else 0.75
	for k in weights.keys():
		weights[k] *= pow(mult, prior.count(k))
	if prior.size() >= 2 and prior[-1] == prior[-2]:
		weights.erase(prior[-1])
	if for_player:
		weights.erase("bouncer")
		# Keep the first bouncer unpredictable and let only a pace bowler
		# serve it. Count the spin overs toward the interval too.
		if batting_bouncer_in == 0: batting_bouncer_in = rng.randi_range(4,24)
		batting_bouncer_in = maxi(1,batting_bouncer_in-1) if spin else batting_bouncer_in-1
		if batting_bouncer_in <= 0:
			batting_bouncer_in = rng.randi_range(21,27)
			return make_delivery("bouncer")
		var key := pick_weighted(weights)
		var lengths: Dictionary = TYPES[key].len.duplicate()
		lengths.erase("bouncer")
		return make_delivery(key,pick_weighted(lengths))
	return make_delivery(pick_weighted(weights))

# Regular CPU deliveries to the player. These refer to the batting plane,
# not the pitch mark; a spinner can pitch away from the line it arrives on.
func batting_feed(d: Dictionary, hand: float) -> Dictionary:
	var line := rng.randf()
	if line < .65:
		d.line = "stumps"
		d.strike_x = rng.randf_range(-.23,.26)*hand
	elif line < .90:
		d.line = "off"
		d.strike_x = rng.randf_range(.38,.69)*hand
	else:
		d.line = "leg"
		d.strike_x = rng.randf_range(-.59,-.36)*hand
	limit_batting_height(d)
	return d

func limit_batting_height(d: Dictionary) -> void:
	var cap := 1.50 if d.length=="bouncer" else (1.30 if d.length=="short" else 1.12)
	d.strike_y = clampf(float(d.h_c),.18,cap-.028)
	d.strike_cap = cap

# Keep genuine wides and their scoring. For the player, reserve them for
# the very ends of the aim meter; normal variation cannot push an ordinary
# tap near off stump into a wide. Same curve for marker and release.
const WIDE_LINE_X := 1.35
const USER_BOWL_LINE_JITTER := 0.025
const BOT_WIDE_CHANCE := 0.008

static func aimed_bowling_line(direction: float) -> float:
	var d := clampf(direction, -1.0, 1.0)
	var edge := 0.16 * smoothstep(0.98, 1.0, absf(d))
	return 1.24 * d + signf(d) * edge

static func is_wide_line(x: float) -> bool:
	return absf(x) > WIDE_LINE_X

# user bowling: line from the direction slider, pace from the power bar
func user_delivery(dir_v: float, power: float) -> Dictionary:
	var key = "fast"
	if power < 0.45:
		key = "slower" if rng.randf() < 0.5 else ("legspin" if rng.randf() < 0.5 else "offspin")
	elif power > 0.9:
		key = "yorker" if rng.randf() < 0.45 else "bouncer" if rng.randf() < 0.3 else "fast"
	elif rng.randf() < 0.3:
		key = "seam" if rng.randf() < 0.5 else ("swing_in" if rng.randf() < 0.5 else "swing_out")
	var d = make_delivery(key)
	d.kmh = lerp(98.0, 150.0, clamp(power, 0.0, 1.0)) if key != "offspin" and key != "legspin" else lerp(72.0, 90.0, clamp(power / 0.5, 0.0, 1.0))
	d.x_t = aimed_bowling_line(dir_v)
	return d

# ---------- launch + flight ----------
# fills pos/vel for a delivery from the release point; returns {pos, vel, ax, tp}
const BALL_RADIUS := 0.16
const MAX_STEP := 0.008
const SURFACES := {
	"mat": {"rebound": 0.60, "carry": 0.83, "roll": 3.4, "delivery": 1.0, "grip": 1.0},
	"concrete": {"rebound": 0.44, "carry": 0.94, "roll": 2.15, "delivery": 0.92, "grip": 0.97},
	"grass": {"rebound": 0.34, "carry": 0.73, "roll": 5.6, "delivery": 0.72, "grip": 0.82},
}
const BALL_MODELS := [
	{"delivery": 1.0, "rebound": 1.0, "grip": 1.0, "drag": 0.0014, "turn": 1.0, "swing": 1.0, "roll": 1.0},
	{"delivery": 1.14, "rebound": 1.19, "grip": 0.97, "drag": 0.0025, "turn": 1.12, "swing": 0.76, "roll": 1.12},
	{"delivery": 0.88, "rebound": 0.80, "grip": 1.05, "drag": 0.0011, "turn": 0.78, "swing": 1.19, "roll": 0.86},
]

func launch(d: Dictionary, release: Vector3, kind := 0) -> Dictionary:
	var model: Dictionary = BALL_MODELS[kind]
	var v := game_speed(d.kmh)
	var tp: float = (d.z_t - release.z) / v
	var lateral: float = d.swing * wx_swing * float(model.swing)
	# With acceleration proportional to elapsed flight, double integration
	# gives a cubic bend. Aim the release to account for the total drift.
	var ax := 6.0 * lateral / (tp * tp)
	var vx: float = (d.x_t - lateral - release.x) / tp
	var vy: float = (BALL_RADIUS - release.y + 0.5 * d.g_pre * tp * tp) / tp
	var vz_after: float = v * d.grip * wx_grip
	var tc := maxf(0.04, (Z_CONTACT - float(d.z_t)) / vz_after)
	var ct: float = d.h_c
	var wear_kick := (2.0 * fposmod(sin(float(d.z_t) * 337.16 + float(d.x_t) * 129.80) * 4112.903, 1.0) - 1.0) * 0.9 * wear
	return {"pos": release, "vel": Vector3(vx, vy, v), "ax": ax, "tp": tp, "z_release": release.z,
		"grip": d.grip * wx_grip, "turn": d.turn * wx_turn * (1.0 + wear * 0.8) * float(model.turn) + wear_kick,
		"bounce_vy": (ct - BALL_RADIUS + 0.5 * GRAV * tc * tc) / tc if d.z_t < Z_CONTACT else 3.0}

# Match the live inbound integrator at release. The ball is never clamped
# or teleported during flight; only the release aim and first bounce are tuned.
func inbound_sample(d: Dictionary, release: Vector3, start: Dictionary, kind: int, lookup: Callable, plane: float) -> Dictionary:
	var pos := release
	var vel: Vector3 = start.vel
	var bounced := false
	var rolling := false
	var air_ticks := 0
	const DT := 1.0/240.0
	for i in range(1300):
		var prior := pos
		var where: String = lookup.call(pos+vel*DT) if lookup.is_valid() else "mat"
		if rolling:
			var slow := roll(vel,where,kind,DT)
			pos += (vel+slow)*(.5*DT)
			vel = slow
		else:
			vel = integrate_air(pos,vel,d,start,kind,DT,true,not bounced)
			pos += vel*DT
			if pos.y <= BALL_RADIUS and vel.y < 0.0:
				pos.y = BALL_RADIUS
				vel = bounce(d,start,vel,where,kind,not bounced)
				if bounced and vel.y<.66: rolling=true
				bounced=true
		if bounced: air_ticks+=1
		if pos.z >= plane:
			var u := clampf((plane-prior.z)/maxf(.0001,pos.z-prior.z),0.0,1.0)
			return {"point":prior.lerp(pos,u),"time":(i+u)*DT,"after":maxf(.02,(air_ticks-1+u)*DT)}
	return {"point":pos,"time":5.42,"after":.02}

func fit_batting_feed(d: Dictionary, release: Vector3, kind: int, lookup: Callable) -> Dictionary:
	var start := launch(d,release,kind)
	if not d.has("strike_x"): return start
	var want := Vector2(d.strike_x,d.strike_y)
	var best := start.duplicate()
	var min_error := INF
	for i in range(5):
		var at := inbound_sample(d,release,start,kind,lookup,Z_CONTACT)
		var point: Vector3 = at.point
		var xerr := want.x-point.x
		var yerr := want.y-point.y
		var error := absf(xerr)+absf(yerr)*.8+maxf(0.,point.y-float(d.strike_cap))*30.0
		if error<min_error:
			min_error=error
			best=start.duplicate()
		if absf(xerr)<.003 and absf(yerr)<.006: break
		var v: Vector3 = start.vel
		v.x += xerr/maxf(.3,at.time)*1.05
		start.vel=v
		var gain := maxf(.065,float(at.after)*float(BALL_MODELS[kind].delivery))
		start.bounce_vy=maxf(.33,float(start.bounce_vy)+clampf(yerr/gain,-2.75,2.75))
	return best

func gravity_for(d: Dictionary, bounced: bool, flying: bool) -> float:
	return float(d.get("g_pre", GRAV)) if flying and not bounced else GRAV

func air_accel_x(launch_data: Dictionary, z: float, pitch_z: float) -> float:
	var start := float(launch_data.z_release)
	var fraction := clampf((z - start) / maxf(0.1, pitch_z - start), 0.0, 1.02)
	return float(launch_data.ax) * fraction

func integrate_air(pos: Vector3, vel: Vector3, d: Dictionary, launch_data: Dictionary, kind: int, dt: float, inbound: bool, first_bounce: bool) -> Vector3:
	vel.y -= gravity_for(d, not first_bounce, inbound) * dt
	if inbound and first_bounce and not launch_data.is_empty():
		vel.x += air_accel_x(launch_data, pos.z, float(d.z_t)) * dt
	# Drag after the pitch and off the bat, not on the tuned release arc.
	if not inbound or not first_bounce:
		var drag := float(BALL_MODELS[kind].drag)
		vel *= exp(-drag * vel.length() * dt)
	return vel

func bounce(d: Dictionary, launch_data: Dictionary, vel: Vector3, surface: String, kind: int, delivery: bool) -> Vector3:
	var s: Dictionary = SURFACES[surface]
	var model: Dictionary = BALL_MODELS[kind]
	var out := vel
	if delivery and not launch_data.is_empty():
		out.y = float(launch_data.bounce_vy) * float(s.delivery) * float(model.delivery)
		out.x = (vel.x + float(d.seam) + float(launch_data.turn)) * float(s.grip)
		out.z *= float(launch_data.grip) * float(s.grip) * float(model.grip)
	else:
		out.y = -vel.y * float(s.rebound) * float(model.rebound)
		out.x *= float(s.carry) * float(model.grip)
		out.z *= float(s.carry) * float(model.grip)
	return out

func roll(vel: Vector3, surface: String, kind: int, dt: float) -> Vector3:
	var speed := Vector2(vel.x, vel.z).length()
	var left := maxf(0.0, speed - float(SURFACES[surface].roll) * float(BALL_MODELS[kind].roll) * dt)
	return Vector3(vel.x, 0.0, vel.z) * (left / speed) if speed > 0.0001 else Vector3.ZERO

func predict_at_stumps(d: Dictionary, release: Vector3, kind := 0, lookup := Callable()) -> Vector3:
	var l := launch(d, release, kind)
	var p := release
	var vel: Vector3 = l.vel
	var tt := 0.0
	var bounced := false
	for i in range(1000):
		var prior := p
		vel = integrate_air(p, vel, d, l, kind, MAX_STEP, true, not bounced)
		p += vel * MAX_STEP
		if p.y <= BALL_RADIUS and vel.y < 0.0:
			var surface := str(lookup.call(p)) if lookup.is_valid() else "mat"
			p.y = BALL_RADIUS
			vel = bounce(d, l, vel, surface, kind, not bounced)
			bounced = true
		if p.z >= Z_STUMPS:
			var alpha := clampf((Z_STUMPS - prior.z) / maxf(0.001, p.z - prior.z), 0.0, 1.0)
			var at := prior.lerp(p, alpha)
			return Vector3(at.x, at.y, tt + MAX_STEP * alpha)
		tt += MAX_STEP
	return Vector3(p.x, p.y, tt)

func field_step(p: Vector3, v: Vector3, rolling: bool, kind: int, dt: float, surface: String) -> Dictionary:
	if rolling:
		var slowed := roll(v, surface, kind, dt)
		p += (v + slowed) * (dt * 0.5)
		p.y = BALL_RADIUS
		return {"p": p, "v": slowed, "bounce": false, "rolling": true}
	v = integrate_air(p, v, {}, {}, kind, dt, false, false)
	p += v * dt
	if p.y <= BALL_RADIUS and v.y < 0.0:
		p.y = BALL_RADIUS
		v = bounce({}, {}, v, surface, kind, false)
		if v.y < 0.66:
			v.y = 0.0
			rolling = true
		return {"p": p, "v": v, "bounce": true, "rolling": rolling}
	return {"p": p, "v": v, "bounce": false, "rolling": false}

# Angles are in batter-relative radians: zero straight, positive off, negative leg.
# Each shot defines its clip, center, allowed angular deviation, pace and clean lift.
const SHOTS = {
	"FORWARD DEFENCE": {"clip":"defend", "ang":0.0, "arc":0.20, "p":0.09, "lift":-0.6, "h":[0.0,1.14], "x":[-0.35,0.49], "risk":0.33, "air":false},
	"BACK-FOOT DEFENCE": {"clip":"back_defend", "ang":1.77, "arc":0.23, "p":0.14, "lift":-0.8, "h":[0.74,1.51], "x":[-0.34,0.62], "risk":0.42, "air":false},
	"STRAIGHT DRIVE": {"clip":"straight_drive", "ang":0.0, "arc":0.24, "p":1.0, "lift":0.38, "h":[0.16,0.91], "x":[-0.36,0.43], "risk":0.88, "air":false},
	"OFF DRIVE": {"clip":"off_drive", "ang":0.37, "arc":0.13, "p":0.93, "lift":0.34, "h":[0.20,0.94], "x":[0.22,0.72], "risk":1.0, "air":false},
	"COVER DRIVE": {"clip":"cover_drive", "ang":0.74, "arc":0.18, "p":0.95, "lift":0.34, "h":[0.17,0.98], "x":[0.44,1.33], "risk":1.08, "air":false},
	"ON DRIVE": {"clip":"on_drive", "ang":-0.46, "arc":0.18, "p":0.93, "lift":0.35, "h":[0.19,0.93], "x":[-0.64,0.14], "risk":1.05, "air":false},
	"SQUARE DRIVE": {"clip":"square_drive", "ang":1.39, "arc":0.16, "p":0.89, "lift":0.28, "h":[0.19,0.96], "x":[0.83,1.75], "risk":1.32, "air":false},
	"BACK-FOOT PUNCH": {"clip":"back_punch", "ang":1.02, "arc":0.20, "p":0.71, "lift":0.24, "h":[0.79,1.64], "x":[0.36,1.08], "risk":0.92, "air":false},
	"SQUARE CUT": {"clip":"cut", "ang":1.82, "arc":0.20, "p":0.90, "lift":0.32, "h":[0.85,1.79], "x":[0.67,1.78], "risk":1.35, "air":false},
	"LATE CUT": {"clip":"late_cut", "ang":2.52, "arc":0.29, "p":0.66, "lift":0.20, "h":[0.67,1.52], "x":[0.72,1.79], "risk":1.67, "air":false},
	"PULL SHOT": {"clip":"pull", "ang":-1.39, "arc":0.32, "p":0.94, "lift":0.59, "h":[1.04,1.69], "x":[-1.1,0.44], "risk":1.28, "air":false},
	"HOOK SHOT": {"clip":"hook", "ang":-2.30, "arc":0.32, "p":0.90, "lift":1.46, "h":[1.69,2.28], "x":[-1.1,0.35], "risk":2.24, "air":false},
	"LEG GLANCE": {"clip":"glance", "ang":-2.39, "arc":0.29, "p":0.33, "lift":0.20, "h":[0.16,1.18], "x":[-1.25,-0.13], "risk":0.60, "air":false},
	"WRISTY FLICK": {"clip":"flick", "ang":-0.94, "arc":0.25, "p":0.79, "lift":0.39, "h":[0.25,1.16], "x":[-0.91,0.19], "risk":0.95, "air":false},
	"SWEEP": {"clip":"sweep", "ang":-1.58, "arc":0.24, "p":0.73, "lift":0.34, "h":[0.12,1.12], "x":[-0.73,0.41], "risk":1.22, "air":false},
	"REVERSE SWEEP": {"clip":"reverse_sweep", "ang":2.28, "arc":0.31, "p":0.67, "lift":0.36, "h":[0.12,1.03], "x":[-0.32,0.86], "risk":1.62, "air":false},
	"PADDLE SWEEP": {"clip":"paddle_sweep", "ang":-2.78, "arc":0.22, "p":0.29, "lift":0.15, "h":[0.11,0.92], "x":[-1.21,-0.10], "risk":0.78, "air":false},
	"LOFTED STRAIGHT DRIVE": {"clip":"loft", "ang":0.0, "arc":0.37, "p":1.12, "lift":1.4, "h":[0.18,1.14], "x":[-0.55,0.94], "risk":1.38, "air":true},
	"SLOG SWEEP": {"clip":"slog", "ang":-1.12, "arc":0.29, "p":1.17, "lift":1.6, "h":[0.13,1.23], "x":[-0.83,0.46], "risk":1.85, "air":true},
	"RAMP SHOT": {"clip":"ramp", "ang":-3.03, "arc":0.30, "p":0.80, "lift":1.5, "h":[0.10,1.02], "x":[-0.53,0.78], "risk":2.02, "air":true},
}

func choose_shot(aim: float, loft: bool, tapped: bool, d: Dictionary, h: float, line_x := INF, block := false, point_up := false) -> String:
	var a := wrapf(aim, -PI, PI)
	var ln := String(d.get("length", "good"))
	var x := float(d.get("x_t", 0.0)) if is_inf(line_x) else line_x
	var spin := absf(float(d.get("turn", 0.0))) > 0.5
	var rise := ln in ["short", "bouncer"] or (ln == "good" and h > 1.14)
	var full := ln in ["full", "yorker"]
	var pads := x < -0.26
	var outside := x > 0.54
	if block:
		return "BACK-FOOT DEFENCE" if rise else "FORWARD DEFENCE"
	if loft and not rise:
		if absf(a) >= 2.68 and not spin and ln == "full" and x >= -0.20 and x <= 0.72 and h <= 1.02:
			return "RAMP SHOT"
		if spin and ln in ["full", "good"] and a <= -0.74 and a >= -1.58 and x >= -0.74 and x <= 0.43 and h <= 1.17:
			return "SLOG SWEEP"
		if ln == "full" and absf(x) <= 0.44 and h <= 1.14 and absf(a) <= 0.68:
			return "LOFTED STRAIGHT DRIVE"
	if tapped and absf(a) < 0.23:
		if rise:
			return "BACK-FOOT DEFENCE"
		if full and ln != "yorker":
			if outside:
				return "COVER DRIVE"
			return "ON DRIVE" if pads else "STRAIGHT DRIVE"
		return "FORWARD DEFENCE"
	if spin and ln == "full" and h < 1.12:
		# A deliberate aim behind point always works. When point is up, a less
		# extreme aim can opt for the gap behind that fielder rather than a drive.
		if a >= (1.48 if point_up else 1.98) and x >= -0.34 and x <= 0.92 and h <= 1.03:
			return "REVERSE SWEEP"
		if a <= -2.24 and pads and h <= 0.92:
			return "PADDLE SWEEP"
		if a <= -1.22 and a >= -2.08 and absf(x) <= 0.55:
			return "SWEEP"
	if rise:
		if a > 0.36 and outside:
			if a > 2.12 and x > 0.76 and ln != "bouncer" and h <= 1.72:
				return "LATE CUT"
			if a >= 1.25 or (x > 1.01 and a > 0.94):
				return "SQUARE CUT"
			return "BACK-FOOT PUNCH"
		if a <= -1.06 and x >= -1.1 and x <= 0.40:
			if h >= 1.69 and h <= 2.42 and (a <= -1.74 or loft):
				return "HOOK SHOT"
			if h >= 0.99 and h < 1.69 and a >= -1.89:
				return "PULL SHOT"
		return "BACK-FOOT DEFENCE"
	if a < -1.80 and pads and h <= 1.18:
		return "LEG GLANCE"
	if ln in ["good", "full"] and a <= -0.68 and a >= -1.40 and x >= -0.91 and x <= 0.19 and h <= 1.16:
		return "WRISTY FLICK"
	if a <= -0.24 and x <= 0.31:
		return "ON DRIVE"
	if a >= 1.08 and x >= 0.90 and (full or h < 0.72):
		return "SQUARE DRIVE"
	if a > 0.52 and x >= 0.58:
		return "COVER DRIVE"
	if a >= 0.24 and x >= 0.21:
		return "OFF DRIVE"
	if full or absf(a) < 0.60:
		return "STRAIGHT DRIVE"
	return "FORWARD DEFENCE"

func shot_heading(spec: Dictionary, aim: float, err: float, timing: float) -> float:
	var ang := float(spec.ang)
	var spread := float(spec.arc)
	var aim_offset := clampf(wrapf(aim - ang, -PI, PI), -spread * 0.60, spread * 0.60)
	# Early is in front of square on either side, late is finer on that same side.
	var side := signf(ang) if absf(ang) > 0.01 else (1.0 if aim >= 0.0 else -1.0)
	var error_offset := side * clampf(err * 2.1 * (1.0 - 0.25 * timing), -spread * 0.78, spread * 0.78)
	return wrapf(ang + clampf(aim_offset + error_offset, -spread, spread), -PI, PI)

func _fit(v: float, lo: float, hi: float, soft: float) -> float:
	if v >= lo and v <= hi:
		return 1.0
	var dist = lo - v if v < lo else v - hi
	return clamp(1.0 - dist / soft, 0.0, 1.0)

# ---------- shot outcome ----------
# ctx: err (s, + late), aim (rad), loft, tapped, ball_pos, ball_vel, d (delivery), window (diff scale),
#      bounced (bool)
# returns {kind, name, type: "miss"|"edge"|"hit", vel, q_timing, quality, fit, label, edge_side}
func resolve_shot(ctx: Dictionary) -> Dictionary:
	var d: Dictionary = ctx.d
	var err: float = ctx.err
	var h: float = ctx.ball_pos.y
	var handed := float(ctx.get("hand", 1.0))
	var bx: float = ctx.ball_pos.x * handed
	var name := String(ctx.get("shot", ""))
	if not SHOTS.has(name):
		name = choose_shot(ctx.aim, ctx.loft, ctx.tapped, d, h, bx)
	var spec: Dictionary = SHOTS[name]
	var defence := name in ["FORWARD DEFENCE", "BACK-FOOT DEFENCE"]
	# timing: smooth bell, scaled by the level window; perfect inside ~0.08 s
	var sigma = 0.11 * ctx.window
	var qt = exp(-pow(err / sigma, 2.0) * 0.8)
	# how well does this shot suit this ball (height, line, loft against yorkers etc.)
	var f_h = _fit(h, spec.h[0], spec.h[1], 0.7)
	var f_x = _fit(bx - 0.0, spec.x[0], spec.x[1], 0.9)
	var fit = f_h * f_x
	if spec.air and d.length == "yorker" and name != "RAMP SHOT":
		fit *= 0.45
	if name in ["SWEEP", "PADDLE SWEEP", "REVERSE SWEEP", "SLOG SWEEP"] and abs(d.turn) < 0.5:
		fit *= 0.6   # sweeping a quick bowler is a gamble
	if name == "HOOK SHOT":
		fit *= lerpf(1.0, 0.84, clampf((float(d.kmh) - 109.0) / 34.0, 0.0, 1.0))
	# bat reach: wide balls and balls over the head are hard to reach
	var reach_x = abs(bx - BAT_X)
	var reach = 1.0 - clamp((reach_x - 0.85) / 0.9, 0.0, 1.0)
	if h > 2.0:
		reach *= 0.6
	var Q = qt * (0.35 + 0.65 * fit) * (0.3 + 0.7 * reach)
	# swing/seam/turn make the ball harder to meet cleanly
	var move_pen = clamp(d.moves * 0.07, 0.0, 0.25)
	Q = clamp(Q - move_pen * (1.0 - qt * 0.5), 0.0, 1.0)
	var r1 = rng.randf()
	var res = {"kind": name, "name": name, "q_timing": qt, "quality": Q, "fit": fit, "type": "hit", "edge_side": 0}
	# play and miss
	var p_miss = clamp((0.28 - Q) * 2.4, 0.0, 0.85)
	if abs(err) > 0.3:
		p_miss = max(p_miss, 0.8)
	if defence:
		p_miss *= 0.40
	if r1 < p_miss:
		res.type = "miss"
		res.label = "PLAY AND MISS"
		return res
	# edge: late = outside edge (slips/keeper), early = inside edge (leg side / onto the pads)
	var air_risk := 1.0
	if name == "HOOK SHOT":
		air_risk += 0.90 * clampf((float(d.kmh) - 105.0) / 42.0, 0.0, 1.0)
	elif name == "RAMP SHOT":
		air_risk += 0.35 * clampf((float(d.kmh) - 115.0) / 35.0, 0.0, 1.0)
	var p_edge = clamp((0.65 - Q) * 0.75 * spec.risk * air_risk * float(ctx.get("edge_mult",1.0)), 0.0, 0.65)
	if d.moves > 0.5:
		p_edge *= 1.25
	var blade: Dictionary = ctx.get("blade", {})
	var across := float(blade.get("across", 0.0))
	var along := float(blade.get("along", 0.0))
	var grazed := absf(across) > 1.32 or absf(along) > 1.13
	if grazed or rng.randf() < p_edge:
		var edge := "outside" if err >= 0.0 else "inside"
		if name in ["HOOK SHOT", "RAMP SHOT"] and not grazed and rng.randf() < 0.72:
			edge = "top"
		elif along < -1.13 or (h < 0.76 and absf(err) > 0.08 and rng.randf() < 0.40):
			edge = "bottom"
		elif along > 1.13 and name in ["HOOK SHOT", "RAMP SHOT", "SLOG SWEEP"]:
			edge = "top"
		return edge_result(edge, name, handed, ctx.ball_pos, ctx.ball_vel, res)
	# clean contact: direction by aim and timing, power by timing, fit and ball pace
	var ang := shot_heading(spec, ctx.aim, err, qt)
	var pace_bonus = 0.12 * clamp(ctx.ball_vel.z, 0.0, 14.0)
	var speed = spec.p * (5.0 + 17.0 * Q * Q + pace_bonus) + 2.0
	if name in ["LEG GLANCE", "PADDLE SWEEP"]:
		speed = minf(speed, 10.2 if name == "LEG GLANCE" else 8.8)
	if spec.air:
		# Give up some horizontal exit pace for elevation.
		speed *= 0.82 if name == "LOFTED STRAIGHT DRIVE" else 0.89
	elif name == "BACK-FOOT PUNCH":
		speed = minf(speed, 17.0)
	if defence:
		speed = (1.15 if name == "FORWARD DEFENCE" else 2.55) + 1.6 * (1.0 - Q)
	var vel = Vector3(handed * sin(ang) * speed, 0.0, -cos(ang) * speed)
	if spec.air:
		# a lofted shot needs timing: under-hit = skier, clean = carry
		var lift_q = Q * (0.5 + 0.5 * f_h)
		vel.y = 2.4 + (10.0 if name == "LOFTED STRAIGHT DRIVE" else 8.7) * lift_q + float(spec.lift) - 2.4 * minf(absf(err) / 0.2, 1.0)
		if name == "RAMP SHOT" and lift_q >= 0.64:
			vel *= Vector3(1.08, 1.0, 1.08)
			vel.z += 0.18 * float(ctx.ball_vel.z)
		if lift_q < 0.5:
			vel.y = rng.randf_range(7.8, 10.2)
			vel = vel * Vector3(0.43, 1.0, 0.43)
			res.label = "MISTIMED LOFT"
	else:
		# along the ground when well timed, pops up when not
		vel.y = 0.5 + spec.lift * (1.0 + 3.8 * (1.0 - Q)) * rng.randf_range(0.6, 1.2)
		if defence:
			vel.y = float(spec.lift)
		elif name in ["LEG GLANCE", "PADDLE SWEEP"]:
			vel.y = lerpf(0.55, 0.15, Q)
		elif absf(err) > 0.025:
			vel.y += minf(absf(err), 0.25) * 2.1
	res.vel = vel
	if not res.has("label"):
		res.label = ""
	return res

# Keep edge families separate so their flight can produce the corresponding
# catch, bowled, ground stop, or deflection in the live simulation.
func edge_result(kind: String, shot: String, hand: float, pos: Vector3, incoming: Vector3, result: Dictionary) -> Dictionary:
	result.type = "edge"
	result.edge_kind = kind
	result.label = kind.to_upper() + " EDGE"
	var pace := clampf(incoming.length(), 6.0, 18.0)
	match kind:
		"outside":
			var a := rng.randf_range(0.46, 0.94) if float(SHOTS[shot].ang) >= 0.0 else rng.randf_range(0.16, 0.54)
			result.vel = Vector3(hand * sin(a) * pace * 0.78, rng.randf_range(0.75, 2.8), cos(a) * pace * 0.78)
		"inside":
			var route := rng.randf()
			if route < 0.36:
				# Chopped back toward the actual wicket, not a forced dismissal.
				var t := maxf(0.05, (Z_STUMPS - pos.z) / maxf(4.0, pace * 0.62))
				result.vel = Vector3(-pos.x / t, -0.55, pace * 0.62)
			elif route < 0.67:
				var t := maxf(0.035, (7.1 - pos.z) / maxf(2.5, pace * 0.37))
				result.vel = Vector3((hand * 0.50 - pos.x) / t, -1.2, pace * 0.37)
			else:
				result.vel = Vector3(-hand * pace * 0.59, 0.25, pace * 0.14)
		"top":
			result.vel = Vector3(hand * rng.randf_range(-1.0, 2.6), rng.randf_range(7.1, 10.5), pace * 0.31)
		"bottom":
			result.vel = Vector3(hand * rng.randf_range(-0.65, 1.2), -rng.randf_range(2.6, 4.4), pace * 0.22)
	result.edge_side = 1 if kind == "outside" else (-1 if kind == "inside" else 0)
	return result

# ---------- AI batter against the user's bowling ----------
# returns {outcome, runs} using the same strings as bowling.gd ("dot","run","four","six","bowled","caught","wide")
func ai_batter(d: Dictionary, skill: float, over_i: int) -> Dictionary:
	if is_wide_line(d.x_t):
		return {"outcome": "wide", "runs": 1}
	var line_c = 1.0 - clamp(abs(d.x_t - 0.15) / 0.9, 0.0, 1.0)         # close to off stump
	var len_c = {"yorker": 0.85, "good": 1.0, "full": 0.55, "short": 0.5, "bouncer": 0.55}.get(d.length, 0.6)
	var pace_c = clamp((d.kmh - 90.0) / 60.0, 0.0, 1.0) if abs(d.turn) < 0.5 else 0.5
	var move_c = clamp(d.moves / 2.2, 0.0, 1.0)
	var threat = clamp(0.3 * line_c + 0.3 * len_c + 0.2 * pace_c + 0.2 * move_c, 0.0, 1.0)
	var bat = clamp(skill, 0.3, 1.2)
	var stump_p = 0.0
	if abs(d.x_t) < 0.4 and d.length in ["yorker", "full", "good"]:
		stump_p = 0.06 + 0.3 * threat * (1.3 - bat) + (0.12 if d.length == "yorker" else 0.0)
	if rng.randf() < stump_p:
		return {"outcome": "bowled", "runs": 0}
	# shot suits the ball: attack loose balls, defend good ones
	var loose = 1.0 - threat
	var wk = 0.03 + 0.14 * threat * (1.35 - bat) + (0.05 if d.length == "bouncer" else 0.0) + 0.04 * move_c
	var four = (0.04 + 0.30 * loose * bat) * (1.4 if d.length in ["full", "short"] and abs(d.x_t) > 0.4 else 1.0)
	var six = (0.01 + 0.16 * pow(loose, 1.4) * bat) * (1.8 if d.length in ["short", "bouncer"] and abs(d.turn) < 0.5 else 1.0)
	var one = 0.24
	var two = 0.08
	var dot = 0.10 + 0.46 * threat
	var tot = dot + one + two + four + six + wk
	var r = rng.randf() * tot
	if r < dot: return {"outcome": "dot", "runs": 0}
	r -= dot
	if r < one: return {"outcome": "run", "runs": 1}
	r -= one
	if r < two: return {"outcome": "run", "runs": 2}
	r -= two
	if r < four: return {"outcome": "four", "runs": 4}
	r -= four
	if r < six: return {"outcome": "six", "runs": 6}
	return {"outcome": "caught", "runs": 0}

static func quick_length(v: Vector2) -> float:
	var hi := maxf(absf(v.x),absf(v.y))
	var lo := minf(absf(v.x),absf(v.y))
	return hi*.9604 + lo*.3978

static func field_distance_for_time(seconds: float, effort: float) -> float:
	var remain := (seconds-.12)*maxf(.1,effort)
	if remain < 0.0: return 0.0
	var walk := 1.4/1.75
	var run := 4.6/3.85
	if remain <= walk: return .62+remain*1.75
	if remain <= walk+run: return 2.02+(remain-walk)*3.85
	return 6.62+(remain-walk-run)*5.5

static func field_reach_seconds(distance: float, effort: float) -> float:
	var reach := maxf(0.0, distance - 0.62)
	return 0.12 + (minf(reach, 1.4) / 1.75 + minf(maxf(reach - 1.4, 0.0), 4.6) / 3.85 + maxf(reach - 6.0, 0.0) / 5.5) / maxf(0.1, effort)

# Applies independently of the selected house catch rule. A no-ball beats a wide.
static func delivery_penalty(wide: bool, no_ball: bool, struck: bool) -> Dictionary:
	var called_wide := wide and not struck and not no_ball
	return {"wide": called_wide, "no_ball": no_ball, "legal": not (called_wide or no_ball), "runs": int(called_wide or no_ball)}
