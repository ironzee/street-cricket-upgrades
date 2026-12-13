extends SceneTree
const EXHIBITION := "exhibition-wa-seattle"
const HISTORY := "usa-pak-2024-dallas"
const FILE := "res://story/exhibitions/us-tour/exhibition-wa-seattle.json"
var failures := 0
var m: Node

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	failures += int(not ok)

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	var history: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(m.story.level_path(HISTORY)))
	var fiction: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	var marker := {"id":EXHIBITION, "stop":"Seattle, WA", "historical":false}
	check(m.story.valid_fixture({"id":HISTORY,"historical":true}, history), "A verified historical fixture keeps the historical path")
	check(m.story.valid_fixture(marker, fiction), "The separate invented exhibition schema is accepted")
	check(not m.story.valid_fixture({"id":EXHIBITION,"stop":"Seattle, WA"},fiction), "Missing type never falls back to historical")
	check(not m.story.valid_fixture({"id":EXHIBITION,"historical":"false"},fiction), "Type must be an actual boolean")
	check(not m.story.valid_fixture({"id":EXHIBITION,"historical":true},fiction), "Fiction cannot masquerade as history")
	var contaminated := fiction.duplicate(true)
	contaminated["historical"] = {"detail":"Fake history not allowed"}
	check(not m.story.valid_fixture(marker,contaminated), "Fiction with a historical finish is rejected")
	contaminated = fiction.duplicate(true)
	contaminated.exhibition["date"] = "2020-01-01"
	check(not m.story.valid_fixture(marker,contaminated), "A fake match date is rejected")
	check(not m.story.valid_fixture({"id":EXHIBITION,"historical":false,"stop":"Seattle, WA","venue":"A match venue claim"},fiction), "A fictional entry cannot claim a real venue")
	m.story.level = fiction
	m.story.entry = marker
	m.story.historical = false
	m.story._show_intro()
	check("Fictional exhibition" in m.story.card_sub.text and "Sound Lanterns vs Cloud Kestrels" in m.story.card_sub.text and "Ryxel on strike" in m.story.card_body.text and "Mavren" in m.story.card_body.text, "Exhibition intro labels fiction and only uses invented teams and roles")
	m.story.btn_row.get_child(0).pressed.emit()
	await process_frame
	check(m.runs == 146 and m.balls == 114 and m.flow.chase_target == 156 and m.story.active_participants() == {"striker":"Ryxel","partner":"Mavren","bowler":"Zyrel"}, "Authored chase launches through the same rules")
	m.story._settle()
	check("Fictional exhibition" in m.story.card_sub.text and "What really happened" not in m.story.card_body.text and "Your finish" in m.story.card_body.text, "No invented historical finish even in the unsaved-result path")
	print("STORY EXHIBITION CONTRACT: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
