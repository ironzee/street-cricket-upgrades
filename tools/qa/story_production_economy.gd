extends SceneTree
const Campaign = preload("res://scripts/story/campaign_progress.gd")
const DALLAS := "usa-pak-2024-dallas"
const NC := "lakr-seo-2024-morrisville"
const OAKLAND := "miny-tsk-2025-oakland"
const SAVE := "user://qa_production_coins.cfg"
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	failures += int(not ok)

func settle(c: RefCounted, id: String, outcome: String) -> bool:
	return c.record_result({"scenario_id": id, "outcome": outcome})

func run() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Campaign.MANIFEST_PATH))
	var c := Campaign.new(manifest, SAVE)
	var pairs := {}
	for item in c.shop_catalog():
		pairs[item.label] = item.price
	check(c.economy_enabled() and pairs == {"Coppergrain":100,"Violet Blade":160,"Chalk White":60,"Ember Orange":90,"Rooftop Teal":120,"Midnight Trim":180} and c.shop_catalog().all(func(i): return i.get("tint") is Color), "Exactly six approved catalog items, prices and renderable tones")
	check(c.coin_balance() == 0 and not FileAccess.file_exists(SAVE), "Fresh install gets no retroactive deposit")
	check(settle(c, DALLAS, "loss") and c.coin_balance() == 0, "Dallas loss grants no reward")
	check(Campaign.new(manifest, SAVE).coin_balance() == 0, "An old loss on reload is not a clear")
	check(settle(c, DALLAS, "tie") and c.coin_balance() == 100, "Dallas tie earns first 100")
	check(Campaign.new(manifest, SAVE).coin_balance() == 100, "The new first-clear payout marker blocks legacy duplication")
	check(settle(c, DALLAS, "win") and c.coin_balance() == 100, "Dallas replay never pays twice")
	check(settle(c, NC, "tie") and c.coin_balance() == 100 and not c.is_unlocked(OAKLAND), "Morrisville tie neither pays nor unlocks Oakland")
	check(settle(c, NC, "win") and c.coin_balance() == 220 and c.is_unlocked(OAKLAND), "Morrisville win earns 120")
	check(settle(c, OAKLAND, "win") and c.coin_balance() == 360, "Oakland win earns 140")
	check(c.purchase_item("chalk-white") == "ok" and c.equip_item("chalk-white") == "ok" and c.coin_balance() == 300 and c.equipped_cosmetics().ball is Color, "Shop debits true approved price and equips actual tone")
	var legacy := ConfigFile.new()
	legacy.set_value("passed", DALLAS, true)
	legacy.set_value("outcomes", DALLAS, "loss") # older clear remains valid after a later failed replay
	legacy.set_value("unrelated", "kept", 1)
	legacy.save(SAVE)
	c = Campaign.new(manifest, SAVE)
	check(c.coin_balance() == 100 and c.is_cleared(DALLAS) and c.last_outcome(DALLAS) == "loss", "Pre-wallet pass earns 100 without replay, preserving a later loss")
	check(Campaign.new(manifest, SAVE).coin_balance() == 100 and c.apply_legacy_dallas_credit() and c.coin_balance() == 100, "Idempotent across restarts and repeat calls")
	legacy.load(SAVE)
	check(legacy.get_value("unrelated", "kept", 0) == 1 and legacy.get_value("coin_clear_paid", DALLAS, false), "Credit and marker persist together with unrelated saves intact")
	var disabled := manifest.duplicate(true)
	disabled.economy_enabled = false
	var fault := "user://qa_production_coins_fault.cfg"
	legacy.erase_section("coins")
	legacy.erase_section("coin_clear_paid")
	legacy.save(fault)
	var blocked := Campaign.new(disabled, fault)
	blocked._economy_configured = true
	blocked._save_path = "user://missing_economy_dir/blocked.cfg"
	check(not blocked.apply_legacy_dallas_credit() and blocked.coin_balance() == 0 and not blocked._save.has_section("coin_clear_paid"), "Failed credit leaves both balance and payout marker unchanged")
	blocked._save_path = fault
	check(blocked.apply_legacy_dallas_credit() and blocked.coin_balance() == 100 and Campaign.new(manifest, fault).coin_balance() == 100, "Recovered storage retries credit once")
	manifest.chapters[0].levels.resize(3)
	manifest.chapters = [manifest.chapters[0]]
	manifest.chapters.append({"id":"fixture-cup", "levels":[{"id":"test-4", "campaign_level":4}, {"id":"test-5","campaign_level":5,"reward_tier":"harder"}, {"id":"test-6","campaign_level":6,"reward_tier":"final"}]})
	manifest.chapters.append({"id":"fixture-next", "levels":[{"id":"test-7", "campaign_level":7}]})
	var future := Campaign.new(manifest, SAVE)
	check([future.first_clear_coins("test-4"),future.first_clear_coins("test-5"),future.first_clear_coins("test-6"),future.first_clear_coins("test-7")] == [142,147,157,159], "Monotonic authored tiers cross chapter boundaries without a reset")
	print("STORY PRODUCTION ECONOMY: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
