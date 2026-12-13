extends SceneTree
# Fireball concept mockup v2 (visual only, not wired into gameplay):
# realistic fire built from the Effekseer repo's sample effect textures
# (github.com/effekseer/Effekseer, Release/Sample): glow.png, Flame01.png,
# Spark001.png, smoke_tex.png. Rendered as additive/alpha billboards.
# A: perfectly timed clean-contact six - thin heat trail behind the ball.
# B: exceptional delivery that bowls the batter - charred stumps, flame licks,
#    sparks and smoke as the wicket breaks.
var m: Node
var output := "user://fireball/"
var rng := RandomNumberGenerator.new()
var fx_nodes: Array = []
var tex := {}
var ribbons: Array = []

func _initialize(): call_deferred("go")

func load_tex(name: String) -> ImageTexture:
	if tex.has(name): return tex[name]
	var img := Image.load_from_file("/tmp/fire-tex/premult/" + name)
	var t := ImageTexture.create_from_image(img)
	tex[name] = t
	return t

func load_tex_alpha(name: String) -> ImageTexture:
	var key := name + "#a"
	if tex.has(key): return tex[key]
	var img := Image.load_from_file("/tmp/fire-tex/" + name)
	var t := ImageTexture.create_from_image(img)
	tex[key] = t
	return t

func sprite(parent: Node, texname: String, at: Vector3, size: float, tint: Color, additive := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	mi.mesh = q
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.params_cull_mode = BaseMaterial3D.CULL_DISABLED
	mt.albedo_texture = load_tex_alpha(texname)
	mt.albedo_color = tint
	mt.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.disable_fog = true
	mi.material_override = mt
	parent.add_child(mi)
	mi.position = at
	fx_nodes.append(mi)
	return mi

# Single feathered ribbon, rather than a chain of dots, for the path behind the ball.
func ribbon(front: Vector3, back: Vector3, size: float):
	var mi := MeshInstance3D.new()
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	mt.disable_fog = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.albedo_texture = load_tex_alpha("heat_ribbon.png")
	mi.material_override = mt
	m.add_child(mi)
	ribbons.append([mi, front, back, size])

func draw_ribbons(cam_pos: Vector3):
	for data in ribbons:
		var front: Vector3 = data[1]
		var back: Vector3 = data[2]
		var axis := (back - front).normalized()
		var across := axis.cross((cam_pos - front).normalized()).normalized() * float(data[3])
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var positions := [front-across, front+across, back-across, back+across]
		var uvs := [Vector2(0,0),Vector2(0,1),Vector2(1,0),Vector2(1,1)]
		for k in [0,1,2,1,3,2]:
			surface.set_uv(uvs[k])
			surface.add_vertex(positions[k])
		data[0].mesh = surface.commit()

func heat_trail(ball_at: Vector3, back: Vector3) -> void:
	var dir := back.normalized()
	ribbon(ball_at + dir * 0.12, ball_at - back * 0.97, 0.48)
	sprite(m, "glow.png", ball_at, 1.65, Color(1.0, 0.39, 0.08, 0.35))
	sprite(m, "glow.png", ball_at, 0.72, Color(1.0, 0.76, 0.38, 0.62))
	for i in range(19):
		var u := pow(rng.randf(), 1.5)
		var jitter := Vector3(rng.randf_range(-0.27, 0.27), rng.randf_range(-0.29, 0.32), rng.randf_range(-0.16, 0.16)) * (0.4+u)
		var at := ball_at - back * u + jitter
		sprite(m, "Spark001.png", at, rng.randf_range(0.035, 0.105), Color(1.0, rng.randf_range(0.5, 0.85), 0.27, rng.randf_range(0.45, 0.85)), false)
	for i in range(15):
		var u := float(i) / 15.0
		var at := ball_at - back * (0.22 + u * 0.73) + Vector3(rng.randf_range(-0.25, 0.25), rng.randf_range(-0.05, 0.31), rng.randf_range(-0.2, 0.2))
		sprite(m, "smoke_tex.png", at, rng.randf_range(0.5, 1.05), Color(0.225, 0.18, 0.20, 0.105), false)

func char_stumps(zkey: float) -> void:
	if not m.stump_sets.has(zkey): return
	var parts: Array = m.stump_sets[zkey][0]
	for pn in parts:
		var m0: Material = pn.material_override
		if m0 is StandardMaterial3D:
			var dup: StandardMaterial3D = m0.duplicate()
			dup.albedo_color = Color(0.09, 0.06, 0.04)
			dup.emission_enabled = true
			dup.emission = Color(0.24, 0.05, 0.015)
			dup.emission_energy_multiplier = 0.3
			pn.material_override = dup

func burn_wicket(zkey: float) -> void:
	char_stumps(zkey)
	if not m.stump_sets.has(zkey): return
	var parts: Array = m.stump_sets[zkey][0]
	# flame licks on the breaking pieces
	for i in range(mini(3, parts.size())):
		var p: Vector3 = parts[i].position
		sprite(m, "feathered_flame.png", p + Vector3(0, 0.27, 0), rng.randf_range(0.70, 1.02), Color(1.0, 0.95, 0.85, 0.89), true)
		sprite(m, "glow.png", p + Vector3(0, 0.14, 0), rng.randf_range(1.0, 1.4), Color(1.0, 0.45, 0.09, 0.26), true)
	# Dark wood chips around the still-readable stump silhouettes.
	var charcoal := StandardMaterial3D.new()
	charcoal.albedo_color = Color(0.14, 0.072, 0.043)
	charcoal.roughness = 0.98
	var ember := charcoal.duplicate() as StandardMaterial3D
	ember.albedo_color = Color(0.28, 0.09, 0.035)
	ember.emission_enabled = true
	ember.emission = Color(1.0, 0.30, 0.055)
	ember.emission_energy_multiplier = 0.5
	for i in range(21):
		var chip := MeshInstance3D.new()
		var wood := BoxMesh.new()
		var w := rng.randf_range(0.017, 0.058)
		wood.size = Vector3(w, w * rng.randf_range(1.7, 4.0), w * 0.62)
		chip.mesh = wood
		chip.material_override = ember if i % 5 == 0 else charcoal
		m.add_child(chip)
		chip.position = Vector3(rng.randf_range(-0.72,0.72), rng.randf_range(0.09,1.40), zkey + rng.randf_range(0.0,0.84))
		chip.rotation = Vector3(rng.randf_range(-2.2,2.2), rng.randf_range(-1.5,1.5), rng.randf_range(-2.4,2.4))
	# spark shower off the break
	for i in range(36):
		var at := Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(0.05, 1.5), zkey + rng.randf_range(-0.6, 0.9))
		sprite(m, "Spark001.png", at, rng.randf_range(0.025, 0.105), Color(1.0, rng.randf_range(0.45, 0.87), 0.3, 0.88), true)
	# smoke rising off the burning wicket
	for i in range(5):
		var at := Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(0.7, 2.3), zkey + rng.randf_range(-0.3, 0.3))
		sprite(m, "smoke_tex.png", at, rng.randf_range(1.2, 2.2), Color(0.19, 0.15, 0.14, 0.34), false)

