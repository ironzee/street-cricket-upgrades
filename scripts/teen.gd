extends RefCounted
# Rooftop XI teen character: one skinned mesh per kid (1 draw call), 13 bones, palette shader.
# Built fully in code. Front of the model is +Z. Palette slots: 0 skin 1 hair 2 shirt 3 stripe 4 pants 5 shoes 6 dark 7 badge 8 band
const SCALE = 1.32
const BAT_REST = Vector3(PI, 0, 0)
const BAT_TAP_MARKS = [0.24, 0.45, 0.66]
const BONES = ["hips", "spine", "head", "shL", "elL", "shR", "elR", "hipL", "knL", "hipR", "knR", "wrL", "wrR"]
const PARENT = {"hips": "", "spine": "hips", "head": "spine", "shL": "spine", "elL": "shL", "shR": "spine", "elR": "shR", "hipL": "hips", "knL": "hipL", "hipR": "hips", "knR": "hipR", "wrL": "elL", "wrR": "elR"}
const BLADE_CENTER := Vector3(0.0, 0.0, 0.385)
const BLADE_SIZE := Vector3(0.115, 0.038, 0.55)
const JOINT = {
	"hips": Vector3(0, 0.92, 0), "spine": Vector3(0, 0.98, 0), "head": Vector3(0, 1.58, 0),
	"shL": Vector3(-0.20, 1.48, 0), "elL": Vector3(-0.225, 1.22, 0.0),
	"shR": Vector3(0.20, 1.48, 0), "elR": Vector3(0.225, 1.22, 0.0),
	"wrL": Vector3(-0.25, 0.95, 0.0), "wrR": Vector3(0.25, 0.95, 0.0),
	"hipL": Vector3(-0.095, 0.90, 0), "knL": Vector3(-0.10, 0.50, 0.01),
	"hipR": Vector3(0.095, 0.90, 0), "knR": Vector3(0.10, 0.50, 0.01),
}
const SHADER = """
shader_type spatial;
uniform vec4 pal[10];
uniform vec4 rim_col : source_color = vec4(1.0, 0.72, 0.42, 1.0);
uniform float rim_amt = 0.30;
void fragment() {
	int s = int(COLOR.r * 16.0 + 0.5);
	vec3 c = pal[s].rgb;
	ALBEDO = c;
	ROUGHNESS = 0.85;
	if (s == 7) { EMISSION = c * 0.4; }
	// UI pass D142: warm rim on silhouette edges so the kids read against the sunset
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	EMISSION += rim_col.rgb * rim * rim_amt;
}
"""
static var shader: Shader
static var mesh_cache := {}
static var skin_cache: Skin
static var shared_anims: AnimationLibrary

# ---------- geometry ----------
class Geo:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var b := PackedInt32Array()
	var w := PackedFloat32Array()
	var idx := PackedInt32Array()
	func add(arrs: Array, xf: Transform3D, slot: int, bone: int):
		var av: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
		var an: PackedVector3Array = arrs[Mesh.ARRAY_NORMAL]
		var ai: PackedInt32Array = arrs[Mesh.ARRAY_INDEX]
		var base = v.size()
		var nb = xf.basis.inverse().transposed()
		for i in range(av.size()):
			v.append(xf * av[i])
			n.append((nb * an[i]).normalized())
			c.append(Color(slot / 16.0, 0, 0, 1))
			b.append(bone); b.append(0); b.append(0); b.append(0)
			w.append(1.0); w.append(0.0); w.append(0.0); w.append(0.0)
		for i in range(ai.size()):
			idx.append(ai[i] + base)

static var _sph: Array
static var _cyl: Array
static var _tor: Array

static func _prims():
	if _sph.is_empty():
		var s = SphereMesh.new()
		s.radius = 1.0; s.height = 2.0; s.radial_segments = 10; s.rings = 6
		_sph = s.get_mesh_arrays()
		var cy = CylinderMesh.new()
		cy.top_radius = 1.0; cy.bottom_radius = 1.0; cy.height = 1.0
		cy.radial_segments = 8; cy.rings = 1; cy.cap_top = false; cy.cap_bottom = false
		_cyl = cy.get_mesh_arrays()
		var t = TorusMesh.new()
		t.inner_radius = 0.9; t.outer_radius = 1.0; t.rings = 14; t.ring_segments = 5
		_tor = t.get_mesh_arrays()

static func sphere(g: Geo, ctr: Vector3, r: Vector3, slot: int, bone: String):
	_prims()
	g.add(_sph, Transform3D(Basis.from_scale(r), ctr), slot, BONES.find(bone))

static func tube(g: Geo, a: Vector3, bpt: Vector3, ra: Vector3, slot: int, bone: String, ends := true):
	# ra = (rx, _, rz) radius, same at both ends
	_prims()
	var d = bpt - a
	var L = d.length()
	var up = d / L
	var q = Quaternion(Vector3.UP, up)
	var bs = Basis(q) * Basis.from_scale(Vector3(ra.x, L, ra.z))
	g.add(_cyl, Transform3D(bs, (a + bpt) / 2.0), slot, BONES.find(bone))
	if ends:
		sphere(g, a, Vector3(ra.x, minf(ra.x, ra.z), ra.z), slot, bone)
		sphere(g, bpt, Vector3(ra.x, minf(ra.x, ra.z), ra.z), slot, bone)

static func torus(g: Geo, ctr: Vector3, r: Vector3, slot: int, bone: String):
	_prims()
	g.add(_tor, Transform3D(Basis.from_scale(r), ctr), slot, BONES.find(bone))

static func build_mesh(kind: String, cap_slot := 2) -> ArrayMesh:
	var cache_key = kind if cap_slot == 2 else kind + ":badge"  # #123: cap color is part of the cache key
	if mesh_cache.has(cache_key):
		return mesh_cache[cache_key]
	var g = Geo.new()
	# pelvis, torso (tee), shoulders
	sphere(g, V(0, 0.95, 0), V(0.155, 0.12, 0.115), 4, "hips")
	tube(g, V(0, 1.02, 0), V(0, 1.40, 0), V(0.150, 0, 0.105), 2, "spine")
	sphere(g, V(0, 1.43, 0), V(0.19, 0.075, 0.105), 2, "spine")
	sphere(g, V(0, 1.10, 0), V(0.152, 0.07, 0.108), 2, "spine")
	sphere(g, V(-0.07, 1.33, 0.098), V(0.024, 0.024, 0.008), 7, "spine")
	# neck + head
	tube(g, V(0, 1.55, 0), V(0, 1.66, 0), V(0.045, 0, 0.045), 0, "head", false)
	sphere(g, V(0, 1.75, 0.005), V(0.104, 0.125, 0.115), 0, "head")
	sphere(g, V(0, 1.72, 0.095), V(0.075, 0.07, 0.04), 0, "head")  # soft cheeks and chin
	sphere(g, V(0, 1.735, 0.122), V(0.018, 0.02, 0.02), 0, "head")  # nose
	for sx in [-1.0, 1.0]:
		sphere(g, V(0.046 * sx, 1.765, 0.098), V(0.030, 0.036, 0.016), 9, "head")  # eye whites, bigger like the mockup
		sphere(g, V(0.048 * sx, 1.762, 0.112), V(0.016, 0.022, 0.010), 6, "head")  # pupils
		tube(g, V(0.020 * sx, 1.798, 0.114), V(0.070 * sx, 1.810, 0.106), V(0.015, 0, 0.009), 1, "head", false)  # brows, thicker, clear of the cap brim
		sphere(g, V(0.106 * sx, 1.745, 0.0), V(0.02, 0.03, 0.022), 0, "head")  # ears
	sphere(g, V(0, 1.69, 0.131), V(0.042, 0.011, 0.012), 6, "head")  # smile, proud of the cheeks
	sphere(g, V(0, 1.6935, 0.142), V(0.024, 0.005, 0.005), 9, "head")  # teeth at the top of the open smile
	# hair / cap
	match kind:
		"cap":
			sphere(g, V(0, 1.815, -0.005), V(0.128, 0.095, 0.135), cap_slot, "head")
			sphere(g, V(0, 1.795, 0.135), V(0.085, 0.012, 0.075), cap_slot, "head")
			sphere(g, V(0, 1.775, -0.04), V(0.11, 0.09, 0.1), 1, "head")
		"braid":
			sphere(g, V(0, 1.80, -0.012), V(0.124, 0.10, 0.132), 1, "head")
			sphere(g, V(0.0, 1.835, 0.06), V(0.09, 0.04, 0.05), 1, "head")
			tube(g, V(0.02, 1.74, -0.12), V(0.04, 1.40, -0.15), V(0.022, 0, 0.022), 1, "head")
		"band":
			sphere(g, V(0, 1.80, -0.012), V(0.124, 0.10, 0.132), 1, "head")
			sphere(g, V(0.02, 1.84, 0.05), V(0.09, 0.045, 0.06), 1, "head")
			torus(g, V(0, 1.795, 0.005), V(0.116, 0.035, 0.126), 8, "head")
		"wavy":
			sphere(g, V(0, 1.81, -0.01), V(0.137, 0.11, 0.142), 1, "head")
			sphere(g, V(-0.1, 1.76, -0.01), V(0.05, 0.07, 0.07), 1, "head")
			sphere(g, V(0.1, 1.76, -0.01), V(0.05, 0.07, 0.07), 1, "head")
			sphere(g, V(0.04, 1.86, 0.06), V(0.07, 0.04, 0.05), 1, "head")
		_:  # mop
			sphere(g, V(0, 1.805, -0.012), V(0.116, 0.09, 0.124), 1, "head")
			sphere(g, V(0.035, 1.84, 0.075), V(0.075, 0.04, 0.05), 1, "head")
			sphere(g, V(-0.055, 1.875, 0.03), V(0.04, 0.035, 0.04), 1, "head")
			sphere(g, V(0.06, 1.88, -0.02), V(0.04, 0.03, 0.04), 1, "head")
	# UI pass C86: more hair volume at the back and crown (visible from the batter camera)
	if kind != "cap":
		sphere(g, V(0, 1.79, -0.075), V(0.12, 0.095, 0.1), 1, "head")
		sphere(g, V(0, 1.86, -0.02), V(0.085, 0.04, 0.085), 1, "head")
	# arms
	for side in ["L", "R"]:
		var sx = -1.0 if side == "L" else 1.0
		var sh = JOINT["sh" + side]
		var el = JOINT["el" + side]
		var wr = V(0.25 * sx, 0.95, 0.0)
		var sl = sh.lerp(el, 0.45)
		sphere(g, sh, V(0.065, 0.07, 0.065), 3, "sh" + side)  # UI pass: contrast raglan sleeves like the kit sheets
		tube(g, sh, sl, V(0.058, 0, 0.058), 3, "sh" + side, false)
		tube(g, sh.lerp(el, 0.40), sh.lerp(el, 0.50), V(0.060, 0, 0.060), 3, "sh" + side, false)
		tube(g, sl, el, V(0.045, 0, 0.045), 0, "sh" + side)
		tube(g, el, wr, V(0.040, 0, 0.040), 0, "el" + side)
		sphere(g, wr + V(0, -0.04, 0), V(0.042, 0.05, 0.045), 0, "wr" + side)
	# legs
	for side in ["L", "R"]:
		var sx = -1.0 if side == "L" else 1.0
		var hp = JOINT["hip" + side]
		var kn = JOINT["kn" + side]
		var an = V(0.10 * sx, 0.10, 0.0)
		tube(g, hp, kn, V(0.088, 0, 0.088), 4, "hip" + side)  # UI pass C89: baggier trousers
		tube(g, kn, an, V(0.068, 0, 0.068), 4, "kn" + side)
		tube(g, hp + V(0.07 * sx, 0, 0), kn + V(0.07 * sx, 0, 0), V(0.016, 0, 0.016), 3, "hip" + side)  # UI pass C87: trim stripe down the outer trouser leg
		sphere(g, V(0.10 * sx, 0.055, 0.055), V(0.062, 0.056, 0.135), 5, "kn" + side)  # chunkier sneakers
		sphere(g, V(0.10 * sx, 0.018, 0.055), V(0.064, 0.014, 0.14), 3, "kn" + side)
	var hb = BONES.find("head")
	var pivot = Vector3(0, 1.58, 0)
	for vi in range(g.v.size()):
		if g.b[vi * 4] == hb:
			g.v[vi] = pivot + (g.v[vi] - pivot) * Vector3(1.22, 1.2, 1.2)
	var am = ArrayMesh.new()
	var arr = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = g.v
	arr[Mesh.ARRAY_NORMAL] = g.n
	arr[Mesh.ARRAY_COLOR] = g.c
	arr[Mesh.ARRAY_BONES] = g.b
	arr[Mesh.ARRAY_WEIGHTS] = g.w
	arr[Mesh.ARRAY_INDEX] = g.idx
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh_cache[cache_key] = am
	return am

# ---------- skeleton ----------
static func _grest(b: String) -> Vector3:
	return JOINT[b]

static func make_skeleton() -> Skeleton3D:
	var sk = Skeleton3D.new()
	sk.name = "Skeleton3D"
	for bn in BONES:
		sk.add_bone(bn)
	for bn in BONES:
		var i = BONES.find(bn)
		var p = PARENT[bn]
		var local = JOINT[bn]
		if p != "":
			sk.set_bone_parent(i, BONES.find(p))
			local = JOINT[bn] - JOINT[p]
		sk.set_bone_rest(i, Transform3D(Basis(), local))
	sk.reset_bone_poses()
	return sk

