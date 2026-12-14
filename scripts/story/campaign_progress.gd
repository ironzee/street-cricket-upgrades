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
var _catalog: Dictionary = {}
var _loaded := true
var _economy_configured := false
var _credit_legacy_dallas := false
var _reward_steps: Dictionary = {}
var _reward_from := 0
var _clear_rewards: Dictionary = {}

func _init(manifest: Dictionary = {}, save_path := SAVE_PATH) -> void:
	_save_path = save_path
	var load_status := _save.load(_save_path)
	_loaded = load_status in [OK, ERR_FILE_NOT_FOUND] and (not FileAccess.file_exists(_save_path) or load_status == OK)
	_economy_configured = manifest.get("economy_enabled", false) == true
	_credit_legacy_dallas = manifest.get("retroactive_dallas_clear", false) == true
	var progression: Variant = manifest.get("coin_progression", {})
	if progression is Dictionary and progression.get("steps") is Dictionary:
		_reward_from = _level_number(progression.get("from_level"))
		_reward_steps = progression.steps
	_route = _valid_route(manifest)
	for item in manifest.get("shop_catalog", []):
		if item is Dictionary and item.get("id") is String and not item.id.is_empty() and item.get("label") is String and item.get("kind") in ["bat", "ball", "kit"] and _units(item.get("price")) > 0:
			_catalog[item.id] = {"id": item.id, "kind": item.kind, "label": item.label, "price": _units(item.price)}
			var tint: Variant = item.get("tint")
			if tint is String and tint.length() == 7 and tint.begins_with("#") and Color.html_is_valid(tint):
				_catalog[item.id].tint = Color.html(tint)
	if _route.is_empty():
		_route.assign(_FALLBACK.duplicate(true))
	var previous := 0
	for level in _route:
		var coins := _units(level.get("clear_coins"))
		if _reward_from > 0 and level.campaign_level >= _reward_from:
			var add := _units(_reward_steps.get(level.get("reward_tier", "standard")))
			coins = _units(previous + add) if previous > 0 and add > 0 else 0
		_clear_rewards[level.id] = coins
		previous = coins
	apply_legacy_dallas_credit()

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

func chapter_progress(chapter_id: String) -> Dictionary:
	var cleared := 0
	var total := 0
	for level in _route:
		if level.chapter_id != chapter_id:
			continue
		total += 1
		cleared += int(_save.get_value("passed", level.id, false) == true)
	return {"cleared": cleared, "total": total}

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

## The legacy [passed] flag proves a clear, not its margin or number of attempts.
func best_stars(id: String) -> int:
	if not is_cleared(id): return 0
	var stored := _units(_save.get_value("story_best_stars", id, 0))
	return stored if stored in [1, 2, 3] else 1

func level_stats(id: String) -> Dictionary:
	return {"attempts": _counter(_save, "story_attempts", id),
		"wins": _counter(_save, "story_wins", id), "retries": _counter(_save, "story_retries", id)}

func _counter(save: ConfigFile, section: String, id: String) -> int:
	return _units(save.get_value(section, id, 0))

func _increment(next: ConfigFile, section: String, id: String) -> void:
	next.set_value(section, id, mini(_counter(next, section, id) + 1, 1000000000))

func _add_attempt(next: ConfigFile, id: String, retry: bool) -> void:
	_increment(next, "story_attempts", id)
	if retry: _increment(next, "story_retries", id)

func record_attempt(id: String, retry: bool) -> bool:
	if not is_unlocked(id): return false
	var next := _copy_save()
	_add_attempt(next, id, retry)
	return _commit(next)

func _clears(id: String, outcome: String, entry: Dictionary) -> bool:
	return outcome == "win" or (outcome == "tie" and (id == DALLAS or entry.get("tie_clears", false) == true))

## Optional per-level grading policy. Omitting it preserves the simple clear award.
func star_result(result: Dictionary) -> Dictionary:
	var id: Variant = result.get("scenario_id")
	var outcome: Variant = result.get("outcome")
	if not id is String or not outcome is String or not is_unlocked(id):
		return {"stars": 0, "reason": ""}
	var entry := _route[_find(id)]
	if not _clears(id, outcome, entry):
		return {"stars": 0, "reason": "Clear the level to earn a star."}
	if outcome == "tie":
		return {"stars": 1, "reason": "A tie clears this level."}
	var margins: Variant = entry.get("star_margins")
	var spare: Variant = result.get("legal_balls_spare")
	if margins is Dictionary and spare is int and spare in range(0, 301):
		var two := _units(margins.get("two"))
		var three := _units(margins.get("three"))
		if two > 0 and three > two and three <= 300:
			if spare >= three: return {"stars": 3, "reason": _margin_reason(three)}
			if spare >= two: return {"stars": 2, "reason": _margin_reason(two)}
	return {"stars": 1, "reason": "Chase won."}

