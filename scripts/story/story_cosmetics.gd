extends RefCounted
## Temporary rendering overrides. This never edits career gear, match rules, or saved settings.

var _meshes: Array[Dictionary] = []
var _jerseys: Array[Dictionary] = []
var ball_color: Variant = null

func apply(main: Node, palette: Dictionary) -> void:
	restore()
	ball_color = palette.get("ball")
	var bat_color: Variant = palette.get("bat")
	var jersey: Variant = palette.get("kit")
	for player in [main.batter, main.nonstriker]:
		if not is_instance_valid(player): continue
		if bat_color is Color:
			var bat: Variant = player.get_meta("bat", null) if player.has_meta("bat") else null
			if player.has_meta("teen") and bat is Node3D:
				var fitted_blade: Variant = player.get_meta("model").get_meta("beach_blade", null)
				if fitted_blade is MeshInstance3D:
					_tint_mesh(fitted_blade, bat_color)
				for piece in bat.get_children():
					# Recolor the actual wooden blade/shoulder, not the player's grip.
					if piece is MeshInstance3D and piece.mesh is BoxMesh:
						_tint_mesh(piece, bat_color)
			elif player == main.batter and is_instance_valid(main.bat_mesh) and main.bat_mesh.is_visible_in_tree():
				_tint_mesh(main.bat_mesh, bat_color)
		if jersey is Color:
			if player.has_meta("teen"):
				var model: Node3D = player.get_meta("model")
				var original: PackedColorArray = model.get_meta("pal")
				var skin: PackedColorArray = original.duplicate()
				skin[2] = jersey
				_jerseys.append({"model": model, "original": original})
				_set_pal(model, skin)
			elif player.has_meta("torso"):
				_tint_mesh(player.get_meta("torso"), jersey)

func _tint_mesh(mesh: MeshInstance3D, tint: Color) -> void:
	var original := mesh.material_override
	var look := original.duplicate() as StandardMaterial3D if original is StandardMaterial3D else StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = false
	look.albedo_color = tint
	_meshes.append({"mesh": mesh, "original": original})
	mesh.material_override = look

func _set_pal(model: Node3D, palette: PackedColorArray) -> void:
	model.set_meta("pal", palette)
	model.get_meta("mat").set_shader_parameter("pal", palette)

func restore() -> void:
	for piece in _meshes:
		if is_instance_valid(piece.mesh): piece.mesh.material_override = piece.original
	for jersey in _jerseys:
		if is_instance_valid(jersey.model): _set_pal(jersey.model, jersey.original)
	_meshes.clear()
	_jerseys.clear()
	ball_color = null
