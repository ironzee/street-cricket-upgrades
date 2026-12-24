extends Node3D
# Painterly sky for Rooftop XI: one sky shader (gradient, haze, sun/moon, stars,
# two drifting cloud layers) plus a few cheap flying birds and kites.
# Hook: SkyFX.apply(tod_name). Pure procedural, no textures, light on phones.

const P = {
	"day": {"top": Color(0.13, 0.40, 0.90), "mid": Color(0.40, 0.66, 0.97), "hor": Color(0.80, 0.90, 1.0), "below": Color(0.7, 0.75, 0.8),
		"sun_col": Color(1.0, 0.98, 0.88), "halo": Color(1.0, 0.95, 0.8), "sun_vis": 1.0, "halo_amt": 0.7, "sun_el": 34.0, "sun_az": 14.0, "sun_size": 0.045,
		"moon": 0.0, "stars": 0.0, "lit": Color(1, 1, 1), "base": Color(0.93, 0.96, 1.0), "shadow": Color(0.60, 0.72, 0.92), "cover": 0.6, "cirrus": 0.65, "birds": true, "bird_col": Color(0.15, 0.17, 0.22), "kites": true},
	"golden": {"top": Color(0.24, 0.46, 0.82), "mid": Color(0.82, 0.72, 0.70), "hor": Color(1.0, 0.80, 0.46), "below": Color(0.8, 0.6, 0.38),
		"sun_col": Color(1.0, 0.90, 0.62), "halo": Color(1.0, 0.74, 0.30), "sun_vis": 1.0, "halo_amt": 1.3, "sun_el": 18.0, "sun_az": 14.0, "sun_size": 0.075,
		"moon": 0.0, "stars": 0.0, "lit": Color(1.0, 0.92, 0.66), "base": Color(1.0, 0.88, 0.76), "shadow": Color(0.62, 0.50, 0.62), "cover": 0.75, "cirrus": 0.6, "birds": true, "bird_col": Color(0.22, 0.14, 0.12), "kites": true},
	"sunset": {"top": Color(0.10, 0.38, 0.62), "mid": Color(0.98, 0.50, 0.22), "hor": Color(1.0, 0.72, 0.26), "below": Color(0.42, 0.24, 0.52),
		"sun_col": Color(1.0, 0.90, 0.50), "halo": Color(1.0, 0.52, 0.10), "sun_vis": 1.0, "halo_amt": 1.5, "sun_el": 11.0, "sun_az": 16.0, "sun_size": 0.125,
		"moon": 0.0, "stars": 0.0, "lit": Color(1.0, 0.84, 0.52), "base": Color(1.0, 0.70, 0.50), "shadow": Color(0.60, 0.38, 0.48), "cover": 0.42, "cirrus": 0.5, "birds": true, "bird_col": Color(0.25, 0.12, 0.14), "kites": true},  # UI pass D145: thinner, warmer sunset clouds
	"dusk": {"top": Color(0.14, 0.12, 0.38), "mid": Color(0.62, 0.30, 0.55), "hor": Color(1.0, 0.50, 0.42), "below": Color(0.5, 0.25, 0.35),
		"sun_col": Color(1.0, 0.55, 0.40), "halo": Color(1.0, 0.35, 0.30), "sun_vis": 0.64, "halo_amt": 0.50, "sun_el": 6.0, "sun_az": 14.0, "sun_size": 0.052,
		"moon": 0.35, "stars": 0.25, "lit": Color(1.0, 0.60, 0.48), "base": Color(0.78, 0.40, 0.58), "shadow": Color(0.30, 0.20, 0.45), "cover": 0.55, "cirrus": 0.6, "birds": true, "bird_col": Color(0.12, 0.07, 0.15), "kites": false},
	"night": {"top": Color(0.015, 0.03, 0.13), "mid": Color(0.05, 0.09, 0.28), "hor": Color(0.18, 0.22, 0.48), "below": Color(0.05, 0.06, 0.14),
		"sun_col": Color(0, 0, 0), "halo": Color(0.25, 0.32, 0.65), "sun_vis": 0.0, "halo_amt": 0.0, "sun_el": -30.0, "sun_az": 8.0, "sun_size": 0.05,
		"moon": 1.0, "stars": 1.0, "lit": Color(0.62, 0.70, 0.95), "base": Color(0.20, 0.26, 0.48), "shadow": Color(0.06, 0.09, 0.22), "cover": 0.4, "cirrus": 0.4, "birds": false, "bird_col": Color(0, 0, 0), "kites": false},
}

