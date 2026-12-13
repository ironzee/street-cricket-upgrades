# Rare fireball spectacle, revised per Z: subtle neon, like a flying star.
# A super-perfect contact confirmed as a six turns the ball into a small bright
# star with a slender golden streak replayed along its flight; a top-grade
# bowled delivery chars the wicket and crumbles it into embers with restrained
# flame. Visuals are deliberately light: small sprites, low-alpha glow, a few
# sparkles, almost no smoke. Textures are from the Effekseer sample packs
# (AndrewFM01, NextSoft01) distributed under CC0:
# https://effekseer.github.io/en/contribute.html
class_name FireballFX
extends Node3D

const TEX := {
	"glow": "res://art/fx/glow.png",
	"flame": "res://art/fx/flame.png",
	"spark": "res://art/fx/spark.png",
	"smoke": "res://art/fx/smoke.png",
}

var host: Node = null
var rng := RandomNumberGenerator.new()
var tex := {}
var live: Array = []
var ball: MeshInstance3D = null
var burning := false
var burn_left := 0.0
var stop_on_slow := false
var burn_elapsed := 0.0
var emit_acc := 0.0
var head_glow: MeshInstance3D
var head_flame: MeshInstance3D
var burn_tween: Tween
var charred := {}

func _ready() -> void:
	rng.seed = int(Time.get_unix_time_from_system()) & 0x7fffffff
	# flying star: soft golden halo plus a small bright white-gold core
	head_glow = _sprite("glow", 0.95, Color(1.0, 0.80, 0.42, 0.34))
	head_flame = _sprite("spark", 0.50, Color(1.0, 0.98, 0.90, 0.95))
	head_glow.visible = false
	head_flame.visible = false

func _tex(tname: String) -> Texture2D:
	if not tex.has(tname):
		tex[tname] = load(TEX[tname])
	return tex[tname]

func _sprite(tname: String, size: float, tint: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	mi.mesh = q
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	mt.disable_fog = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.albedo_texture = _tex(tname)
	mt.albedo_color = tint
	mi.material_override = mt
	add_child(mi)
	return mi

func ignite(b: MeshInstance3D, seconds := -1.0, slow_stop := false) -> void:
	ball = b
	burning = true
	burn_left = seconds
	burn_elapsed = 0.0
	stop_on_slow = slow_stop
	head_glow.visible = true
	head_flame.visible = true

func extinguish() -> void:
	burning = false
	head_glow.visible = false
	head_flame.visible = false

func _emit(at: Vector3) -> void:
	# slender streak: one small soft glow behind the star
	var g := _sprite("glow", rng.randf_range(0.34, 0.48), Color(1.0, 0.78, 0.40, 0.30))
	g.position = at + Vector3(rng.randf_range(-0.04, 0.04), rng.randf_range(-0.04, 0.04), rng.randf_range(-0.04, 0.04))
	live.append({n = g, age = 0.0, life = 0.32, size0 = (g.mesh as QuadMesh).size.x, grow = 1.0, vel = Vector3(0, 0.25, 0), a0 = 0.26})
	if rng.randf() < 0.35:
		var s := _sprite("spark", rng.randf_range(0.025, 0.055), Color(1.0, rng.randf_range(0.85, 0.95), 0.7, 0.9))
		s.position = at + Vector3(rng.randf_range(-0.14, 0.14), rng.randf_range(-0.14, 0.14), rng.randf_range(-0.14, 0.14))
		live.append({n = s, age = 0.0, life = rng.randf_range(0.25, 0.45), size0 = (s.mesh as QuadMesh).size.x, grow = 0.15, vel = Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(0.4, 1.3), rng.randf_range(-0.7, 0.7)), a0 = 0.85})
	if rng.randf() < 0.06:
		var sm := _sprite("smoke", rng.randf_range(0.4, 0.55), Color(0.24, 0.20, 0.22, 0.08))
		sm.position = at + Vector3(rng.randf_range(-0.1, 0.1), rng.randf_range(0.0, 0.18), rng.randf_range(-0.1, 0.1))
		live.append({n = sm, age = 0.0, life = rng.randf_range(0.5, 0.8), size0 = (sm.mesh as QuadMesh).size.x, grow = 1.2, vel = Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(0.4, 0.7), rng.randf_range(-0.12, 0.12)), a0 = 0.08})

