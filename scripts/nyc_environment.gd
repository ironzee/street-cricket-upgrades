extends Node3D
## Display-only venue built from Ironzee's authored meshes, shared atlas textures,
## and approved street-canyon composition. No gameplay dimensions or RNG here.
const DIR = "res://art/nyc_environment/"
const FILES := ["01-red-brick-corner-walkup.glb", "02-brownstone-apartment-walkup.glb", "03-green-awning-corner-deli.glb", "04-bay-front-brownstone-rowhouse.glb", "05-prewar-industrial-loft.glb", "06-street-canyon.glb", "07-manhattan-distant-skyline.glb", "08-parallax-rear-rooftops.glb", "09-nyc-cedar-water-tank.glb", "10-xi-roof-access-penthouse.glb", "11-brick-parapet-corner.glb", "12-amber-gooseneck-lantern.glb", "13-brick-parapet-straight.glb", "14-concrete-roof-tile-module.glb"]
var mesh_library: Dictionary = {}
var urban_roof: Node3D
var brick_sections: MultiMeshInstance3D
var brick_corners: MultiMeshInstance3D
var sky_texture: ImageTexture

func load_mesh(id: int) -> Mesh:
	if mesh_library.has(id): return mesh_library[id]
	var sc := load(DIR + FILES[id - 1]) as PackedScene
	if not sc:
		push_error("Missing NYC model %s" % id)
		return null
	var inst := sc.instantiate()
	var source := inst as MeshInstance3D
	if not source:
		var meshes := inst.find_children("*", "MeshInstance3D", true, false)
		if not meshes.is_empty(): source = meshes[0]
	var mesh: Mesh = source.mesh if source else null
	if mesh:
		for i in mesh.get_surface_count():
			var surface := mesh.surface_get_material(i) as BaseMaterial3D
			if surface: surface.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mesh_library[id] = mesh
	else:
		push_error("NYC model %s did not import a mesh" % id)
	inst.free()
	return mesh

func location(at: Vector3, yaw: float, size := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)).scaled_local(size), at)

func place(parent: Node3D, id: int, label: String, at: Vector3, yaw: float, size := Vector3.ONE) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.name = label
	obj.mesh = load_mesh(id)
	obj.transform = location(at, yaw, size)
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(obj)
	return obj

func repeat(parent: Node3D, id: int, label: String, positions: Array[Transform3D]) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = load_mesh(id)
	mm.instance_count = positions.size()
	for i in positions.size(): mm.set_instance_transform(i, positions[i])
	var obj := MultiMeshInstance3D.new()
	obj.name = label
	obj.multimesh = mm
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(obj)
	return obj

func build_city(parent: Node3D) -> void:
	for side in [-1., 1.]:
		var face := 0. if side < 0. else 180.
		var tag := "Far" if side < 0. else "Reverse"
		place(parent, 1, tag + "RedBrick", Vector3(-17.0, -5.6, side*27.), face-14.)
		place(parent, 2, tag + "Brownstone", Vector3(17.5, -5.2, side*28.), face+10.)
		place(parent, 3, tag + "Deli", Vector3(10.2, -7.0, side*35.), face-8.)
		place(parent, 6, tag + "StreetCanyon", Vector3(1.8, -11.0, side*52.), face, Vector3(1.35,1.0,1.0))
		place(parent, 8, tag + "ParallaxLeft", Vector3(-35., -5.5, side*77.), face)
		place(parent, 8, tag + "ParallaxRight", Vector3(33., -5.0, side*82.), face)
		place(parent, 7, tag + "Manhattan", Vector3(3.0, -9.0, side*148.), face, Vector3(1.32,.57,.83))
	for side in [-1.,1.]:
		place(parent, 4, "SideBrownstone", Vector3(side*26., -4.5, -9.), -side*90.+14.)
		place(parent, 5, "SideLoft", Vector3(side*29., -5.7, 6.), -side*90.-13.)
		place(parent, 1, "SideWalkup", Vector3(side*32., -4.1, 19.), -side*90.)