var mat: ShaderMaterial
var base_pos := Vector3(-2.4, 4.8, 18.6)
var birds: Array = []
var kites: Array = []
var flock: Array = []  # ledger #95: pigeon flock fly-by
var wisps: Array = []  # ledger #96: rooftop steam wisps
var circlers: Array = []  # ledger #154: birds circling at dusk
var meteor: MeshInstance3D = null  # #216: rare night shooting star
var meteor_mat: StandardMaterial3D = null
var meteor_t := 0.0
var meteor_wait := 12.0
var meteor_from := Vector3.ZERO
var meteor_to := Vector3.ZERO
var night_now := false
var t := 0.0
var bird_mat: StandardMaterial3D

static func dir_of(el: float, az: float) -> Vector3:
	var e = deg_to_rad(el)
	var a = deg_to_rad(az)
	return Vector3(sin(a) * cos(e), sin(e), -cos(a) * cos(e)).normalized()

func setup(env: Environment, cam_pos: Vector3):
	base_pos = cam_pos
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders_sky.gdshader")
	var sky = Sky.new()
	sky.sky_material = mat
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_256  # 32px radiance made ambient/reflections crawl on facades (Z phone report)
	env.sky = sky
	env.fog_sky_affect = 0.0
	env.background_mode = Environment.BG_SKY
	_build_birds()
	_build_kites()
	_build_flock()
	_build_wisps()
	_build_circlers()
	_build_meteor()

func _unshaded(c: Color) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.disable_fog = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _tri_mesh(pts: PackedVector3Array) -> ArrayMesh:
	var am = ArrayMesh.new()
	var arr = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am

func _build_birds():
	bird_mat = _unshaded(Color(0.15, 0.15, 0.2))
	# a swept wing, pivot at the body (x=0)
	var wing_r = _tri_mesh(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.55, 0.05, 0), Vector3(1.3, -0.25, 0), Vector3(0, 0, 0), Vector3(1.3, -0.25, 0), Vector3(0.45, -0.18, 0)]))
	var wing_l = _tri_mesh(PackedVector3Array([Vector3(0, 0, 0), Vector3(-1.3, -0.25, 0), Vector3(-0.55, 0.05, 0), Vector3(0, 0, 0), Vector3(-0.45, -0.18, 0), Vector3(-1.3, -0.25, 0)]))
	var rng = RandomNumberGenerator.new()
	rng.seed = 11
	for i in range(8):
		var b = Node3D.new()
		var r = MeshInstance3D.new()
		r.mesh = wing_r
		r.material_override = bird_mat
		var l = MeshInstance3D.new()
		l.mesh = wing_l
		l.material_override = bird_mat
		b.add_child(r)
		b.add_child(l)
		var s = rng.randf_range(0.9, 1.7)
		b.scale = Vector3(s, s, s)
		b.position = Vector3(rng.randf_range(-40, 40), rng.randf_range(22, 40), rng.randf_range(-100, -90))
		add_child(b)
		birds.append({"n": b, "r": r, "l": l, "ph": rng.randf() * 6.28, "sp": rng.randf_range(2.0, 3.6), "fl": rng.randf_range(5.0, 8.0)})

func _build_kites():
	var cols = [Color(0.95, 0.30, 0.35), Color(0.98, 0.80, 0.25), Color(0.30, 0.75, 0.85), Color(0.55, 0.35, 0.80)]
	var pos = [Vector3(-34, 30, -96), Vector3(22, 38, -98), Vector3(44, 26, -94), Vector3(-8, 42, -99)]
	for i in range(4):
		var k = Node3D.new()
		var body = MeshInstance3D.new()
		body.mesh = _tri_mesh(PackedVector3Array([Vector3(0, 1.5, 0), Vector3(-1.0, 0, 0), Vector3(0, -1.5, 0), Vector3(0, 1.5, 0), Vector3(0, -1.5, 0), Vector3(1.0, 0, 0)]))
		body.material_override = _unshaded(cols[i])
		k.add_child(body)
		var cross = MeshInstance3D.new()
		cross.mesh = _tri_mesh(PackedVector3Array([Vector3(-0.07, 1.5, 0.01), Vector3(-0.07, -1.5, 0.01), Vector3(0.07, -1.5, 0.01), Vector3(-0.07, 1.5, 0.01), Vector3(0.07, -1.5, 0.01), Vector3(0.07, 1.5, 0.01)]))
		cross.material_override = _unshaded(cols[i].darkened(0.4))
		k.add_child(cross)
		# tail: little bows hanging down
		for j in range(5):
			var bow = MeshInstance3D.new()
			bow.mesh = _tri_mesh(PackedVector3Array([Vector3(-0.35, 0, 0), Vector3(0.35, 0.2, 0), Vector3(0, 0, 0), Vector3(0, 0, 0), Vector3(0.35, -0.2, 0), Vector3(-0.35, 0, 0)]))
			bow.material_override = _unshaded(cols[(i + j) % 4])
			bow.position = Vector3(sin(j * 1.3) * 0.5, -1.9 - j * 0.75, 0)
			k.add_child(bow)
		k.scale = Vector3.ONE * 1.6
		k.position = pos[i]
		add_child(k)
		kites.append({"n": k, "p0": pos[i], "ph": i * 1.7})

