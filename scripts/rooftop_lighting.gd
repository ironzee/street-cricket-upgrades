extends Node3D
## Display-only lighting pass. The main viewport stays on the WebGL renderer.
const CONCRETE := preload("res://art/lighting/concrete.gdshader")
const WINDOW := preload("res://art/lighting/window.gdshader")
const HAZE := preload("res://art/lighting/haze.gdshader")

var environment: Environment
var sun: DirectionalLight3D
var haze: MeshInstance3D
var contact: MultiMeshInstance3D
var game: Node3D
var window_materials: Array[ShaderMaterial] = []
var level := 1
var brooklyn := true
var evening := false

func setup(p_game: Node3D, p_environment: Environment, p_sun: DirectionalLight3D, city: Node3D, roof: Node3D) -> void:
	game = p_game
	environment = p_environment
	sun = p_sun
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = .91
	environment.tonemap_white = 1.52
	environment.adjustment_contrast = 1.09
	environment.adjustment_saturation = 1.14
	environment.ssao_radius = .65
	environment.ssao_intensity = 1.35
	environment.ssao_power = 1.05
	environment.ssao_detail = .38
	environment.glow_intensity = .30
	environment.glow_bloom = 0.0
	environment.glow_hdr_threshold = 1.17
	environment.glow_hdr_scale = 1.10
	# Match the soft source in the sunset art without changing the light direction.
	sun.light_angular_distance = 1.8
	sun.directional_shadow_blend_splits = true

	_apply_deck(roof.get_node("ConcreteDeck") as MultiMeshInstance3D)
	for node in city.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		if not mesh_node.visible or mesh_node.mesh == null:
			continue
		for i in mesh_node.mesh.get_surface_count():
			var original := mesh_node.get_active_material(i) as StandardMaterial3D
			if original == null or not original.resource_name.begins_with("glass-") or original.albedo_texture == null:
				continue
			var pane := ShaderMaterial.new()
			pane.shader = WINDOW
			pane.set_shader_parameter("window_atlas", original.albedo_texture)
			pane.set_shader_parameter("glass_tint", original.albedo_color)
			pane.set_shader_parameter("pane_light", original.emission if original.emission_enabled else Color.BLACK)
			mesh_node.set_surface_override_material(i, pane)
			window_materials.append(pane)

	var full_quad := QuadMesh.new()
	full_quad.size = Vector2(2.0, 2.0)
	haze = MeshInstance3D.new()
	haze.name = "StreetCanyonFogVolume"
	haze.mesh = full_quad
	haze.extra_cull_margin = 4096.0
	haze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mist := ShaderMaterial.new()
	mist.shader = HAZE
	mist.render_priority = -2
	haze.material_override = mist
	add_child(haze)

	_make_contact_shadows()

func _make_contact_shadows() -> void:
	# Ambient contact gradients stay readable even on the Low tier. Use one draw
	# for all the characters and both wickets, with no extra lights or physics.
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, .23, .55, .79, 1.0])
	gradient.colors = PackedColorArray([Color(.10,.075,.11,.58), Color(.10,.075,.11,.46), Color(.10,.075,.11,.18), Color(.10,.075,.11,.035), Color(0,0,0,0)])
	var fade := GradientTexture2D.new()
	fade.width = 32
	fade.height = 32
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(.5,.5)
	fade.fill_to = Vector2(1,.5)
	fade.gradient = gradient
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_texture = fade
	material.render_priority = 1
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = plane
	instances.instance_count = 12
	contact = MultiMeshInstance3D.new()
	contact.name = "CreaseContactShadows"
	contact.multimesh = instances
	contact.material_override = material
	contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(contact)
	_update_contacts()

func _process(_delta: float) -> void:
	_update_contacts()

