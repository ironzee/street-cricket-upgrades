extends SceneTree
## Run in a scratch Godot project with copies of the four private inputs.
## First run godot --headless --import --quit, then run this script once.
func _initialize() -> void: call_deferred("convert")

func convert() -> void:
	for file_name: String in ["batter.fbx", "bowler.fbx", "keeper.fbx", "flame-bat.glb"]:
		var packed := load("res://" + file_name) as PackedScene
		if packed == null:
			push_error("Could not import " + file_name)
			quit(1)
			return
		var actor := packed.instantiate()
		root.add_child(actor)
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var result := doc.append_from_scene(actor, state)
		if result == OK:
			result = doc.write_to_filesystem(state, ProjectSettings.globalize_path("res://" + file_name.get_basename() + "-export.glb"))
		actor.free()
		if result != OK:
			push_error("Could not convert " + file_name + ": " + error_string(result))
			quit(1)
			return
	quit()