func apply(tod: String):
	if not P.has(tod) or mat == null:
		return
	var p = P[tod]
	mat.set_shader_parameter("c_top", p["top"])
	mat.set_shader_parameter("c_mid", p["mid"])
	mat.set_shader_parameter("c_hor", p["hor"])
	mat.set_shader_parameter("c_below", p["below"])
	mat.set_shader_parameter("sun_dir", dir_of(p["sun_el"], p["sun_az"]))
	mat.set_shader_parameter("sun_col", p["sun_col"])
	mat.set_shader_parameter("halo_col", p["halo"])
	mat.set_shader_parameter("sun_size", p["sun_size"])
	mat.set_shader_parameter("sun_vis", p["sun_vis"])
	mat.set_shader_parameter("halo_amt", p["halo_amt"])
	mat.set_shader_parameter("moon_dir", dir_of(15.0, -10.0))
	mat.set_shader_parameter("moon_vis", p["moon"])
	mat.set_shader_parameter("star_vis", p["stars"])
	mat.set_shader_parameter("cl_lit", p["lit"])
	mat.set_shader_parameter("cl_base", p["base"])
	mat.set_shader_parameter("cl_shadow", p["shadow"])
	mat.set_shader_parameter("cl_cover", p["cover"])
	mat.set_shader_parameter("cirrus_amt", p["cirrus"])
	bird_mat.albedo_color = p["bird_col"]
	for b in birds:
		b["n"].visible = p["birds"]
	for k in kites:
		k["n"].visible = p["kites"]
	for f in flock:
		f["n"].visible = p["birds"]
	for c2 in circlers:
		c2["n"].visible = tod == "dusk"
	night_now = (tod == "night")
	if meteor != null:
		meteor.visible = false
		meteor_t = 0.0

func _build_meteor():
	# #216: a rare shooting star, night only - one quick streak, then gone
	meteor_mat = _unshaded(Color(1.0, 0.98, 0.90))
	meteor_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	meteor = MeshInstance3D.new()
	var mq = QuadMesh.new()
	mq.size = Vector2(3.2, 0.18)
	meteor.mesh = mq
	meteor.material_override = meteor_mat
	meteor.visible = false
	add_child(meteor)

func _build_flock():
	# ledger #95: a loose V of pigeons crossing the sky, wraps around
	var g = Node3D.new()
	g.position = Vector3(-70.0, 33.0, -80.0)
	add_child(g)
	for i in range(6):
		var b = MeshInstance3D.new()
		b.mesh = _tri_mesh(PackedVector3Array([Vector3(0, 0, 0.3), Vector3(-0.5, 0.15, -0.2), Vector3(0, 0, -0.1), Vector3(0, 0, 0.3), Vector3(0.5, 0.15, -0.2), Vector3(0, 0, -0.1)]))
		b.material_override = _unshaded(Color(0.25, 0.26, 0.30))
		b.position = Vector3(i * 1.1 * (1 if i % 2 == 0 else -1), i * 0.3, i * 0.8)
		g.add_child(b)
	flock.append({"n": g})

func _build_wisps():
	# ledger #96: steam wisps rising from rooftop vents, slow loop
	for i in range(3):
		var wm = StandardMaterial3D.new()
		wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wm.albedo_color = Color(0.95, 0.93, 0.90, 0.30)
		wm.disable_fog = true
		var wsp = SphereMesh.new()
		wsp.radius = 0.5
		wsp.height = 1.0
		wsp.radial_segments = 8
		var wi = MeshInstance3D.new()
		wi.mesh = wsp
		wi.material_override = wm
		var bp = [Vector3(-12.0, 12.0, -40.0), Vector3(8.0, 15.0, -48.0), Vector3(30.0, 10.0, -38.0)][i]
		wi.position = bp
		add_child(wi)
		wisps.append({"n": wi, "p0": bp, "ph": i * 2.1, "m": wm})

