extends Node
# CAMERA SECTION (camera-follow): batting view at delivery, smooth ball-follow after a hit,
# zoom out for long hits and run-chasing, short slow-mo punch-in on FOUR and SIX, pickup hold,
# glide back to the wide view for the next ball. Bowling uses the same post-hit tracking.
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
	# Main advances the ball after calling update(); track the final position for this frame.
	process_priority = 20
	_make_shot_visuals()
	_clear_shot_graphics()

var cine_t := 0.0
var cine_pos := Vector3.ZERO
var cine_look := Vector3.ZERO
var big_track := 0.0
var entry_track := false

# closer low side cut on a diving catch, with a short slow-mo beat
func catch_cut(fpos: Vector3, fwd: Vector3):
	if reduce_motion or uses_broadcast():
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
	if reduce_motion or uses_broadcast():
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
	if reduce_motion or uses_broadcast():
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
	if reduce_motion or uses_broadcast():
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

# Presentation only. The incoming push uses the delivery clock, not camera
# displacement, so neither physics nor the input time/coordinates are changed.
const WIDE_POS := Vector3(-6.5, 6.7, 19.4)
const WIDE_LOOK := Vector3(-0.4, 1.15, -0.6)
const WIDE_FOV := 59.0
const CREASE_POS := Vector3(-5.10, 3.45, 10.2)
const CREASE_LOOK := Vector3(-0.1, 0.57, 3.75)
const CREASE_FOV := 43.0
const CREASE_HOLD := 0.46
const BOWL_WIDE_POS := Vector3(7.8, 6.5, -20.4)
const BOWL_WIDE_LOOK := Vector3(0.0, 1.15, -3.0)
const BOWL_WIDE_FOV := 62.0
const BOWL_CLOSE_POS := Vector3(4.9, 3.15, -2.6)
const BOWL_CLOSE_LOOK := Vector3(0.1, 0.88, 6.8)
const BOWL_CLOSE_FOV := 39.0
var bowling_release_z := 0.0
var bowling_saw_hit := false
var bowling_phase := ""

var batting_view := false
var release_seen := false
var delivery_locked := false
var approach_start_pos := Vector3.ZERO
var approach_start_look := Vector3.ZERO
var approach_start_fov := WIDE_FOV
var had_hit := false
var terminal_t := 0.0
var old_state := -1
var wickets_at_release := 0
var ball_overlay: BallSightline
var track_layer: CanvasLayer
var shot_view: ShotGraphic
var shot_shadow: MeshInstance3D
var roof_hold: MeshInstance3D
var seen_shot := false
var shot_age := 0.0
var shot_entry := Vector3.ZERO
var boundary_kind := ""
var boundary_point := Vector3.ZERO
var hold_started := false
var shot_history: Array[Vector3] = []
var history_age := 0.0

class ShotGraphic extends Control:
	var center := Vector2.ZERO
	var trace := PackedVector2Array()
	var radius := 7.5
	func _draw():
		for i in range(1, trace.size()):
			var strength := float(i) / float(trace.size() - 1)
			var thick := lerpf(1.5, 5.0, strength)
			draw_line(trace[i-1], trace[i], Color(0.20, 0.10, 0.07, 0.58 * strength), thick + 2.0, true)
			draw_line(trace[i-1], trace[i], Color(1.0, 0.85, 0.49, 0.87 * strength), thick, true)
		draw_circle(center, radius + 3.0, Color(1.0, 0.78, 0.36, 0.23), true, -1.0, true)
		draw_circle(center, radius + 1.4, Color(0.19, 0.08, 0.04, 0.97), true, -1.0, true)
		draw_circle(center, radius, Color(1.0, 0.51, 0.25), true, -1.0, true)
		draw_arc(center, radius - 0.8, 0.0, TAU, 20, Color(1.0, 0.95, 0.66), 1.9, true)
		draw_arc(center + Vector2(-1.6, -0.6), radius * 0.58, -1.18, 1.05, 8, Color(1.0, 0.89, 0.75), 1.15, true)
		draw_circle(center + Vector2(-2.8, -2.7), 1.35, Color(1.0, 0.99, 0.91), true, -1.0, true)