func _margin_reason(minimum: int) -> String:
	return "Won with at least %d legal %s to spare." % [minimum, "ball" if minimum == 1 else "balls"]

static func _units(value: Variant) -> int:
	if (value is int or value is float) and value >= 1 and value <= 1000000000 and value == floor(value):
		return int(value)
	return 0

func _commit(next: ConfigFile) -> bool:
	if not _loaded:
		return false
	var temp := _save_path + ".pending"
	if next.save(temp) != OK:
		return false
	if DirAccess.rename_absolute(temp, _save_path) != OK:
		DirAccess.remove_absolute(temp)
		return false
	_save = next
	return true

func _copy_save() -> ConfigFile:
	var copy := ConfigFile.new()
	copy.parse(_save.encode_to_text())
	return copy

func coin_balance() -> int:
	return _units(_save.get_value("coins", "balance", 0))

func economy_enabled() -> bool:
	return _loaded and _economy_configured and not _catalog.is_empty()

func first_clear_coins(id: String) -> int:
	return int(_clear_rewards.get(id, 0))

func apply_legacy_dallas_credit() -> bool:
	if not economy_enabled() or not _credit_legacy_dallas or not is_cleared(DALLAS):
		return true
	if _save.get_value("coin_clear_paid", DALLAS, false) == true:
		return true
	var amount := first_clear_coins(DALLAS)
	var total := _units(coin_balance() + amount)
	if amount <= 0 or total <= 0: return false
	var next := _copy_save()
	next.set_value("coins", "balance", total)
	next.set_value("coin_clear_paid", DALLAS, true)
	return _commit(next)

func shop_catalog() -> Array:
	return _catalog.values().duplicate(true)

func owns_item(id: String) -> bool:
	return _save.get_value("shop_owned", id, false) == true

func equipped_item(kind: String) -> String:
	var item: Variant = _save.get_value("shop_equipped", kind, "")
	return item if item is String and owns_item(item) and _catalog.has(item) and _catalog[item].kind == kind else ""

func equipped_cosmetics() -> Dictionary:
	var look := {}
	if not economy_enabled(): return look
	for kind in ["bat", "ball", "kit"]:
		var id := equipped_item(kind)
		if not id.is_empty() and _catalog[id].has("tint"):
			look[kind] = _catalog[id].tint
	return look

func purchase_item(id: String) -> String:
	if not _economy_configured or not _catalog.has(id): return "unknown_item"
	if not _loaded: return "save_failed"
	if owns_item(id): return "already_owned"
	var price: int = _catalog[id].price
	if coin_balance() < price: return "insufficient_funds"
	var next := _copy_save()
	next.set_value("coins", "balance", coin_balance() - price)
	next.set_value("shop_owned", id, true)
	return "ok" if _commit(next) else "save_failed"

func equip_item(id: String) -> String:
	if not _economy_configured or not _catalog.has(id): return "unknown_item"
	if not _loaded: return "save_failed"
	if not owns_item(id): return "not_owned"
	var next := _copy_save()
	next.set_value("shop_equipped", _catalog[id].kind, id)
	return "ok" if _commit(next) else "save_failed"

func record_result(result: Dictionary) -> bool:
	var id: Variant = result.get("scenario_id")
	var outcome: Variant = result.get("outcome")
	if not id is String or not outcome is String or not outcome in OUTCOMES or not is_unlocked(id):
		return false
	var next := _copy_save()
	next.set_value("outcomes", id, outcome)
	var entry := _route[_find(id)]
	if result.get("completed_attempt", false) == true:
		if result.get("attempt_pending", false) == true:
			_add_attempt(next, id, result.get("retry", false) == true)
		if outcome == "win": _increment(next, "story_wins", id)
	if _clears(id, outcome, entry):
		next.set_value("story_best_stars", id, maxi(best_stars(id), int(star_result(result).stars)))
		if not is_cleared(id):
			var amount := first_clear_coins(id) if economy_enabled() else 0
			if amount > 0:
				var sum := coin_balance() + amount
				if sum > 1000000000: return false
				next.set_value("coins", "balance", sum)
				next.set_value("coin_clear_paid", id, true)
		next.set_value("passed", id, true)
	if not _commit(next):
		push_warning("Story Play progress could not be saved to this device.")
		return false
	return true

func _find(id: String) -> int:
	for i in range(_route.size()):
		if _route[i].id == id:
			return i
	return -1
