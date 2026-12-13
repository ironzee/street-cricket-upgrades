extends SceneTree

const Campaign = preload("res://scripts/story/campaign_progress.gd")
const DALLAS := Campaign.DALLAS
const SECOND := "fixture-test-level-two"
const THIRD := "fixture-test-level-three"
const SAVE := "user://numbered_progress_smoke.cfg"
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _expect(condition: bool, what: String) -> void:
	if not condition:
		failures += 1
		push_error(what)

func _result(id: String, outcome: String) -> Dictionary:
	return {"scenario_id": id, "outcome": outcome}

func _manifest(number: Variant = 2) -> Dictionary:
	# Synthetic fixtures stress chapter ordering. They are not shipped content.
	return {"version": 1, "chapters": [
		{"id": "one-day", "levels": [{"id": THIRD, "campaign_level": 3.0}]},
		{"id": "us-tour", "levels": [{"id": SECOND, "campaign_level": number}, {"id": DALLAS}]},
	]}

func _run() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	var p = Campaign.new(_manifest(), SAVE)
	_expect(p.level_number(DALLAS) == 1 and p.level_number(THIRD) == 3, "Sort a single route across chapters")
	_expect(p.is_unlocked(DALLAS) and not p.is_unlocked(SECOND) and not p.is_unlocked(THIRD), "Only the first level starts open")
	_expect(not p.record_result(_result(SECOND, "win")), "Locked result may not advance the route")
	_expect(not p.record_result({}) and not FileAccess.file_exists(SAVE), "Quit and invalid payload never write")
	p.record_result(_result(DALLAS, "loss"))
	_expect(not p.is_unlocked(SECOND), "Loss does not open the next level")
	p.record_result(_result(DALLAS, "tie"))
	_expect(p.is_unlocked(SECOND) and p.next_level().id == SECOND, "Dallas tie clears and opens the next level")
	p.record_result(_result(SECOND, "tie"))
	_expect(not p.is_unlocked(THIRD), "A future level tie must opt in to count")
	p.record_result(_result(SECOND, "win"))
	_expect(p.is_unlocked(THIRD), "A clear opens the next chapter without renumbering")
	p.record_result(_result(DALLAS, "loss"))
	p = Campaign.new(_manifest(), SAVE)
	_expect(p.is_cleared(DALLAS) and p.last_outcome(DALLAS) == "loss" and p.is_unlocked(THIRD), "A later loss cannot revoke a saved clear")
	p.record_result(_result(THIRD, "win"))
	_expect(p.next_level().is_empty(), "No placeholder after the last available level")
	for invalid in [3, 4, 2.5, "2", 201]:
		var bad = Campaign.new(_manifest(invalid), SAVE)
		_expect(bad.route_length() == 1 and bad.level_number(DALLAS) == 1, "Malformed numbering safely leaves pilot only")
	var old := ConfigFile.new()
	old.set_value("passed", DALLAS, true)
	old.set_value("outcomes", DALLAS, "tie")
	old.set_value("unrelated", "untouched", true)
	old.save(SAVE)
	p = Campaign.new(_manifest(), SAVE)
	_expect(p.is_cleared(DALLAS) and p.last_outcome(DALLAS) == "tie" and p.is_unlocked(SECOND), "Existing v1 Dallas data remains valid")
	p.record_result(_result(SECOND, "win"))
	old.clear()
	old.load(SAVE)
	_expect(old.get_value("unrelated", "untouched", false), "Writes preserve unrelated keys and do not create a wallet")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("Story campaign smoke: %s" % ("PASS" if failures == 0 else "%d FAILURES" % failures))
	quit(failures)