class BallSightline extends Control:
	var center := Vector2.ZERO
	var tint := Color(0.85, 0.24, 0.14)
	func _draw():
		draw_circle(center, 4.3, Color(0.10, 0.06, 0.05, 0.90), true, -1.0, true)
		draw_circle(center, 3.2, tint, true, -1.0, true)
		draw_arc(center, 3.5, 0.0, TAU, 16, Color(1.0, 0.95, 0.75, 0.95), 1.0, true)

func uses_broadcast() -> bool:
	return m != null and m.bowl != null and not m.bowl.active and m.state in [m.BOWL_RUNUP, m.BOWL_ARM, m.FLIGHT, m.HITBALL, m.BETWEEN]

func _on_batting_side(value: Vector3) -> Vector3:
	return Vector3(-value.x, value.y, value.z) if m.lefty else value

func _runup_push(st: int):
	var runup_length: float = maxf(0.1, float(m.bstyle.get("dur", 1.0)))
	var t := smoothstep(0.0, runup_length * 0.87, float(m.runup_t)) if st == m.BOWL_RUNUP else 1.0
	pos = approach_start_pos.lerp(_on_batting_side(CREASE_POS), t)
	look = approach_start_look.lerp(_on_batting_side(CREASE_LOOK), t)
	fov = lerpf(approach_start_fov, CREASE_FOV, t)

func _incoming_target(dt: float):
	if not release_seen:
		release_seen = true
		wickets_at_release = m.wickets
		delivery_locked = true
	if m.ball_pos.z > m.Z_STUMPS + 0.35 and m.keeper_exchange.get("phase", "") == "bye_chase":
		# The hitting window has passed; keep a missed ball and the moving keeper visible.
		var bye: Vector3 = m.ball_pos
		pos = pos.lerp(Vector3(-7.6 + clampf(bye.x * 0.20, -5.0, 5.0), 6.9, clampf(bye.z + 6.0, 15.0, 24.0)), _damp(4.5, dt))
		look = look.lerp(Vector3(bye.x * 0.52, 1.0, clampf(bye.z - 2.0, 6.0, 17.0)), _damp(5.5, dt))
		fov = lerpf(fov, 63.0, _damp(3.5, dt))
func _follow_target(dt: float, bp: Vector3, bowling := false):
	if not seen_shot:
		# Start from the exact incoming camera heading; no first-frame cut.
		shot_entry = (look - pos).normalized() - (bp - pos).normalized()
		seen_shot = true
	else:
		shot_age += dt
	var blend := smoothstep(0.0, 0.42, shot_age)
	var destination := Vector3(clampf(bp.x * 0.66 - 7.2, -17.0, 14.0), clampf(8.7 + bp.y * 0.52, 8.7, 15.0), clampf(bp.z * 0.70 + 14.5, -8.0, 21.0))
	if bowling:
		# Widen from the bowling end without cutting through the pitch to the batting camera.
		destination = Vector3(clampf(bp.x * 0.65 + 8.0, -10.0, 17.0), clampf(8.2 + bp.y * 0.55, 8.2, 15.0), clampf(bp.z * 0.65 - 12.0, -21.0, 8.0))
	pos = pos.lerp(destination, _damp(3.8, dt) * blend)
	var axis := (bp - pos).normalized()
	# Direct aim keeps the ball near center instead of chasing a lagging crop.
	# The small high-in-frame bias leaves room for the foot of the shot.
	var up := axis.cross(Vector3.UP).normalized().cross(axis).normalized()
	var aim := (axis + shot_entry * (1.0 - blend) - up * 0.075 * blend).normalized()
	look = pos + aim * 18.0
	fov = lerpf(fov, 59.0 + clampf(bp.y * 0.85, 0.0, 8.0), _damp(4.0, dt) * blend)