static func get_skin() -> Skin:
	if skin_cache == null:
		skin_cache = Skin.new()
		for i in range(BONES.size()):
			skin_cache.add_named_bind(BONES[i], Transform3D(Basis(), -JOINT[BONES[i]]))
	return skin_cache

# ---------- animation ----------
static func _pose_dict(d: Dictionary) -> Dictionary:
	var o = {}
	for b in BONES:
		o[b] = d.get(b, Vector3.ZERO)
	return o

# ---- per-shot bat clips (bat_<kind>): every shot has its own body and arm movement ----
# fields: cy/hy/fy spine yaw (coil, at impact, follow), sl spine pitch at impact, lh/hh/fh shoulder pitch
# (load, impact, follow), sy/sf shoulder yaw at impact and follow, el elbow at impact, kf/kb front/back knee,
# st front hip stride, dy crouch drop
const SHOT_CLIPS = {
	"drive": {"cy": 0.5, "hy": -0.3, "fy": -0.9, "sl": 0.3, "lh": -1.0, "hh": -1.45, "fh": -2.1, "sy": -0.3, "sf": -0.9, "el": -0.35, "kf": 0.6, "kb": 0.4, "st": -0.6, "dy": -0.12},
	"straight_drive": {"cy": 0.3, "hy": -0.05, "fy": -0.3, "sl": 0.3, "lh": -1.1, "hh": -1.5, "fh": -2.7, "sy": -0.1, "sf": -0.2, "el": -0.25, "kf": 0.8, "kb": 0.3, "st": -0.85, "dy": -0.12},
	"cover_drive": {"cy": 0.6, "hy": -0.55, "fy": -1.25, "sl": 0.25, "lh": -1.0, "hh": -1.4, "fh": -2.3, "sy": -0.7, "sf": -1.3, "el": -0.35, "kf": 0.85, "kb": 0.35, "st": -0.9, "dy": -0.14},
	"on_drive": {"cy": -0.1, "hy": 0.45, "fy": 0.95, "sl": 0.3, "lh": -1.0, "hh": -1.45, "fh": -2.4, "sy": 0.45, "sf": 1.1, "el": -0.35, "kf": 0.75, "kb": 0.3, "st": -0.7, "dy": -0.12},
	"cut": {"cy": 0.9, "hy": -0.55, "fy": -1.0, "sl": -0.1, "lh": -2.0, "hh": -1.3, "fh": -0.9, "sy": -0.6, "sf": -1.1, "el": -0.25, "kf": 0.3, "kb": 0.75, "st": 0.3, "dy": -0.1},
	"upper_cut": {"cy": 0.8, "hy": -0.4, "fy": -0.9, "sl": -0.25, "lh": -2.6, "hh": -1.9, "fh": -1.2, "sy": -0.5, "sf": -1.0, "el": -0.2, "kf": 0.2, "kb": 0.4, "st": 0.35, "dy": 0.05},
	"pull": {"cy": 0.7, "hy": 0.85, "fy": 1.6, "sl": -0.05, "lh": -1.4, "hh": -1.5, "fh": -1.6, "sy": 0.6, "sf": 1.4, "el": -0.3, "kf": 0.3, "kb": 0.7, "st": 0.2, "dy": -0.12},
	"hook": {"cy": 0.9, "hy": 0.9, "fy": 1.75, "sl": -0.3, "lh": -1.8, "hh": -2.3, "fh": -2.0, "sy": 0.7, "sf": 1.6, "el": -0.25, "kf": 0.3, "kb": 0.5, "st": 0.35, "dy": -0.05},
	"glance": {"cy": 0.1, "hy": 0.6, "fy": 0.85, "sl": 0.3, "lh": -1.1, "hh": -1.3, "fh": -1.1, "sy": 0.4, "sf": 0.6, "el": -0.6, "kf": 0.7, "kb": 0.3, "st": -0.6, "dy": -0.13},
	"sweep": {"cy": 0.4, "hy": 0.6, "fy": 1.3, "sl": 1.0, "lh": -0.7, "hh": -0.9, "fh": -1.2, "sy": 0.8, "sf": 1.5, "el": -0.4, "kf": 1.6, "kb": 1.45, "st": -1.2, "dy": -0.5},
	"reverse_sweep": {"cy": -0.2, "hy": -0.7, "fy": -1.4, "sl": 1.0, "lh": -0.7, "hh": -0.9, "fh": -1.1, "sy": -0.9, "sf": -1.6, "el": -0.4, "kf": 1.6, "kb": 1.45, "st": -1.2, "dy": -0.5},
	"scoop": {"cy": 0.0, "hy": 0.2, "fy": 0.4, "sl": -0.7, "lh": -0.6, "hh": -0.9, "fh": -2.9, "sy": 0.1, "sf": 0.3, "el": -0.3, "kf": 0.9, "kb": 1.15, "st": -0.4, "dy": -0.32},
	"helicopter": {"cy": 1.2, "hy": 0.0, "fy": -2.2, "sl": 0.1, "lh": -1.6, "hh": -1.5, "fh": -2.9, "sy": 0.0, "sf": -1.5, "el": -0.2, "kf": 0.6, "kb": 0.5, "st": -0.5, "dy": -0.12},
	"slog": {"cy": 0.9, "hy": 0.9, "fy": 1.55, "sl": 0.2, "lh": -2.4, "hh": -1.5, "fh": -2.0, "sy": 0.8, "sf": 1.5, "el": -0.2, "kf": 0.9, "kb": 0.5, "st": -0.8, "dy": -0.22},
	"loft": {"cy": 0.4, "hy": -0.2, "fy": -0.5, "sl": 0.1, "lh": -2.3, "hh": -1.6, "fh": -3.0, "sy": -0.2, "sf": -0.5, "el": -0.2, "kf": 0.5, "kb": 0.3, "st": -0.5, "dy": -0.08},
	"loft_cover": {"cy": 0.6, "hy": -0.6, "fy": -1.0, "sl": 0.1, "lh": -2.3, "hh": -1.5, "fh": -2.8, "sy": -0.6, "sf": -1.1, "el": -0.2, "kf": 0.5, "kb": 0.3, "st": -0.5, "dy": -0.08},
	"late_cut": {"cy": 0.5, "hy": -0.8, "fy": -1.2, "sl": 0.4, "lh": -1.2, "hh": -1.0, "fh": -0.8, "sy": -0.9, "sf": -1.2, "el": -0.5, "kf": 0.5, "kb": 0.7, "st": 0.1, "dy": -0.2},
	"fine_glance": {"cy": 0.1, "hy": 0.9, "fy": 1.2, "sl": 0.3, "lh": -1.1, "hh": -1.2, "fh": -1.0, "sy": 0.8, "sf": 1.0, "el": -0.7, "kf": 0.8, "kb": 0.3, "st": -0.6, "dy": -0.14},
	"flick": {"cy": 0.2, "hy": 0.8, "fy": 1.4, "sl": 0.1, "lh": -1.8, "hh": -1.6, "fh": -2.2, "sy": 0.5, "sf": 1.2, "el": -0.3, "kf": 0.6, "kb": 0.4, "st": -0.5, "dy": -0.1},
	"ramp": {"cy": -0.3, "hy": -0.1, "fy": 0.3, "sl": -0.35, "lh": -0.9, "hh": -1.1, "fh": -2.4, "sy": 0.0, "sf": 0.2, "el": -0.6, "kf": 0.5, "kb": 0.9, "st": -0.3, "dy": -0.28},
	"dab": {"cy": 0.0, "hy": 0.0, "fy": 0.0, "sl": 0.45, "lh": -0.8, "hh": -0.9, "fh": -0.9, "sy": 0.0, "sf": 0.0, "el": -0.8, "kf": 0.4, "kb": 0.4, "st": -0.2, "dy": -0.1},
	"lofted_on": {"cy": -0.1, "hy": 0.5, "fy": 1.0, "sl": 0.1, "lh": -2.3, "hh": -1.6, "fh": -2.9, "sy": 0.5, "sf": 1.0, "el": -0.2, "kf": 0.5, "kb": 0.3, "st": -0.5, "dy": -0.1},
	"defend": {"cy": 0.2, "hy": -0.05, "fy": -0.1, "sl": 0.55, "lh": -0.9, "hh": -1.2, "fh": -1.2, "sy": 0.0, "sf": 0.0, "el": -0.9, "kf": 0.9, "kb": 0.3, "st": -0.7, "dy": -0.18},
	"off_drive": {"cy": 0.45, "hy": -0.31, "fy": -0.71, "sl": 0.28, "lh": -1.13, "hh": -1.47, "fh": -2.43, "sy": -0.39, "sf": -0.72, "el": -0.23, "kf": 0.78, "kb": 0.32, "st": -0.76, "dy": -0.13},
	"square_drive": {"cy": 0.61, "hy": -0.67, "fy": -1.45, "sl": 0.24, "lh": -1.4, "hh": -1.42, "fh": -1.88, "sy": -0.9, "sf": -1.55, "el": -0.11, "kf": 0.75, "kb": 0.45, "st": -0.56, "dy": -0.11},
	"back_punch": {"cy": 0.48, "hy": -0.33, "fy": -0.61, "sl": -0.10, "lh": -1.33, "hh": -1.41, "fh": -1.58, "sy": -0.30, "sf": -0.55, "el": -0.51, "kf": 0.38, "kb": 0.74, "st": 0.26, "dy": -0.13},
	"paddle_sweep": {"cy": 0.24, "hy": 0.93, "fy": 1.12, "sl": 0.88, "lh": -0.81, "hh": -0.75, "fh": -0.91, "sy": 0.59, "sf": 1.00, "el": -0.68, "kf": 1.45, "kb": 1.48, "st": -1.18, "dy": -0.47},
}

static func _shot_clip(p: Dictionary) -> Animation:
	var keys = []
	var tt = p.get("times", [0.0, 0.12, 0.30, 0.50, 0.75])
	for i in range(5):
		var spy: float
		var shx: float
		var shy: float
		var lean: float
		var el: float
		var kf: float
		var dyy: float
		match i:
			0:
				spy = p.cy * 0.8; shx = p.lh * 0.9; shy = 0.15; lean = 0.22; el = -1.2; kf = 0.65; dyy = -0.14
			1:
				spy = p.cy; shx = p.lh; shy = 0.25; lean = 0.25; el = -1.3; kf = 0.7; dyy = -0.16
			2:
				spy = p.hy; shx = p.hh; shy = p.sy; lean = p.sl; el = p.el; kf = p.kf; dyy = p.dy
			3:
				spy = lerpf(p.hy, p.fy, 0.7); shx = lerpf(p.hh, p.fh, 0.6); shy = lerpf(p.sy, p.sf, 0.7); lean = p.sl * 0.7; el = -0.7; kf = p.kf * 0.8; dyy = p.dy * 0.8
			_:
				spy = p.fy; shx = p.fh; shy = p.sf; lean = p.sl * 0.5; el = -1.0; kf = p.kf * 0.6; dyy = p.dy * 0.6
		var pose := {"spine": V(lean, spy), "head": V(-0.1, -spy * 0.65), "shL": V(shx, shy + 0.15, 0.15), "shR": V(shx - 0.05, shy, -0.1), "elL": V(el), "elR": V(el - 0.05), "hipL": V(p.st * (0.4 if i < 2 else 1.0), spy * 0.2, -0.1), "hipR": V(0.15, spy * 0.2, 0.1), "knL": V(kf), "knR": V(p.kb), "y": dyy}
		var keys_by_beat: Dictionary = p.get("keys", {})
		if keys_by_beat.has(i):
			pose.merge(keys_by_beat[i], true)
		if p.get("two_hand", false) and i >= 2:
			match_grip_hand(pose, p.get("reverse_grip", false))
		keys.append([tt[i], pose])
	return _clip(keys, float(tt[4]), false)

# Fit the leading arm to the trail hand's bat grip in this keyed pose. Bone
# lengths stay fixed, so the solver never stretches an arm to reach the handle.
static func match_grip_hand(pose: Dictionary, reverse_grip: bool):
	var hips := Transform3D(Basis.from_euler(pose.get("hips", Vector3.ZERO)), JOINT.hips)
	var spine := hips * Transform3D(Basis.from_euler(pose.spine), JOINT.spine - JOINT.hips)
	var pivot := spine * Transform3D(Basis.from_euler(pose.shL), JOINT.shL - JOINT.spine)
	var trail := spine * Transform3D(Basis.from_euler(pose.shR), JOINT.shR - JOINT.spine)
	var fore := trail * Transform3D(Basis.from_euler(pose.elR), JOINT.elR - JOINT.shR)
	var bat_basis := fore.basis * Basis.from_euler(pose.get("bat", BAT_REST))
	var wrist := fore * Vector3(0.0, -0.30, 0.0) + bat_basis.z * (-0.075 if reverse_grip else 0.075)
	var upper: float = JOINT.shL.distance_to(JOINT.elL)
	var lower := 0.30
	var toward: Vector3 = wrist - pivot.origin
	var reach := clampf(toward.length(), 0.08, upper + lower - 0.008)
	var axis := toward.normalized()
	var p0 := (upper * upper + reach * reach - lower * lower) / (2.0 * reach)
	var hint: Vector3 = pivot.basis * (JOINT.elL - JOINT.shL)
	var side := (hint - axis * hint.dot(axis)).normalized()
	if side.length_squared() < 0.5:
		side = axis.cross(Vector3.FORWARD).normalized()
	var shoulder_dir := (axis * p0 + side * sqrt(maxf(0.0, upper * upper - p0 * p0))).normalized()
	var shoulder_basis := Basis(Quaternion(hint.normalized(), shoulder_dir)) * pivot.basis
	var elbow_pos := pivot.origin + shoulder_dir * upper
	var elbow_dir := (pivot.origin + axis * reach - elbow_pos).normalized()
	var elbow_ref := -shoulder_basis.y
	var elbow_basis := Basis(Quaternion(elbow_ref, elbow_dir)) * shoulder_basis
	pose.shL = (spine.basis.inverse() * shoulder_basis).get_euler()
	pose.elL = (shoulder_basis.inverse() * elbow_basis).get_euler()