func build_roof(parent: Node3D, half: float, wall_height: float) -> void:
	urban_roof = Node3D.new()
	urban_roof.name = "IronzeeNYCCourtArt"
	parent.add_child(urban_roof)
	var hut_at := Vector3(-14.55,0.,-12.8)
	var hut_size := Vector3(1.35,1.25,1.23)
	place(urban_roof, 10, "BrickPenthouse", hut_at, 3., hut_size)
	place(urban_roof, 9, "CedarWaterTank", hut_at + Vector3(1.02,3.90,-.68), -7., Vector3.ONE*.78)
	var p := half+.23
	var yh := wall_height/1.19
	var corners: Array[Transform3D] = []
	corners.append(location(Vector3(-p,0,p),0.,Vector3(1.,yh,1.)))
	corners.append(location(Vector3(p,0,p),90.,Vector3(1.,yh,1.)))
	corners.append(location(Vector3(p,0,-p),180.,Vector3(1.,yh,1.)))
	corners.append(location(Vector3(-p,0,-p),270.,Vector3(1.,yh,1.)))
	brick_corners = repeat(urban_roof,11,"BrickCorners",corners)
	var walls: Array[Transform3D] = []
	var step := (p-2.)/6.
	for i in 12:
		var f := (i-5.5)*step
		var s := Vector3(step/3.12,yh,1.)
		walls.append(location(Vector3(f,0,-p),0.,s))
		walls.append(location(Vector3(f,0,p),180.,s))
		walls.append(location(Vector3(-p,0,f),90.,s))
		walls.append(location(Vector3(p,0,f),-90.,s))
	brick_sections = repeat(urban_roof,13,"BrickParapet",walls)
	var fixtures: Array[Transform3D] = []
	for x in [-15.,-8.,0.,8.,15.]:
		fixtures.append(location(Vector3(x,.27,-half+.02),0.,Vector3.ONE*.85))
		fixtures.append(location(Vector3(x,.27,half-.02),180.,Vector3.ONE*.85))
	for z in [-13.,-4.,5.,14.]:
		fixtures.append(location(Vector3(-half+.02,.27,z),90.,Vector3.ONE*.85))
		fixtures.append(location(Vector3(half-.02,.27,z),-90.,Vector3.ONE*.85))
	repeat(urban_roof,12,"AmberWallLanterns",fixtures)
	var tiles: Array[Transform3D] = []
	for x in range(-5,6):
		for z in range(-5,6):
			tiles.append(location(Vector3(x*4.,-.043,z*4.),0.))
	var deck := repeat(urban_roof,14,"ConcreteDeck",tiles)
	for i in deck.multimesh.mesh.get_surface_count():
		var material := deck.multimesh.mesh.surface_get_material(i) as BaseMaterial3D
		if material: material.albedo_color *= Color(.79,.76,.72,1.)
	# One warm exterior light at the roof-access door, not one light per fixture.
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(-14.,2.78,-9.8)
	lamp.light_color = Color(1.,.70,.40)
	lamp.omni_range = 7.
	lamp.light_energy = 1.52
	urban_roof.add_child(lamp)

func sky() -> ImageTexture:
	if sky_texture: return sky_texture
	var img := Image.new()
	if img.load_jpg_from_buffer(FileAccess.get_file_as_bytes(DIR + "sky-only.rjpg")) == OK:
		img.generate_mipmaps()
		sky_texture = ImageTexture.create_from_image(img)
	return sky_texture

func flash_brick(tint: Color) -> void:
	for brick in [brick_corners,brick_sections]:
		var mesh: Mesh = brick.multimesh.mesh
		for i in mesh.get_surface_count():
			var material := mesh.surface_get_material(i) as BaseMaterial3D
			if not material: continue
			material.emission_enabled = true
			material.emission = tint
			material.emission_energy_multiplier = .36
			create_tween().tween_property(material,"emission_energy_multiplier",0.,.70)