func burn_wicket(parts: Array) -> void:
	# char the real flying stump pieces
	for pn in parts:
		var m0 = (pn as MeshInstance3D).material_override
		if m0 is StandardMaterial3D:
			if not charred.has(pn):
				charred[pn] = m0
			var dup: StandardMaterial3D = m0.duplicate()
			dup.albedo_color = Color(0.10, 0.06, 0.04)
			dup.emission_enabled = true
			dup.emission = Color(0.85, 0.22, 0.06)
			dup.emission_energy_multiplier = 0.32
			(pn as MeshInstance3D).material_override = dup
	if parts.is_empty():
		return
	var zc: float = (parts[0] as Node3D).position.z
	for i in range(mini(3, parts.size())):
		var p: Vector3 = (parts[i] as Node3D).position
		var f := _sprite("flame", rng.randf_range(0.45, 0.65), Color(1.0, 0.90, 0.72, 0.65))
		f.position = p + Vector3(0, 0.26, 0)
		live.append({n = f, age = 0.0, life = 2.0, size0 = (f.mesh as QuadMesh).size.x, grow = 0.55, vel = Vector3(0, 0.2, 0), a0 = 0.65, follow = parts[i], off = Vector3(0, 0.26, 0)})
		var g := _sprite("glow", rng.randf_range(0.55, 0.80), Color(1.0, 0.42, 0.14, 0.18))
		g.position = p + Vector3(0, 0.13, 0)
		live.append({n = g, age = 0.0, life = 2.2, size0 = (g.mesh as QuadMesh).size.x, grow = 0.8, vel = Vector3(0, 0.16, 0), a0 = 0.18, follow = parts[i], off = Vector3(0, 0.13, 0)})
	for i in range(16):
		var s := _sprite("spark", rng.randf_range(0.022, 0.055), Color(1.0, rng.randf_range(0.60, 0.88), 0.4, 0.85))
		s.position = Vector3(rng.randf_range(-0.55, 0.55), rng.randf_range(0.1, 1.1), zc + rng.randf_range(-0.3, 0.55))
		live.append({n = s, age = 0.0, life = rng.randf_range(0.4, 1.0), size0 = (s.mesh as QuadMesh).size.x, grow = 0.1, vel = Vector3(rng.randf_range(-1.2, 1.2), rng.randf_range(0.6, 2.2), rng.randf_range(-0.7, 1.2)), a0 = 0.8})
	for i in range(4):
		var sm := _sprite("smoke", rng.randf_range(0.45, 0.75), Color(0.20, 0.17, 0.18, 0.12))
		sm.position = Vector3(rng.randf_range(-0.22, 0.22), rng.randf_range(0.5, 1.5), zc + rng.randf_range(-0.18, 0.28))
		live.append({n = sm, age = -rng.randf_range(0.0, 0.6), life = rng.randf_range(1.4, 2.1), size0 = (sm.mesh as QuadMesh).size.x, grow = 1.4, vel = Vector3(rng.randf_range(-0.1, 0.1), rng.randf_range(0.4, 0.75), rng.randf_range(-0.1, 0.1)), a0 = 0.12})
	# disintegrate: once the fire takes hold the pieces crumble away
	if burn_tween and burn_tween.is_valid():
		burn_tween.kill()
	burn_tween = create_tween()
	burn_tween.tween_interval(1.5)
	for pn in parts:
		burn_tween.parallel().tween_property(pn, "scale", Vector3.ZERO, 1.1).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)

# Replay a confirmed fireball flight as a flying-star streak: a slender line of
# small bright star cores with a soft golden halo along the recorded path, so
# the whole shot reads as a streaking star only once the six is confirmed.
func trail_replay(ring, from_idx := 0) -> void:
	var n: int = ring.size()
	if n - from_idx < 2:
		return
	var stride := maxi(1, (n - from_idx) / 36)
	for i in range(from_idx, n, stride):
		var p: Vector3 = ring.sample(i)
		var f := _sprite("spark", rng.randf_range(0.30, 0.42), Color(1.0, 0.98, 0.90, 0.95))
		f.position = p
		live.append({n = f, age = 0.0, life = 0.9, size0 = (f.mesh as QuadMesh).size.x, grow = 0.2, vel = Vector3(0, 0.1, 0), a0 = 0.95})
		var g := _sprite("glow", rng.randf_range(0.60, 0.80), Color(1.0, 0.80, 0.40, 0.35))
		g.position = p
		live.append({n = g, age = 0.0, life = 1.1, size0 = (g.mesh as QuadMesh).size.x, grow = 0.55, vel = Vector3(0, 0.08, 0), a0 = 0.35})

func unchar_all() -> void:
	for pn in charred.keys():
		if is_instance_valid(pn):
			(pn as MeshInstance3D).material_override = charred[pn]
	charred.clear()

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var cam_pos := cam.global_position if cam else Vector3.ZERO
	if burning:
		if not is_instance_valid(ball):
			extinguish()
		else:
			burn_elapsed += delta
			head_glow.position = ball.global_position
			head_flame.position = ball.global_position + Vector3(0, 0.02, 0)
			var f := 0.46 + 0.06 * sin(Time.get_ticks_msec() * 0.045)
			(head_flame.mesh as QuadMesh).size = Vector2(f, f)
			emit_acc += delta
			while emit_acc >= 0.04:
				emit_acc -= 0.04
				_emit(ball.global_position)
			if burn_left > 0.0:
				burn_left -= delta
				if burn_left <= 0.0:
					extinguish()
			if burning and stop_on_slow and host and burn_elapsed > 0.4 and "ball_vel" in host and (host.ball_vel as Vector3).length() < 1.5:
				extinguish()
	if burning:
		head_glow.look_at(cam_pos, Vector3.UP, true)
		head_flame.look_at(cam_pos, Vector3.UP, true)
	for i in range(live.size() - 1, -1, -1):
		var d: Dictionary = live[i]
		if not is_instance_valid(d.n):
			live.remove_at(i)
			continue
		d.age += delta
		var u: float = d.age / d.life
		if u < 0.0:
			continue
		if u >= 1.0:
			d.n.queue_free()
			live.remove_at(i)
			continue
		if d.has("follow"):
			if is_instance_valid(d.follow):
				d.n.position = (d.follow as Node3D).global_position + d.off
		else:
			d.n.position += d.vel * delta
		var mt: StandardMaterial3D = d.n.material_override
		var c: Color = mt.albedo_color
		c.a = d.a0 * (1.0 - u)
		mt.albedo_color = c
		var sz: float = d.size0 * (1.0 + d.grow * u)
		(d.n.mesh as QuadMesh).size = Vector2(sz, sz)
		d.n.look_at(cam_pos, Vector3.UP, true)
