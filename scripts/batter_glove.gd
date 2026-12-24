extends RefCounted
## Closed cricket glove: the inner grip is a hollow sleeve that fits the shaft.
## The cuff points at the forearm. The padded fingers wrap the other way.
static var models: Array[ArrayMesh] = []

static func make(left: bool) -> MeshInstance3D:
	if models.is_empty():
		models.assign([build(false), build(true)])
	var glove := MeshInstance3D.new()
	glove.mesh = models[int(left)]
	return glove

static func ring_point(y: float, r: float, angle: float) -> Vector3:
	return Vector3(cos(angle) * r, y, sin(angle) * r)

static func quad(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for p in [a, b, c, a, c, d]: s.add_vertex(p)

static func mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = .87
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

static func pad_radius(y: float, angle: float, left: bool) -> float:
	var edge := sqrt(maxf(0.0, 1.0 - pow(absf(y / .044), 4)))
	var roll := -.18 if left else .18
	var fingers := 0.5 - 0.5 * cos((y + .038) / .019 * TAU)
	var back := smoothstep(-.65, .90, -cos(angle + roll))
	return .026 + edge * (.014 + back * (.010 + .006 * fingers))

static func thumb_point(yaw: float, pitch: float, sign_thumb: float) -> Vector3:
	var spot := Vector3(cos(yaw) * cos(pitch), sin(pitch), sin(yaw) * cos(pitch))
	var axes := Basis(Vector3.RIGHT, sign_thumb * -.34)
	return Vector3(.010, .007, sign_thumb * .038) + axes * (spot * Vector3(.029, .030, .015))

static func build(left: bool) -> ArrayMesh:
	var result := ArrayMesh.new()
	var s := SurfaceTool.new()
	var cream := Color(.87, .90, .94)
	var edge := Color(.67, .76, .84)
	var cuff := Color(.37, .47, .55)
	var suede := Color(.59, .62, .66)
	for surface in range(4):
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		s.set_material(mat([cream, edge, cuff, suede][surface]))
		if surface < 2:
			for row in range(40):
				var y := lerpf(-.040, .040, row / 40.0)
				var z := y + .002
				for i in range(24):
					var a := TAU * i / 24.0
					var b := TAU * (i + 1) / 24.0
					var seam := row in [10, 19, 29] and cos((a+b)*.5) < -.22
					if int(seam) != surface: continue
					quad(s,ring_point(y,pad_radius(y,a,left),a),ring_point(z,pad_radius(z,a,left),a),ring_point(z,pad_radius(z,b,left),b),ring_point(y,pad_radius(y,b,left),b))
			if surface == 0:
				var sign_thumb := 1.0 if left else -1.0
				for row in range(10):
					for i in range(18):
						var p := PI * (row/10.0 - .5)
						var q := p + PI/10.0
						var a := TAU * i / 18.0
						var b := a + TAU / 18.0
						quad(s,thumb_point(a,p,sign_thumb),thumb_point(b,p,sign_thumb),thumb_point(b,q,sign_thumb),thumb_point(a,q,sign_thumb))
		if surface == 2:
			for row in range(7):
				for i in range(24):
					var a := TAU * i / 24.0
					var b := TAU * (i + 1) / 24.0
					var x := lerpf(.024,.108,row/7.0)
					var z := x + .012
					var r := .034 + .006 * sin(PI * row / 7.0)
					var rz := .034 + .006 * sin(PI * (row+1) / 7.0)
					quad(s,Vector3(x,cos(b)*r,sin(b)*r),Vector3(x,cos(a)*r,sin(a)*r),Vector3(z,cos(a)*rz,sin(a)*rz),Vector3(z,cos(b)*rz,sin(b)*rz))
		if surface == 3:
			for i in range(24):
				var a := TAU * i / 24.0
				var b := TAU * (i + 1) / 24.0
				var ra := pad_radius(.040,a,left)
				var rb := pad_radius(.040,b,left)
				quad(s, ring_point(-.040, .0189, a), ring_point(-.040, ra, a), ring_point(-.040, rb, b), ring_point(-.040, .0189, b))
				quad(s, ring_point(.040, .0189, b), ring_point(.040, rb, b), ring_point(.040, ra, a), ring_point(.040, .0189, a))
				quad(s, ring_point(-.040, .0189, a), ring_point(-.040, .0189, b), ring_point(.040, .0189, b), ring_point(.040, .0189, a))
		s.generate_normals()
		s.index()
		s.commit(result)
	return result
