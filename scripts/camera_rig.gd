extends Node
# CAMERA SECTION (camera-follow): batting view at delivery, smooth ball-follow after a hit,
# zoom out for long hits and run-chasing, short slow-mo punch-in on FOUR and SIX, pickup hold,
# glide back to the batting view for the next ball. The bowling view (bowling.gd) owns its own camera.
var m
var pos := Vector3.ZERO
var look := Vector3.ZERO
var fov = 64.0
var hold_t = 0.0
var hold_target := Vector3.ZERO
var punch = 0.0
var was_bowling = false
var slow_token = 0
var follow_on = true
var skippable := false  # #189: a tap cuts the current beauty shot short
var track_batters := false  # #187: close_up follows the live midpoint of the batters
var reduce_motion := false  # #195: no cinematic cuts, no shake, no slow-mo

# framing limits that keep the whole roof in view
const POS_MIN = Vector3(-7.0, 4.64, 16.6)
const POS_MAX = Vector3(7.0, 8.6, 23.0)
const LOOK_LIM = 14.0
const FOV_MAX_EXTRA = 12.0

func setup(main_node):
	m = main_node
	pos = m.cam_base
	look = m.BAT_LOOK
	fov = m.BAT_FOV

var cine_t := 0.0
var cine_pos := Vector3.ZERO
var cine_look := Vector3.ZERO
var big_track := 0.0
var entry_track := false

# closer low side cut on a diving catch, with a short slow-mo beat
func catch_cut(fpos: Vector3, fwd: Vector3):
	if reduce_motion:
		return
	cine_t = 1.7
	var side = Vector3(-fwd.z, 0, fwd.x)
	if side.z < 0.0:
		side = -side  # camera on the batting-camera side, so nobody blocks the dive
	cine_pos = fpos + side * 4.2 + Vector3(0, 1.0, 0) + fwd * 2.4
	cine_look = fpos + Vector3(0, 0.55, 0) + fwd * 0.3
	if m.fast:
		return
	slow_token += 1
	var tok = slow_token
	Engine.time_scale = 0.3
	await get_tree().create_timer(0.9, true, false, true).timeout
	if tok == slow_token:
		Engine.time_scale = 1.0

# lofted shots (#55): a quick wide cut so the flight reads against the skyline
func loft_cut():
	if reduce_motion:
		return
	cine_t = 1.1
	cine_pos = m.cam_base + Vector3(-10.0, 4.5, 6.0)
	cine_look = Vector3(0, 3.0, -2.0)

func track_big_hit():
	if not reduce_motion: big_track = .94

func batter_entry():
	if reduce_motion: return
	cine_t = 1.14
	entry_track = true
	skippable = true

func result_beat(won: bool):
	if reduce_motion: return
	cine_t = 1.7 if won else 1.28
	cine_pos = Vector3(5.2,4.9,8.5) if won else Vector3(-4.0,3.35,13.8)
	cine_look = Vector3(0,1.1,1.0) if won else Vector3(3.0,.9,7.0)

func over_handoff():
	if reduce_motion: return
	cine_t = .48
	cine_pos = m.cam_base + Vector3(-2.2,1.4,.9)
	cine_look = Vector3(0.0,1.0,-8.0)
	skippable = true

# six (#44): a short slow-mo beat so the flight off the roof reads
func big_hit_beat():
	if reduce_motion:
		return
	if m.fast:
		return
	slow_token += 1
	var tok = slow_token
	Engine.time_scale = 0.35
	await get_tree().create_timer(0.7, true, false, true).timeout
	if tok == slow_token:
		Engine.time_scale = 1.0

# bowled / run out: close cut on the broken stumps with a short slow-mo
func stump_cut(base: Vector3, away: Vector3):
	if reduce_motion:
		return
	cine_t = 1.08
	cine_pos = base + Vector3(3.2, 1.3, 0.7 * (1.0 if away.z > 0.0 else -1.0))
	cine_look = base + Vector3(0, 0.5, 0.5 * away.z)
	if m.fast:
		return
	slow_token += 1
	var tok = slow_token
	Engine.time_scale = 0.43
	await get_tree().create_timer(0.54, true, false, true).timeout
	if tok == slow_token:
		Engine.time_scale = 1.0

func close_call(base: Vector3, direction: Vector3):
	if reduce_motion:
		return
	cine_t = 1.0
	cine_pos = base + Vector3(3.7, 1.15, 1.15 * signf(direction.z))
	cine_look = base + Vector3(0, 0.47, -0.46 * signf(base.z))
	if m.fast:
		return
	slow_token += 1
	var tok = slow_token
	Engine.time_scale = 0.44
	await get_tree().create_timer(0.52, true, false, true).timeout
	if tok == slow_token:
		Engine.time_scale = 1.0

var contact_kick := Vector3.ZERO

func contact_nudge(hand: float):
	if not reduce_motion:
		contact_kick = Vector3(-0.09 * hand, 0.045, 0.14)

func _damp(rate: float, dt: float) -> float:
	return 1.0 - exp(-rate * dt)

