extends Node
## #92: heads track the ball. Runs after the AnimationPlayers (high priority)
## and adds a small extra rotation on top of the animated head pose.
var watchers: Array = []
var target: Node3D = null

func _init():
	process_priority = 100

func add_watcher(model: Node3D) -> void:
	var skel := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel == null:
		return
	var h := skel.find_bone("head")
	if h < 0:
		return
	watchers.append({"skel": skel, "head": h, "root": model, "prev": Quaternion.IDENTITY})

func _process(_delta: float) -> void:
	if target == null:
		return
	var tp = target.global_position
	for w in watchers:
		if not is_instance_valid(w.root):
			continue
		var head_pos = w.root.global_position + Vector3(0, 1.7, 0)
		var dir = tp - head_pos
		var flat = Vector2(dir.x, dir.z).length()
		var yaw = wrapf(atan2(dir.x, dir.z) - w.root.rotation.y, -PI, PI)
		yaw = clamp(yaw, -0.75, 0.75)
		var pitch = clamp(atan2(dir.y, flat), -0.45, 0.45)
		var extra = Quaternion(Vector3(1, 0, 0), -pitch * 0.6) * Quaternion(Vector3(0, 1, 0), yaw * 0.7)
		var q = w.skel.get_bone_pose_rotation(w.head) * w.prev.inverse() * extra
		w.prev = extra
		w.skel.set_bone_pose_rotation(w.head, q)
