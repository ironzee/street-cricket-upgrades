extends SceneTree
## Run with a disposable XDG_DATA_HOME. Covers clear sightlines, material isolation and ground birds.
const KIT := preload("res://character/beach/player_kit.gdshader")
var failures := 0

func _initialize(): call_deferred("run")

func check(value: bool, message: String):
	print("PASS " if value else "FAIL ", message)
	if not value: failures += 1

func kit_mesh(actor: Node3D) -> MeshInstance3D:
	for mesh: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
		if mesh.material_override is ShaderMaterial and mesh.material_override.shader == KIT:
			return mesh
	return null

func run():
	var settings := ConfigFile.new()
	settings.set_value("settings", "tod", "auto")
	settings.save("user://rooftopxi.cfg")
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	check(m.meta.tod_mode == "day" and m.tod_name == "day", "a profile saved with Auto starts in DAY")
	m.meta._cycle_tod()
	m.meta._cycle_tod()
	check(m.meta.tod_mode == "dusk" and m.tod_name == "dusk", "DUSK can still be selected")
	m.meta.tod_mode = "day"
	m.meta._apply_tod()
	m.set_process(false)
	m.cam_rig.set_process(false)
	m.flow.force_defaults()
	m.flow.launch_match()
	m.next_ball()
	var rig = m.cam_rig
	rig.pos = rig.CREASE_POS
	rig.look = rig.CREASE_LOOK
	rig.fov = rig.CREASE_FOV
	rig._apply_broadcast_view()
	var players: Array[MeshInstance3D] = [kit_mesh(m.batter), kit_mesh(m.nonstriker), kit_mesh(m.bowler), kit_mesh(m.keeper)]
	if players.has(null):
		check(false, "all four player roles have an actual kit mesh")
		quit(1)
		return
	var originals: Array[Material] = []
	for mesh in players: originals.append(mesh.material_override)
	m.keeper.position = m.batter.position + Vector3(1.6, 0.0, -1.9)
	rig._update_sightline(true)
	check(players[3].material_override == originals[3], "a keeper behind the striker stays opaque")
	var between: Vector3 = m.cam.position.lerp(m.batter.position + Vector3.UP * .6, .70)
	m.keeper.position = Vector3(between.x, 0.15, between.z)
	var keeper_origin: Vector3 = m.keeper.position
	check(rig._keeper_blocks_batter(m.cam.position), "test setup puts the keeper in the batting sightline")
	rig._update_sightline(true)
	check(not rig._keeper_blocks_batter(m.cam.position) and players[3].material_override == originals[3] and m.keeper.position == keeper_origin, "camera clears the keeper without fading or moving him")
	for i in 3:
		var material := players[i].material_override as ShaderMaterial
		check(material == originals[i] and is_equal_approx(float(material.get_shader_parameter("crease_visibility")), 1.0), "protected role %d never receives a fade" % i)
	rig._update_sightline(false)
	check(players[3].material_override == originals[3], "keeper material stays opaque outside the delivery view")
	# Use the regular frame path for bird visibility while batting and bowling.
	m.set_process(true)
	await process_frame
	await process_frame
	var any_bird_visible := false
	for bird: Dictionary in m.mynas: any_bird_visible = any_bird_visible or bird.n.is_visible_in_tree()
	check(not any_bird_visible, "ground birds stay away during a batting delivery")
	m.state = m.BOWLING
	m.bowl.phase = "run"
	for bird: Dictionary in m.mynas: bird.n.show()
	await process_frame
	await process_frame
	any_bird_visible = false
	for bird: Dictionary in m.mynas: any_bird_visible = any_bird_visible or bird.n.is_visible_in_tree()
	check(not any_bird_visible, "ground birds stay away during a user-bowled delivery")
	m.queue_free()
	await process_frame
	quit(1 if failures else 0)
