extends SceneTree
## Run this same script on the b120 source and the model branch; compare the
## POSE_SHA line. Every authored clip and both sides use the actual model rig.
func _initialize(): call_deferred("verify")

func signature(k: Node3D, clip: String, seconds: float) -> String:
	var model: Node3D = k.get_meta("model")
	var ap: AnimationPlayer = k.get_meta("anim")
	var sk: Skeleton3D = model.get_node("Skeleton3D")
	ap.seek(seconds,true)
	sk.force_update_all_bone_transforms()
	var s := "%s@%.5f" % [clip,seconds]
	for i in range(sk.get_bone_count()):
		s += ":" + str(sk.get_bone_global_pose(i))
	var chars = load("res://scripts/chars.gd")
	var xform: Transform3D = chars.bat_transform(k)
	s += ":" + str(xform)
	var pt: Vector3 = xform * chars.Teen.BLADE_CENTER
	s += ":" + str(chars.blade_contact(k,pt,.16))
	s += ":" + str(chars.pad_touch(k,model.global_transform * Vector3(.1,.58,.08),.16))
	return s

func verify() -> void:
	var chars = load("res://scripts/chars.gd")
	var ps := PackedStringArray()
	var clips := 0
	var shot_clips := 0
	for i in range(2):
		var k: Node3D = chars.make(i==1)
		root.add_child(k)
		k.rotation.y = PI
		k.scale.x = -1.0 if i==1 else 1.0
		chars.set_role(k,"bat")
		var ap: AnimationPlayer = k.get_meta("anim")
		for clip in ap.get_animation_list():
			var anim := ap.get_animation(clip)
			chars.play_controlled(k,clip)
			assert(ap.current_animation == clip)
			for sample in range(41):
				ps.append(signature(k,clip,anim.length*sample/41.))
			ps.append(str(anim.length)+":"+str(anim.loop_mode))
			clips += 1
			if clip.begins_with("bat_"): shot_clips += 1
		k.free()
	print("POSE_SHA ", "\n".join(ps).sha256_text()," / ",clips," clips across both handedness checks (",shot_clips," batting clips), ",clip_count(ps,clips)," samples")
	quit()

func clip_count(samples: PackedStringArray, clip_total: int) -> int:
	return samples.size() - clip_total