const BOWL_ACTIONS := {
	"fast":     [1.35, -15.4, 0.32, 0.91, 147.0],
	"seam":     [1.34, -15.0, 0.32, 0.87, 133.0],
	"swing_in": [1.38, -14.8, 0.32, 0.83, 131.0],
	"swing_out":[1.38, -14.8, 0.32, 0.83, 131.0],
	"yorker":   [1.35, -15.4, 0.278, 0.91, 143.0],
	"bouncer":  [1.35, -15.4, 0.369, 0.91, 146.0],
	"slower":   [1.36, -14.0, 0.309, 0.76, 108.0],
	"knuckle":  [1.38, -13.8, 0.322, 0.73, 102.0],
	"offspin":  [1.21, -11.0, 0.29, 0.59, 84.0],
	"legspin":  [1.23, -11.25, 0.32, 0.61, 85.0],
	"googly":   [1.23, -11.25, 0.32, 0.61, 86.0],
	"doosra":   [1.22, -11.0, 0.30, 0.57, 83.0],
	"carrom":   [1.22, -11.0, 0.315, 0.56, 87.0],
}

static func bowl_style(key: String, speed := 0.0, variant := 0) -> Dictionary:
	var t := key if BOWL_ACTIONS.has(key) else "fast"
	var a: Array = BOWL_ACTIONS[t]
	var spin := t in ["offspin", "legspin", "googly", "doosra", "carrom"]
	var pace := clampf(speed / float(a[4]), 0.77, 1.19) if speed > 0.0 else 1.0
	return {"run": "runup_" + t, "bowl": "bowl_" + t, "dur": float(a[0]) / sqrt(pace), "z0": float(a[1]), "release": float(a[2]),
		"rs": pace, "stride": posmod(variant, 3), "spin": spin, "gait_cycle": float(a[3])}

static func approach_alpha(u: float, spin: bool) -> float:
	return (0.67 * u + 0.33 * u * u) if spin else (0.20 * u + 0.54 * u * u + 0.26 * u * u * u)

static func release_target(key: String) -> Vector3:
	match key:
		"yorker": return V(0.66, 1.58, 0.38)
		"slower": return V(0.71, 1.71, 0.32)
		"knuckle": return V(0.50, 1.84, 0.38)
		"bouncer": return V(0.25, 2.92, 0.31)
		"offspin": return V(0.33, 2.28, 0.32)
		"legspin", "googly": return V(0.39, 2.31, 0.30)
		"carrom": return V(0.59, 2.13, 0.29)
		"doosra": return V(0.48, 2.22, 0.32)
		"swing_in": return V(0.30, 2.42, 0.37)
		"swing_out": return V(0.45, 2.41, 0.40)
		"seam": return V(0.28, 2.46, 0.37)
		_: return V(0.26, 2.78, 0.36)

# Inverse-chain aim: solve shoulder and elbow to place the animated held ball at release.
# Both hands stay in the original mesh; the right wrist rotates independently.
static func fit_bowling_hand(pose: Dictionary, target: Vector3, wrist: Vector3) -> Dictionary:
	var hips := Transform3D(Basis.from_euler(pose.get("hips", Vector3.ZERO)), JOINT.hips + V(float(pose.get("x",0.0)),float(pose.get("y",0.0)),float(pose.get("z",0.0))))
	var spine := hips * Transform3D(Basis.from_euler(pose.get("spine", Vector3.ZERO)), JOINT.spine - JOINT.hips)
	var arm: Transform3D = spine * Transform3D(Basis.IDENTITY, JOINT.shR - JOINT.spine)
	var ray := target / SCALE - arm.origin
	var upper: Vector3 = JOINT.elR - JOINT.shR
	var lower: Vector3 = JOINT.wrR - JOINT.elR + Basis.from_euler(wrist) * V(-0.095,-0.06,0.07)
	var u := upper.length()
	var l := lower.length()
	var d := clampf(ray.length(), absf(u-l) + 0.015, u+l-0.005)
	var aim := ray.normalized()
	var bend := (Vector3.RIGHT - aim * aim.x).normalized()
	var along := (u*u + d*d - l*l) / (2.0*d)
	var elbow_dir := aim * along + bend * sqrt(maxf(0.0,u*u-along*along))
	var upper_basis := Basis(Quaternion(upper.normalized(),elbow_dir.normalized()))
	var fore_basis := Basis(Quaternion(lower.normalized(),(aim*d-elbow_dir).normalized()))
	return pose.merged({"shR": (spine.basis.inverse()*upper_basis).get_euler(),
		"elR": (upper_basis.inverse()*fore_basis).get_euler(), "wrR": wrist},true)

static func _clip(keys: Array, length: float, loop: bool) -> Animation:
	# keys: [[t, {bone: euler, "y": hips_y_delta}], ...]
	var a = Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var tr = {}
	for b in BONES:
		var t = a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(t, NodePath("Skeleton3D:" + b))
		tr[b] = t
	var tb = a.add_track(Animation.TYPE_ROTATION_3D)
	a.track_set_path(tb, NodePath("Skeleton3D/BatGrip/Bat"))
	var tp = a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(tp, NodePath("Skeleton3D:hips"))
	for k in keys:
		var t: float = k[0]
		var d: Dictionary = k[1]
		for b in BONES:
			var e: Vector3 = d.get(b, Vector3.ZERO)
			a.rotation_track_insert_key(tr[b], t, Quaternion.from_euler(e))
		var dy: float = d.get("y", 0.0)
		var dz: float = d.get("z", 0.0)
		var dx: float = d.get("x", 0.0)
		a.position_track_insert_key(tp, t, JOINT["hips"] + Vector3(dx, dy, dz))
		a.rotation_track_insert_key(tb, t, Quaternion.from_euler(d.get("bat", BAT_REST)))
	return a

static func V(x: float, y := 0.0, z := 0.0) -> Vector3:
	return Vector3(x, y, z)

static func common_anims() -> AnimationLibrary:
	# Clips only target the shared skeleton/bat topology. Playback and poses stay per rig.
	if shared_anims == null: shared_anims = build_anims()
	return shared_anims