func _update_contacts() -> void:
	if not contact or not is_instance_valid(game):
		return
	var mm := contact.multimesh
	var actors: Array = [game.batter, game.nonstriker, game.bowler, game.keeper, game.umpire, game.sq_umpire] + game.fielders
	for i in 10:
		var player := actors[i] as Node3D if i < actors.size() else null
		var p := player.global_position if is_instance_valid(player) and player.is_visible_in_tree() else Vector3(0,-10,0)
		var scale := Vector3(.93, 1, .79) if p.y < .26 else Vector3(.63, 1, .54)
		p.y = .012 if p.y > -5 else p.y
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(scale), p))
	for i in 2:
		var z: float = game.Z_STUMPS if i == 0 else game.Z_BOWL_STUMPS
		var p := Vector3(0, .012, z)
		var pieces: Array = game.stump_sets.get(z, [[],[]])[0]
		if not pieces.is_empty() and (pieces[1].position - Vector3(0,.425,z)).length_squared() > .08:
			p.y = -10.0
		mm.set_instance_transform(10 + i, Transform3D(Basis.from_scale(Vector3(.81,1,.46)),p))

func _apply_deck(deck: MultiMeshInstance3D) -> void:
	var mesh := deck.multimesh.mesh
	for i in mesh.get_surface_count():
		var material := mesh.surface_get_material(i) as StandardMaterial3D
		if material == null or not material.resource_name.begins_with("concrete") or material.albedo_texture == null:
			continue
		var detail := ShaderMaterial.new()
		detail.shader = CONCRETE
		detail.set_shader_parameter("concrete_atlas", material.albedo_texture)
		detail.set_shader_parameter("concrete_detail", _detail_texture())
		detail.set_shader_parameter("base_tint", material.albedo_color.lerp(Color(1.0, .98, .96), .38))
		mesh.surface_set_material(i, detail)

func _detail_texture() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.seed = 130
	noise.frequency = .132
	noise.fractal_octaves = 3
	const N := 128
	var height := noise.get_seamless_image(N, N, false, false, 0.20)
	var map := Image.create_empty(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var n := height.get_pixel(x, y).r
			var nx := height.get_pixel(posmod(x - 1, N), y).r - height.get_pixel((x + 1) % N, y).r
			var ny := height.get_pixel(x, posmod(y - 1, N)).r - height.get_pixel(x, (y + 1) % N).r
			var cavity := smoothstep(.12, .82, n)
			var rough := smoothstep(.16, .84, .85 * n + .15 * height.get_pixel((x + 61) % N, (y + 57) % N).r)
			map.set_pixel(x, y, Color(.5 + nx * .58, .5 + ny * .58, cavity, rough))
	map.generate_mipmaps()
	return ImageTexture.create_from_image(map)

func set_quality(value: int) -> void:
	level = value
	_refresh_visibility()

func set_venue(is_brooklyn: bool) -> void:
	brooklyn = is_brooklyn
	_refresh_visibility()

func apply_time(tod: String, palette: Dictionary, bulbs: Array) -> void:
	evening = tod in ["golden", "sunset", "dusk", "night"]
	if tod == "dusk":
		environment.ambient_light_color = Color(.72, .73, .88)
		environment.ambient_light_energy = .58
		sun.light_color = Color(1.0, .82, .73)
		sun.light_energy = .68
	var mist := haze.material_override as ShaderMaterial
	var haze_color := {"day": Color(.64, .75, .89), "golden": Color(.76, .65, .60), "sunset": Color(.72, .54, .58), "dusk": Color(.55, .48, .60), "night": Color(.21, .27, .48)}
	mist.set_shader_parameter("mist", haze_color[tod])
	mist.set_shader_parameter("sunlight_dir", sun.transform.basis.z)
	mist.set_shader_parameter("density", .004 if tod == "dusk" else .006)
	for pane in window_materials:
		pane.set_shader_parameter("sky_low", palette.hor)
		pane.set_shader_parameter("sky_high", palette.top)
	for row in bulbs:
		var material := (row.n as MeshInstance3D).material_override as StandardMaterial3D
		material.emission_energy_multiplier = 2.4 if tod in ["golden", "sunset", "dusk"] else 1.8
	_refresh_visibility()

func _refresh_visibility() -> void:
	if not haze:
		return
	haze.visible = brooklyn and evening and level >= 1
	environment.ssao_enabled = level == 2
	environment.glow_enabled = evening and level >= 1