func _build_circlers():
	# ledger #154: a few birds circle a thermal over the roof at dusk (straight-flight birds already exist)
	for i in range(4):
		var b = Node3D.new()
		var r = MeshInstance3D.new()
		r.mesh = _tri_mesh(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.55, 0.05, 0), Vector3(1.3, -0.25, 0), Vector3(0, 0, 0), Vector3(1.3, -0.25, 0), Vector3(0.45, -0.18, 0)]))
		var l = MeshInstance3D.new()
		l.mesh = _tri_mesh(PackedVector3Array([Vector3(0, 0, 0), Vector3(-1.3, -0.25, 0), Vector3(-0.55, 0.05, 0), Vector3(0, 0, 0), Vector3(-0.45, -0.18, 0), Vector3(-1.3, -0.25, 0)]))
		r.material_override = bird_mat
		l.material_override = bird_mat
		b.add_child(r)
		b.add_child(l)
		add_child(b)
		b.visible = false
		circlers.append({"n": b, "r": r, "l": l, "ph": i * 1.57, "fl": 4.0 + i * 0.7, "rad": 9.0 + i * 1.5, "h": 16.0 + i * 1.2})

func _process(delta):
	t += delta
	if OS.get_cmdline_user_args().has("--skycam"):
		var c = get_viewport().get_camera_3d()
		if c:
			c.rotation_degrees.x = 22.0
	for b in birds:
		var n: Node3D = b["n"]
		if not n.visible:
			continue
		n.position.x += delta * b["sp"]
		n.position.y += sin(t * 0.7 + b["ph"]) * delta * 0.5
		if n.position.x > 60:
			n.position.x = -60
		var f = sin(t * b["fl"] + b["ph"])
		b["r"].rotation.z = f * 0.5 + 0.1
		b["l"].rotation.z = -f * 0.5 - 0.1
	for k in kites:
		var n: Node3D = k["n"]
		if not n.visible:
			continue
		n.position = k["p0"] + Vector3(sin(t * 0.4 + k["ph"]) * 2.5, cos(t * 0.55 + k["ph"]) * 1.5, 0)
		n.rotation.z = sin(t * 0.8 + k["ph"]) * 0.18
	for f in flock:
		var fn: Node3D = f["n"]
		if fn.visible:
			fn.position.x += delta * 3.5
			fn.position.y = 33.0 + sin(t * 0.5) * 1.2
			if fn.position.x > 75.0:
				fn.position.x = -75.0
	for c in circlers:
		var cn: Node3D = c["n"]
		if not cn.visible:
			continue
		var ca = t * 0.45 + c["ph"]
		cn.position = Vector3(cos(ca) * c["rad"], c["h"] + sin(t * 0.5 + c["ph"]) * 0.8, -10.0 + sin(ca) * c["rad"])
		cn.look_at(cn.position + Vector3(-sin(ca), 0.0, cos(ca)), Vector3.UP)
		var cf = sin(t * c["fl"] + c["ph"]) * 0.35
		c["r"].rotation.z = cf + 0.15
		c["l"].rotation.z = -cf - 0.15
	for w in wisps:
		var wn: MeshInstance3D = w["n"]
		var cy = fmod(t * 0.25 + w["ph"], 1.0)
		wn.position = w["p0"] + Vector3(sin(t * 0.8 + w["ph"]) * 0.4, cy * 5.0, 0)
		var ws = 1.0 + cy * 1.5
		wn.scale = Vector3(ws, ws, ws)
		w["m"].albedo_color.a = 0.30 * (1.0 - cy)
	# #216: rare shooting star - a brief diagonal streak on night skies only
	if night_now and meteor != null:
		if meteor_t > 0.0:
			meteor_t -= delta
			var mp = 1.0 - max(meteor_t, 0.0) / 0.7
			meteor.position = meteor_from.lerp(meteor_to, mp)
			meteor_mat.albedo_color.a = (1.0 - mp) * 0.85
			if meteor_t <= 0.0:
				meteor.visible = false
				meteor_wait = randf_range(22.0, 45.0)
		else:
			meteor_wait -= delta
			if meteor_wait <= 0.0:
				meteor_t = 0.7
				meteor_from = Vector3(randf_range(-55.0, 5.0), randf_range(38.0, 46.0), -95.0)
				meteor_to = meteor_from + Vector3(randf_range(14.0, 22.0), -randf_range(7.0, 11.0), 0)
				meteor.position = meteor_from
				meteor.rotation.z = atan2(meteor_to.y - meteor_from.y, meteor_to.x - meteor_from.x)
				meteor.visible = true
