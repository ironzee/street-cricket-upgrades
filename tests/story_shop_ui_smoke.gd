extends SceneTree
const MapUI = preload("res://scripts/story/us_tour_map.gd")
const Campaign = preload("res://scripts/story/campaign_progress.gd")
const DALLAS := "usa-pak-2024-dallas"
const SAVE := "user://synthetic_story_shop_ui.cfg"
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	failures += int(not ok)

func shot(label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			for _i in range(2): await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(arg.trim_prefix("--out=").path_join(label + ".png"))

func run() -> void:
	if FileAccess.file_exists(SAVE) or FileAccess.file_exists(MapUI.SAVE_PATH):
		push_error("Use a fresh isolated profile")
		quit(1)
		return
	var map := MapUI.new()
	root.add_child(map)
	map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map.show_tour(true)
	check(map._shop_button.visible and "0 coins" in map._shop_button.text, "Authored production shop starts at zero on a fresh save")
	var factory := {"economy_enabled": true, "version": 1, "chapters": [{"id": "us-tour", "levels": [{"id": DALLAS, "campaign_level": 1, "clear_coins": 18}]}], "shop_catalog": [
		{"id": "fixture-bat", "label": "Test bat", "kind": "bat", "price": 11},
		{"id": "fixture-ball", "label": "Test ball", "kind": "ball", "price": 19},
		{"id": "fixture-kit", "label": "Test jersey", "kind": "kit", "price": 8},
	]}
	var off := factory.duplicate(true)
	off.economy_enabled = false
	map._campaign = Campaign.new(off, SAVE)
	map.show_tour(true)
	check(not map._shop_button.visible, "Disabled economy hides even a nonempty catalog")
	var campaign := Campaign.new(factory, SAVE)
	map._campaign = campaign
	check(map.record_story_result({"scenario_id": DALLAS, "outcome": "tie"}), "Single shared bridge accepts a first-clear settlement")
	map.show_tour(true, {"scenario_id": DALLAS, "outcome": "loss"}, true)
	check(campaign.last_outcome(DALLAS) == "tie" and campaign.coin_balance() == 18, "Refresh-only navigation cannot write or award again")
	check("18 coins" in map._shop_button.text and map._shop_button.visible, "Shop entry gets balance from same campaign")
	map._shop_button.pressed.emit()
	var shop: Control = map._shop
	check(shop.visible and not map._back.has_focus() and "18" in shop._balance.text, "Shop isolates focus and shows accurate balance")
	check(map._credit_links.size() == 2 and map._credit_links.all(func(link): return link.focus_mode == Control.FOCUS_NONE), "Attribution links cannot take focus through the shop modal")
	check(shop._rows.get_child(1).get_child(1).disabled, "Unaffordable item cannot be bought")
	check("Jersey" in shop._rows.get_child(2).get_child(0).text, "Kit is labeled Jersey")
	await shot("story-shop-synthetic-list")
	shop._rows.get_child(0).get_child(1).pressed.emit()
	check(shop._confirm.visible and "11 Story coins" in shop._question.text and campaign.coin_balance() == 18, "Preview shows exact cost without spending")
	await shot("story-shop-synthetic-confirm")
	map.close_shop()
	check(shop.visible and not shop._confirm.visible and campaign.coin_balance() == 18, "Cancel leaves balance and modal intact")
	shop._rows.get_child(0).get_child(1).pressed.emit()
	shop._yes.pressed.emit()
	check(campaign.coin_balance() == 7 and campaign.owns_item("fixture-bat") and "Purchased" in shop._status.text, "Confirmed purchase uses campaign result and refreshes balance")
	check(shop._rows.get_child(2).get_child(1).disabled, "Other items reflect the updated balance")
	shop._rows.get_child(0).get_child(1).pressed.emit()
	check(campaign.equipped_item("bat") == "fixture-bat" and "Equipped" in shop._rows.get_child(0).get_child(0).text, "Equip updates ownership UI without a second debit")
	map.close_shop()
	check(not shop.visible and "7 coins" in map._shop_button.text and map._shop_button.has_focus(), "Back restores map focus and balance")
	check(map._credit_links.all(func(link): return link.focus_mode != Control.FOCUS_NONE), "Closing shop restores attribution link focus")
	var reopened := Campaign.new(factory, SAVE)
	check(reopened.coin_balance() == 7 and reopened.equipped_item("bat") == "fixture-bat", "Reload keeps synthetic purchase and equip")
	print("STORY SHOP UI: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