func clear_fx():
	for d in ribbons: d[0].queue_free()
	ribbons.clear()
	for n in fx_nodes:
		if is_instance_valid(n): n.queue_free()
	fx_nodes.clear()

func frame(name: String, cam_pos: Vector3, look: Vector3, fov := 60.0):
	m.cam.position = cam_pos
	m.cam.look_at(look)
	m.cam.fov = fov
	draw_ribbons(cam_pos)
	for n in fx_nodes:
		if is_instance_valid(n):
			n.look_at(cam_pos, Vector3.UP, true)
	await process_frame
	m.cam.look_at(look)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output + name + ".png")
	print("saved ", name)

func go():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fire-out="):
			output = arg.trim_prefix("--fire-out=").trim_suffix("/") + "/"
	var visual: bool = DisplayServer.get_name() != "headless"
	if visual:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	rng.seed = 7
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	for n in [m, m.flow, m.bowl, m.ui, m.cam_rig, m.head_look]: n.set_process(false)
	for tw in get_processed_tweens(): tw.kill()
	m.ui.banner.hide()
	m.fast = true
	m.flow.mode = "match"
	m.ex.set_difficulty("NORMAL")
	m.meta.stats.matches = 1
	m.ui.goto("")
	m.begin_innings()
	m.ball_live = false

	# --- A: the perfect six carries a thin heat trail over the roof ---
	m.set_time_of_day("dusk")
	m.Chars.play(m.batter, "bat_lofted_on")
	(m.batter.get_meta("anim") as AnimationPlayer).seek(0.42, true)
	m.ball.visible = false
	m.hud_callout.modulate.a = 0.0
	m.ui.banner.visible = false
	m.ui.toss_banner.visible = false
	var six_ball := Vector3(3.0, 4.8, -2.2)
	m.ball.position = six_ball
	m.ball.visible = true
	heat_trail(six_ball, Vector3(2.5, 3.8, -7.7))
	await frame("fireball-six", Vector3(9.5, 2.5, 8.5), Vector3(-1.0, 3.5, -1.5), 55.0)
	clear_fx()

	# --- B: the perfect ball chars and burns the wicket ---
	m.set_time_of_day("sunset")
	m.Chars.play(m.batter, "bat_drive")
	(m.batter.get_meta("anim") as AnimationPlayer).seek(0.16, true)
	m.Chars.play(m.keeper, "keeper_take")
	m.keeper.position += Vector3(-2.6, 0, 0.5)
	m.rng.seed = 192
	m.break_stumps(m.Z_STUMPS, Vector3(0.25, 0.4, 1.0))
	for tw in get_processed_tweens(): tw.custom_step(0.14)
	var in_ball := Vector3(0.1, 0.62, 7.45)
	m.ball.position = in_ball
	ribbon(in_ball, in_ball + Vector3(0.17, -0.13, -3.6), 0.37)
	sprite(m, "glow.png", in_ball, 0.55, Color(1.0, 0.56, 0.2, 0.52))
	burn_wicket(m.Z_STUMPS)
	await frame("fireball-bowled", Vector3(2.6, 1.9, 11.6), Vector3(-0.2, 0.7, 5.2), 54.0)
	clear_fx()
	m.restore_stumps()
	print("FIREBALL MOCK DONE")
	quit(0)
