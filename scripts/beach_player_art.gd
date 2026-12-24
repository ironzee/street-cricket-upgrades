extends RefCounted
## CC0 render meshes fitted to Rooftop XI's skeleton. This module never plays
## an animation or owns any gameplay transforms, hitboxes, or match state.
const BASE := "res://character/beach/"
const KIT_SHADER = preload("res://character/beach/player_kit.gdshader")
const NUMBERS = preload("res://character/beach/shirt_numbers.png")
const FACE_M = preload("res://character/beach/male_head.webp")
const FACE_F = preload("res://character/beach/female_head.webp")
const KIT_M = preload("res://character/beach/male_kit_detail.webp")
const KIT_F = preload("res://character/beach/female_kit_detail.webp")
const STRIDE := 27
static var meshes: Dictionary = {}
static var gear_material: StandardMaterial3D

static func _mesh(key: String, skinned: bool) -> ArrayMesh:
	if meshes.has(key):
		return meshes[key]
	var raw := FileAccess.get_file_as_bytes(BASE + key + ".rxm").decompress_dynamic(2000000, FileAccess.COMPRESSION_GZIP)
	assert(raw.size() >= 12 and raw.slice(0,4).get_string_from_ascii() == "RXM1", "Invalid player mesh: " + key)
	var count := raw.decode_u32(4)
	var index_count := raw.decode_u32(8)
	assert(raw.size() == 12 + count * STRIDE + index_count * 2, "Truncated player mesh: " + key)
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var colors := PackedColorArray()
	var joints := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	positions.resize(count); normals.resize(count); colors.resize(count)
	uv.resize(count); uv2.resize(count); indices.resize(index_count)
	if skinned:
		joints.resize(count*4); weights.resize(count*4)
	var off := 12
	for i in range(count):
		positions[i] = Vector3(raw.decode_s16(off), raw.decode_s16(off+2), raw.decode_s16(off+4)) / 10000.0
		normals[i] = (Vector3(raw.decode_s8(off+6), raw.decode_s8(off+7), raw.decode_s8(off+8)) / 127.0).normalized()
		uv[i] = Vector2(raw.decode_u16(off+9), raw.decode_u16(off+11)) / 65535.0
		colors[i] = Color8(raw[off+13],raw[off+14],raw[off+15],raw[off+16])
		uv2[i] = Vector2(raw[off+17],raw[off+18]) / 255.0
		if skinned:
			var sum := 0.0
			for j in range(4): sum += raw[off+23+j]
			for j in range(4):
				joints[i*4+j] = raw[off+19+j]
				weights[i*4+j] = raw[off+23+j] / maxf(sum,1.0)
		off += STRIDE
	for i in range(index_count): indices[i] = raw.decode_u16(off+i*2)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	if skinned:
		arrays[Mesh.ARRAY_BONES] = joints
		arrays[Mesh.ARRAY_WEIGHTS] = weights
	var loaded := ArrayMesh.new()
	loaded.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	meshes[key] = loaded
	return loaded