func _ground_mark(ring: bool) -> MeshInstance3D:
	var mark := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	mark.mesh = plane
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var gradient := Gradient.new()
	if ring:
		gradient.offsets = PackedFloat32Array([0.0, 0.55, 0.66, 0.78, 0.90, 1.0])
		gradient.colors = PackedColorArray([Color(0.11,0.06,0.03,0.12), Color(0.11,0.06,0.03,0.28), Color(1.0,0.83,0.43,0.98), Color(1.0,0.83,0.43,0.98), Color(0.12,0.07,0.04,0.32), Color(0.10,0.06,0.04,0.0)])
	else:
		gradient.offsets = PackedFloat32Array([0.0, 0.28, 0.75, 1.0])
		gradient.colors = PackedColorArray([Color(0.04,0.025,0.02,1.0), Color(0.04,0.025,0.02,0.89), Color(0.04,0.025,0.02,0.21), Color(0.04,0.025,0.02,0.0)])
	var texture := GradientTexture2D.new()
	texture.width = 32
	texture.height = 32
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.gradient = gradient
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = texture
	mark.material_override = mat
	mark.visible = false
	m.add_child(mark)
	return mark

func _make_shot_visuals():
	if is_instance_valid(shot_view): return
	track_layer = CanvasLayer.new()
	track_layer.layer = 1
	add_child(track_layer)
	shot_view = ShotGraphic.new()
	shot_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track_layer.add_child(shot_view)
	shot_shadow = _ground_mark(false)
	roof_hold = _ground_mark(true)
	roof_hold.scale = Vector3(1.17, 1.0, 1.17)

func _shot_graphics(bp: Vector3, dt: float):
	_make_shot_visuals()
	var point: Vector2 = m.cam.unproject_position(bp)
	if not m.cam.is_position_behind(bp):
		history_age += dt
		if shot_history.is_empty() or (history_age >= 0.024 and shot_history.back().distance_squared_to(bp) > 0.025):
			shot_history.append(bp)
			history_age = 0.0
			if shot_history.size() > 9: shot_history.pop_front()
		if history_age > 0.09 and shot_history.size() > 1:
			shot_history.pop_front()
		var trace := PackedVector2Array()
		if not reduce_motion:
			for prior in shot_history:
				if not m.cam.is_position_behind(prior): trace.append(m.cam.unproject_position(prior))
			if not trace.is_empty() and trace[trace.size()-1].distance_squared_to(point) > 0.20: trace.append(point)
		shot_view.trace = trace
		shot_view.center = point
		shot_view.radius = clampf(8.8 - m.cam.position.distance_to(bp) * 0.056, 6.2, 8.0)
		shot_view.show()
		shot_view.queue_redraw()
		_guard_callout(point)
	else:
		shot_view.hide()
	var height := clampf(bp.y / 11.0, 0.0, 1.0)
	var shade_size := lerpf(0.86, 1.45, height)
	shot_shadow.position = Vector3(bp.x, 0.034, bp.z)
	shot_shadow.scale = Vector3(shade_size, 1.0, shade_size)
	shot_shadow.material_override.albedo_color.a = lerpf(0.92, 0.66, height)
	shot_shadow.visible = maxf(absf(bp.x), absf(bp.z)) < m.ROOF_HALF - 0.15
	roof_hold.hide()

func _guard_callout(point: Vector2):
	if is_instance_valid(m.ui) and m.ui.has_method("protect_ball_view"):
		m.ui.protect_ball_view(point)

func _clear_shot_graphics():
	if is_instance_valid(shot_view):
		shot_view.hide()
		shot_shadow.hide()
		roof_hold.hide()

func _reset_shot():
	_clear_shot_graphics()
	seen_shot = false
	shot_age = 0.0
	hold_started = false
	boundary_kind = ""
	shot_history.clear()
	history_age = 0.0

func _mark_boundary(kind: String):
	boundary_kind = kind
	# Use the real scoring position. An airborne six ends at the roof line;
	# do not predict or invent an out-of-play landing point.
	var at: Vector3 = m.ball_pos
	var edge: float = m.ROOF_HALF - 0.48
	if maxf(absf(at.x), absf(at.z)) >= m.ROOF_HALF - 0.85:
		var edge_proj := at * (edge / maxf(absf(at.x), absf(at.z)))
		boundary_point = Vector3(edge_proj.x, 0.06, edge_proj.z)
	else:
		boundary_point = Vector3(at.x, 0.06, at.z)

