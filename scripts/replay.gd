extends RefCounted
# Broadcast-style replay: the last few seconds of the match are recorded (poses of every
# player, the ball, the stumps), then played back from other camera angles in slow motion.
# The live game is frozen while it plays and restored afterwards. Tap to skip.

var m
var nodes: Array = []
var skels: Array = []
var aps: Array = []
var buf: Array = []
var acc := 0.0
var frame := 0
var first_frame := 0
var rel_frame := -1
var contact_frame := -1
var playing := false
var pending := false
var live = null
var clip: Array = []
var angles: Array = []
var seg := 0
var tpos := 0.0
var ramp_t := 0.0  # #179: ease-in ramp into slow-mo
var last_ms := 0
var cam_look := Vector3.ZERO
var cam_pos := Vector3.ZERO
var ov: Array = []
var kind_note := ""
var review_end := 0.0
var review_frame := -1
var shot_acc := 0.0
var shot_n := 0
const MAX_FRAMES = 240
const STEP = 1.0 / 30.0
const SPEED = 0.7

func setup(main):
	m = main

func _walk(n: Node):
	if n is Skeleton3D:
		skels.append(n)
	if n is Node3D and not (n is Label3D):
		nodes.append(n)
	if n is AnimationPlayer:
		aps.append(n)
	for c in n.get_children():
		_walk(c)

func collect():
	nodes.clear()
	skels.clear()
	aps.clear()
	var roots = [m.batter, m.nonstriker, m.bowler, m.keeper]
	roots.append_array(m.fielders)
	for r in roots:
		if r != null and is_instance_valid(r):
			_walk(r)
	for k in m.stump_sets.keys():
		for p in m.stump_sets[k][0]:
			if is_instance_valid(p):
				nodes.append(p)
	if m.ball != null:
		nodes.append(m.ball)

func snap() -> Array:
	var tf = []
	for n in nodes:
		tf.append(n.transform if is_instance_valid(n) else Transform3D())
	var bp = []
	for s in skels:
		var a = []
		if is_instance_valid(s):
			for i in s.get_bone_count():
				a.append(s.get_bone_pose(i))
		bp.append(a)
	var blade = Vector3.INF
	if m.batter != null and m.batter.has_meta("bat") and m.batter.get_meta("bat") != null:
		blade = (m.batter.get_meta("bat") as Node3D).global_transform * Vector3(0, 0, 0.34)
	return [tf, bp, m.ball.visible, blade]

func apply(fa: Array, fb, f: float):
	var tfa: Array = fa[0]
	for i in range(min(nodes.size(), tfa.size())):
		var n = nodes[i]
		if not is_instance_valid(n):
			continue
		n.transform = tfa[i] if fb == null else tfa[i].interpolate_with(fb[0][i], f)
	for si in range(min(skels.size(), fa[1].size())):
		var s = skels[si]
		if not is_instance_valid(s):
			continue
		var ba: Array = fa[1][si]
		for i in range(min(ba.size(), s.get_bone_count())):
			s.set_bone_pose(i, ba[i] if fb == null else ba[i].interpolate_with(fb[1][si][i], f))
	m.ball.visible = fa[2]

func record(delta: float):
	if playing or m.fast:
		return
	acc += delta
	if acc < STEP:
		return
	acc = fmod(acc, STEP)
	if nodes.is_empty():
		collect()
	buf.append(snap())
	frame += 1
	if buf.size() > MAX_FRAMES:
		buf.pop_front()
		first_frame += 1

func mark_release():
	rel_frame = frame
	contact_frame = -1
	review_frame = -1
	collect()
	buf.clear()
	first_frame = frame
	acc = 0.0

func mark_contact():
	contact_frame = frame

# the ball meets the bat face: around the contact frame the recorded ball is pulled onto the bat blade
# (gameplay keeps its own numbers; this only changes what the replay shows)
func _close_contact_gap(ci: int):
	if ci < 1 or ci >= clip.size() or m.ball == null:
		return
	var bi = nodes.find(m.ball)
	if bi >= 0 and ci < clip.size() and clip[ci].size() >= 4 and clip[ci][3] != Vector3.INF:
		print("  [replay-contact] ball-to-bat gap %.2f m closed" % ((clip[ci][0][bi] as Transform3D).origin.distance_to(clip[ci][3])))
	if bi < 0:
		return
	for k in range(-7, 5):
		var i = ci + k
		if i < 0 or i >= clip.size():
			continue
		var fr: Array = clip[i]
		if fr.size() < 4 or fr[3] == Vector3.INF:
			continue
		var w = 0.0
		if k <= 0:
			w = pow((k + 7) / 7.0, 2.0)
		else:
			w = 1.0 - k / 5.0
		var tf: Transform3D = fr[0][bi]
		tf.origin = tf.origin.lerp(fr[3], w)
		fr[0][bi] = tf

func request_runout(z: float, out: bool) -> bool:
	if pending or playing or buf.size() < 20 or m.fast or m.cam_rig.reduce_motion or m.cam_rig.uses_broadcast(): return false
	review_end = z
	review_frame = frame
	request("runout", "OUT" if out else "NOT OUT")
	return true

func request(kind: String, note: String):
	if playing or pending or m.fast or m.cam_rig.uses_broadcast() or buf.size() < 20:
		return
	pending = true
	kind_note = note.to_lower()
	await m.get_tree().create_timer(0.7, true, false, true).timeout
	pending = false
	if buf.size() < 10 or playing:
		return
	begin(kind)