static func _skin_mesh(key: String, sk: Skeleton3D, skin: Skin, look: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(key, true)
	mi.material_override = look
	mi.skin = skin
	mi.skeleton = NodePath("..")
	# Godot cannot infer the furthest running leg or the fully extended loft/sweep.
	mi.custom_aabb = AABB(Vector3(-1.5,-.65,-1.4), Vector3(3.,3.35,2.8))
	sk.add_child(mi)
	return mi

static func _part(key: String, parent: Node3D, look: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(key, false)
	mi.material_override = look
	parent.add_child(mi)
	return mi

static func _look(pal: PackedColorArray, mode: int) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = KIT_SHADER
	sm.set_shader_parameter("pal",pal)
	sm.set_shader_parameter("part_mode",mode)
	sm.set_shader_parameter("crease_visibility", 1.0)
	return sm

static func _attach(sk: Skeleton3D, bone: String) -> BoneAttachment3D:
	var a := BoneAttachment3D.new()
	a.bone_name = bone
	sk.add_child(a)
	return a

static func fit(model: Node3D, sk: Skeleton3D, skin: Skin, pal: PackedColorArray, i: int, cap: bool, hair_kind: String, bat: Node3D, pads: Array) -> void:
	if gear_material == null:
		gear_material = StandardMaterial3D.new()
		gear_material.vertex_color_use_as_albedo = true
		gear_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		gear_material.roughness = .78
	var kind := "female" if i % 4 == 1 or i % 7 == 4 else "male"
	var body_look := _look(pal, 0)
	body_look.set_shader_parameter("number_tile", float(i % 11))
	body_look.set_shader_parameter("jersey_atlas", NUMBERS)
	body_look.set_shader_parameter("kit_detail", KIT_F if kind == "female" else KIT_M)
	var body := _skin_mesh(kind, sk, skin, body_look)
	var gloves_look := _look(pal, 2)
	gloves_look.set_shader_parameter("has_number", false)
	var batting_gloves := _skin_mesh("bat_hands", sk, skin, gloves_look)
	var head_look := _look(pal, 1)
	head_look.set_shader_parameter("face_tex", FACE_F if kind == "female" else FACE_M)
	var hair_look := _look(pal, 2)
	var head := _attach(sk, "head")
	_part(kind+"_head",head,head_look)
	var style: String = {"hair_mop":"swept", "hair_braid":"ponytail", "hair_headband":"bob", "hair_wavy":"fringe"}.get(hair_kind,"swept")
	var hair := _part(style,head,hair_look)
	var cap_mesh := _part("cap",head,hair_look) if cap else null
	var helmet := _part("helmet",head,hair_look)
	var hat := _part("umpire_hat",head,gear_material)
	var blade_look := gear_material.duplicate() as StandardMaterial3D
	for old in bat.get_children(): old.hide()
	var blade := _part("bat",bat,blade_look)
	model.set_meta("beach_blade",blade)
	var pad_bat := []
	var pad_keeper := []
	for pad in pads:
		# The tested BoxMesh is kept for pad_touch; only its rendered surface is replaced.
		pad.hide()
		pad_bat.append(_part("pad_bat",pad.get_parent(),gear_material))
		pad_keeper.append(_part("pad_keeper",pad.get_parent(),gear_material))
	var kept_gloves := []
	for j in range(2):
		var hand := _attach(sk, "wrL" if j==0 else "wrR")
		kept_gloves.append(_part("keeper_r" if j==0 else "keeper_l",hand,gear_material))
		_part("boot",_attach(sk,"knL" if j==0 else "knR"),gear_material)
	model.set_meta("mat",body_look) # Story jersey overlays keep their existing palette slot.
	model.set_meta("beach_parts", {"body":body, "batting_gloves":batting_gloves,
		"hair":hair,"cap":cap_mesh,"helmet":helmet,"hat":hat,"keeper_gloves":kept_gloves,
		"batter_pads":pad_bat,"keeper_pads":pad_keeper,"head_look":head_look,"hair_look":hair_look})
	set_role(model,"field")

static func set_role(model: Node3D, role: String) -> void:
	var parts: Dictionary = model.get_meta("beach_parts")
	model.get_meta("mat").set_shader_parameter("cover_hands", role in ["bat","keeper"])
	parts.batting_gloves.visible = role == "bat"
	parts.helmet.visible = role in ["bat","keeper"]
	parts.hat.visible = role == "umpire"
	parts.hair.visible = not (role in ["bat","keeper","umpire"]) and parts.cap == null
	if parts.cap: parts.cap.visible = not (role in ["bat","keeper","umpire"])
	for mesh in parts.keeper_gloves: mesh.visible = role == "keeper"
	for mesh in parts.keeper_pads: mesh.visible = role == "keeper"
	for mesh in parts.batter_pads: mesh.visible = role == "bat"
	model.get_meta("mat").set_shader_parameter("has_number", role != "umpire")

static func tint_blade(model: Node3D, tint: Color) -> void:
	var blade: MeshInstance3D = model.get_meta("beach_blade")
	var sm := blade.material_override.duplicate() as StandardMaterial3D
	sm.vertex_color_use_as_albedo = tint == Color.WHITE
	sm.albedo_color = tint
	blade.material_override = sm

static func set_kit(model: Node3D, pal: PackedColorArray, kit: Dictionary) -> void:
	var parts: Dictionary = model.get_meta("beach_parts")
	var cap_pal := pal.duplicate()
	cap_pal[8] = kit["cap"]
	parts.hair_look.set_shader_parameter("pal",cap_pal)
	model.get_meta("mat").set_shader_parameter("cuff_style", int(kit.get("stripe2",0)) == 1)
	var is_warm: bool = kit["shirt"].r > kit["shirt"].g
	model.get_meta("mat").set_shader_parameter("tone_tile", 2.0 if is_warm else 0.0)
