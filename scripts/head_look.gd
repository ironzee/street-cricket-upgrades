extends Node
## Add ball gaze to the current authored head pose. Late priority follows model animation.
var watchers: Array = []
var target: Node3D
var game: Node

func _init():
	process_priority = 100

func add_watcher(root: Node3D) -> void:
	var model := root.get_meta("model", root) as Node3D
	var skel := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel == null or skel.find_bone("head") < 0:
		return
	watchers.append({"skel": skel, "head": skel.find_bone("head"), "root": root,
		"ap": root.get_meta("anim", null), "axis": Vector2.ZERO, "applied": Quaternion.IDENTITY,
		"raw": Quaternion.IDENTITY})

func _process(delta: float) -> void:
	if not is_instance_valid(target) or not is_instance_valid(game):
		return
	var game_live: bool = game.state in [game.FLIGHT, game.HITBALL] and game.ball_live and target.visible
	for w: Dictionary in watchers:
		var node: Node3D = w.root
		if not is_instance_valid(node) or not node.visible:
			continue
		var skel: Skeleton3D = w.skel
		var authored := skel.get_bone_pose_rotation(w.head)
		if absf(authored.dot(w.applied)) > 0.999999:
			authored = w.raw
		var aim := Vector2.ZERO
		var player: AnimationPlayer = w.ap
		var clip: String = player.current_animation if player else ""
		if game_live and clip in ["", "idle", "keeper_ready", "keeper_up", "field_set", "run", "field_walk", "field_sprint"]:
			var gaze_from := node.global_position + Vector3.UP * 1.69
			var local_dir := node.global_basis.orthonormalized().inverse() * (target.global_position - gaze_from)
			aim = Vector2(clampf(atan2(local_dir.x,local_dir.z), -0.85, 0.85), clampf(atan2(local_dir.y, Vector2(local_dir.x,local_dir.z).length()), -0.37, 0.54))
			if clip in ["run", "field_walk", "field_sprint"]:
				aim *= 0.48
		w.axis = (w.axis as Vector2).lerp(aim, 1.0 - exp(-11.0 * delta))
		w.raw = authored
		var extra := Quaternion(Vector3.UP, w.axis.x) * Quaternion(Vector3.RIGHT, -w.axis.y)
		w.applied = authored * extra
		skel.set_bone_pose_rotation(w.head, w.applied)
