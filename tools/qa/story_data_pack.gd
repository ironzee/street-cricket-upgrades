extends SceneTree

const StoryData = preload("res://scripts/story/story_data.gd")
const MANIFEST := "res://story/manifest.json"

func _initialize() -> void:
	var failures := 0
	var count := 0
	var authored: Variant = StoryData.read_json(MANIFEST)
	if not authored is Dictionary:
		push_error("Missing authored manifest")
		quit(1)
		return
	var paths: Array[String] = [MANIFEST]
	for chapter in authored.chapters:
		for level in chapter.levels:
			paths.append("res://story/%s/%s/%s.json" % ["levels" if level.historical else "exhibitions", chapter.id, level.id])
	for path in paths:
		var source: Variant = StoryData.read_json(path)
		var packed: Variant = StoryData.read_packed_json(path)
		count += 1
		if not source is Dictionary or source != packed:
			print("FAIL packed parity: " + path)
			failures += 1
	var copy: Variant = StoryData.read_packed_json(MANIFEST)
	if copy is Dictionary:
		copy.chapters[0].levels.clear()
	if StoryData.read_packed_json(MANIFEST) != authored:
		print("FAIL cached manifest changed after caller mutated its copy")
		failures += 1
	print("STORY PACK: %d/%d JSON objects match; %d failures" % [count - failures, count, failures])
	quit(0 if failures == 0 else 1)