# returns false while another system (bowling view) owns the camera
func update(dt: float, shake: Vector3) -> bool:
	if reduce_motion:
		cine_t = 0.0
		shake = Vector3.ZERO
		contact_kick = Vector3.ZERO
	else:
		shake += contact_kick
		contact_kick = contact_kick.move_toward(Vector3.ZERO, 1.6 * dt)
	if cine_t <= 0.0:
		skippable = false
		track_batters = false
		entry_track = false
	if m.state == m.BOWLING:
		was_bowling = true
		return false
	if was_bowling:
		was_bowling = false
		pos = m.cam_base
		look = m.BAT_LOOK
		fov = m.BAT_FOV
	if cine_t > 0.0:
		if entry_track and m.batter != null:
			var p: Vector3 = m.batter.position
			cine_pos = Vector3(clampf(p.x-3.0,-5.0,8.0),2.1,13.7)
			cine_look = p + Vector3(-.48,.94,0)
		cine_t -= dt / maxf(Engine.time_scale, 0.1)
		if track_batters and m.batter != null and m.nonstriker != null:
			var lm = (m.batter.position + m.nonstriker.position) * 0.5
			cine_pos = lm + Vector3(2.8, 1.6, 2.2)
			cine_look = lm + Vector3(0, 1.0, 0)

		pos = pos.lerp(cine_pos, _damp(6.0, dt))
		look = look.lerp(cine_look, _damp(8.0, dt))
		fov = lerp(fov, 46.0, _damp(5.0, dt))
		m.cam.position = pos + shake
		m.cam.fov = fov
		m.cam.look_at(look, Vector3.UP)
		return true
	if not follow_on:
		return false
	var following = m.state == m.HITBALL or (m.state == m.BETWEEN and hold_t > 0.0)
	var tpos: Vector3 = m.cam_base
	var tlook: Vector3 = m.BAT_LOOK
	var tfov = m.BAT_FOV
	var rate_p = 2.0
	var rate_l = 2.2
	# #253: slow broadcast push-in while the bowler runs in, released at the delivery
	if (m.state == m.BOWL_RUNUP or m.state == m.BOWL_ARM) and not reduce_motion:
		var in_dir253: Vector3 = (m.BAT_LOOK - m.cam_base).normalized()
		tpos = m.cam_base + in_dir253 * 2.4 + Vector3(-3.1, -0.3, 0)
		# Hold a side-on sightline through the crease during the taps. The keeper
		# otherwise overlaps the striker and hides the bat blade at ground level.
		tlook.x -= 0.7
		tfov = m.BAT_FOV - 6.0
		rate_p = 1.6
	if following and not reduce_motion:
		var bp: Vector3 = m.ball_pos if m.state == m.HITBALL else hold_target
		hold_target = bp
		var lead = m.ball_vel * 0.12 if m.state == m.HITBALL else Vector3.ZERO
		var dist = Vector2(bp.x, bp.z - m.Z_CONTACT).length()
		tlook = Vector3(clamp(bp.x + lead.x, -LOOK_LIM, LOOK_LIM), clamp(bp.y * 0.4 + 0.7, 0.8, 2.6), clamp(bp.z + lead.z, -LOOK_LIM, 10.0))
		tpos = m.cam_base + Vector3(bp.x * 0.22, dist * 0.12, dist * 0.10)
		tpos = tpos.clamp(POS_MIN, POS_MAX)
		tfov = m.BAT_FOV + clamp(dist * 0.5, 0.0, FOV_MAX_EXTRA)
		rate_p = 2.6
		rate_l = 4.5
		if big_track > 0.0 and m.state == m.HITBALL:
			big_track = maxf(0.0,big_track-dt)
			tlook.y = clampf(.76*bp.y+1.05,1.3,5.3)
			tpos.y = minf(POS_MAX.y,tpos.y+1.1)
			tfov = minf(m.BAT_FOV+FOV_MAX_EXTRA,tfov+3.5)
			rate_l = 7.0
	if m.state == m.BETWEEN and hold_t > 0.0:
		hold_t -= dt
	pos = pos.lerp(tpos, _damp(rate_p, dt))
	look = look.lerp(tlook, _damp(rate_l, dt))
	fov = lerp(fov, tfov, _damp(2.4, dt))
	punch = lerp(punch, 0.0, _damp(3.0, dt))
	m.cam.position = pos + shake
	m.cam.fov = fov - punch
	m.cam.look_at(look, Vector3.UP)
	return true

# #187: tight cut on the batters meeting mid-pitch after a milestone
func close_up(p: Vector3, dur := 2.6):
	if reduce_motion:
		return
	cine_t = dur
	track_batters = true
	cine_pos = p + Vector3(2.8, 1.6, 2.2)
	cine_look = p + Vector3(0, 1.0, 0)

# #188: pre-match establishing shot across the rooftop skyline
func establish():
	if reduce_motion:
		return
	cine_t = 2.0
	cine_pos = m.cam_base + Vector3(-14.0, 6.0, 6.0)
	cine_look = Vector3(4.0, 7.0, -40.0)

# #189: a beat on the skyline between overs, skippable with a tap
func skyline_cut():
	if reduce_motion:
		return
	cine_t = 1.1
	skippable = true
	cine_pos = m.cam_base + Vector3(6.0, 5.0, 3.0)
	cine_look = Vector3(-6.0, 9.0, -50.0)

# FOUR / SIX: slow-mo beat, FOV punch, longer hold on the ball before gliding back
func highlight(kind: String):
	if reduce_motion:
		return
	hold_t = 0.7 if kind == "six" else 0.5
	punch = 9.0 if kind == "six" else 5.0
	if m.fast:
		return
	slow_token += 1
	var tok = slow_token
	Engine.time_scale = 0.4
	await get_tree().create_timer(0.55 if kind == "six" else 0.4, true, false, true).timeout
	if tok == slow_token:
		Engine.time_scale = 1.0

# ball fielded: brief hold so the pickup is visible
func pickup():
	hold_t = max(hold_t, 0.35)

func reset():
	cine_t = 0.0
	big_track = 0.0
	entry_track = false
	slow_token += 1
	Engine.time_scale = 1.0
	hold_t = 0.0