static func build_anims() -> AnimationLibrary:
	var lib = AnimationLibrary.new()
	# idle: relaxed, breathing, arms slightly bent
	var ik = []
	for i in range(5):
		var s = sin(i / 4.0 * TAU)
		ik.append([i * 0.5, {"spine": V(0.03 * s, 0.04 * s), "head": V(-0.02 * s, -0.05 * s), "shL": V(0.06, 0, 0.10), "shR": V(0.06, 0, -0.10), "elL": V(-0.18), "elR": V(-0.18), "hipL": V(-0.04), "hipR": V(-0.04), "knL": V(0.08), "knR": V(0.08), "y": -0.02 + 0.004 * s}])
	lib.add_animation("idle", _clip(ik, 2.0, true))
	# Toe on the crease, side-on hips and shoulders, head turned back toward the bowler.
	var grounded = {"hips": V(0, 1.16), "spine": V(0.55, 0.10, -0.58), "head": V(0.441, -1.289, 0.685),
		"shR": V(-0.398, -0.10, 0.242), "elR": V(-0.07), "shL": V(-0.163, -0.22, 0.985), "elL": V(-0.008),
		"hipL": V(-0.30, 0, -0.13), "hipR": V(-0.08, 0, 0.13), "knL": V(0.49), "knR": V(0.22),
		"bat": V(1.312, 0.955, 0.828), "y": -0.038}
	var light_heel = grounded.merged({"hipR": V(-0.12, 0, 0.20), "knR": V(0.53)}, true)
	lib.add_animation("bat_idle", _clip([[0.0, grounded], [0.67, light_heel], [1.34, grounded]], 1.34, true))
	# Preserve the individual stance aliases with different weight shifts, all bat-down.
	var open_heel = grounded.merged({"hipL": V(-0.27, 0, -0.16), "knL": V(0.51)}, true)
	lib.add_animation("bat_idle_open", _clip([[0.0, grounded], [0.78, open_heel], [1.56, grounded]], 1.56, true))
	lib.add_animation("bat_idle_crouch", _clip([[0.0, light_heel], [0.59, grounded], [1.18, light_heel]], 1.18, true))
	var lift = grounded.merged({"spine": V(0.52, 0.10, -0.47), "shR": V(-0.006, -0.009, 0.131), "elR": V(-0.721),
		"shL": V(-0.130, -0.183, 0.964), "elL": V(-0.012), "bat": V(1.408, 2.226, 2.10)}, true)
	var taps := [[0.0, grounded]]
	for t in BAT_TAP_MARKS:
		taps.append([t - 0.10, lift])
		taps.append([t, grounded])
	taps.append([1.0, grounded])
	lib.add_animation("bat_tap", _clip(taps, 1.0, false))
	var gather = grounded.merged({"spine": V(0.44, 0.11, -0.32), "shR": V(0.12, 0.018, 0.137), "elR": V(-0.822),
		"shL": V(-0.102, -0.132, 0.837), "elL": V(-0.012), "bat": V(0.696, 1.318, 1.428)}, true)
	var set = grounded.merged({"spine": V(0.34, 0.18, -0.22), "head": V(0.177, -1.368, 0.377),
		"shR": V(0.376, 0.016, 0.019), "elR": V(-1.302), "shL": V(-0.154, -0.156, 0.743), "elL": V(-0.010),
		"hipL": V(-0.20, 0, -0.18), "hipR": V(-0.05, 0, 0.19), "knL": V(0.41), "knR": V(0.19),
		"x": -0.075, "z": -0.085, "bat": V(-0.438, 0.797, 2.563)}, true)
	var step_pose = gather.merged({"hipR": V(-0.17, 0, 0.26), "knR": V(0.45), "x": -0.025, "z": -0.045}, true)
	# Keep the sightline fixed while the blade completes the gather.
	var steady := set.merged({"head": V(0.177, -1.368, 0.377)}, true)
	var plant := step_pose.merged({"head": V(0.366, -1.301, 0.529)}, true)
	lib.add_animation("bat_trigger", _clip([[0.0, grounded], [0.13, plant], [0.26, steady], [0.50, steady]], 0.50, false))
	var scratch := grounded.merged({"x": 0.035, "z": -0.08}, true)
	lib.add_animation("bat_guard", _clip([[0.0, lift], [0.23, grounded], [0.44, scratch], [0.63, grounded]], 0.63, false))
	var glove := grounded.merged({"shR": V(-0.10, 0.10, 0.23), "elR": V(-0.90), "shL": V(-0.38, -0.22, 1.0), "elL": V(-0.38), "head": V(0.57, -1.23, 0.57)}, true)
	var helmet := grounded.merged({"shL": V(-1.50, -0.50, 0.62), "elL": V(-1.38), "head": V(0.44, -1.15, 0.60)}, true)
	lib.add_animation("bat_check_glove", _clip([[0.0, grounded], [0.27, glove], [0.52, glove], [0.82, grounded]], 0.82, false))
	lib.add_animation("bat_check_helmet", _clip([[0.0, grounded], [0.26, helmet], [0.55, helmet], [0.88, grounded]], 0.88, false))
	var wet_in := grounded.merged({"shR": V(-0.46, -0.84, 0.94), "elR": V(-1.39), "shL": V(-0.58, 0.23, 0.99), "elL": V(-0.45), "head": V(0.76, -1.03, 0.56), "bat": V(0.85, 0.55, -0.30)}, true)
	var wet_out := wet_in.merged({"shR": V(-0.44, -0.55, 0.77), "elR": V(-0.98)}, true)
	lib.add_animation("bat_wet_wipe", _clip([[0.0, grounded], [0.19, wet_in], [0.39, wet_out], [0.65, grounded]], 0.65, false))
	lib.add_animation("bat_backup_ready", _clip([[0.0, grounded], [0.68, grounded]], 0.68, true))
	# Boundary flourish remains separate from the pre-delivery routine.
	lib.add_animation("bat_twirl", _clip([
		[0.0, grounded],
		[0.22, {"shR": V(-1.5, 0.35, -0.2), "elR": V(-0.8)}],
		[0.5, {"shR": V(-1.15, 0.7, 0.35), "elR": V(-1.6), "head": V(-0.12, -0.2)}],
		[0.72, {"shR": V(-1.0, -0.1, -0.1), "elR": V(-1.25)}],
		[0.9, grounded]], 0.9, false))
	# #115: keeper appeal, both arms shoot up
	lib.add_animation("throw", _clip([
		[0.0, {"spine": V(0.1, 0.0)}],
		[0.18, {"spine": V(0.12, -0.35), "shR": V(-0.5, 0.55, -0.35), "elR": V(-1.5)}],
		[0.38, {"spine": V(0.14, 0.3), "shR": V(-2.3, -0.4, 0.0), "elR": V(-0.15)}],
		[0.6, {"spine": V(0.1, 0.1), "shR": V(-0.9, -0.25, 0.1), "elR": V(-0.5)}]], 0.6, false))
	# #121: one arm straight up for the milestone high-five
	lib.add_animation("highfive", _clip([
		[0.0, {"spine": V(0.1, 0.0)}],
		[0.2, {"spine": V(-0.06, 0.0), "shR": V(-2.95, 0.0, -0.12), "elR": V(-0.05), "y": 0.04}],
		[0.5, {"spine": V(-0.06, 0.0), "shR": V(-2.9, 0.0, -0.12), "elR": V(-0.05), "y": 0.04}],
		[0.7, {"spine": V(0.1, 0.0), "shR": V(-0.2, 0.0, -0.05), "elR": V(-0.3)}]], 0.7, false))
	# #209: bowler wipes his brow on hot afternoons - right forearm across the face, small rub
	lib.add_animation("wipe", _clip([
		[0.0, {"spine": V(0.12, 0.0)}],
		[0.28, {"spine": V(0.14, 0.05), "head": V(0.12, 0.0), "shR": V(-1.9, 0.35, -0.5), "elR": V(-2.4)}],
		[0.5, {"spine": V(0.14, 0.05), "head": V(0.12, 0.0), "shR": V(-1.82, 0.28, -0.5), "elR": V(-2.3)}],
		[0.66, {"spine": V(0.14, 0.05), "head": V(0.12, 0.0), "shR": V(-1.9, 0.35, -0.5), "elR": V(-2.4)}],
		[1.0, {"spine": V(0.1, 0.0), "shR": V(-0.2, 0.0, -0.05), "elR": V(-0.3)}]], 1.0, false))
	# #247: keeper points into the field to move a fielder - rises out of his crouch, one arm out horizontal, hold, back down
	lib.add_animation("point", _clip([
		[0.0, {"spine": V(0.45, 0.0), "y": -0.3}],
		[0.22, {"spine": V(0.08, -0.15), "head": V(-0.1, -0.25), "shR": V(-1.55, 0.25, -0.1), "elR": V(-0.06), "shL": V(-0.4, 0, 0.15), "elL": V(-0.5), "hipL": V(-0.15), "hipR": V(-0.15), "knL": V(0.25), "knR": V(0.25), "y": -0.03}],
		[0.66, {"spine": V(0.08, -0.15), "head": V(-0.1, -0.25), "shR": V(-1.5, 0.28, -0.1), "elR": V(-0.05), "shL": V(-0.4, 0, 0.15), "elL": V(-0.5), "hipL": V(-0.15), "hipR": V(-0.15), "knL": V(0.25), "knR": V(0.25), "y": -0.03}],
		[0.95, {"spine": V(0.45, 0.0), "y": -0.3}]], 0.95, false))
	# #249: keeper claps his gloves in encouragement after a dot ball - rises, hands meet in front twice, back to the crouch
	lib.add_animation("clap", _clip([
		[0.0, {"spine": V(0.45, 0.0), "y": -0.3}],
		[0.18, {"spine": V(0.15, 0.0), "shL": V(-1.1, 0.0, 0.55), "shR": V(-1.1, 0.0, -0.55), "elL": V(-0.7), "elR": V(-0.7), "y": -0.05}],
		[0.32, {"spine": V(0.15, 0.0), "shL": V(-1.35, 0.0, 0.24), "shR": V(-1.35, 0.0, -0.24), "elL": V(-0.5), "elR": V(-0.5), "y": -0.05}],
		[0.44, {"spine": V(0.15, 0.0), "shL": V(-1.1, 0.0, 0.55), "shR": V(-1.1, 0.0, -0.55), "elL": V(-0.7), "elR": V(-0.7), "y": -0.05}],
		[0.58, {"spine": V(0.15, 0.0), "shL": V(-1.35, 0.0, 0.24), "shR": V(-1.35, 0.0, -0.24), "elL": V(-0.5), "elR": V(-0.5), "y": -0.05}],
		[0.8, {"spine": V(0.45, 0.0), "y": -0.3}]], 0.8, false))
	# #251: standing umpire waves a four - right arm sweeps horizontally across the body, twice, then back down
	lib.add_animation("signal_four", _clip([
		[0.0, {"spine": V(0.1, 0.0)}],
		[0.2, {"shR": V(-1.55, -0.95, -0.1), "elR": V(-0.08)}],
		[0.45, {"shR": V(-1.55, 0.95, -0.1), "elR": V(-0.08)}],
		[0.7, {"shR": V(-1.55, -0.95, -0.1), "elR": V(-0.08)}],
		[1.0, {"spine": V(0.1, 0.0), "shR": V(-0.2, 0.0, -0.05), "elR": V(-0.3)}]], 1.0, false))
	lib.add_animation("appeal", _clip([
		[0.0, {"spine": V(0.15, 0.1), "y": -0.1}],
		[0.22, {"spine": V(-0.12, 0.05), "shL": V(-2.7, 0.0, 0.35), "shR": V(-2.7, 0.0, -0.35), "elL": V(-0.1), "elR": V(-0.1), "y": 0.05}],
		[0.55, {"spine": V(-0.1, 0.05), "shL": V(-2.6, 0.0, 0.35), "shR": V(-2.6, 0.0, -0.35), "y": 0.05}],
		[0.8, {"spine": V(0.1, 0.1), "shL": V(-1.6, 0.0, 0.3), "shR": V(-1.6, 0.0, -0.3), "y": -0.05}]], 0.8, false))
	var wide_pose := {"shR": V(0,0,1.47),"shL": V(0,0,-1.47),"elR": V(-0.05),"elL": V(-0.05)}
	var no_ball_pose := {"shR": V(0,0,1.47),"elR": V(-0.05),"elL": V(-0.12)}
	var leg_bye_pose := {"spine": V(0.25,0,0.07),"hipR": V(-1.05),"knR": V(1.76),"shR": V(-0.73,0,0.05),"elR": V(-0.23),"head": V(0.3),"y": -0.06}
	var dead_pose := {"shR": V(-0.91,0,-0.29),"shL": V(-0.91,0,0.29),"elR": V(-0.52),"elL": V(-0.52)}
	for cue in [["signal_wide",wide_pose],["signal_no_ball",no_ball_pose],["signal_leg_bye",leg_bye_pose],["signal_dead",dead_pose]]:
		lib.add_animation(cue[0],_clip([[0.0,{}],[0.19,cue[1]],[0.80,cue[1]],[1.03,{}]],1.03,false))
	lib.add_animation("signal_out", _clip([
		[0.0, {}], [0.20, {"shR": V(-2.9,0.07,-0.22), "elR": V(-0.10)}],
		[0.78, {"shR": V(-2.9,0.07,-0.22), "elR": V(-0.10)}], [0.94, {}]], 0.94, false))
	lib.add_animation("signal_not_out", _clip([
		[0.0, {"head": V(0)}], [0.14, {"head": V(0,-0.36)}],
		[0.25, {"head": V(0,0.41)}], [0.36, {"head": V(0,-0.25)}],
		[0.52, {"head": V(0)}]], 0.52, false))
	lib.add_animation("break_wicket", _clip([
		[0.0, {"spine": V(0.27), "shR": V(-0.78,0,-0.15), "elR": V(-0.47), "y": -0.16}],
		[0.22, {"spine": V(0.45), "shR": V(-1.45,0,-0.10), "elR": V(-0.10), "knL": V(0.4), "knR": V(0.46), "y": -0.18}],
		[0.45, {"spine": V(0.24), "shR": V(-0.8,0,-0.12), "elR": V(-0.35), "y": -0.10}]], 0.45, false))
	# run
	var rk = []
	for i in range(9):
		var p = i / 8.0 * TAU
		var c = cos(p)
		var s = sin(p)
		rk.append([i * 0.075, {"hipL": V(-0.9 * s), "hipR": V(0.9 * s), "knL": V(0.25 + 1.0 * maxf(0.0, c)), "knR": V(0.25 + 1.0 * maxf(0.0, -c)), "shL": V(0.8 * s, 0, 0.12), "shR": V(-0.8 * s, 0, -0.12), "elL": V(-1.25), "elR": V(-1.25), "spine": V(0.2, 0.18 * s), "head": V(-0.1, -0.12 * s), "y": -0.07 + 0.04 * absf(c)}])
	lib.add_animation("run", _clip(rk, 0.6, true))
	# Short relaxed steps close to the ball, then a distinct long-stride chase.
	for sprint: bool in [false, true]:
		var gait := []
		var period := 0.49 if sprint else 0.96
		for i in range(9):
			var phase := i / 8.0 * TAU
			var step := sin(phase)
			var gait_lift := cos(phase)
			var leg := (1.02 if sprint else 0.40) * step
			var arm := (0.91 if sprint else 0.33) * step
			gait.append([i * period / 8.0, {"spine": V(0.37 if sprint else 0.07, 0.14 * step), "head": V(-0.16 if sprint else -0.045),
				"hipL": V(-leg), "hipR": V(leg), "knL": V(0.16 + (1.22 if sprint else 0.46) * maxf(0.0, gait_lift)), "knR": V(0.16 + (1.22 if sprint else 0.46) * maxf(0.0, -gait_lift)),
				"shL": V(arm, 0, 0.12), "shR": V(-arm, 0, -0.12), "elL": V(-1.12 if sprint else -0.34), "elR": V(-1.12 if sprint else -0.34), "y": (-0.15 if sprint else -0.043) + (0.11 if sprint else 0.025) * absf(gait_lift)}])
		lib.add_animation("field_sprint" if sprint else "field_walk", _clip(gait, period, true))
	var pickup_still := {"y": -0.49, "spine": V(0.94, 0.1), "head": V(0.13, -0.1), "hipL": V(-0.72, 0, -0.15), "hipR": V(-0.55, 0, 0.13), "knL": V(1.17), "knR": V(1.21), "shL": V(0.35, 0.12, 0.15), "shR": V(0.05, -0.10, -0.12), "elR": V(-0.17), "elL": V(-0.33), "z": 0.13}
	var pickup_attack := {"y": -0.50, "hips": V(0.13, 0.32, 0.18), "spine": V(0.92, -0.08, 0.21), "head": V(0.28, -0.11), "hipL": V(-0.97, -0.08, -0.17), "hipR": V(0.23, 0.19, 0.11), "knL": V(1.31), "knR": V(1.05), "shL": V(-0.64, 0.10, 0.64), "shR": V(0.13, -0.17, -0.11), "elR": V(-0.15), "elL": V(-0.64), "x": 0.13, "z": 0.28}
	var barrier := {"y": -0.46, "hips": V(0.0, 0.24), "spine": V(0.67, -0.21, -0.12), "head": V(0.21, 0.19), "hipL": V(-1.30, 0, -0.49), "hipR": V(0.17, 0.01, 0.38), "knL": V(1.36), "knR": V(1.69), "shL": V(0.17, 0.12, 0.25), "shR": V(0.21, -0.09, -0.13), "elR": V(-0.12), "elL": V(-0.28), "z": 0.19}
	for pair in [["field_collect", pickup_still], ["field_attack", pickup_attack], ["field_barrier", barrier]]:
		var field_gather: Dictionary = pair[1]
		lib.add_animation(pair[0], _clip([[0.0, {"spine": V(0.25), "knL": V(0.35), "knR": V(0.23), "y": -0.07}],
			[0.15, field_gather.merged({"y": -0.29, "elR": V(-0.46)}, true)], [0.28, field_gather],
			[0.49, {"spine": V(0.20, -0.14), "shR": V(-0.7, 0.2, -0.12), "elR": V(-1.25), "shL": V(-0.35, 0.02, 0.14), "elL": V(-0.74), "knL": V(0.26), "knR": V(0.20), "y": -0.055}]], 0.49, false))
	lib.add_animation("keeper_take", _clip([
		[0.0, {"spine": V(0.45), "shL": V(-0.53, 0.09, 0.11), "shR": V(-0.53, -0.09, -0.11), "elL": V(-0.48), "elR": V(-0.48), "knL": V(0.70), "knR": V(0.70), "y": -0.21}],
		[0.24, {"spine": V(0.62), "shL": V(-0.58, 0.02, -0.11), "shR": V(-0.58, -0.02, 0.09), "elL": V(-0.54), "elR": V(-0.54), "hipL": V(-0.56), "hipR": V(-0.52), "knL": V(1.08), "knR": V(1.06), "y": -0.29, "z": 0.13}],
		[0.43, {"spine": V(0.18), "shL": V(-0.60, 0.11, 0.19), "shR": V(-0.62, -0.08, -0.12), "elL": V(-1.29), "elR": V(-1.35), "hipL": V(-0.05), "hipR": V(-0.03), "knL": V(0.27), "knR": V(0.26), "y": -0.06}]], 0.44, false))
	# bat swing (one shot): coil, swing through, follow through
	var sk = [
		[0.0, {"spine": V(0.22, 0.55), "head": V(-0.12, -0.45), "shL": V(-1.0, 0.2, 0.15), "shR": V(-1.0, -0.1, -0.1), "elL": V(-1.2), "elR": V(-1.25), "hipL": V(-0.45, 0, -0.1), "hipR": V(-0.2, 0, 0.1), "knL": V(0.65), "knR": V(0.4), "y": -0.16}],
		[0.12, {"spine": V(0.25, 0.8), "head": V(-0.12, -0.7), "shL": V(-0.9, 0.3, 0.15), "shR": V(-0.9, 0.0, -0.1), "elL": V(-1.3), "elR": V(-1.3), "hipL": V(-0.5, 0, -0.1), "hipR": V(-0.15, 0, 0.1), "knL": V(0.7), "knR": V(0.45), "y": -0.18}],
		[0.30, {"spine": V(0.2, -0.35), "head": V(-0.1, 0.1), "shL": V(-1.45, -0.3, 0.1), "shR": V(-1.5, -0.4, -0.1), "elL": V(-0.35), "elR": V(-0.3), "hipL": V(-0.55, 0.2, -0.1), "hipR": V(0.1, 0.2, 0.1), "knL": V(0.5), "knR": V(0.5), "y": -0.14}],
		[0.50, {"spine": V(0.1, -1.0), "head": V(-0.05, 0.6), "shL": V(-1.9, -0.9, 0.1), "shR": V(-1.8, -1.0, -0.1), "elL": V(-0.8), "elR": V(-0.9), "hipL": V(-0.5, 0.4, -0.1), "hipR": V(0.15, 0.5, 0.1), "knL": V(0.4), "knR": V(0.35), "y": -0.1}],
		[0.75, {"spine": V(0.05, -1.15), "head": V(0, 0.7), "shL": V(-2.2, -1.0, 0.1), "shR": V(-2.0, -1.1, -0.1), "elL": V(-1.1), "elR": V(-1.2), "hipL": V(-0.45, 0.5, -0.1), "hipR": V(0.2, 0.6, 0.1), "knL": V(0.35), "knR": V(0.25), "y": -0.08}],
	]
	lib.add_animation("swing", _clip(sk, 0.75, false))
	var execution_keys := {
		# Cover hits around the ball, reaching into a deep, braced front knee.
		"cover_drive": {1:{"x": -0.04, "z": 0.08}, 2:{"bat": V(0.712, 2.253, 1.378), "x": -0.18, "z": 0.21, "y": -0.27, "knL": V(1.12), "hipL": V(-1.0, 0.08, -0.12), "hipR": V(0.26, -0.15, 0.1), "shL": V(-1.34, -0.56, 0.19), "shR": V(-1.38, -0.61, -0.07)}, 3:{"bat": V(0.646, 1.296, 0.486), "x": -0.20, "z": 0.19, "y": -0.23, "knL": V(0.97)}, 4:{"bat": V(0.646, 1.296, 0.486), "x": -0.17, "z": 0.18, "y": -0.14}},
		# Off drive is narrower and more upright, with a compact finish.
		"off_drive": {2:{"bat": V(1.226, 2.399, 1.831), "x": -0.08, "z": 0.17, "y": -0.13, "elR": V(-0.09), "elL": V(-0.24), "shR": V(-1.22, -0.23, -0.09), "shL": V(-1.24, -0.18, 0.13)}, 3:{"bat": V(0.688, 0.863, -1.466), "z": 0.15, "elR": V(-0.33), "shR": V(-1.61, -0.43, -0.08)}, 4:{"bat": V(0.688, 0.863, -1.466), "z": 0.14, "shR": V(-1.83, -0.52, -0.08)}},
		# On drive keeps the front shoulder closed before following through to mid-on.
		"on_drive": {1:{"spine": V(0.18, 0.19, -0.12)}, 2:{"bat": V(0.980, 3.072, -2.397), "x": 0.14, "z": 0.15, "head": V(-0.04, -0.49, 0.1), "shR": V(-1.25, 0.31, -0.15), "shL": V(-1.18, 0.44, 0.14)}, 3:{"bat": V(0.877, -2.211, -0.997), "x": 0.16, "z": 0.12, "spine": V(0.16, 0.74, 0.15)}, 4:{"bat": V(0.877, -2.211, -0.997), "x": 0.15, "z": 0.10}},
		# Square drive carries the hips to the wide ball and releases both elbows.
		"square_drive": {1:{"x": -0.15, "z": 0.04}, 2:{"bat": V(1.260, 0.581, -0.782), "x": -0.32, "z": 0.17, "y": -0.15, "hipL": V(-0.68, -0.26, -0.30), "hipR": V(0.18, 0.0, 0.18), "shR": V(-1.34, -0.74, -0.17), "shL": V(-1.35, -0.66, 0.15), "elR": V(-0.04)}, 3:{"bat": V(0.823, 1.690, 0.920), "x": -0.34, "z": 0.15}, 4:{"bat": V(0.823, 1.690, 0.920), "x": -0.29, "z": 0.12}},
		# Back-foot punch stops at shoulder height rather than spilling into a drive.
		"back_punch": {1:{"x": -0.04, "z": -0.11}, 2:{"bat": V(1.267, 0.462, -1.993), "x": -0.12, "z": -0.21, "y": -0.14, "spine": V(-0.17, -0.28, 0.05), "shR": V(-1.45, -0.38, 0.01), "shL": V(-1.49, -0.24, 0.18), "elR": V(-0.48), "hipR": V(0.47, 0.06, 0.13)}, 3:{"bat": V(1.204, 1.728, -0.374), "x": -0.12, "z": -0.19, "shR": V(-1.56, -0.45, 0.04), "elR": V(-0.60)}, 4:{"bat": V(1.204, 1.728, -0.374), "x": -0.08, "z": -0.14, "shR": V(-1.44, -0.42, 0.04), "elR": V(-0.65)}},
		# Square cut rolls the face down across a planted, loaded back foot.
		"cut": {1:{"x": -0.10, "z": -0.11}, 2:{"bat": V(1.082, -2.348, 1.706), "x": -0.27, "z": -0.16, "spine": V(-0.22, -0.46, -0.10), "shR": V(-1.48, -0.73, -0.20), "shL": V(-1.49, -0.55, 0.14), "elR": V(-0.13), "knR": V(0.84)}, 3:{"bat": V(0.744, 3.027, 0.842), "x": -0.29, "z": -0.17, "spine": V(-0.08, -0.97, -0.06)}, 4:{"bat": V(0.744, 3.027, 0.842), "x": -0.23, "z": -0.12}},
		# Let the ball travel deeper and use an open face; wrists give rather than whip.
		"late_cut": {1:{"x": -0.08, "z": -0.19}, 2:{"bat": V(0.429, -2.773, 2.377), "x": -0.16, "z": -0.34, "y": -0.22, "spine": V(0.37, -0.56, -0.15), "shR": V(-0.96, -0.50, -0.19), "shL": V(-1.05, -0.43, 0.15), "elR": V(-0.64)}, 3:{"bat": V(0.739, -2.508, 2.024), "x": -0.15, "z": -0.33, "shR": V(-0.88, -0.66, -0.11), "elR": V(-0.76)}, 4:{"bat": V(0.739, -2.508, 2.024), "x": -0.13, "z": -0.30}},
		# Pull starts at the hips, then the shoulders and bat wrap through square leg.
		"pull": {1:{"z": -0.13, "spine": V(-0.11, -0.52, 0.06)}, 2:{"bat": V(1.207, 2.324, -1.978), "x": 0.11, "z": -0.17, "hips": V(0.04, 0.43, 0.06), "spine": V(-0.12, 0.49, 0.11), "shR": V(-1.51, 0.43, -0.17), "shL": V(-1.53, 0.57, 0.16), "elR": V(-0.10), "hipR": V(0.29, 0.05, 0.16)}, 3:{"bat": V(0.085, -2.202, -0.604), "x": 0.16, "z": -0.15, "hips": V(0.05, 0.66, 0.06), "spine": V(-0.08, 0.94, 0.14)}, 4:{"bat": V(0.085, -2.202, -0.604), "x": 0.15, "z": -0.10, "hips": V(0.04, 0.72, 0.03)}},
		# The hook gets the head inside the line before pivoting above the shoulder.
		"hook": {1:{"x": -0.10, "z": -0.10, "hips": V(0.03,-0.27,-0.08), "spine": V(-0.15,-0.37,-0.22), "head": V(-0.32,0.24,-0.07)}, 2:{"bat": V(1.026, 2.572, -1.487), "x": -0.10, "z": -0.19, "y": -0.033, "hips": V(0.02,0.55,-0.16), "spine": V(-0.18,0.62,-0.11), "head": V(-0.29,-0.57,0.08), "shR": V(-1.98,0.47,-0.02), "elR": V(-0.45), "hipR": V(0.17,0.2,0.25), "knR": V(0.53)}, 3:{"bat": V(0.610, -2.680, -1.336), "x": 0.04, "z": -0.23, "hips": V(0.02,0.88,-0.09), "spine": V(-0.03,0.85,0.10), "shR": V(-1.92,0.99,-0.08), "elR": V(-0.92)}, 4:{"bat": V(0.610, -2.680, -1.336), "x": 0.08, "z": -0.16, "hips": V(0.01,0.96,-0.07), "spine": V(0.11,0.9,0.06)}},
		# The glance yields both elbows and turns the blade a few degrees by the pad.
		"glance": {1:{"x": 0.02, "z": 0.04, "shR": V(-0.60,0.05,-0.06), "elR": V(-0.83)}, 2:{"bat": V(0.475, 2.625, -3.126), "x": 0.13, "z": 0.03, "y": -0.15, "spine": V(0.32,0.32,0.09), "head": V(0.17,-0.29,0.0), "shR": V(-0.71,0.19,-0.26), "elR": V(-0.42), "hipL": V(-0.43,0.15,-0.20), "knL": V(0.68)}, 3:{"bat": V(0.313, 2.461, -2.699), "x": 0.14, "z": 0.01, "spine": V(0.29,0.48,0.10), "shR": V(-0.65,0.46,-0.20), "elR": V(-0.73)}, 4:{"bat": V(0.313, 2.461, -2.699), "x": 0.11, "spine": V(0.2,0.4,0.07), "shR": V(-0.55,0.38,-0.14), "elR": V(-0.63)}},
		# Flick keeps the head near the line and closes the blade sharply through the wrists.
		"flick": {1:{"x": 0.07, "z": 0.10, "hips": V(0.03,-0.14,0.02), "shR": V(-1.01,-0.21,-0.18), "elR": V(-0.94)}, 2:{"bat": V(0.933, 3.104, -3.057), "x": 0.13, "z": 0.15, "y": -0.08, "hips": V(0.03,0.22,0.04), "spine": V(0.13,0.41,0.05), "head": V(0.01,-0.62,-0.06), "shR": V(-1.31,0.40,-0.18), "elR": V(-0.29), "hipL": V(-0.56,0.22,-0.19), "knL": V(0.64)}, 3:{"bat": V(1.031, -1.576, 0.672), "x": 0.13, "z": 0.14, "hips": V(0.04,0.34,0.06), "spine": V(0.13,0.76,0.06), "head": V(0.01,-1.0,-0.06), "shR": V(-1.49,0.70,-0.10), "elR": V(-0.58)}, 4:{"bat": V(1.031, -1.576, 0.672), "x": 0.11, "z": 0.12, "head": V(0.01,-0.94,-0.07)}},
		# Keep the front shin near vertical and drop the right knee under the hip.
		"sweep": {1:{"z": 0.16, "y": -0.35, "hipL": V(-0.98,0.04,-0.22), "hipR": V(0.15,0.04,0.09), "knL": V(0.96), "knR": V(1.28)}, 2:{"bat": V(0.658, 0.714, 1.912), "x": 0.05, "z": 0.24, "y": -0.47, "spine": V(0.55,0.38,0.08), "head": V(0.11,-0.34,0), "shR": V(-0.75,0.48,-0.18), "elR": V(-0.30), "hipL": V(-1.25,0.12,-0.23), "hipR": V(0.16,0.10,0.06), "knL": V(1.26), "knR": V(1.62)}, 3:{"bat": V(1.097, -0.571, 0.801), "x": 0.10, "z": 0.24, "y": -0.47, "spine": V(0.47,0.92,0.10), "shR": V(-0.91,1.1,-0.10), "elR": V(-0.44), "hipL": V(-1.25,0.12,-0.23), "hipR": V(0.16,0.10,0.06), "knL": V(1.26), "knR": V(1.62)}, 4:{"bat": V(1.097, -0.571, 0.801), "z": 0.21, "y": -0.40}},
		# Reverse the hand order as the bat sweeps to the off side.
		"reverse_sweep": {1:{"x": -0.06, "z": 0.11, "y": -0.37, "shR": V(-0.71,0.35,0.04), "elR": V(-0.60), "hipL": V(-0.98,-0.16,-0.2), "knL": V(1.02), "knR": V(1.3)}, 2:{"bat": V(1.096, -0.259, -1.207), "x": -0.17, "z": 0.20, "y": -0.46, "spine": V(0.58,-0.52,-0.18), "head": V(0.04,0.55,0.09), "shR": V(-0.96,-0.78,-0.05), "elR": V(-0.27), "hipL": V(-1.22,-0.30,-0.18), "hipR": V(0.15,-0.19,0.10), "knL": V(1.30), "knR": V(1.63)}, 3:{"bat": V(1.289, -0.868, -2.061), "x": -0.22, "z": 0.18, "y": -0.46, "spine": V(0.45,-0.87,-0.14), "shR": V(-0.98,-0.91,0.12), "elR": V(-0.58), "hipL": V(-1.22,-0.30,-0.18), "hipR": V(0.15,-0.19,0.10), "knL": V(1.3), "knR": V(1.63)}, 4:{"bat": V(1.289, -0.868, -2.061), "x": -0.20, "y": -0.40}},
		# Paddle bends lower and stays compact, letting the ball travel beside the knee.
		"paddle_sweep": {1:{"x": 0.11, "z": 0.04, "y": -0.39, "shR": V(-0.6,0.19,-0.13)}, 2:{"bat": V(0.430, 2.293, 2.547), "x": 0.21, "z": 0.08, "y": -0.49, "spine": V(0.83,0.37,0.23), "head": V(0.15,-0.46,-0.07), "shR": V(-0.61,0.30,-0.09), "elR": V(-0.57), "hipL": V(-1.08,0.10,-0.26), "hipR": V(0.12,0.06,0.10), "knL": V(1.15), "knR": V(1.66)}, 3:{"bat": V(0.284, 2.171, 2.768), "x": 0.21, "z": 0.06, "y": -0.49, "spine": V(0.72,0.51,0.21), "shR": V(-0.58,0.50,-0.08), "elR": V(-0.77), "hipL": V(-1.08,0.10,-0.26), "hipR": V(0.12,0.06,0.10), "knL": V(1.15), "knR": V(1.66)}, 4:{"bat": V(0.284, 2.171, 2.768), "x": 0.17, "z": 0.03, "y": -0.42}},
		# A long high-elbow finish sends the loft back past the bowler.
		"loft": {1:{"z": 0.10, "y": -0.11, "shR": V(-2.04,-0.10,-0.04), "elR": V(-1.43)}, 2:{"bat": V(0.762, 2.789, 2.619), "x": 0.015, "z": 0.20, "y": -0.15, "spine": V(0.07,-0.11,-0.08), "head": V(-0.12,0.02,-0.05), "shR": V(-1.12,-0.16,-0.10), "elR": V(-0.13), "hipL": V(-0.63,0,-0.12), "knL": V(0.64)}, 3:{"bat": V(1.394, 2.792, 0.047), "z": 0.25, "y": -0.12, "spine": V(-0.18,-0.08,-0.08), "head": V(-0.36,0.09,0.1), "shR": V(-2.32,-0.21,-0.15), "elR": V(-0.4)}, 4:{"bat": V(1.394, 2.792, 0.047), "z": 0.24, "y": -0.09, "shR": V(-2.68,-0.35,-0.18), "elR": V(-0.55)}},
		# Slog sweep drives from the dropping rear knee into an upward, full-body arc.
		"slog": {1:{"z": 0.15, "y": -0.32, "hips": V(0.01,-0.45,0.05), "spine": V(0.31,-0.38,0.15), "shR": V(-1.58,-0.26,-0.04), "elR": V(-0.83)}, 2:{"bat": V(0.961, 0.109, 1.239), "x": 0.04, "z": 0.23, "y": -0.43, "hips": V(0.04,0.24,0.09), "spine": V(0.46,0.52,0.17), "shR": V(-0.85,0.45,-0.13), "elR": V(-0.20), "hipL": V(-1.14,0.18,-0.19), "hipR": V(0.15,0.15,0.08), "knL": V(1.1), "knR": V(1.58)}, 3:{"bat": V(1.147, -0.406, 0.298), "x": 0.17, "z": 0.22, "y": -0.32, "hips": V(0.15,0.76,0.11), "spine": V(0.12,0.78,0.08), "shR": V(-2.04,0.96,-0.13), "elR": V(-0.48)}, 4:{"bat": V(1.147, -0.406, 0.298), "x": 0.21, "z": 0.19, "y": -0.19, "hips": V(0.08,0.93,0.06), "shR": V(-2.45,1.18,-0.1), "elR": V(-0.62)}},
		# The ramp waits low, keeps the eyes on the ball, then gives it a short upward face.
		"ramp": {1:{"x": -0.12, "z": -0.10, "y": -0.27, "head": V(-0.12,0.03,0.02), "shR": V(-0.52,-0.16,-0.11), "elR": V(-0.42)}, 2:{"bat": V(0.008, -2.903, 2.780), "x": -0.16, "z": -0.17, "y": -0.36, "spine": V(0.27,-0.19,-0.10), "head": V(-0.06,0.18,0.05), "shR": V(-0.49,-0.23,-0.18), "elR": V(-0.55), "hipL": V(-0.58,-0.13,-0.20), "hipR": V(0.03,0.12,0.12), "knL": V(0.98), "knR": V(1.10)}, 3:{"bat": V(-0.954, -1.318, -2.085), "x": -0.18, "z": -0.19, "y": -0.35, "spine": V(0.22,-0.13,-0.08), "head": V(-0.09,0.13,0.05), "shR": V(-0.84,-0.26,-0.12), "elR": V(-0.67)}, 4:{"bat": V(-0.954, -1.318, -2.085), "x": -0.16, "z": -0.18, "y": -0.28, "head": V(-0.08,0.15,0.05), "shR": V(-0.69,-0.21,-0.16), "elR": V(-0.71)}},
	}
	for sk_kind in SHOT_CLIPS:
		if sk_kind not in ["defend", "straight_drive"]:
			lib.add_animation("bat_" + sk_kind, _shot_clip(SHOT_CLIPS[sk_kind].merged({"keys": execution_keys.get(sk_kind, {}), "two_hand": execution_keys.has(sk_kind), "reverse_grip": sk_kind == "reverse_sweep", "times": [0.0, 0.16, 0.30, 0.41, 0.57] if sk_kind in ["back_punch", "glance", "paddle_sweep"] else [0.0, 0.12, 0.30, 0.50, 0.75]}, true)))
	# Soft forward block: move to the ball with the blade upright, then yield the hands.
	var block := grounded.merged({"spine": V(0.45, 0.12, -0.48), "shR": V(-0.48, -0.12, 0.22), "elR": V(-0.15), "hipL": V(-0.44, 0, -0.15), "knL": V(0.64), "z": 0.13, "y": -0.082, "bat": V(1.384, 2.525, -2.354)}, true)
	var soft := block.merged({"elR": V(-0.24), "z": 0.11, "bat": V(1.211, 2.386, -2.472)}, true)
	lib.add_animation("bat_defend", _clip([[0.0, steady], [0.14, grounded], [0.30, block], [0.51, soft], [0.74, grounded]], 0.74, false))
	# Play the rising ball late: rear foot takes the load and high hands kill it down.
	var back := steady.merged({"spine": V(0.07, 0.14, -0.35), "shR": V(-0.86, 0.05, 0.16), "elR": V(-0.63), "shL": V(-0.91, -0.1, 0.42), "elL": V(-0.69), "hipL": V(-0.18), "hipR": V(0.15, 0, 0.13), "knR": V(0.70), "knL": V(0.28), "z": -0.19, "x": -0.14, "y": -0.13, "bat": V(0.155, -3.139, -1.662)}, true)
	var give := back.merged({"shR": V(-0.71, 0.05, 0.16), "elR": V(-0.74), "bat": V(0.171, 2.973, -1.711)}, true)
	lib.add_animation("bat_back_defend", _clip([[0.0, steady], [0.12, plant], [0.30, back], [0.50, give], [0.74, grounded]], 0.74, false))
	# Drive through a braced front leg, and finish with the blade above the shoulder.
	var drive_hit := block.merged({"spine": V(0.48, 0.11, -0.47), "head": V(0.38, -1.27, 0.62), "shR": V(-0.82, -0.10, 0.25), "elR": V(-0.08), "shL": V(-0.57, -0.26, 0.86), "elL": V(-0.24), "hipL": V(-0.53, 0, -0.16), "knL": V(0.70), "z": 0.17, "x": 0.06, "y": -0.10, "bat": V(1.223, -2.909, -1.429)}, true)
	var drive_finish := drive_hit.merged({"spine": V(0.18, -0.42, -0.26), "head": V(0.09, -0.69, 0.23), "shR": V(-1.95, -0.35, 0.76), "elR": V(-0.54), "shL": V(-1.83, -0.58, 0.65), "elL": V(-0.52), "bat": V(0.568, -0.073, 1.904)}, true)
	lib.add_animation("bat_straight_drive", _clip([[0.0, steady], [0.12, steady], [0.30, drive_hit], [0.53, drive_finish], [0.74, drive_finish]], 0.74, false))
	# bowl (one shot): run-up stride into a high windmill release
	var wk = [
		[0.0, {"spine": V(0.15), "shR": V(0.1), "shL": V(-0.4, 0, 0.2), "elR": V(-0.2), "hipL": V(-0.5), "hipR": V(0.3), "knL": V(0.4), "knR": V(0.3), "y": -0.05}],
		[0.2, {"spine": V(-0.1), "shR": V(1.2, 0, -0.2), "shL": V(-1.6, 0, 0.2), "elR": V(-0.15), "hipL": V(-0.9), "hipR": V(0.5), "knL": V(0.5), "knR": V(0.5), "y": -0.12}],
		[0.4, {"spine": V(-0.2), "shR": V(-1.6, 0, -0.1), "shL": V(-1.4, 0, 0.3), "elR": V(-0.1), "hipL": V(-1.0), "hipR": V(0.6), "knL": V(0.4), "knR": V(0.4), "y": -0.14}],
		[0.55, {"spine": V(0.45), "shR": V(-3.2, 0, -0.1), "shL": V(-0.2, 0, 0.4), "elR": V(-0.05), "head": V(0.15), "hipL": V(-0.8), "hipR": V(0.5), "knL": V(0.3), "knR": V(0.35), "y": -0.18}],
		[0.85, {"spine": V(0.75), "shR": V(-4.3, 0, -0.1), "shL": V(0.5, 0, 0.4), "elR": V(-0.3), "head": V(0.2), "hipL": V(-0.4), "hipR": V(0.2), "knL": V(0.5), "knR": V(0.6), "y": -0.2}],
	]
	lib.add_animation("bowl", _clip(wk, 0.85, false))
	# catch: dive forward, arms reaching, body horizontal-ish
	var ck = [
		[0.0, {"spine": V(0.2), "shL": V(-1.3, 0, 0.1), "shR": V(-1.3, 0, -0.1), "elL": V(-0.4), "elR": V(-0.4), "hipL": V(-0.4), "hipR": V(0.3), "knL": V(0.7), "knR": V(0.5), "y": -0.2}],
		[0.25, {"spine": V(1.0), "head": V(-0.8), "shL": V(-2.5, 0, 0.1), "shR": V(-2.5, 0, -0.1), "elL": V(-0.15), "elR": V(-0.15), "hipL": V(0.7), "hipR": V(0.8), "knL": V(0.3), "knR": V(0.4), "y": -0.25, "z": 0.2}],
		[0.5, {"spine": V(1.35), "head": V(-1.0), "shL": V(-2.7, 0, 0.1), "shR": V(-2.7, 0, -0.1), "elL": V(-0.1), "elR": V(-0.1), "hipL": V(0.9), "hipR": V(1.0), "knL": V(0.2), "knR": V(0.3), "y": -0.45, "z": 0.55}],
	]
	lib.add_animation("catch", _clip(ck, 0.5, false))
	# dive catch: whole body horizontal, arms stretched out, hands together, legs trailing
	var dk = [
		[0.0, {"spine": V(0.25), "head": V(-0.2), "shL": V(-1.2, 0, 0.1), "shR": V(-1.2, 0, -0.1), "elL": V(-0.5), "elR": V(-0.5), "hipL": V(-0.7), "hipR": V(0.5), "knL": V(0.9), "knR": V(0.6), "y": -0.1}],
		[0.18, {"hips": V(0.9), "spine": V(0.1), "head": V(-0.6), "shL": V(-2.2, 0, -0.05), "shR": V(-2.2, 0, 0.05), "elL": V(-0.1), "elR": V(-0.1), "hipL": V(0.3), "hipR": V(0.4), "knL": V(0.5), "knR": V(0.7), "y": 0.0, "z": 0.2}],
		[0.40, {"hips": V(1.4), "spine": V(0.15), "head": V(-1.1), "shL": V(-2.9, 0, -0.08), "shR": V(-2.9, 0, 0.08), "elL": V(-0.05), "elR": V(-0.05), "hipL": V(0.1), "hipR": V(0.2), "knL": V(0.5), "knR": V(0.8), "y": -0.55, "z": 0.45}],
	]
	lib.add_animation("dive", _clip(dk, 0.4, false))
	# jump catch: spring up, arms overhead
	var jpk = [
		[0.0, {"spine": V(0.2), "shL": V(-0.6, 0, 0.1), "shR": V(-0.6, 0, -0.1), "elL": V(-0.8), "elR": V(-0.8), "knL": V(0.6), "knR": V(0.6), "y": -0.15}],
		[0.2, {"spine": V(-0.15), "head": V(-0.5), "shL": V(-2.8, 0, 0.1), "shR": V(-2.8, 0, -0.1), "elL": V(-0.2), "elR": V(-0.2), "hipL": V(-0.4), "hipR": V(-0.4), "knL": V(1.0), "knR": V(1.0), "y": 0.45}],
		[0.45, {"spine": V(0.1), "head": V(-0.3), "shL": V(-2.6, 0, 0.1), "shR": V(-2.6, 0, -0.1), "elL": V(-0.3), "elR": V(-0.3), "knL": V(0.7), "knR": V(0.7), "y": -0.05}],
	]
	lib.add_animation("jump", _clip(jpk, 0.45, false))
	# slide stop: low, one leg out, body tipped
	var slk = [
		[0.0, {"spine": V(0.3), "knL": V(0.6), "knR": V(0.6), "y": -0.15}],
		[0.2, {"spine": V(-0.4, 0, 0.3), "head": V(0.3), "shL": V(-1.2, 0, 0.4), "elL": V(-0.3), "hipL": V(-1.4, 0, 0.2), "hipR": V(0.8), "knL": V(0.2), "knR": V(1.4), "y": -0.5, "z": 0.3}],
		[0.5, {"spine": V(-0.3, 0, 0.25), "head": V(0.25), "hipL": V(-1.3, 0, 0.2), "hipR": V(0.7), "knL": V(0.2), "knR": V(1.3), "y": -0.5, "z": 0.3}],
	]
	lib.add_animation("slide", _clip(slk, 0.5, false))
	# keeper / fielder ready crouch
	var rdk = []
	for i in range(5):
		var s = sin(i / 4.0 * TAU)
		rdk.append([i * 0.5, {"spine": V(0.55 + 0.02 * s), "head": V(-0.45), "shL": V(-0.7, 0, 0.18), "shR": V(-0.7, 0, -0.18), "elL": V(-0.9), "elR": V(-0.9), "hipL": V(-1.0, 0, -0.1), "hipR": V(-1.0, 0, 0.1), "knL": V(1.7), "knR": V(1.7), "y": -0.36 + 0.006 * s, "z": 0.0}])
	lib.add_animation("keeper_ready", _clip(rdk, 2.0, true))
	# Fielders call and clear the catcher, load the feet between balls and brake on a lost chase.
	lib.add_animation("field_mine", _clip([
		[0.0, {"spine": V(0.16), "shR": V(-0.64, 0, -0.28), "elR": V(-1.16), "head": V(-0.16)}],
		[0.13, {"spine": V(-0.13, 0.18), "shR": V(-2.86, -0.12, -0.21), "elR": V(-0.16), "shL": V(-0.90, 0.32, 0.23), "elL": V(-0.86), "head": V(-0.45, -0.36), "knR": V(0.32)}],
		[0.27, {"shR": V(-2.95, 0.06, -0.43), "elR": V(-0.29), "shL": V(-1.2, 0.25, 0.43), "elL": V(-0.42), "head": V(-0.33, 0.29), "knL": V(0.46), "y": -0.07}],
		[0.38, {"spine": V(0.28), "shR": V(-1.1, 0.16, -0.16), "elR": V(-0.8), "shL": V(-1.13, -0.16, 0.16), "elL": V(-0.8), "knL": V(0.51), "knR": V(0.52), "y": -0.16}]], 0.38, false))
	lib.add_animation("field_brake", _clip([
		[0.0, {"spine": V(0.36), "hipL": V(-0.49), "hipR": V(0.23), "knL": V(0.50), "knR": V(0.74), "shL": V(-0.4, 0.45, 0.52), "shR": V(0.32, -0.4, -0.53), "y": -0.10}],
		[0.15, {"spine": V(-0.31), "head": V(0.18), "hipL": V(-0.71), "hipR": V(0.03), "knL": V(0.82), "knR": V(0.81), "shL": V(-0.75, 0.55, 0.64), "shR": V(-0.71, -0.55, -0.64), "y": -0.24}],
		[0.36, {"spine": V(0.46), "knL": V(1.12), "knR": V(1.23), "hipL": V(-0.62), "hipR": V(-0.63), "y": -0.26}]], 0.36, false))
	lib.add_animation("field_set", _clip([
		[0.0, {"spine": V(0.02), "hipL": V(0.0, 0.0, -0.07), "hipR": V(0.0, 0.0, 0.07), "head": V(0, 0.36)}],
		[0.15, {"head": V(-0.11, -0.28), "shR": V(-0.22, 0.0, -0.34), "elR": V(-1.02), "hipL": V(-0.21, 0, -0.25), "hipR": V(-0.21, 0, 0.25), "knL": V(0.47), "knR": V(0.51), "y": -0.10}],
		[0.34, rdk[0][1]]], 0.34, false))
	var up := {"spine": V(0.42), "head": V(-0.28), "shL": V(-1.0, 0.04, 0.16), "shR": V(-1.0, -0.03, -0.16), "elL": V(-0.72), "elR": V(-0.72), "hipL": V(-0.89, 0, -0.2), "hipR": V(-0.89, 0, 0.2), "knL": V(1.52), "knR": V(1.52), "y": -0.33}
	lib.add_animation("keeper_up", _clip([[0.0, up], [0.78, up.merged({"y": -0.36, "head": V(-0.3, -0.06)}, true)], [1.56, up]], 1.56, true))
	var scoop := {"spine": V(0.88), "head": V(0.06), "shL": V(-0.76, 0.18, -0.08), "shR": V(-0.76, -0.20, 0.08), "elL": V(-0.16), "elR": V(-0.12), "hipL": V(-0.92, 0.0, -0.3), "hipR": V(-0.59, 0.0, 0.11), "knL": V(1.52), "knR": V(1.22), "y": -0.48, "z": 0.26}
	lib.add_animation("field_scoop", _clip([[0.0, rdk[0][1]], [0.15, scoop], [0.36, scoop.merged({"elR": V(-0.94), "elL": V(-1.12), "head": V(-0.16), "spine": V(0.62)}, true)]], 0.36, false))
	# The first key matches the gather's final set pose so the ball stays in hand.
	var set_pose := {"spine": V(0.20, -0.14), "shR": V(-0.7, 0.2, -0.12), "elR": V(-1.25), "shL": V(-0.35, 0.02, 0.14), "elL": V(-0.74), "knL": V(0.26), "knR": V(0.20), "y": -0.055}
	lib.add_animation("field_return_release", _clip([[0.0, set_pose],
		[0.14, {"spine": V(-0.16, 0.68), "shR": V(-1.83, -0.4, -0.54), "elR": V(-1.65), "shL": V(-1.19, 0.28, 0.29), "elL": V(-0.50), "head": V(-0.06, -0.51), "hipL": V(-0.24), "knL": V(0.40), "y": -0.09}],
		[0.36, {"spine": V(0.32, -0.27), "shR": V(-1.69, -0.11, -0.11), "elR": V(-0.13), "shL": V(-0.53, 0.16, 0.31), "elL": V(-0.95), "head": V(-0.13), "hipL": V(-0.64), "hipR": V(0.18), "knL": V(0.48), "knR": V(0.48), "z": 0.14, "y": -0.10}],
		[0.54, {"spine": V(0.46, -0.39), "shR": V(-0.48, 0.01, 0.19), "elR": V(-0.40), "hipL": V(-0.23), "knL": V(0.44), "knR": V(0.64), "z": 0.18, "y": -0.12}]], 0.54, false))
	# celebrate: bat/fist up, bounce
	var cb = []
	for i in range(5):
		var s = sin(i / 4.0 * TAU)
		var jump = absf(sin(i / 4.0 * PI * 2.0)) * 0.1
		cb.append([i * 0.2, {"spine": V(-0.12), "head": V(-0.25), "shR": V(-3.0, 0, -0.3), "shL": V(-2.5, 0, 0.45), "elR": V(-0.3), "elL": V(-1.5), "hipL": V(-0.1), "hipR": V(-0.1), "knL": V(0.3), "knR": V(0.3), "y": -0.05 + jump}])
	lib.add_animation("celebrate", _clip(cb, 0.8, true))
	# six_pose: both arms straight up, back arched, big bounce - the money shot
	var sp = []
	for i in range(5):
		var s2 = sin(i / 4.0 * TAU)
		var jump2 = absf(sin(i / 4.0 * PI * 2.0)) * 0.14
		sp.append([i * 0.2, {"spine": V(-0.22), "head": V(-0.35), "shR": V(-3.1, 0, -0.15), "shL": V(-3.1, 0, 0.15), "elR": V(-0.1), "elL": V(-0.1), "hipL": V(-0.05), "hipR": V(-0.05), "knL": V(0.2), "knR": V(0.2), "y": -0.04 + jump2}])
	lib.add_animation("six_pose", _clip(sp, 0.8, true))

	# Distinct cricket actions, with distinct timed hand paths, wrist keys and approach clips.
	for t: String in BOWL_ACTIONS:
		var a := bowl_style(t)
		var spin: bool = a.spin
		var sidestep := 0.10 if t in ["legspin","googly","swing_out"] else (-0.08 if t in ["offspin","swing_in"] else 0.0)
		var power := 0.35 if spin else (0.71 if t in ["slower","knuckle"] else 1.0)
		var gait := []
		var cycle: float = a.gait_cycle
		for i in range(9):
			var beat := i / 8.0 * TAU
			var swing := sin(beat)
			var heel := cos(beat)
			gait.append([cycle * i / 8.0, {"hipL": V(-0.91*power*swing,0.0,-sidestep), "hipR": V(0.91*power*swing,0.0,sidestep),
				"knL": V(0.14+(0.24+0.82*power)*maxf(0.0,heel)), "knR": V(0.14+(0.24+0.82*power)*maxf(0.0,-heel)),
				"shL": V((0.32+0.42*power)*swing,0.0,0.10),"shR": V(-0.27-0.43*power*swing,0.0,-0.12),"elL": V(-0.77-0.39*power),"elR": V(-1.26),
				"spine": V(0.02+0.29*power,0.07*swing+sidestep),"head": V(-0.02-0.20*power,-0.06*swing-sidestep),
				"y": -0.04+0.06*power*absf(heel), "wrR": V(0,-sidestep,0)}])
		lib.add_animation(a.run,_clip(gait,cycle,true))
		var release: float = a.release
		var side := 0.72 if t in ["legspin","googly"] else (0.18 if t == "offspin" else (0.32 if spin else 0.42))
		var low := t in ["yorker","slower"]
		var cock := V(-0.91,0.61,0.21) if t == "offspin" else (V(-0.23,-0.76,-0.61) if t == "legspin" else (V(-0.53,0.90,0.50) if t == "googly" else (V(-0.76,-0.37,-0.70) if t == "doosra" else (V(-0.88,0.27,0.61) if t == "carrom" else V(-0.12,0.06,-0.05)))))
		var flick := V(0.55,-0.38,-0.18) if t == "offspin" else (V(0.51,0.99,0.43) if t == "legspin" else (V(0.40,-1.12,-0.61) if t == "googly" else (V(0.47,1.14,0.96) if t == "doosra" else (V(1.08,-0.69,-0.96) if t == "carrom" else V(0.13,0.12,0.06)))))
		var load_pose := {"spine":V(0.04,side),"head":V(-0.05,-side*0.82),"hipL":V(-0.61 if spin else -0.98),"hipR":V(0.28 if spin else 0.45),"knL":V(0.49 if spin else 1.11),"knR":V(0.33),"shL":V(-1.47 if spin else -2.12,0.12,0.22),"elL":V(-0.41),"y":0.04 if spin else 0.10}
		var snap_pose := {"spine":V(0.45 if low else (0.09 if t == "bouncer" else 0.17),0.37 if t in ["legspin","googly"] else -0.06),"head":V(-0.05,-sidestep),"hipL":V(-0.61),"hipR":V(0.54 if not spin else 0.21),"knL":V(0.27),"knR":V(0.63 if not spin else 0.32),"shL":V(0.44,0.07,0.36),"elL":V(-0.88),"y":-0.10 if low else (0.23 if t == "bouncer" else 0.16),"z":0.13}
		var release_at := release_target(t)
		var load_at := V(0.46 if spin else 0.39,1.50,-0.32 if spin else -0.53)
		var up_at := release_at + V(0.06,-0.20,-0.40)
		var follow := {"spine":V(0.72 if not spin else 0.39,-0.41),"head":V(-0.11,0.23),"hipL":V(-0.31),"hipR":V(0.81 if not spin else 0.42),"knR":V(0.72),"shL":V(0.76,0.22,0.31),"shR":V(-4.55,-0.40,0.24),"elR":V(-0.28),"wrR":flick,"y":-0.18,"z":0.27}
		var start_pose := {"spine":V(0.20*power,side*0.3),"shR":V(-0.65),"elR":V(-1.26),"shL":V(-0.95),"elL":V(-0.99),"hipL":V(-0.5*power),"hipR":V(0.22),"knL":V(0.41*power),"wrR":cock*0.18}
		var keys := [[0.0,start_pose],[0.105,fit_bowling_hand(load_pose,load_at,cock)],
			[release-0.063,fit_bowling_hand(snap_pose,up_at,cock)], [release,fit_bowling_hand(snap_pose,release_at,cock.lerp(flick,0.92))],
			[release+0.07, follow.merged({"shR":V(-3.88,-0.3,0.20),"wrR":flick},true)], [0.58,follow],
			[0.85,{"spine":V(0.22,-0.18),"head":V(-0.11,0.14),"hipR":V(-0.37),"hipL":V(0.20),"knL":V(0.32),"knR":V(0.48),"shR":V(-0.54),"elR":V(-0.38),"y":-0.065}]]
		lib.add_animation(a.bowl,_clip(keys,0.85,false))

	lib.add_animation("bowl_slow_to_walk", _clip([
		[0.0,{"spine":V(0.48),"hipL":V(-0.53),"hipR":V(0.29),"knL":V(0.58),"knR":V(0.79),"y":-0.13}],
		[0.20,{"spine":V(0.24),"hipL":V(0.35),"hipR":V(-0.47),"knL":V(0.58),"shR":V(-0.33),"y":-0.06}],
		[0.39,{"spine":V(0.13),"hipL":V(-0.28),"hipR":V(0.43),"knR":V(0.69),"shL":V(-0.35),"y":-0.06}],
		[0.58,{"spine":V(0.36),"knL":V(0.40),"knR":V(0.48),"y":-0.10}]],0.58,false))
	var cloth := {"spine":V(0.22,0.27),"shL":V(-0.41,0.21,0.33),"elL":V(-1.2),"shR":V(-0.55,-0.4,-0.38),"elR":V(-1.62),"head":V(0.17,-0.32)}
	var W2 := V(0.24,1.45,0.34)
	var W1 := V(0.10,1.41,0.37)
	lib.add_animation("bowl_wipe_walk", _clip([
		[0.0,cloth.merged({"hipL":V(-0.32),"hipR":V(0.31)},true)],
		[0.15,fit_bowling_hand(cloth.merged({"hipL":V(-0.22),"hipR":V(0.41),"knR":V(0.47)},true),W1,V(0.22,0.2,0.1))],
		[0.31,fit_bowling_hand(cloth.merged({"hipL":V(0.23),"hipR":V(-0.29),"knL":V(0.51)},true),W2,V(-0.42,0.25,-0.1))],
		[0.47,fit_bowling_hand(cloth.merged({"hipL":V(0.30),"hipR":V(-0.35),"knR":V(0.24)},true),W1,V(0.29,0.4,0.09))],
		[0.66,{"spine":V(0.12),"hipL":V(-0.40),"hipR":V(0.30),"elR":V(-0.7)}]],0.66,false))
	var inspect := {"spine":V(0.12),"head":V(0.42,0.31),"shL":V(-0.64,0.14,0.13),"elL":V(-0.76),"knL":V(0.28),"knR":V(0.33),"y":-0.035}
	lib.add_animation("bowl_inspect", _clip([
		[0.0,inspect.merged({"head":V(0.11,0.09)},true)],
		[0.14,fit_bowling_hand(inspect,V(.33,1.71,.56),V(-0.22,-0.71,0.35))],
		[0.32,fit_bowling_hand(inspect,V(.32,1.70,.52),V(0.66,1.21,-0.61))],
		[0.53,{"elR":V(-0.62),"head":V(0.07),"spine":V(0.10)}]],0.53,false))
	lib.add_animation("bowl_consult", _clip([
		[0.0,{}],[0.14,{"spine":V(0.06,-0.19),"head":V(-0.02,-0.59),"shL":V(-0.85,0.46,0.54),"elL":V(-1.22),"elR":V(-0.43)}],
		[0.32,{"spine":V(0.11,-0.15),"head":V(0.22,-0.38),"shL":V(-1.05,0.43,0.62),"elL":V(-1.17),"elR":V(-0.39)}],[0.49,{}]],0.49,false))
	lib.add_animation("bowl_howzat", _clip([
		[0.0,{"spine":V(0.45),"hipL":V(-0.53),"knL":V(0.47),"elR":V(-0.78)}],
		[0.13,{"shR":V(-2.97,0,-0.17),"elR":V(-0.11),"shL":V(-0.99,-0.03,0.71),"elL":V(-0.67),"head":V(-0.29,0.19),"spine":V(-0.11),"hipL":V(-0.72),"knR":V(0.31)}],
		[0.47,{"shR":V(-2.86,0,-0.2),"elR":V(-0.21),"shL":V(-1.22,-0.29,0.56),"head":V(-0.16,-0.44),"spine":V(-0.07)}],[0.68,{}]],0.68,false))
	var frown := {"spine":V(0.21),"head":V(0.44),"shL":V(-2.14,0.52,0.74),"shR":V(-2.14,-0.52,-0.74),"elL":V(-1.83),"elR":V(-1.83),"y":-0.08}
	lib.add_animation("bowl_frustration", _clip([
		[0.0,{"spine":V(0.42),"head":V(0.52),"hipR":V(-0.31),"knR":V(0.63)}],
		[0.13,{"hipR":V(-1.05),"knR":V(0.16),"hipL":V(0.20),"spine":V(-0.17),"shL":V(-0.73,0,0.66),"shR":V(-0.84,0,-0.69),"head":V(0.24)}],
		[0.33,frown],[0.54,frown],[0.72,{"head":V(0.36),"spine":V(0.33)}]],0.72,false))
	var one := {"spine":V(0.78,0.31),"head":V(0.09,-0.52),"hipL":V(-0.92),"hipR":V(-0.49),"knL":V(1.39),"knR":V(1.08),"shL":V(0.32,0.1,0.92),"elL":V(-0.31),"shR":V(-0.69,0.06,-0.29),"elR":V(-0.16),"y":-0.40}
	lib.add_animation("field_tip_one", _clip([[0.0,rdk[0][1]],[0.15,one],[0.32,one.merged({"elR":V(-0.97),"wrR":V(0.43,-0.51,0.26)},true)]],0.32,false))

	# Dejected walk: slow trudge, head down, shoulders slumped, arms hanging.
	var jk = []
	for i in range(9):
		var ph = i / 8.0 * TAU
		var st = sin(ph)
		jk.append([i * 0.1375, {"hips": V(0.06, 0, 0.03 * st), "y": -0.06 + 0.012 * cos(2.0 * ph), "spine": V(0.38, 0, 0.03 * st), "head": V(0.42, 0.08 * st), "shL": V(0.15, 0, 0.22), "shR": V(0.15, 0, -0.22), "elL": V(-0.12), "elR": V(-0.12), "hipL": V(-0.28 * st), "hipR": V(0.28 * st), "knL": V(0.05 + 0.38 * maxf(0.0, -st)), "knR": V(0.05 + 0.38 * maxf(0.0, st))}])
	lib.add_animation("dejected", _clip(jk, 1.1, true))
	return lib