func _apply_broadcast_view():
	m.cam.position = pos
	m.cam.fov = fov
	m.cam.look_at(look, Vector3.UP)

func reset_bowling_camera():
	pos = BOWL_WIDE_POS
	look = BOWL_WIDE_LOOK
	fov = BOWL_WIDE_FOV
	bowling_phase = ""
	bowling_saw_hit = false
	_reset_shot()
	_apply_broadcast_view()

func _bowling_camera(dt: float):
	var phase: String = m.bowl.phase
	var bp: Vector3 = m.bowl.pos
	if not reduce_motion:
		match phase:
			"dir", "power", "run", "arm":
				if phase == "run" and bowling_phase != "run":
					reset_bowling_camera()
				var a := _damp(5.5, dt)
				pos = pos.lerp(BOWL_WIDE_POS, a)
				look = look.lerp(BOWL_WIDE_LOOK, a)
				fov = lerpf(fov, BOWL_WIDE_FOV, a)
			"fly":
				if bowling_phase != "fly": bowling_release_z = bp.z
				# Read the existing world-space flight; never change its clock or trajectory.
				var zoom := smoothstep(bowling_release_z, m.Z_CONTACT - 0.6, bp.z)
				pos = BOWL_WIDE_POS.lerp(BOWL_CLOSE_POS, zoom)
				look = BOWL_WIDE_LOOK.lerp(BOWL_CLOSE_LOOK, zoom)
				fov = lerpf(BOWL_WIDE_FOV, BOWL_CLOSE_FOV, zoom)
			"hit":
				bowling_saw_hit = true
				_follow_target(dt, bp, true)
			"keeper", "catch_settle", "gap":
				# A short hold preserves a take/result, then go wide for the next delivery.
				if phase == "gap" and m.bowl.t > (0.22 if bowling_saw_hit else 0.10):
					var a := _damp(5.2, dt)
					pos = pos.lerp(BOWL_WIDE_POS, a)
					look = look.lerp(BOWL_WIDE_LOOK, a)
					fov = lerpf(fov, BOWL_WIDE_FOV, a)
	else:
		pos = BOWL_WIDE_POS
		look = BOWL_WIDE_LOOK
		fov = BOWL_WIDE_FOV
	bowling_phase = phase
	_apply_broadcast_view()

func _process(delta: float):
	if m == null or m.state == m.PAUSED: return
	if m.state == m.BOWLING and m.bowl.active:
		_clear_shot_graphics()
		_bowling_camera(minf(delta, 0.07))
		return
	if not uses_broadcast() or (is_instance_valid(m.rp) and m.rp.playing):
		_clear_shot_graphics()
		return
	var step := minf(delta, 0.07)
	if m.state == m.HITBALL and m.ball_live and m.ball.visible:
		had_hit = true
		var bp: Vector3 = m.ball_pos
		if not reduce_motion:
			_follow_target(step, bp)
			_apply_broadcast_view()
		_update_sightline(true)
		if is_instance_valid(ball_overlay): ball_overlay.hide()
		_shot_graphics(bp, step)
	elif m.state == m.BETWEEN and not boundary_kind.is_empty():
		if not hold_started:
			terminal_t = 0.76
			hold_started = true
		if terminal_t > 0.0:
			if not reduce_motion:
				var target := boundary_point + Vector3.UP * 0.68
				look = look.lerp(target, _damp(4.7, step))
				_apply_broadcast_view()
			_make_shot_visuals()
			shot_view.hide()
			shot_shadow.hide()
			roof_hold.position = boundary_point
			roof_hold.material_override.albedo_color.a = clampf(terminal_t * 9.0, 0.0, 0.92)
			roof_hold.show()
			_guard_callout(m.cam.unproject_position(boundary_point))
		else:
			_clear_shot_graphics()
	else:
		_clear_shot_graphics()
		if m.state == m.FLIGHT and m.ball_live and not m.cam.is_position_behind(m.ball_pos):
			_guard_callout(m.cam.unproject_position(m.ball_pos))

