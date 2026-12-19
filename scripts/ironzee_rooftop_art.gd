extends RefCounted
## Display-only meshes from Ironzee's asset pack. Nothing here has collision or
## participates in ball, AI, score, team rosters, or authored animation state.
const BASE := "res://art/ironzee_pack/"
static var meshes: Dictionary = {}
static var matte: StandardMaterial3D
static var luminous: ShaderMaterial

static func _mesh(key: String) -> ArrayMesh:
	if meshes.has(key): return meshes[key]
	var raw := FileAccess.get_file_as_bytes(BASE+key+".zpm").decompress_dynamic(2000000,FileAccess.COMPRESSION_GZIP)
	assert(raw.size() >= 14 and raw.slice(0,4).get_string_from_ascii()=="ZPM1","Invalid rooftop mesh: "+key)
	var vertex_count := raw.decode_u32(4)
	var index_count := raw.decode_u32(8)
	var color_count := raw.decode_u16(12)
	var wide := color_count > 255
	var colors_at := 14+vertex_count*8
	var palette_at := colors_at+color_count*3
	var indices_at := palette_at+vertex_count*(2 if wide else 1)
	assert(raw.size()==indices_at+index_count*2,"Truncated rooftop mesh: "+key)
	var position := PackedVector3Array()
	var normal := PackedVector3Array()
	var color := PackedColorArray()
	var index := PackedInt32Array()
	position.resize(vertex_count); normal.resize(vertex_count); color.resize(vertex_count); index.resize(index_count)
	for i in range(vertex_count):
		var j := 14+i*2
		position[i]=Vector3(raw.decode_s16(j),raw.decode_s16(j+vertex_count*2),raw.decode_s16(j+vertex_count*4))/700.
		var u := raw.decode_s8(14+vertex_count*6+i)/127.0
		var v := raw.decode_s8(14+vertex_count*7+i)/127.0
		var z := 1.0-absf(u)-absf(v)
		if z<0.0:
			var old := u
			u=(1.0-absf(v))*(1.0 if u>=0.0 else -1.0)
			v=(1.0-absf(old))*(1.0 if v>=0.0 else -1.0)
		normal[i]=Vector3(u,v,z).normalized()
		var c := colors_at+(raw.decode_u16(palette_at+i*2) if wide else raw[palette_at+i])*3
		color[i]=Color8(raw[c],raw[c+1],raw[c+2])
	for i in range(index_count): index[i]=raw.decode_u16(indices_at+i*2)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=position
	a[Mesh.ARRAY_NORMAL]=normal
	a[Mesh.ARRAY_COLOR]=color
	a[Mesh.ARRAY_INDEX]=index
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	meshes[key]=m
	return m

static func part(root: Node3D, key: String, light := false, shadows := false) -> MeshInstance3D:
	if matte==null:
		matte=StandardMaterial3D.new()
		matte.vertex_color_use_as_albedo=true
		matte.vertex_color_is_srgb=true
		matte.roughness=.89
		matte.cull_mode=BaseMaterial3D.CULL_DISABLED
	if luminous==null:
		luminous=ShaderMaterial.new()
		var shader := Shader.new()
		shader.code="shader_type spatial; render_mode cull_disabled; void fragment(){ ALBEDO=COLOR.rgb; EMISSION=COLOR.rgb*1.1; ROUGHNESS=.72; }"
		luminous.shader=shader
	var prop := MeshInstance3D.new()
	prop.mesh=_mesh(key)
	prop.material_override=luminous if light else matte
	if not shadows: prop.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(prop)
	return prop

static func place(parent: Node3D, key: String, label: String, at: Vector3, size := Vector3.ONE, turn := 0., shadows := false) -> Node3D:
	var root := Node3D.new()
	root.name=label
	root.position=at
	root.scale=size
	root.rotation_degrees.y=turn
	parent.add_child(root)
	part(root,key,false,shadows)
	if key=="11": part(root,"11f").name="FACE_swap_this_mesh"
	if key in ["12","13"]: part(root,key+"e",true)
	if key in ["23","24","25","26"]:
		var img := Image.new()
		if img.load_webp_from_buffer(FileAccess.get_file_as_bytes(BASE+key+"-chest.rwebp")) == OK:
			var chest := MeshInstance3D.new()
			var quad := QuadMesh.new()
			quad.size=Vector2(.323,.31)
			var ink := StandardMaterial3D.new()
			ink.albedo_texture=ImageTexture.create_from_image(img)
			ink.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			ink.roughness=.85
			chest.position=Vector3(0,1.012,.124)
			chest.mesh=quad
			chest.material_override=ink
			chest.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(chest)
	return root