# ---------- instance ----------


static func make(i: int, cap: bool, hair_kind: String, skin: Color, hair: Color) -> Node3D:
	if shader == null:
		shader = Shader.new()
		shader.code = SHADER
	var model = Node3D.new()
	model.name = "Teen"
	var sk = make_skeleton()
	model.add_child(sk)
	var kind = "cap" if cap else {"hair_mop": "mop", "hair_braid": "braid", "hair_headband": "band", "hair_wavy": "wavy"}.get(hair_kind, ["mop", "braid", "band", "wavy"][i % 4])
	var mi = MeshInstance3D.new()
	var cap_slot = 7 if cap and i % 3 == 1 else 2  # #123: a third of the capped kids wear the badge color
	mi.mesh = build_mesh(kind, cap_slot)
	sk.add_child(mi)
	mi.skin = get_skin()
	mi.skeleton = NodePath("..")
	var sm = ShaderMaterial.new()
	sm.shader = shader
	var pal = PackedColorArray([skin, hair, Color(0.05, 0.35, 0.42), Color(0.93, 0.89, 0.78), Color(0.10, 0.12, 0.22), Color(0.96, 0.96, 0.94), Color(0.07, 0.05, 0.05), Color(0.95, 0.75, 0.1), Color(0.95, 0.75, 0.10), Color(1, 1, 1)])
	sm.set_shader_parameter("pal", pal)
	mi.material_override = sm
	model.set_meta("mat", sm)
	model.set_meta("pal", pal)
	# bat, held in the right hand (bone elR local: hand is 0.30 below the elbow, bat along +Z)
	var ba = BoneAttachment3D.new()
	ba.name = "BatGrip"
	ba.bone_name = "elR"
	sk.add_child(ba)
	var bat = Node3D.new()
	bat.name = "Bat"
	var bm = MeshInstance3D.new()
	var bx = BoxMesh.new()
	bx.size = Vector3(0.05, 0.012, 0.50)
	bm.mesh = bx
	bm.position = Vector3(0, 0, 0.30)
	var bmat = StandardMaterial3D.new()
	bmat.albedo_color = Color(0.85, 0.70, 0.45)
	bm.material_override = bmat
	bat.add_child(bm)
	var hm = MeshInstance3D.new()
	var hc = CylinderMesh.new()
	hc.top_radius = 0.014; hc.bottom_radius = 0.014; hc.height = 0.22
	hm.mesh = hc
	hm.rotation = Vector3(PI / 2, 0, 0)
	hm.position = Vector3(0, 0, -0.04)
	var grmat = StandardMaterial3D.new()  # #125: grip color varies per kid
	grmat.albedo_color = [Color(0.12, 0.12, 0.14), Color(0.55, 0.1, 0.1), Color(0.1, 0.2, 0.45), Color(0.12, 0.35, 0.18)][i % 4]
	hm.material_override = grmat
	bat.add_child(hm)
	var bm2 = MeshInstance3D.new()
	var bx2 = BoxMesh.new()
	bx2.size = BLADE_SIZE  # UI pass C91: flatter, wider blade
	bm2.mesh = bx2
	bm2.position = BLADE_CENTER
	bm2.material_override = bmat
	bat.add_child(bm2)
	bat.position = Vector3(0.0, -0.30, 0.0)
	bat.rotation = BAT_REST
	ba.add_child(bat)
	bat.visible = false
	# keeper gloves
	var gl = []
	for side in ["elL", "elR"]:
		var ga = BoneAttachment3D.new()
		ga.bone_name = side
		sk.add_child(ga)
		var gm = MeshInstance3D.new()
		var gs = SphereMesh.new()
		gs.radius = 0.075; gs.height = 0.15; gs.radial_segments = 8; gs.rings = 4
		gm.mesh = gs
		gm.position = Vector3(0, -0.34, 0.02)
		var gmat = StandardMaterial3D.new()
		gmat.albedo_color = Color(0.85, 0.87, 0.9)
		gm.material_override = gmat
		ga.add_child(gm)
		gm.visible = false
		gl.append(gm)
	# catch ball held in both hands (attached to the right hand bone)
	var cba = BoneAttachment3D.new()
	cba.bone_name = "wrR"
	sk.add_child(cba)
	var cbm = MeshInstance3D.new()
	var cbs = SphereMesh.new()
	cbs.radius = 0.062; cbs.height = 0.124; cbs.radial_segments = 8; cbs.rings = 4
	cbm.mesh = cbs
	cbm.position = Vector3(-0.095, -0.06, 0.07)
	var cbmat = StandardMaterial3D.new()
	cbmat.albedo_color = Color(0.8, 0.12, 0.1)
	cbm.material_override = cbmat
	cbm.visible = false
	cba.add_child(cbm)
	model.set_meta("hand_ball", cbm)
	model.set_meta("glove_nodes", gl)
	# batter pads (#98): light foam pads strapped on both shins
	var padmat = StandardMaterial3D.new()
	padmat.albedo_color = Color(0.92, 0.93, 0.9)
	var pd = []
	for side2 in ["knL", "knR"]:
		var pa = BoneAttachment3D.new()
		pa.bone_name = side2
		sk.add_child(pa)
		var pm = MeshInstance3D.new()
		var pbx = BoxMesh.new()
		pbx.size = Vector3(0.15, 0.32, 0.11)
		pm.mesh = pbx
		pm.position = Vector3(0, 0.08, 0.08)
		pm.material_override = padmat
		pm.visible = false
		pa.add_child(pm)
		pd.append(pm)
	model.set_meta("pad_nodes", pd)
	# wrist bands (#124): sweat bands on both wrists for half the kids, tinted by apply_kit
	if i % 2 == 0:
		var wb = []
		for side3 in ["elL", "elR"]:
			var wa = BoneAttachment3D.new()
			wa.bone_name = side3
			sk.add_child(wa)
			var wm = MeshInstance3D.new()
			var wc = CylinderMesh.new()
			wc.top_radius = 0.052; wc.bottom_radius = 0.052; wc.height = 0.04
			wc.radial_segments = 8
			wm.mesh = wc
			wm.position = Vector3(0, -0.24, 0.02)
			var wmat = StandardMaterial3D.new()
			wmat.albedo_color = Color(0.95, 0.95, 0.92)
			wm.material_override = wmat
			wa.add_child(wm)
			wb.append(wm)
		model.set_meta("band_nodes", wb)
	# jersey number on the back (#97)
	var num = Label3D.new()
	num.text = str(1 + (i % 11))
	num.font_size = 96
	num.pixel_size = 0.0022
	num.modulate = Color(1, 1, 1, 0.92)
	num.outline_size = 10
	num.outline_modulate = Color(0, 0, 0, 0.6)
	var na = BoneAttachment3D.new()
	na.bone_name = "spine"
	sk.add_child(na)
	num.position = Vector3(0, 0.22, -0.085)
	num.rotation_degrees.y = 180
	na.add_child(num)
	model.set_meta("bat_node", bat)
	var ap = AnimationPlayer.new()
	model.add_child(ap)
	ap.root_node = ap.get_path_to(model)
	ap.add_animation_library("", common_anims())
	model.set_meta("anim", ap)
	return model

