extends SceneTree

const Campaign = preload("res://scripts/story/campaign_progress.gd")
const DALLAS := "usa-pak-2024-dallas"
const NC := "lakr-seo-2024-morrisville"
var m: Node
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	failures += int(not ok)

func play(id: String) -> void:
	m.ui.open_story_map()
	m.ui.story_map._pins[id].pressed.emit()
	if m.ui.story_map.venue_chooser_is_open():
		m.ui.story_map._chooser.find_child(id, true, false).pressed.emit()
	m.ui.story_map._action.pressed.emit()
	m.story.btn_row.get_child(0).pressed.emit()
	await process_frame

func finish(score: int, added: int) -> void:
	m.balls = 119
	m.runs = score
	m.cur_wide = false
	m.cur_noball = false
	m.trial_live = false
	m.end_ball(added, false, "single" if added else "dot")
	for _i in range(150):
		if m.story.settled: return
		await process_frame

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	if not m.ui.has_method("record_story_result"):
		check(false, "UI settlement bridge is present")
		quit(1)
		return
	await play(DALLAS)
	var campaign = m.ui.story_map._campaign
	await finish(159, 0)
	check(m.story.result_saved and campaign.is_cleared(DALLAS), "Dallas clear commits immediately on the shared map Campaign")
	check(Campaign.open_default().is_unlocked(NC), "Independent reload unlocks Morrisville before any result button is pressed")
	m.story.btn_row.get_child(1).pressed.emit()
	await play(NC)
	var path: String = campaign._save_path
	campaign._save_path = "user://qa_missing_parent/blocked.cfg"
	await finish(142, 1)
	check(not m.story.result_saved and not campaign.is_cleared(NC) and not Campaign.open_default().is_cleared(NC), "A blocked write neither changes the shared campaign nor the persisted save")
	check("Result not saved" in m.story.card_body.text and not "Level cleared" in m.story.card_body.text and m.story.btn_row.get_child(0).text == "RETRY SAVE" and m.story.btn_row.get_child(1).text == "LEAVE UNSAVED", "Failed result cannot be confused with saved progress")
	m.story.btn_row.get_child(0).pressed.emit()
	check(not m.story.result_saved and m.story.btn_row.get_child(0).text == "RETRY SAVE", "Retry keeps the same outstanding result when the device still cannot save")
	campaign._save_path = path
	m.story.btn_row.get_child(1).pressed.emit()
	check(m.ui.cur_screen == "story_map" and not campaign.is_cleared(NC), "Leave Unsaved never causes even a now-possible write on map return")
	await play(NC)
	campaign._save_path = "user://qa_missing_parent/blocked.cfg"
	await finish(142, 1)
	campaign._save_path = path
	m.story.btn_row.get_child(0).pressed.emit()
	check(m.story.result_saved and campaign.is_cleared(NC) and Campaign.open_default().is_cleared(NC), "Explicit retry commits the same pending win when storage recovers")
	check(m.story.btn_row.get_child(0).text == "RETRY" and m.story.btn_row.get_child(1).text == "MAP" and "Level cleared" in m.story.card_body.text, "Saved result restores normal actions and success copy")
	check(campaign.record_result({"scenario_id": NC, "outcome": "loss"}), "Set a deliberate later outcome to detect duplicate saves")
	m.story._save_result()
	m.story.btn_row.get_child(1).pressed.emit()
	check(Campaign.open_default().last_outcome(NC) == "loss", "Neither a stale callback nor map return rewrites a successfully saved result")
	print("STORY SETTLEMENT: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
