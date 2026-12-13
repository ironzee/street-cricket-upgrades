extends SceneTree
const Campaign = preload("res://scripts/story/campaign_progress.gd")
const DALLAS := "usa-pak-2024-dallas"
const SAV := "user://qa_story_cosmetic.cfg"
var failures := 0
var m: Node

func _initialize() -> void:
	run.call_deferred()

func ck(value: bool, label: String) -> void:
	print(("PASS " if value else "FAIL ") + label)
	failures += int(not value)

func shot(title: String) -> void:
	if DisplayServer.get_name() == "headless": return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			for _i in range(3): await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(arg.trim_prefix("--out=").path_join(title + ".png"))

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	var manifest := {"economy_enabled": true, "version": 1, "chapters": [{"id": "us-tour", "levels": [{"id": DALLAS, "clear_coins": 4}]}], "shop_catalog": [
		{"id": "test-bat", "kind": "bat", "label": "Fixture bat", "price": 1, "tint": "#CE55C9"},
		{"id": "test-kit", "kind": "kit", "label": "Fixture jersey", "price": 1, "tint": "#E4781B"},
		{"id": "test-ball", "kind": "ball", "label": "Fixture ball", "price": 1, "tint": "#25B79D"},
	]}
	var campaign := Campaign.new(manifest, SAV)
	ck(campaign.equipped_cosmetics().is_empty(), "Unowned gear cannot affect visual state")
	ck(campaign.record_result({"scenario_id": DALLAS, "outcome": "tie"}), "Fixture only: award first clear to obtain the three visual items")
	for id in ["test-bat", "test-kit", "test-ball"]:
		ck(campaign.purchase_item(id) == "ok" and campaign.equip_item(id) == "ok", "Persist equipped " + id)
	m.ui.story_map._campaign = Campaign.new(manifest, SAV)
	var player: Node3D = m.batter.get_meta("model")
	var partner: Node3D = m.nonstriker.get_meta("model")
	var bat: Node3D = m.batter.get_meta("bat")
	var blade: MeshInstance3D = bat.get_child(2)
	var grip: MeshInstance3D = bat.get_child(1)
	var grip_original := grip.material_override
	var blade_original := blade.material_override
	var player_original: PackedColorArray = player.get_meta("pal")
	var partner_original: PackedColorArray = partner.get_meta("pal")
	var kind_original: int = m.ball_kind
	var gear_original: String = m.meta.gear_bat
	m.ui.open_story_map()
	m.ui.story_map._pins[DALLAS].pressed.emit()
	if m.ui.story_map.venue_chooser_is_open():
		m.ui.story_map._chooser.find_child(DALLAS, true, false).pressed.emit()
	m.ui.story_map._action.pressed.emit()
	m.story.btn_row.get_child(0).pressed.emit()
	await process_frame
	ck(blade.material_override.albedo_color.is_equal_approx(Color.html("#CE55C9")) and grip.material_override == grip_original, "Visible held blade tint uses equipped bat and preserves grip")
	ck(player.get_meta("pal")[2].is_equal_approx(Color.html("#E4781B")) and partner.get_meta("pal")[2].is_equal_approx(Color.html("#E4781B")), "Both active batters wear equipped jersey tint")
	ck(m.ball.material_override.albedo_color.is_equal_approx(Color.html("#25B79D")) and m.ball_kind == 0, "Ball tint applies without changing historical leather physics")
	m.ball_scuff = 0.1
	m.ball_look()
	ck(m.ball.material_override.albedo_color.is_equal_approx(Color.html("#25B79D").darkened(0.1)), "Cosmetic tint survives normal material refresh and scuff effects")
	ck(m.meta.gear_bat == gear_original and m.ui.s_team.text == "USA" and m.story.active_participants().striker == "Aaron", "Career gear and historical HUD identity are untouched")
	await shot("story-fixture-cosmetics-844")
	m.story.abort()
	ck(blade.material_override == blade_original and player.get_meta("pal") == player_original and partner.get_meta("pal") == partner_original, "Exit restores exact bat materials and both kit palettes")
	ck(m.story.cosmetics.ball_color == null and m.ball.material_override.albedo_color.is_equal_approx(m.COL.ball.darkened(0.1)) and m.ball_kind == kind_original, "Exit restores ball visual and previous ball rule")
	print("STORY COSMETICS: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
