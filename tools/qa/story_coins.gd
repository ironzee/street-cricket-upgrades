extends SceneTree

const Campaign = preload("res://scripts/story/campaign_progress.gd")
const DALLAS := "usa-pak-2024-dallas"
const NC := "lakr-seo-2024-morrisville"
const SAVE := "user://qa_story_coins.cfg"
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func ck(condition: bool, label: String) -> void:
	print(("PASS " if condition else "FAIL ") + label)
	failures += int(not condition)

func settle(c: RefCounted, id: String, outcome: String) -> bool:
	return c.record_result({"scenario_id": id, "outcome": outcome})

func run() -> void:
	var manifest := {"economy_enabled": true, "version": 1, "chapters": [{"id": "us-tour", "levels": [
		{"id": DALLAS, "campaign_level": 1, "tie_clears": true, "clear_coins": 30},
		{"id": NC, "campaign_level": 2, "tie_clears": false, "clear_coins": 25},
	]}], "shop_catalog": [
		{"id": "test-bat", "kind": "bat", "label": "Test bat", "price": 20},
		{"id": "test-ball", "kind": "ball", "label": "Test ball", "price": 15},
		{"id": "test-kit", "kind": "kit", "label": "Test jersey", "price": 10},
		{"id": "invalid", "kind": "kit", "label": "Invalid", "price": -1},
	]}
	DirAccess.remove_absolute(SAVE)
	var disabled := manifest.duplicate(true)
	disabled.economy_enabled = false
	var off = Campaign.new(disabled, "user://qa_story_coins_off.cfg")
	ck(not off.economy_enabled() and off.purchase_item("test-bat") == "unknown_item", "Disabled economy rejects purchases with an authored catalog")
	ck(settle(off, DALLAS, "tie") and off.coin_balance() == 0, "Disabled economy still records progress without coins")
	var c = Campaign.new(manifest, SAVE)
	ck(c.economy_enabled() and Campaign.open_default().economy_enabled(), "The authored production and fixture catalogs both enable the shop")
	ck(c.coin_balance() == 0 and c.shop_catalog().size() == 3, "Fresh wallet and validated catalog")
	var leaked: Array = c.shop_catalog()
	leaked[0].price = 1
	ck(c.shop_catalog()[0].price == 20, "Catalog reads cannot edit prices")
	ck(not settle(c, NC, "win") and not c.record_result({}) and not FileAccess.file_exists(SAVE), "Locked level and quit do not write")
	ck(settle(c, DALLAS, "loss") and c.coin_balance() == 0 and not c.is_cleared(DALLAS), "Loss earns nothing")
	ck(settle(c, DALLAS, "tie") and c.is_cleared(DALLAS) and c.coin_balance() == 30, "First Dallas tie clears and awards in one write")
	ck(settle(c, DALLAS, "win") and settle(c, DALLAS, "loss") and c.coin_balance() == 30, "Replay and subsequent loss do not award again or erase clear")
	ck(settle(c, NC, "tie") and c.coin_balance() == 30 and not c.is_cleared(NC), "Non-qualifying Morrisville tie earns nothing")
	ck(c.equip_item("test-bat") == "not_owned" and c.purchase_item("invalid") == "unknown_item", "Reject unowned equips and invalid catalog entries")
	ck(c.purchase_item("test-bat") == "ok" and c.owns_item("test-bat") and c.coin_balance() == 10, "Purchase debits coins and unlocks item together")
	ck(c.purchase_item("test-bat") == "already_owned" and c.purchase_item("test-ball") == "insufficient_funds" and c.coin_balance() == 10, "Duplicate and unaffordable purchases do not debit")
	ck(c.equip_item("test-bat") == "ok" and c.equipped_item("bat") == "test-bat", "Equip persists an owned cosmetic")
	c = Campaign.new(manifest, SAVE)
	ck(c.coin_balance() == 10 and c.is_cleared(DALLAS) and c.equipped_item("bat") == "test-bat", "Reload preserves coins, progress, and gear")
	ck(settle(c, NC, "win") and c.coin_balance() == 35 and c.is_cleared(NC), "Morrisville first win awards independently")
	ck(c.purchase_item("test-ball") == "ok" and c.purchase_item("test-kit") == "ok" and c.coin_balance() == 10, "Ball and jersey have independent ownership")
	var legacy := ConfigFile.new()
	legacy.set_value("passed", DALLAS, true)
	legacy.set_value("outcomes", DALLAS, "tie")
	legacy.set_value("custom", "kept", 123)
	legacy.save(SAVE)
	c = Campaign.new(manifest, SAVE)
	ck(c.is_cleared(DALLAS) and c.coin_balance() == 0 and c.is_unlocked(NC), "Legacy Dallas clear is preserved; backfill not enabled")
	ck(settle(c, DALLAS, "win") and c.coin_balance() == 0, "Replaying a legacy clear does not silently backfill")
	legacy.load(SAVE)
	ck(legacy.get_value("custom", "kept") == 123, "Unrelated save values preserved")
	var blocked = Campaign.new(manifest, "user://qa_missing_parent/not-written.cfg")
	ck(not settle(blocked, DALLAS, "win") and blocked.coin_balance() == 0 and not blocked.is_cleared(DALLAS), "Failed save commits neither clear nor coins")
	DirAccess.remove_absolute(SAVE)
	print("STORY COINS: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