# #134: stripe-colored cuff bands at the sleeve ends (the kit's second stripe style)
static func add_cuff_stripes(model: Node3D, col: Color):
	if model.has_meta("cuff_nodes"):
		for c0 in model.get_meta("cuff_nodes"):
			c0.material_override.albedo_color = col
		return
	var sk: Skeleton3D = null
	for ch in model.get_children():
		if ch is Skeleton3D:
			sk = ch
	if sk == null:
		return
	var cn = []
	for side in ["shL", "shR"]:
		var off = (JOINT["el" + side[-1]] - JOINT[side]) * 0.52
		var ca = BoneAttachment3D.new()
		ca.bone_name = side
		sk.add_child(ca)
		var cm = MeshInstance3D.new()
		var cc = CylinderMesh.new()
		cc.top_radius = 0.066; cc.bottom_radius = 0.066; cc.height = 0.07
		cc.radial_segments = 8
		cm.mesh = cc
		cm.position = off
		var cmat = StandardMaterial3D.new()
		cmat.albedo_color = col
		cm.material_override = cmat
		ca.add_child(cm)
		cn.append(cm)
	model.set_meta("cuff_nodes", cn)

static func apply_kit(model: Node3D, kit: Dictionary):
	var sm: ShaderMaterial = model.get_meta("mat")
	var pal: PackedColorArray = model.get_meta("pal")
	pal[2] = kit["shirt"]
	pal[3] = kit["stripe"]
	pal[4] = kit["pants"]
	pal[7] = kit["badge"]
	model.set_meta("pal", pal)
	sm.set_shader_parameter("pal", pal)
	if model.has_meta("band_nodes"):
		for wb2 in model.get_meta("band_nodes"):
			wb2.material_override.albedo_color = kit["stripe"]
	if int(kit.get("stripe2", 0)) == 1:
		add_cuff_stripes(model, kit["stripe"])  # #134: second stripe style - cuff bands instead of plain raglans