func begin(kind: String):
	var a = 0
	if kind == "runout":
		a = clampi(review_frame-first_frame-35,0,maxi(0,buf.size()-14))
	elif contact_frame >= 0:
		a = clamp(contact_frame - first_frame - 14, 0, buf.size() - 1)
	else:
		a = clamp(rel_frame - first_frame + 20, 0, buf.size() - 1)
	clip = buf.slice(a)
	if kind != "runout": _close_contact_gap(contact_frame - first_frame - a)
	if clip.size() < 6:
		return
	live = snap()
	playing = true
	if m.ui != null:
		m.ui.visible = false
	if kind == "runout": m.hud_timing.modulate.a = 0.0
	m.cam_rig.slow_token += 1
	Engine.time_scale = 0.0
	for ap in aps:
		if is_instance_valid(ap):
			ap.active = false
	angles = ["side"]
	if kind == "runout":
		angles = ["crease", "crease_high"]
	elif kind == "wicket" and (kind_note.contains("bowled") or kind_note.contains("lbw")):
		angles.append("stumps")
	else:
		angles.append("high")
	seg = 0
	tpos = 0.0
	ramp_t = 0.0
	last_ms = Time.get_ticks_msec()
	cam_pos = Vector3(6.2, 2.6, 0.0)
	cam_look = Vector3(0, 1.0, 0.0)
	_overlay(kind)
	print("[replay] start %s frames=%d angles=%s" % [kind, clip.size(), str(angles)])

func _overlay(kind: String):
	var top = ColorRect.new()
	top.color = Color(0, 0, 0, 0.78)
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 34
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.ui_root.add_child(top)
	var bot = ColorRect.new()
	bot.color = Color(0, 0, 0, 0.78)
	bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot.offset_top = -34
	bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.ui_root.add_child(bot)
	var l1 = m.label("RUN-OUT REVIEW  •  " + kind_note.to_upper() if kind == "runout" else "REPLAY", 22, m.COL.gold, m.ui_root)
	l1.position = Vector2(16, 3)
	l1.name = "replay_l1"
	var stamp = m.label(m.ui.BUILD_TAG.replace("batch-","b"), 12, m.COL.cream, m.ui_root)
	stamp.position = Vector2(809,3)
	var l2 = m.label("TAP TO SKIP", 16, Color(1, 1, 1, 0.85), m.ui_root)
	l2.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	l2.position = Vector2(16, m.ui_root.size.y - 28)
	ov = [top, bot, l1, l2, stamp]
	for o in ov:
		o.z_index = 100

func tick(delta: float) -> bool:
	if not playing:
		return false
	var now = Time.get_ticks_msec()
	var dt = float(now - last_ms) / 1000.0
	last_ms = now
	# #179: start near real-time, ease into slow-mo over the first 0.6s of each angle
	ramp_t += dt
	var k = minf(ramp_t / 0.6, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	var sp = SPEED * lerp(1.6, 1.0, k)
	tpos += dt * sp / STEP
	var idx = int(tpos)
	if idx >= clip.size() - 1:
		seg += 1
		tpos = 0.0
		ramp_t = 0.0
		idx = 0
		if seg >= angles.size():
			finish()
			return true
	var f = tpos - float(idx)
	apply(clip[idx], clip[idx + 1], f)
	_camera(clip[idx], dt)
	if m.replay_shot_dir != "":
		shot_acc += dt
		if shot_acc >= (0.12 if m.replay_shot_dir.ends_with("_fine") else 0.45):
			shot_acc = 0.0
			shot_n += 1
			m.save_shot("%s/p%02d.png" % [m.replay_shot_dir, shot_n])
	return true

func _ball_pos(fr: Array) -> Vector3:
	for i in range(nodes.size()):
		if nodes[i] == m.ball:
			return (fr[0][i] as Transform3D).origin
	return Vector3(0, 1, 0)

func _camera(fr: Array, dt: float):
	var cam: Camera3D = m.cam
	var bp = _ball_pos(fr)
	var want_pos = cam_pos
	var want_look = cam_look
	match angles[seg]:
		"crease":
			want_pos = Vector3(4.5,.88,review_end - signf(review_end)*.65)
			want_look = Vector3(0,.46,review_end-signf(review_end)*.65)
			cam.fov = 43.0
		"crease_high":
			want_pos = Vector3(-4.0,3.9,review_end+signf(review_end)*3.2)
			want_look = Vector3(0,.35,review_end-signf(review_end)*.64)
			cam.fov = 43.0
		"side":
			want_pos = Vector3(6.2, 2.6, clamp(bp.z, -5.0, 7.0))
			want_look = Vector3(0.0, 1.2, clamp(bp.z, -6.0, 8.0))
			cam.fov = 55.0
		"high":
			want_pos = Vector3(-9.5, 5.0, 10.5)
			want_look = Vector3(bp.x, max(bp.y, 0.6), bp.z) if bp.z < 8.5 else Vector3(0, 1.0, 6.0)
			cam.fov = 58.0
		"stumps":
			want_pos = Vector3(2.4, 1.4, 11.2)
			want_look = Vector3(0.0, 0.7, 8.0)
			cam.fov = 48.0
	var k = clamp(dt * 6.0, 0.0, 1.0)
	cam_pos = cam_pos.lerp(want_pos, k)
	cam_look = cam_look.lerp(want_look, k)
	cam.position = cam_pos
	cam.look_at(cam_look, Vector3.UP)

func finish():
	if not playing:
		return
	playing = false
	if m.ui != null:
		m.ui.visible = true
	if live != null:
		apply(live, null, 0.0)
	for ap in aps:
		if is_instance_valid(ap):
			ap.active = true
	for o in ov:
		if is_instance_valid(o):
			o.queue_free()
	ov.clear()
	Engine.time_scale = 1.0
	m.cam.fov = m.BAT_FOV
	contact_frame = -1
	print("[replay] done")
