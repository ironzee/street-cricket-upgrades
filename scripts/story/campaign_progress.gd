extends RefCounted
## One route across chapters; saves are keyed by stable scenario ID, not label or order.

const MANIFEST_PATH := "res://story/manifest.json"
const SAVE_PATH := "user://story_play_v1.cfg"
const DALLAS := "usa-pak-2024-dallas"
const FINALE_LEVEL := 200
const OUTCOMES := ["win", "tie", "loss"]
const _FALLBACK := [{"id": DALLAS, "campaign_level": 1, "stop": "Dallas, TX", "chapter_id": "us-tour"}]

var _route: Array[Dictionary] = []
var _save := ConfigFile.new()
var _save_path: String

func _init(manifest: Dictionary = {}, save_path := SAVE_PATH) -> void:
	_save_path = save_path
	_save.load(_save_path)
	_route = _valid_route(manifest)
	if _route.is_empty():
		_route.assign(_FALLBACK.duplicate(true))

static func open_default() -> RefCounted:
	var parsed: Variant = null
	if FileAccess.file_exists(MANIFEST_PATH):
		parsed = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	return new(parsed if parsed is Dictionary else {}, SAVE_PATH)

static func _level_number(value: Variant) -> int:
	if value is int:
		return value
	if value is float and is_finite(value) and value == floor(value) and value >= 1.0 and value <= float(FINALE_LEVEL):
		return int(value)
	return 0

static func _valid_route(manifest: Dictionary) -> Array[Dictionary]:
	var route: Array[Dictionary] = []
	if manifest.get("version") != 1:
		return route
	var chapters: Variant = manifest.get("chapters")
	if not chapters is Array:
		return route
	var seen := {}
	for chapter in chapters:
		if not chapter is Dictionary or not chapter.get("id") is String or not chapter.get("levels") is Array:
			return []
		for level in chapter.levels:
			if not level is Dictionary or not level.get("id") is String or level.id.is_empty() or seen.has(level.id):
				return []
			var n: int = _level_number(level.get("campaign_level", 1 if level.id == DALLAS and chapter.id == "us-tour" else 0))
			if n < 1 or n > FINALE_LEVEL:
				return []
			seen[level.id] = true
			var item: Dictionary = level.duplicate(true)
			item["chapter_id"] = chapter.id
			item["campaign_level"] = n
			route.append(item)
	route.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.campaign_level < b.campaign_level)
	for i in range(route.size()):
		if route[i].campaign_level != i + 1:
			return []
	if not route.is_empty() and (route[0].id != DALLAS or route[0].chapter_id != "us-tour"):
		return []
	return route

func route_length() -> int:
	return _route.size()

func level_number(id: String) -> int:
	return _find(id) + 1

func chapter_levels(chapter_id: String) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	for level in _route:
		if level.chapter_id == chapter_id:
			items.append(level.duplicate(true))
	return items

func next_level() -> Dictionary:
	for entry in _route:
		if not is_cleared(entry.id):
			return entry.duplicate(true)
	return {}

func is_unlocked(id: String) -> bool:
	var index := _find(id)
	if index < 0:
		return false
	for i in range(index):
		if not is_cleared(_route[i].id):
			return false
	return true

func is_cleared(id: String) -> bool:
	return _find(id) >= 0 and _save.get_value("passed", id, false) == true

func last_outcome(id: String) -> String:
	var value: Variant = _save.get_value("outcomes", id, "")
	return value if value is String and value in OUTCOMES else ""

func record_result(result: Dictionary) -> bool:
	var id: Variant = result.get("scenario_id")
	var outcome: Variant = result.get("outcome")
	if not id is String or not outcome is String or not outcome in OUTCOMES or not is_unlocked(id):
		return false
	_save.set_value("outcomes", id, outcome)
	# Dallas explicitly counts a tie as a clear. Other levels must opt in.
	if outcome == "win" or (outcome == "tie" and (id == DALLAS or _route[_find(id)].get("tie_clears", false) == true)):
		_save.set_value("passed", id, true)
	if _save.save(_save_path) != OK:
		push_warning("Story Play progress could not be saved to this device.")
	return true

func _find(id: String) -> int:
	for i in range(_route.size()):
		if _route[i].id == id:
			return i
	return -1