func _keeper_blocks_batter(camera: Vector3) -> bool:
	# Camera only: don't push the keeper out of the physics catch zone or fade him.
	var keeper: Node3D = m.keeper
	if not is_instance_valid(keeper) or not keeper.is_visible_in_tree(): return false
	var view: Node3D = keeper.get_meta("mixamo", keeper)
	var feet := view.global_position
	var bounds := Vector3(1.35, 2.10, 1.08) if view != keeper else Vector3(1.00, 1.78, .82)
	var reach := AABB(feet - Vector3(bounds.x*.5, .03, bounds.z*.5), bounds)
	for height: float in [.20, .68, 1.14, 1.64]:
		for x: float in [-.36, .0, .36]:
			var target: Vector3 = m.batter.global_position + Vector3(x, height, 0.0)
			if reach.intersects_segment(camera, target) != null:
				return true
	return false

func _clear_keeper_sightline():
	if not _keeper_blocks_batter(pos): return
	# Search progressively wider rails without changing the interpolated camera
	# target. Prefer the existing side on ties to preserve the broadcast angle.
	var side := -1.0 if pos.x <= 0.0 else 1.0
	var clear_pos := pos
	for i in range(1, 17):
		for preferred: float in [side, -side]:
			var probe := pos + Vector3(preferred * 0.45 * i, 0.0, 0.0)
			if not _keeper_blocks_batter(probe):
				m.cam.position = probe
				m.cam.look_at(look, Vector3.UP)
				return
	# Should only be needed for a late scramble close to the batter. Lift
	# without making the gameplay keeper move or become translucent.
	clear_pos.y += 2.0
	m.cam.position = clear_pos
	m.cam.look_at(look, Vector3.UP)

func _blocks(player: Node3D, ball_world: Vector3, point: Vector2) -> bool:
	if not is_instance_valid(player) or not player.visible: return false
	var origin: Vector3 = player.global_position
	var cam_local: Vector3 = m.cam.to_local(origin + Vector3.UP)
	if cam_local.z < m.cam.to_local(ball_world).z - 0.08 or cam_local.z >= -0.01: return false
	# A conservative projected silhouette keeps the ball legible behind arms or gear.
	var low: Vector2 = m.cam.unproject_position(origin - Vector3.UP * 0.06)
	var high: Vector2 = m.cam.unproject_position(origin + Vector3.UP * 2.18)
	var pad: float = maxf(4.0, low.distance_to(high) * 0.34)
	return Rect2(Vector2(minf(low.x, high.x) - pad, minf(low.y, high.y) - 4.0), Vector2(absf(low.x-high.x)+2.0*pad, absf(low.y-high.y)+8.0)).has_point(point)

func _update_sightline(active: bool):
	var draw_ball := false
	if active:
		_clear_keeper_sightline()
		if m.ball_live and m.ball.visible and not m.cam.is_position_behind(m.ball_pos):
			var point: Vector2 = m.cam.unproject_position(m.ball_pos)
			var hit_keeper := _blocks(m.keeper, m.ball_pos, point)
			# Keep the actual ball position readable if a foreground model covers it.
			var bat_wicket := AABB(Vector3(-.30, 0.0, m.Z_STUMPS - .075), Vector3(.60, .95, .15))
			draw_ball = bat_wicket.intersects_segment(m.cam.global_position, m.ball_pos) != null or hit_keeper or _blocks(m.batter, m.ball_pos, point) or _blocks(m.bowler, m.ball_pos, point) or _blocks(m.umpire, m.ball_pos, point)
			if draw_ball:
				if not is_instance_valid(ball_overlay):
					var layer := CanvasLayer.new()
					layer.layer = 1
					add_child(layer)
					ball_overlay = BallSightline.new()
					ball_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
					layer.add_child(ball_overlay)
				ball_overlay.center = point
				ball_overlay.tint = m.ball.material_override.albedo_color if m.ball.material_override is StandardMaterial3D else Color(0.85,0.24,0.14)
				ball_overlay.queue_redraw()
	if is_instance_valid(ball_overlay): ball_overlay.visible = draw_ball

