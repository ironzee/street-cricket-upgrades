extends Node3D
## Display-only lighting pass. The main viewport stays on the WebGL renderer.
const CONCRETE := preload("res://art/lighting/concrete.gdshader")
const WINDOW := preload("res://art/lighting/window.gdshader")
const HAZE := preload("res://art/lighting/haze.gdshader")
const RUNOFF := preload("res://art/lighting/runoff.gdshader")
const REFLECTION_LAYER := 19
# Away from the pitch, beside the cedar tank and the access shed.
const RUNOFF_AT := Vector3(-11.50, 0.016, -9.68)

var camera: Camera3D
var environment: Environment
var sun: DirectionalLight3D
var haze: MeshInstance3D
var runoff: MeshInstance3D
var mirror: SubViewport
var mirror_camera: Camera3D
var mirror_environment: Environment
var window_materials: Array[ShaderMaterial] = []
var level := 1
var brooklyn := true
var golden_air := true

func setup(p_camera: Camera3D, p_environment: Environment, p_sun: DirectionalLight3D, city: Node3D, roof: Node3D) -> void:
	camera = p_camera
	environment = p_environment
	sun = p_sun
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.02
	environment.tonemap_white = 1.65
	environment.adjustment_contrast = 1.035
	environment.adjustment_saturation = 1.08
	environment.ssao_radius = .65
	environment.ssao_intensity = 1.15
	environment.ssao_power = 1.05
	environment.ssao_detail = .38
	environment.glow_intensity = .62
	environment.glow_bloom = 0.0
	environment.glow_hdr_threshold = 1.02
	environment.glow_hdr_scale = 1.10
	# Match the soft source in the sunset art without changing the light direction.
	sun.light_angular_distance = 1.8
	sun.directional_shadow_blend_splits = true

	_apply_deck(roof.get_node("ConcreteDeck") as MultiMeshInstance3D)
	for node in city.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		if not mesh_node.visible or mesh_node.mesh == null:
			continue
		mesh_node.set_layer_mask_value(REFLECTION_LAYER, true)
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

	var wet_plane := PlaneMesh.new()
	wet_plane.size = Vector2(1.72, 1.02)
	runoff = MeshInstance3D.new()
	runoff.name = "CedarTankRunoff"
	runoff.mesh = wet_plane
	runoff.position = RUNOFF_AT
	runoff.rotation_degrees.y = -14.0
	runoff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var water := ShaderMaterial.new()
	water.shader = RUNOFF
	runoff.material_override = water
	roof.add_child(runoff)

	if DisplayServer.get_name() == "headless":
		return
	mirror = SubViewport.new()
	mirror.name = "CedarRunoffPlanarReflection"
	mirror.size = Vector2i(256, 144)
	mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
	mirror.positional_shadow_atlas_size = 0
	add_child(mirror)
	mirror_camera = Camera3D.new()
	mirror_camera.cull_mask = 0
	mirror_camera.set_cull_mask_value(REFLECTION_LAYER, true)
	mirror_camera.environment = environment.duplicate() as Environment
	mirror_environment = mirror_camera.environment
	mirror_environment.glow_enabled = false
	mirror_environment.ssao_enabled = false
	# Keep this low-res viewport as raw scene color; main camera tone-maps once.
	mirror_environment.adjustment_enabled = false
	mirror_environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	mirror_environment.tonemap_exposure = 1.0
	mirror.add_child(mirror_camera)
	mirror_camera.make_current()
	water.set_shader_parameter("mirror_atlas", mirror.get_texture())
	RenderingServer.frame_pre_draw.connect(_update_mirror)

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
	golden_air = tod != "day"
	if brooklyn and tod in ["golden", "sunset"]:
		# Keep the concrete warm and the teal/purple kits readable in shade.
		environment.ambient_light_color = Color(.76, .78, .94)
		environment.ambient_light_energy = .53
		sun.light_color = Color(1.0, .83, .61)
		sun.light_energy = 1.02
	var mist := haze.material_override as ShaderMaterial
	var haze_color := {"day": Color(.64, .75, .89), "golden": Color(.76, .65, .60), "sunset": Color(.72, .54, .58), "dusk": Color(.61, .43, .61), "night": Color(.21, .27, .48)}
	mist.set_shader_parameter("mist", haze_color[tod])
	mist.set_shader_parameter("sunlight_dir", sun.transform.basis.z)
	mist.set_shader_parameter("density", .011 if tod in ["sunset", "dusk"] else .008)
	var water := runoff.material_override as ShaderMaterial
	water.set_shader_parameter("sky_low", palette.hor)
	water.set_shader_parameter("sky_high", palette.top)
	water.set_shader_parameter("caustics_light", .075 if tod in ["night", "dusk"] else .32)
	for pane in window_materials:
		pane.set_shader_parameter("sky_low", palette.hor)
		pane.set_shader_parameter("sky_high", palette.top)
	for row in bulbs:
		var material := (row.n as MeshInstance3D).material_override as StandardMaterial3D
		material.emission_energy_multiplier = 2.4 if tod in ["golden", "sunset", "dusk"] else 1.8
	if mirror_environment:
		mirror_environment.ambient_light_color = environment.ambient_light_color
		mirror_environment.ambient_light_energy = environment.ambient_light_energy
		mirror_environment.fog_light_color = environment.fog_light_color
		mirror_environment.fog_density = environment.fog_density
	_refresh_visibility()

func _refresh_visibility() -> void:
	if not haze:
		return
	haze.visible = brooklyn and level >= 1
	environment.ssao_enabled = level == 2
	environment.glow_enabled = golden_air and level >= 1

func _update_mirror() -> void:
	if not is_instance_valid(camera) or not is_instance_valid(runoff):
		return
	var viewport_size := camera.get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var p := runoff.global_position
	var screen := Rect2(Vector2.ZERO, viewport_size).grow(24.0)
	var visible_water := brooklyn and level >= 1 and camera.global_position.y > p.y + .07 and not camera.is_position_behind(p) and screen.has_point(camera.unproject_position(p))
	var water := runoff.material_override as ShaderMaterial
	water.set_shader_parameter("mirror_live", visible_water)
	mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible_water else SubViewport.UPDATE_DISABLED
	if not visible_water:
		return
	mirror.size = Vector2i(256, maxi(80, roundi(256.0 * viewport_size.y / viewport_size.x)))
	mirror_camera.fov = camera.fov
	mirror_camera.keep_aspect = camera.keep_aspect
	mirror_camera.near = camera.near
	mirror_camera.far = camera.far
	var center := camera.global_position
	center.y = 2.0 * p.y - center.y
	var forward := -camera.global_basis.z
	var up := camera.global_basis.y
	forward.y = -forward.y
	up.y = -up.y
	mirror_camera.look_at_from_position(center, center + forward, up)