func _broadcast_update(dt: float):
	var st: int = m.state
	var step := minf(dt, 0.07)
	if st == m.BOWL_RUNUP or st == m.BOWL_ARM:
		if old_state != m.BOWL_RUNUP and old_state != m.BOWL_ARM:
			release_seen = false
			delivery_locked = false
			had_hit = false
			terminal_t = 0.0
			_reset_shot()
			approach_start_pos = pos
			approach_start_look = look
			approach_start_fov = fov
		_runup_push(st)
	elif st == m.FLIGHT and not had_hit:
		_incoming_target(step)
	elif st == m.HITBALL or (st == m.FLIGHT and had_hit):
		had_hit = true
	elif st == m.BETWEEN:
		if old_state != m.BETWEEN:
			# Keep the crease in view after a miss/wicket, or hold the landing on a hit.
			terminal_t = CREASE_HOLD if not had_hit or m.wickets > wickets_at_release else 0.55
			if not boundary_kind.is_empty(): terminal_t = 0.76
		if terminal_t > 0.0:
			terminal_t -= step
			if not had_hit or m.wickets > wickets_at_release:
				var a := _damp(3.5, step)
				pos = pos.lerp(_on_batting_side(CREASE_POS), a)
				look = look.lerp(_on_batting_side(CREASE_LOOK), a)
				fov = lerpf(fov, CREASE_FOV, a)
		else:
			_return_wide(step, 3.1)
	_apply_broadcast_view()
	if st != m.HITBALL: _update_sightline(st in [m.BOWL_RUNUP, m.BOWL_ARM, m.FLIGHT])
	if st == m.BETWEEN and terminal_t <= 0.0: _clear_keeper_sightline()
	old_state = st

func _return_wide(dt: float, rate: float):
	var a := _damp(rate, dt)
	pos = pos.lerp(WIDE_POS,a)
	look = look.lerp(WIDE_LOOK,a)
	fov = lerpf(fov,WIDE_FOV,a)


func contact_nudge(hand: float):
	if not reduce_motion:
		contact_kick = Vector3(-0.09 * hand, 0.045, 0.14)

func _damp(rate: float, dt: float) -> float:
	return 1.0 - exp(-rate * dt)

# Main owns non-broadcast play; the bowling camera updates after its simulation.
func update(dt: float, shake: Vector3) -> bool:
	if uses_broadcast():
		if not batting_view:
			pos = m.cam.position
			look = pos - m.cam.transform.basis.z * 14.0
			fov = m.cam.fov
			old_state = -1
			release_seen = false
			had_hit = false
			terminal_t = 0.0
			_reset_shot()
		batting_view = true
		was_bowling = false
		cine_t = 0.0
		skippable = false
		if reduce_motion:
			# Reduced motion gets the clear crease camera without the animated push.
			if m.state in [m.BOWL_RUNUP, m.BOWL_ARM, m.FLIGHT]:
				pos = _on_batting_side(CREASE_POS)
				look = _on_batting_side(CREASE_LOOK)
				fov = CREASE_FOV
			else:
				_return_wide(minf(dt,0.07), 4.0)
			_apply_broadcast_view()
			_update_sightline(m.state in [m.BOWL_RUNUP, m.BOWL_ARM, m.FLIGHT, m.HITBALL])
		else:
			_broadcast_update(dt)
		return true
	if batting_view:
		batting_view = false
		_update_sightline(false)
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
		return true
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
	if uses_broadcast():
		_mark_boundary(kind)
		return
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
	_reset_shot()
	_update_sightline(false)
	cine_t = 0.0
	big_track = 0.0
	entry_track = false
	slow_token += 1
	Engine.time_scale = 1.0
	hold_t = 0.0
