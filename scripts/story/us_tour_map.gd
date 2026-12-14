extends Control
## Story Play navigation only. Historical checkpoint state and scoring live in the runtime.

signal back_requested
signal launch_requested(scenario_id: String)

const U = preload("res://scripts/ui_util.gd")
const Campaign = preload("res://scripts/story/campaign_progress.gd")
const Shop = preload("res://scripts/story/story_shop.gd")
const MAP = preload("res://art/story/us_lower48.svg")
const NORTHEAST_MAP = preload("res://art/story/us_northeast.svg")
const NE_STATES := ["NJ", "RI", "VT", "CT", "NH", "ME"]
const NE_BOUNDS := Rect2(719, 42, 245, 299)
const NE_RECT := Rect2(165, 133, 205, 250)
const ALASKA_MAP = preload("res://art/story/us_alaska.svg")
const HAWAII_MAP = preload("res://art/story/us_hawaii.svg")
const ALASKA_BOUNDS := Rect2(-63, 453, 273, 161)
const HAWAII_BOUNDS := Rect2(209, 520, 131, 91)
const ALASKA_RECT := Rect2(47, 176, 225, 133)
const HAWAII_RECT := Rect2(297, 175, 190, 132)
const DALLAS := Campaign.DALLAS
const SAVE_PATH := Campaign.SAVE_PATH
const GOLD := Color("ffc775")
const CREAM := Color("fff0da")
const SOFT := Color("a9c2c6")
const MAP_PANEL := Rect2(32, 113, 470, 304)
const MAP_RECT := Rect2(41, 125, 451, 284)
const MAP_VIEW := Vector2(975, 615)
const CHAPTER := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const CHAPTER_SHORT := {CHAPTER: "TOUR", T20: "T20", ODI: "ODI"}
const CRICSHEET_SOURCE := "https://cricsheet.org/licensing/"
const CRICSHEET_LICENSE := "https://opendatacommons.org/licenses/by/1-0/"
const LIGHTING_LABELS := {
	"day": "Daylight", "golden": "Golden hour", "sunset": "Evening",
	"dusk": "Dusk", "night": "Night",
}
const MARKER_TOUCH := Vector2(50, 46)
const MARKER_BADGE := Vector2(28, 23)
const DARK := Color("111e2b")
const CITY_ANCHOR := Color("bfffe9")
const LEADER_INK := Color("0d2530")

var _pin: Button
var _back: Button
var _action: Button
var _status: Label
var _best_stars: Label
var _card: Control
var _progress: Label
var _campaign: RefCounted
var _selected := false
var _current := DALLAS
var _levels := {}
var _pins := {}
var _pin_frames := {}
var _venue_groups := {}
var _venue_marker_ids: Array[String] = []
var _chooser: Control
var _chooser_key := ""
var _chooser_focus := {}
var _kicker: Label
var _reward: Label
var _city: Label
var _matchup: Label
var _event: Label
var _venue: Label
var _lighting: Label
var _shop_button: Button
var _shop: Control
var _map_focus_modes := {}
var _credit_links: Array[LinkButton] = []
var _runtime_ready := false
var _chapter := CHAPTER
var _tabs := {}
var _chapter_label: Label
var _atlas: Control
var _atlas_leaders: Control
var _overview: Control
var _northeast: Control
var _northeast_leaders: Control
var _region_toggle: Button
var _offshore: Control
var _offshore_leaders: Control
var _offshore_toggle: Button
var _offshore_stop := ""
var _region_key := "overview"
var _overview_stop := DALLAS
var _northeast_stop := ""
var _city_locator: Control
var _city_link_edge: Line2D
var _city_link: Line2D
var _city_dot: Panel
var _tour_index: Button
var _stage_panel: Panel
var _cup_panels := {}
var _cup_rows := {}
var _stage_buttons := {}
var _stage_states := {}
var _remembered := {}
var _highlight := ButtonGroup.new()

func _ready() -> void:
	U.load_fonts()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_campaign = Campaign.open_default()
	_build()

func record_story_result(result: Dictionary) -> bool:
	return _campaign != null and _campaign.record_result(result)

func show_tour(runtime_ready: bool, result: Dictionary = {}, already_settled := false) -> void:
	close_venue_chooser(false)
	_runtime_ready = runtime_ready
	var scenario: Variant = result.get("scenario_id", "")
	var been_recorded := already_settled or record_story_result(result)
	if result.is_empty():
		_campaign.apply_legacy_dallas_credit()
	_refresh_shop_button()
	if been_recorded and _levels.has(scenario):
		_set_chapter(_levels[scenario].chapter_id, scenario, true)
	else:
		_select(_current, _selected)
	_focus_current.call_deferred()

func _focus_current() -> void:
	if not is_visible_in_tree() or shop_is_open() or venue_chooser_is_open(): return
	var control: Button = _stop_button(_current)
	if control != null and control.is_visible_in_tree():
		control.grab_focus()
	else:
		_tabs[_chapter].grab_focus()

func _build() -> void:
	_panel(Rect2(13, 12, 828, 450), Color("111e2b"), Color("3b5061"), 20)
	_text("ROOFTOP XI / STORY PLAY", Rect2(134, 24, 466, 20), 15, GOLD)
	_chapter_label = _text("", Rect2(693, 30, 117, 27), 16, SOFT)
	var tabs := ButtonGroup.new()
	var chapters := [[CHAPTER, "U.S. Tour", 132, 105], [T20, "T20 World Cup", 245, 180]]
	if _campaign.chapter_levels(ODI).any(_valid_stage):
		chapters = [[CHAPTER, "U.S. Tour", 132, 95], [T20, "T20 World Cup", 234, 138], [ODI, "ODI World Cup", 380, 141]]
	for data in chapters:
		var id: String = data[0]
		var tab := _button(data[1], Rect2(data[2], 51, data[3], 45), false)
		tab.name = {CHAPTER: "USTourTab", T20: "T20WorldCupTab", ODI: "ODIWorldCupTab"}[id]
		if chapters.size() == 3: tab.add_theme_font_size_override("font_size", 16)
		tab.toggle_mode = true
		tab.button_group = tabs
		tab.add_theme_stylebox_override("pressed", U.sbox(Color("41656a"), Color("9dc4ad"), 10, 2))
		tab.pressed.connect(_open_chapter.bind(id))
		_tabs[id] = tab
	_back = _button("Back", Rect2(32, 27, 82, 46), false)
	_back.name = "Back"
	_back.pressed.connect(func() -> void: back_requested.emit())

	_atlas = Control.new()
	_atlas.name = "TourAtlas"
	_place(self, _atlas, Rect2(0, 0, 854, 480))
	_panel(MAP_PANEL, Color("132a36"), Color("365564"), 14, _atlas)
	_overview = Control.new()
	_place(_atlas, _overview, Rect2(0, 0, 854, 480))
	_atlas_texture(MAP, MAP_RECT, _overview)
	_atlas_leaders = Control.new()
	_place(_overview, _atlas_leaders, Rect2(0, 0, 854, 480))
	_northeast = Control.new()
	_place(_atlas, _northeast, Rect2(0, 0, 854, 480))
	_atlas_texture(NORTHEAST_MAP, NE_RECT, _northeast)
	_text("NORTHEAST", Rect2(49, 125, 135, 28), 17, GOLD, false, _northeast)
	_northeast_leaders = Control.new()
	_place(_northeast, _northeast_leaders, Rect2(0, 0, 854, 480))
	_northeast.hide()
	_offshore = Control.new()
	_place(_atlas, _offshore, Rect2(0, 0, 854, 480))
	_panel(Rect2(42, 130, 235, 211), Color("142d39"), Color("365564"), 10, _offshore)
	_panel(Rect2(290, 130, 202, 211), Color("142d39"), Color("365564"), 10, _offshore)
	_atlas_texture(ALASKA_MAP, ALASKA_RECT, _offshore)
	_atlas_texture(HAWAII_MAP, HAWAII_RECT, _offshore)
	_text("ALASKA", Rect2(54, 136, 120, 30), 18, GOLD, false, _offshore)
	_text("HAWAII", Rect2(303, 136, 120, 30), 18, GOLD, false, _offshore)
	_text("Separate maps · different scales", Rect2(53, 344, 250, 25), 14, SOFT, false, _offshore)
	_offshore_leaders = Control.new()
	_place(_offshore, _offshore_leaders, Rect2(0, 0, 854, 480))
	_offshore.hide()
	for level in _campaign.chapter_levels(CHAPTER):
		var geo: Variant = level.get("map", {})
		if not level.get("historical") is bool or not geo is Dictionary or not _valid_pin(geo.get("pin")):
			continue
		level["map"] = geo
		_levels[level.id] = level
		_pins[level.id] = null
		var key := _venue_key(geo.pin)
		if not _venue_groups.has(key):
			_venue_groups[key] = []
		_venue_groups[key].append(level)
	for group in _venue_groups.values():
		_add_marker(group)
		if _northeast_stop.is_empty() and _is_northeast(group[0]):
			_northeast_stop = group[0].id
		if _offshore_stop.is_empty() and _is_offshore(group[0]):
			_offshore_stop = group[0].id
	if not _northeast_stop.is_empty():
		_region_toggle = _button(("Northeast" if _tabs.has(ODI) else "Northeast map"), Rect2(527, 75, 78, 44) if _tabs.has(ODI) else Rect2(413, 75, 132, 44), false)
		_region_toggle.name = "NortheastMapToggle"
		_region_toggle.add_theme_font_size_override("font_size", 12 if _tabs.has(ODI) else 16)
		_region_toggle.pressed.connect(_toggle_region)
	if not _offshore_stop.is_empty():
		_offshore_toggle = _button(("AK / HI" if _tabs.has(ODI) else "Alaska / Hawaii"), Rect2(609, 75, 77, 44) if _tabs.has(ODI) else Rect2(550, 75, 133, 44), false)
		_offshore_toggle.name = "AlaskaHawaiiMapToggle"
		_offshore_toggle.add_theme_font_size_override("font_size", 12 if _tabs.has(ODI) else 15)
		_offshore_toggle.pressed.connect(_toggle_offshore)
	if _venue_marker_ids.size() <= DENSE_ATLAS_CAPTIONS.size():
		_layout_marker_labels()
	else:
		_tour_index = _button("Find a city", Rect2(690, 55, 120, 45), false)
		_tour_index.name = "TourIndex"
		_tour_index.add_theme_font_size_override("font_size", 15)
		_tour_index.pressed.connect(_open_venue_chooser.bind(""))
	_build_city_locator()
	_pin = _pins.get(DALLAS)
	_build_stage_list(T20)
	if _tabs.has(ODI): _build_stage_list(ODI)
	_progress = _text("", Rect2(35, 429, 235, 19), 14, GOLD)
	_build_credits()

	_card = _panel(Rect2(520, 113, 301, 304), Color("213444"), Color("54717d"), 14)
	_kicker = _text("", Rect2(20, 17, 261, 26), 15, GOLD, false, _card)
	_reward = _text("", Rect2(153, 17, 128, 26), 13, CREAM, false, _card)
	_reward.name = "FirstClearReward"
	_reward.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_city = _text("", Rect2(19, 49, 261, 46), 34, CREAM, true, _card)
	_matchup = _text("", Rect2(21, 99, 260, 46), 25, CREAM, false, _card)
	_event = _text("", Rect2(21, 141, 260, 23), 19, SOFT, false, _card)
	_venue = _text("", Rect2(21, 165, 260, 43), 18, SOFT, false, _card)
	_lighting = _text("", Rect2(21, 206, 260, 17), 14, SOFT, false, _card)
	_status = _text("", Rect2(21, 223, 260, 20), 16, GOLD, false, _card)
	_best_stars = _text("", Rect2(179, 223, 102, 20), 14, GOLD, false, _card)
	_best_stars.name = "BestStars"
	_best_stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for label in [_kicker, _city, _matchup, _event, _venue, _lighting, _status, _best_stars]:
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for label in [_matchup, _venue]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.max_lines_visible = 2
	_action = _button("", Rect2(19, 244, 263, 46), true, _card)
	_action.name = "ChallengeAction"
	_action.pressed.connect(_on_action)
	_shop_button = _button("Shop", (Rect2(536, 26, 147, 43) if _tabs.has(ODI) else Rect2(460, 29, 207, 45)), false)
	if _tabs.has(ODI): _shop_button.add_theme_font_size_override("font_size", 16)
	_shop_button.pressed.connect(_open_shop)
	_shop = Shop.new()
	add_child(_shop)
	_shop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shop.close_requested.connect(close_shop)
	_refresh_shop_button()
	_set_chapter(CHAPTER, DALLAS)

func _build_credits() -> void:
	# Dedicate the map footer to visible ODC attribution; no gameplay action opens a link.
	var lead := _text("Contains match data from", Rect2(289, 423, 146, 30), 13, SOFT)
	lead.name = "MatchDataAttribution"
	_credit_link("Cricsheet", CRICSHEET_SOURCE, Rect2(436, 429, 72, 26))
	_text("under the", Rect2(497, 423, 56, 30), 13, SOFT)
	_credit_link("ODC Attribution License 1.0", CRICSHEET_LICENSE, Rect2(556, 429, 248, 26))

func _credit_link(caption: String, url: String, rect: Rect2) -> void:
	var link := LinkButton.new()
	link.text = caption
	link.uri = url
	link.tooltip_text = url
	link.underline = LinkButton.UNDERLINE_MODE_ALWAYS
	link.add_theme_font_override("font", U.F_BODY)
	link.add_theme_font_size_override("font_size", 14)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		link.add_theme_color_override(key, CREAM)
	_place(self, link, rect, false)
	_credit_links.append(link)

func _refresh_shop_button() -> void:
	if _shop_button == null: return
	var catalog: Variant = _campaign.shop_catalog() if _campaign.has_method("shop_catalog") else []
	var enabled: bool = _campaign.economy_enabled() if _campaign.has_method("economy_enabled") else false
	_shop_button.visible = enabled and catalog is Array and not catalog.is_empty()
	if _shop_button.visible:
		_shop_button.text = "Shop  •  %d coins" % int(_campaign.coin_balance())

func _open_shop() -> void:
	if not _shop_button.visible or shop_is_open(): return
	_map_focus_modes.clear()
	var controls := _navigation_controls()
	for button in controls:
		_map_focus_modes[button] = button.focus_mode
		button.focus_mode = Control.FOCUS_NONE
	_shop.open(_campaign)

func shop_is_open() -> bool:
	return _shop != null and _shop.visible

func close_shop() -> void:
	if not shop_is_open(): return
	if _shop.cancel_confirmation(): return
	_shop.hide()
	for button in _map_focus_modes:
		button.focus_mode = _map_focus_modes[button]
	_map_focus_modes.clear()
	_refresh_shop_button()
	_shop_button.grab_focus()

func _atlas_texture(texture: Texture2D, rect: Rect2, parent: Control) -> void:
	var art := TextureRect.new()
	art.texture = texture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	_place(parent, art, rect)

func _is_northeast(level: Dictionary) -> bool:
	return level.get("chapter_id", "") == CHAPTER and level.get("map", {}).get("state", "") in NE_STATES

func _is_offshore(level: Dictionary) -> bool:
	return level.get("chapter_id", "") == CHAPTER and level.get("map", {}).get("state", "") in ["AK", "HI"]

func _set_region(region: String) -> void:
	_region_key = region
	_overview.visible = region == "overview"
	_northeast.visible = region == "northeast"
	_offshore.visible = region == "offshore"
	if is_instance_valid(_region_toggle):
		_region_toggle.text = ("U.S. map" if _tabs.has(ODI) else "U.S. overview") if region == "northeast" else ("Northeast" if _tabs.has(ODI) else "Northeast map")
	if is_instance_valid(_offshore_toggle):
		_offshore_toggle.text = ("U.S. map" if _tabs.has(ODI) else "U.S. overview") if region == "offshore" else ("AK / HI" if _tabs.has(ODI) else "Alaska / Hawaii")
	_wire_marker_focus()

func _toggle_region() -> void:
	if shop_is_open() or venue_chooser_is_open(): return
	var id := _overview_stop if _region_key == "northeast" else _northeast_stop
	if not id.is_empty(): _select(id, true)

func _toggle_offshore() -> void:
	if shop_is_open() or venue_chooser_is_open(): return
	var id := _overview_stop if _region_key == "offshore" else _offshore_stop
	if not id.is_empty(): _select(id, true)

func _level_anchor(level: Dictionary) -> Vector2:
	var point := Vector2(float(level.map.pin[0]), float(level.map.pin[1]))
	if _is_northeast(level):
		return NE_RECT.position + NE_RECT.size * (point - NE_BOUNDS.position) / NE_BOUNDS.size
	if _is_offshore(level):
		var is_alaska: bool = level.map.state == "AK"
		var bounds := ALASKA_BOUNDS if is_alaska else HAWAII_BOUNDS
		var rect := ALASKA_RECT if is_alaska else HAWAII_RECT
		return rect.position + rect.size * (point - bounds.position) / bounds.size
	return _marker_center(level.map.pin)

func _valid_pin(value: Variant) -> bool:
	if not value is Array or value.size() != 2:
		return false
	for n in value:
		if not (n is int or n is float) or not is_finite(float(n)):
			return false
	return float(value[0]) >= 0 and float(value[0]) <= MAP_VIEW.x and float(value[1]) >= 0 and float(value[1]) <= MAP_VIEW.y

func _venue_key(xy: Array) -> String:
	# Variant arrays preserve the exact numeric values; no pixel or city-name rounding.
	return var_to_str([float(xy[0]), float(xy[1])])

func _marker_center(xy: Array) -> Vector2:
	return MAP_RECT.position + MAP_RECT.size * Vector2(float(xy[0]), float(xy[1])) / MAP_VIEW

func _display_marker_center(level: Dictionary) -> Vector2:
	var anchor := _level_anchor(level)
	if _is_offshore(level):
		return Vector2(204, 289) if level.map.state == "AK" else Vector2(353, 254)
	if _is_northeast(level):
		match level.map.state:
			"NJ": return Vector2(256, 309)
			"RI": return Vector2(359, 264)
			"VT": return Vector2(250, 185)
			"CT": return Vector2(303, 255)
			"NH": return Vector2(327, 194)
			"ME": return Vector2(390, 170)
	# Where nearby touch targets overlap, move only the badge. Its leader
	# ends at the exact city coordinate, not at the shifted hitbox.
	match level.id:
		"lakr-seo-2024-morrisville": return anchor + Vector2(52, 7)
		"miny-tsk-2025-oakland": return anchor + Vector2(-7, 0)
		"ban-sa-2024-nassau": return anchor + Vector2(20, -27)
		"exhibition-wa-seattle": return anchor + Vector2(17, -7)
		"exhibition-id-boise": return anchor + Vector2(-17, -11)
		"exhibition-il-chicago": return anchor + Vector2(-22, 2)
		"exhibition-ga-atlanta": return anchor + Vector2(-7, 71)
		"exhibition-co-denver": return anchor + Vector2(-42, 27)
		"exhibition-mn-minneapolis": return anchor + Vector2(19, -62)
		"exhibition-ma-boston": return anchor + Vector2(5, -53)
		"exhibition-az-phoenix": return anchor + Vector2(-26, 0)
		"exhibition-mo-kansas-city": return anchor + Vector2(-20, 18)
		"exhibition-la-new-orleans": return anchor + Vector2(-11, 16)
		"exhibition-or-portland": return anchor + Vector2(-26, 0)
		"exhibition-ut-salt-lake-city": return anchor + Vector2(7, -2)
		"exhibition-mi-detroit": return anchor + Vector2(45, -70)
		"exhibition-nm-albuquerque": return anchor + Vector2(-23, 26)
		"exhibition-pa-pittsburgh": return anchor + Vector2(18, -39)
		"exhibition-ky-louisville": return anchor + Vector2(61, 25)
		"exhibition-mt-billings": return anchor + Vector2(25, 0)
		"exhibition-ok-tulsa": return anchor + Vector2(-63, 58)
		"exhibition-wi-milwaukee": return anchor + Vector2(32, -69)
		"exhibition-nv-reno": return anchor + Vector2(21, 0)
		"exhibition-ia-des-moines": return anchor + Vector2(24, -50)
		"exhibition-va-richmond": return anchor + Vector2(44, 74)
		"exhibition-ar-little-rock": return anchor + Vector2(11, 18)
		"exhibition-ne-omaha": return anchor + Vector2(-9, -6)
		"exhibition-in-indianapolis": return anchor + Vector2(-36, 28)
		"exhibition-wy-cheyenne": return anchor + Vector2(6, -5)
		"exhibition-oh-columbus": return anchor + Vector2(-10, -51)
		"exhibition-ms-jackson": return anchor + Vector2(-60, 44)
		"exhibition-sd-sioux-falls": return anchor + Vector2(-6, -29)
		"exhibition-tn-nashville": return anchor + Vector2(16, 0)
		"exhibition-sc-greenville": return anchor + Vector2(29, 40)
		"exhibition-al-birmingham": return anchor + Vector2(14, 19)
		"exhibition-ks-wichita": return anchor + Vector2(-49, 3)
		"exhibition-nd-fargo": return anchor + Vector2(-6, -41)
		"wi-pak-2025-lauderhill": return anchor + Vector2(-5, 0)
		"exhibition-de-dover": return anchor + Vector2(32, 0)
		"exhibition-md-baltimore": return anchor + Vector2(-62, -2)
		"exhibition-wv-charleston": return anchor + Vector2(28, -16)
	return anchor

func _add_pin_leader(center: Vector2, anchor: Vector2, layer: Control) -> void:
	var line := Line2D.new()
	line.width = 1.0
	line.default_color = Color("638d8a")
	line.antialiased = true
	line.points = PackedVector2Array([center, anchor])
	layer.add_child(line)
	_panel(Rect2(anchor - Vector2(2, 2), Vector2(4, 4)), Color("638d8a"), Color("132a36"), 2, layer)

func _build_city_locator() -> void:
	# This decorative layer is above badges (a city can be under another badge),
	# but below the index and other overlays. It never changes a touch target.
	_city_locator = Control.new()
	_city_locator.name = "SelectedCityLocator"
	_place(_atlas, _city_locator, Rect2(0, 0, 854, 480))
	for width in [8.0, 4.0]:
		var line := Line2D.new()
		line.width = width
		line.default_color = LEADER_INK if width == 8.0 else CITY_ANCHOR
		line.antialiased = true
		line.begin_cap_mode = Line2D.LINE_CAP_ROUND
		line.end_cap_mode = Line2D.LINE_CAP_ROUND
		_city_locator.add_child(line)
		if width == 8.0: _city_link_edge = line
		else: _city_link = line
	_city_dot = _panel(Rect2(0, 0, 16, 16), CITY_ANCHOR, LEADER_INK, 8, _city_locator)
	_city_dot.add_theme_stylebox_override("panel", U.sbox(CITY_ANCHOR, LEADER_INK, 8, 3))
	var key := _panel(Rect2(47, 379, 129, 30), LEADER_INK, Color("365564"), 8, _city_locator)
	_panel(Rect2(10, 10, 10, 10), CITY_ANCHOR, LEADER_INK, 5, key)
	_text("City location", Rect2(27, 0, 100, 30), 16, CITY_ANCHOR, false, key)
	_city_locator.hide()

func _show_city_locator(id: String) -> void:
	_city_locator.hide()
	var selected_pin: Button = _pins.get(id)
	if _chapter != CHAPTER or selected_pin == null: return
	var anchor := _level_anchor(_levels[id])
	var center := selected_pin.position + selected_pin.size * 0.5
	var bounds := Rect2(center - MARKER_BADGE * 0.5, MARKER_BADGE)
	# For tiny offsets, the badge already covers its anchor. Avoid putting the
	# dot over its number. For other stops, start just inside the badge edge.
	if bounds.grow(8).has_point(anchor): return
	var delta := anchor - center
	var scale := minf((bounds.size.x * 0.5 - 3) / maxf(absf(delta.x), 1.0),
		(bounds.size.y * 0.5 - 3) / maxf(absf(delta.y), 1.0))
	var edge := center + delta * scale
	var points := PackedVector2Array([edge, anchor])
	_city_link_edge.points = points
	_city_link.points = points
	_city_dot.position = anchor - _city_dot.size * 0.5
	_city_locator.show()
	# Keep the selected number at full contrast. De-emphasize nearby numbers
	# only where the bright line or city dot crosses them.
	for marker: Button in _marker_buttons():
		if marker == selected_pin or not marker.is_visible_in_tree(): continue
		var hitbox := Rect2(marker.position + (marker.size - MARKER_BADGE) * 0.5, MARKER_BADGE).grow(4)
		var corners := [hitbox.position, Vector2(hitbox.end.x, hitbox.position.y), hitbox.end,
			Vector2(hitbox.position.x, hitbox.end.y)]
		var crossed := hitbox.grow(3).has_point(anchor)
		for i in range(4):
			if Geometry2D.segment_intersects_segment(edge, anchor, corners[i], corners[(i + 1) % 4]) != null:
				crossed = true
		if crossed: marker.modulate.a = 0.38


func _add_marker(group: Array) -> void:
	var level: Dictionary = group[0]
	var id: String = level.id
	var xy: Array = level.map.pin
	var regional := _is_northeast(level)
	var offshore := _is_offshore(level)
	var layer := _offshore if offshore else (_northeast if regional else _overview)
	var anchor := _level_anchor(level)
	var center := _display_marker_center(level)
	if center != anchor:
		_add_pin_leader(center, anchor, _offshore_leaders if offshore else (_northeast_leaders if regional else _atlas_leaders))
	var city := _city_name(level)
	var halo := Rect2(center - Vector2(17, 15), Vector2(34, 30))
	# At the coast, crop the decorative halo at the map edge without moving the pin.
	halo = halo.intersection(MAP_PANEL)
	_pin_frames[id] = _panel(halo, Color("266b61"), Color("74b09b"), 8, layer)
	var pin := _button("%02d" % int(level.campaign_level), Rect2(center - MARKER_TOUCH * 0.5, MARKER_TOUCH), true, layer)
	_style_marker(pin)
	pin.name = id
	pin.tooltip_text = str(level.get("stop", city))
	_venue_marker_ids.append(id)
	for stop in group:
		_pins[stop.id] = pin
	if group.size() == 1:
		pin.pressed.connect(func() -> void: _select(id, true, true))
	else:
		var key := _venue_key(xy)
		pin.tooltip_text = "%s • %d stops" % [city, group.size()]
		pin.pressed.connect(_open_venue_chooser.bind(key))
		var extent := 15.0 if group.size() < 100 else 21.0
		var badge := _panel(Rect2(center + Vector2(10, -17), Vector2(extent, 15)), Color("174c51"), Color("a9dfcc"), 7, layer)
		var count := _text(str(group.size()), Rect2(0, 0, extent, 15), 11, CREAM, false, badge)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _style_marker(pin: Button) -> void:
	pin.add_theme_font_size_override("font_size", 16)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := pin.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		var inset := (MARKER_TOUCH - MARKER_BADGE) * 0.5
		if state == "focus":
			inset -= Vector2(2, 2)
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			style.set_content_margin(side, 0.0)
			style.set_expand_margin(side, -inset.x if side in [SIDE_LEFT, SIDE_RIGHT] else -inset.y)
		for corner in [CORNER_TOP_LEFT, CORNER_TOP_RIGHT, CORNER_BOTTOM_RIGHT, CORNER_BOTTOM_LEFT]:
			style.set_corner_radius(corner, 6)
		pin.add_theme_stylebox_override(state, style)


# The densest atlas uses fitted captions; their leaders keep names associated with their numbered badges.
const DENSE_ATLAS_CAPTIONS := {
	"lakr-seo-2024-morrisville": [Vector2(388, 303), 16],
	"wi-pak-2025-lauderhill": [Vector2(358, 339), 16],
	"exhibition-ga-atlanta": [Vector2(313, 260), 16],
	"ban-sa-2024-nassau": [Vector2(293, 129), 16],
	"exhibition-mi-detroit": [Vector2(368, 209), 12],
	"exhibition-mn-minneapolis": [Vector2(168, 179), 14],
	"exhibition-il-chicago": [Vector2(228, 214), 18],
	"exhibition-ma-boston": [Vector2(428, 174), 16],
	"exhibition-mo-kansas-city": [Vector2(178, 359), 18],
	"exhibition-ut-salt-lake-city": [Vector2(38, 344), 18],
	"exhibition-az-phoenix": [Vector2(163, 279), 18],
	"exhibition-co-denver": [Vector2(178, 204), 12],
	"miny-tsk-2025-oakland": [Vector2(38, 279), 12],
	"usa-pak-2024-dallas": [Vector2(168, 314), 18],
	"exhibition-la-new-orleans": [Vector2(191, 384), 14],
	"exhibition-id-boise": [Vector2(38, 194), 18],
	"exhibition-wa-seattle": [Vector2(173, 144), 18],
	"exhibition-or-portland": [Vector2(174, 119), 14],
}

func _layout_marker_labels() -> void:
	if _venue_marker_ids.size() == DENSE_ATLAS_CAPTIONS.size() and _venue_marker_ids.all(func(id: String) -> bool: return DENSE_ATLAS_CAPTIONS.has(id)):
		for id in _venue_marker_ids:
			var entry: Array = DENSE_ATLAS_CAPTIONS[id]
			var caption := _city_name(_levels[id]).to_upper()
			var font_size: int = entry[1]
			var width := ceilf(U.F_BODY.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x) + 3
			var rect := Rect2(entry[0], Vector2(width, 20))
			_add_label_leader(_display_marker_center(_levels[id]), rect)
			var label := _text(caption, rect, font_size, CREAM, false, _atlas)
			label.name = "CityLabel_" + id
		return
	# Reserve every touch target before fitting labels. Never move a city pin to make text fit.
	var occupied: Array[Rect2] = []
	for id in _venue_marker_ids:
		var pin: Button = _pins[id]
		occupied.append(Rect2(pin.position, pin.size).grow(3))
		if _venue_groups[_venue_key(_levels[id].map.pin)].size() > 1:
			occupied.append(Rect2(pin.position + Vector2(38, -8), Vector2(33, 26)))
	var bounds := MAP_PANEL.grow(-6)
	# Fit the least flexible coast and central-cluster captions before their neighbors.
	var label_order := ["lakr-seo-2024-morrisville", "wi-pak-2025-lauderhill", "exhibition-il-chicago", "exhibition-ga-atlanta", "exhibition-mo-kansas-city"]
	for id in _venue_marker_ids:
		if id not in label_order: label_order.append(id)
	for id in label_order:
		if id not in _venue_marker_ids: continue
		var level: Dictionary = _levels[id]
		var center := _display_marker_center(level)
		var caption := _city_name(level).to_upper()
		var east := center.x > MAP_RECT.position.x + MAP_RECT.size.x * 0.68
		var placed := false
		for font_size in [16 if east else 18, 14, 12]:
			var w := ceilf(U.F_BODY.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x) + 3
			var right := Vector2(34, -12)
			var left := Vector2(-34 - w, -12)
			var candidates := [left, right] if east else [right, left]
			# Try short offsets above/below before diagonal positions in dense regions.
			for y in [-52, 29, -63, 39, -74, 49, -83, 59, 69, 79, -93]:
				for dx in [0.0, 14.0, -14.0, 28.0, -28.0, 42.0, -42.0, 56.0, -56.0, 70.0, -70.0]:
					candidates.append(Vector2(-w / 2 + dx, y))
			for dy in [-27.0, 7.0, -42.0, 22.0, 34.0, -56.0, 47.0, -68.0]:
				candidates.append(Vector2(left.x, dy))
				candidates.append(Vector2(right.x, dy))
			for offset in candidates:
				var rect := Rect2(center + offset, Vector2(w, 22))
				if not bounds.encloses(rect): continue
				var collides := false
				for reserved in occupied:
					if reserved.intersects(rect):
						collides = true
						break
				if collides: continue
				if offset.y != -12:
					_add_label_leader(center, rect)
				var label := _text(caption, rect, font_size, CREAM, false, _atlas)
				label.name = "CityLabel_" + id
				occupied.append(rect.grow(3))
				placed = true
				break
			if placed: break

func _add_label_leader(center: Vector2, rect: Rect2) -> void:
	var anchor := center.clamp(rect.position + Vector2(1, 1), rect.end - Vector2(1, 1))
	var delta := anchor - center
	var scale := minf(28.0 / maxf(absf(delta.x), 1.0), 25.0 / maxf(absf(delta.y), 1.0))
	if scale >= 1.0: return
	var line := Line2D.new()
	line.width = 1.25
	line.default_color = Color("739fa3")
	line.antialiased = true
	line.points = PackedVector2Array([center + delta * scale, anchor])
	_atlas_leaders.add_child(line)

func _marker_buttons() -> Array:
	return _venue_marker_ids.map(func(id: String) -> Button: return _pins[id])

func _navigation_controls() -> Array:
	return [_back, _action, _shop_button] + _tabs.values() + _marker_buttons() + _stage_buttons.values() + _cup_rows.get(ODI, {}).values() + _credit_links + ([_tour_index] if is_instance_valid(_tour_index) else []) + ([_region_toggle] if is_instance_valid(_region_toggle) else []) + ([_offshore_toggle] if is_instance_valid(_offshore_toggle) else [])

func venue_chooser_is_open() -> bool:
	return is_instance_valid(_chooser)

func close_venue_chooser(restore_focus := true) -> void:
	if not venue_chooser_is_open(): return
	_chooser.hide()
	_chooser.queue_free()
	_chooser = null
	for button in _chooser_focus:
		button.focus_mode = _chooser_focus[button]
	_chooser_focus.clear()
	if restore_focus:
		if _chooser_key.is_empty():
			_tour_index.grab_focus()
		else:
			_pins[_venue_groups[_chooser_key][0].id].grab_focus()
	_chooser_key = ""

func _open_venue_chooser(key: String) -> void:
	if venue_chooser_is_open() or shop_is_open(): return
	_chooser_key = key
	var is_index := key.is_empty()
	var group: Array = _pins.keys().map(func(id: String) -> Dictionary: return _levels[id]) if is_index else _venue_groups[key]
	var first: Dictionary = group[0]
	var center := _marker_center(first.map.pin)
	for control in _navigation_controls():
		_chooser_focus[control] = control.focus_mode
		control.focus_mode = Control.FOCUS_NONE
	var backdrop := ColorRect.new()
	backdrop.name = "VenueChooser"
	backdrop.color = Color(0.025, 0.06, 0.09, 0.72)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_place(self, backdrop, Rect2(0, 0, 854, 480), false)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.gui_input.connect(func(event: InputEvent) -> void:
		if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed):
			backdrop.accept_event()
			close_venue_chooser())
	_chooser = backdrop
	var popup := Panel.new()
	popup.add_theme_stylebox_override("panel", U.sbox(Color("213444"), Color("83aaad"), 14, 2))
	var width := 378.0
	var body_height := 245.0 if is_index else minf(176.0, 60.0 * group.size() - 6.0)
	var height := 76.0 + body_height
	var position_on_map := Vector2(238, 81) if is_index else Vector2(clampf(center.x - width * 0.5, 32.0, 822.0 - width), clampf(center.y - height - 12.0, 89.0, 416.0 - height))
	_place(backdrop, popup, Rect2(position_on_map, Vector2(width, height)), false)
	var venue := str(first.get("venue", ""))
	for stop in group:
		if not stop.historical or stop.get("venue", "") != venue:
			venue = ""
			break
	var header := _text("U.S. Tour cities" if is_index else (venue if not venue.is_empty() else _city_name(first)), Rect2(16, 8, 290, 26), 20, CREAM, true, popup)
	header.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_text(("%d stops • Scroll to find a city" % group.size()) if is_index else ("%s  •  %d stops" % [first.stop, group.size()]), Rect2(16, 37, 290, 20), 15, SOFT, false, popup)
	var close := _button("Close", Rect2(308, 11, 55, 44), false, popup)
	close.add_theme_font_size_override("font_size", 16)
	close.pressed.connect(func() -> void: close_venue_chooser())
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.name = "VenueScroll"
	_place(popup, scroll, Rect2(16, 62, 346, body_height), false)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 6)
	scroll.add_child(rows)
	var focusable: Array[Button] = [close]
	for stop in group:
		var id: String = stop.id
		var status := _stop_status(id)
		var look := _look(stop)
		var row := _button("", Rect2(), false, rows)
		row.name = id
		row.custom_minimum_size.y = 54
		row.disabled = status == "Locked" and not is_index
		var kind := " • Fictional exhibition" if stop.historical == false else ""
		row.tooltip_text = "%s | %s%s" % [stop.get("title", ""), stop.get("matchup", ""), kind]
		row.pressed.connect(_choose_stop.bind(id, is_index))
		var heading := _text("%02d  %s" % [stop.campaign_level, stop.stop if is_index else stop.get("title", _city_name(stop))], Rect2(10, 1, 310, 26), 16, SOFT if row.disabled else CREAM, false, row)
		heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var details := "%s  •  %s  •  %s%s" % [stop.get("matchup", ""), look, status, kind]
		if is_index: details = "%s%s" % [status, kind]
		var detail := _text(details, Rect2(10, 27, 310, 21), 14, SOFT if row.disabled else GOLD, false, row)
		detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if not row.disabled:
			focusable.append(row)
	for i in focusable.size():
		var button := focusable[i]
		var previous := focusable[(i + focusable.size() - 1) % focusable.size()]
		var following := focusable[(i + 1) % focusable.size()]
		button.focus_neighbor_left = button.get_path_to(button)
		button.focus_neighbor_right = button.get_path_to(button)
		button.focus_neighbor_top = button.get_path_to(previous)
		button.focus_neighbor_bottom = button.get_path_to(following)
		button.focus_next = button.get_path_to(following)
		button.focus_previous = button.get_path_to(previous)
	focusable[1 if focusable.size() > 1 else 0].grab_focus()

func _choose_stop(id: String, preview_locked := false) -> void:
	if not venue_chooser_is_open() or (not preview_locked and not _campaign.is_unlocked(id)): return
	close_venue_chooser(false)
	_select(id, true, true)

func _stop_status(id: String) -> String:
	if _campaign.is_cleared(id): return "Cleared"
	return "Available" if _campaign.is_unlocked(id) else "Locked"

func _look(level: Dictionary) -> String:
	var presentation: Variant = level.get("presentation", {})
	return LIGHTING_LABELS.get(presentation.get("time_of_day", ""), "") if presentation is Dictionary else ""

func _build_stage_list(chapter_id: String) -> void:
	var panel := _panel(MAP_PANEL, Color("132a36"), Color("365564"), 14)
	panel.name = "WorldCupStages" if chapter_id == T20 else "ODIWorldCupStages"
	_cup_panels[chapter_id] = panel
	var buttons := {}
	_cup_rows[chapter_id] = buttons
	if chapter_id == T20: _stage_panel = panel
	_text("GREATEST FINISHES" if chapter_id == T20 else "ODI WORLD CUP FINISHES", Rect2(16, 9, 425, 28), 22, CREAM, true, panel)
	_text("Verified matches from different tournaments, not one bracket.", Rect2(16, 37, 437, 23), 16, SOFT, false, panel)
	var scroll := ScrollContainer.new()
	scroll.name = "StageScroll"
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_place(panel, scroll, Rect2(15, 70, 440, 218), false)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 7)
	scroll.add_child(rows)
	for level in _campaign.chapter_levels(chapter_id):
		if not _valid_stage(level): continue
		var id: String = level.id
		_levels[id] = level
		var row := _button("", Rect2(), false, rows)
		row.name = id
		row.custom_minimum_size.y = 65
		row.toggle_mode = true
		row.button_group = _highlight
		row.add_theme_stylebox_override("pressed", U.sbox(Color("254c50"), Color("a9dfcc"), 10, 2))
		row.pressed.connect(_select.bind(id, true))
		buttons[id] = row
		if chapter_id == T20: _stage_buttons[id] = row
		row.tooltip_text = "%s\n%s, %s · %s %d" % [level.matchup, level.venue, level.stop, level.stage, int(level.year)]
		_text("%02d" % int(level.campaign_level), Rect2(11, 5, 40, 53), 22, GOLD, true, row)
		var match_label := _stage_line(row, "Matchup", level.matchup, Rect2(58, 4, 248, 26), 19, CREAM, true)
		_fit_card_line(match_label, 19, 15)
		_stage_line(row, "Venue", level.venue, Rect2(58, 28, 248, 18), 15, SOFT)
		_stage_line(row, "Round", "%s  •  %d" % [level.stage, int(level.year)], Rect2(58, 46, 248, 15), 13, SOFT)
		_text("Verified match", Rect2(316, 8, 103, 21), 13, GOLD, false, row)
		_stage_states[id] = _text("", Rect2(316, 32, 103, 20), 14, SOFT, false, row)
	if buttons.is_empty():
		var label := _text("No verified challenges available yet.", Rect2(15, 84, 420, 35), 18, SOFT, false, panel)
		label.name = "EmptyStageList"

func _stage_line(parent: Control, node_name: String, value: String, rect: Rect2, font_size: int, color: Color, display := false) -> Label:
	# Apply overrun before assigning the text. Otherwise Label can expand to
	# its untrimmed minimum width and keep that width beside the badging.
	var label := _text("", rect, font_size, color, display, parent)
	label.name = node_name
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.text = value
	label.size.x = rect.size.x
	return label


func _valid_stage(level: Dictionary) -> bool:
	if level.get("historical") != true or not level.get("historical") is bool:
		return false
	for field in ["matchup", "venue", "stage", "stop", "event", "prompt"]:
		if not level.get(field) is String or level[field].strip_edges().is_empty(): return false
	var year: Variant = level.get("year")
	return (year is int or year is float) and year == floor(year) and year >= 1000 and year <= 9999

func _stop_button(id: String) -> Button:
	return _pins.get(id) if _chapter == CHAPTER else _cup_rows.get(_chapter, {}).get(id)

func _open_chapter(id: String) -> void:
	if not shop_is_open() and not venue_chooser_is_open():
		_set_chapter(id)

func _set_chapter(id: String, requested := "", activated := false) -> void:
	if not _tabs.has(id): return
	if not _current.is_empty(): _remembered[_chapter] = [_current, _selected]
	_chapter = id
	var is_tour := id == CHAPTER
	_atlas.visible = is_tour
	if is_instance_valid(_tour_index): _tour_index.visible = is_tour
	if is_instance_valid(_region_toggle): _region_toggle.visible = is_tour
	if is_instance_valid(_offshore_toggle): _offshore_toggle.visible = is_tour
	for chapter_id in _cup_panels:
		_cup_panels[chapter_id].visible = chapter_id == id
	for tab_id in _tabs:
		_tabs[tab_id].set_pressed_no_signal(tab_id == id)
	_chapter_label.text = {CHAPTER: "CHAPTER 01", T20: "CHAPTER 02", ODI: "CHAPTER 03"}[id]
	var buttons: Dictionary = _pins if is_tour else _cup_rows.get(id, {})
	var fallback: String = "" if buttons.is_empty() else buttons.keys()[0]
	var saved: Array = _remembered.get(id, [fallback, not is_tour])
	var next: String = requested if buttons.has(requested) else saved[0]
	_wire_marker_focus()
	_select(next if buttons.has(next) else fallback, activated if buttons.has(requested) else saved[1])

func _wire_marker_focus() -> void:
	var ordered: Array = _marker_buttons().filter(func(pin: Button) -> bool: return pin.is_visible_in_tree()) if _chapter == CHAPTER else _cup_rows.get(_chapter, {}).values()
	if _chapter == CHAPTER and is_instance_valid(_offshore_toggle): ordered.push_front(_offshore_toggle)
	if _chapter == CHAPTER and is_instance_valid(_region_toggle): ordered.push_front(_region_toggle)
	var first: Button = ordered[0] if not ordered.is_empty() else _tabs[_chapter]
	_back.focus_neighbor_right = _back.get_path_to(_tabs[CHAPTER])
	_back.focus_neighbor_bottom = _back.get_path_to(first)
	for tab in _tabs.values():
		tab.focus_neighbor_bottom = tab.get_path_to(first)
	for i in ordered.size():
		var pin: Button = ordered[i]
		var previous: Button = _tabs[_chapter] if i == 0 else ordered[i - 1]
		var next: Button = (_tour_index if _chapter == CHAPTER and is_instance_valid(_tour_index) else _action) if i == ordered.size() - 1 else ordered[i + 1]
		if _chapter == CHAPTER:
			pin.focus_neighbor_left = pin.get_path_to(previous)
			pin.focus_neighbor_right = pin.get_path_to(next)
		else:
			pin.focus_neighbor_top = pin.get_path_to(previous)
			if i < ordered.size() - 1:
				pin.focus_neighbor_bottom = pin.get_path_to(next)
			pin.focus_neighbor_right = pin.get_path_to(_action)
	if _chapter == CHAPTER and is_instance_valid(_tour_index) and not ordered.is_empty():
		_tour_index.focus_neighbor_left = _tour_index.get_path_to(ordered[-1])
		_tour_index.focus_neighbor_right = _tour_index.get_path_to(_action)

func _city_name(level: Dictionary) -> String:
	return str(level.get("stop", "")).get_slice(",", 0).strip_edges()

func _select(id: String, selected: bool, focus_action := false) -> void:
	_card.visible = _levels.has(id)
	if not _card.visible:
		_current = ""
		_selected = false
		_reward.hide()
		_progress.text = ""
		_action.disabled = true
		_city_locator.hide()
		return
	_current = id
	_selected = selected
	var level: Dictionary = _levels[id]
	if _chapter == CHAPTER:
		if _is_offshore(level):
			_offshore_stop = id
			_set_region("offshore")
		elif _is_northeast(level):
			_northeast_stop = id
			_set_region("northeast")
		else:
			_overview_stop = id
			_set_region("overview")
	var city := _city_name(level)
	var number := int(level.campaign_level)
	var unlocked: bool = _campaign.is_unlocked(id)
	for marker_id in _venue_marker_ids:
		var marker: Button = _pins[marker_id]
		var group: Array = _venue_groups[_venue_key(_levels[marker_id].map.pin)]
		var badge_level: Dictionary = group[0]
		var any_unlocked := false
		for stop in group:
			if _campaign.is_unlocked(stop.id):
				badge_level = stop
				any_unlocked = true
				break
		marker.text = "%02d" % int(badge_level.campaign_level)
		_pin_frames[marker_id].visible = marker == _pins.get(id)
		marker.modulate = Color.WHITE if any_unlocked else Color(0.62, 0.70, 0.79)
	_show_city_locator(id)
	var is_tour: bool = level.chapter_id == CHAPTER
	var geo: Dictionary = level.get("map", {}) if is_tour else {}
	for stage_id in _stage_states:
		_stage_states[stage_id].text = _stop_status(stage_id)
	if not is_tour:
		for stage_id in _cup_rows.get(_chapter, {}):
			_cup_rows[_chapter][stage_id].set_pressed_no_signal(stage_id == id)
	var region := str(geo.get("state_name", geo.get("state", ""))).to_upper() if is_tour else ("VERIFIED ODI" if _chapter == ODI else "VERIFIED MATCH")
	_kicker.text = "LEVEL %d / %s" % [number, region]
	var reward: int = _campaign.first_clear_coins(id) if unlocked and not _campaign.is_cleared(id) and _campaign.economy_enabled() else 0
	_reward.visible = reward > 0
	_reward.text = "First clear: +%d coins" % reward if _reward.visible else ""
	_kicker.size.x = 132 if _reward.visible else 261
	_fit_card_line(_kicker, 15, 10)
	# Keep a tournament stop's full location visible when it fits the title.
	# The list and intro retain the full location even when the card needs the city alone.
	var full_stop := str(level.get("stop", city))
	var city_font := _city.get_theme_font("font")
	var show_full_stop := not is_tour and city_font.get_string_size(full_stop, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x <= _city.size.x
	_city.text = full_stop if show_full_stop else city
	_city.tooltip_text = full_stop
	_matchup.text = str(level.get("matchup", ""))
	_event.text = (str(level.get("event", "")) if level.historical else "Fictional exhibition") if is_tour else ("%s  •  %d ODI" % [level.stage, int(level.year)] if _chapter == ODI else "%s  •  %d" % [level.stage, int(level.year)])
	_event.add_theme_color_override("font_color", SOFT if level.historical else GOLD)
	_venue.text = str(level.get("venue", "")) if level.historical else ""
	_fit_card_line(_city, 34, 20 if show_full_stop else 24)
	# Fictional team names may need a second line. Keep the type label below both lines.
	_matchup.size.y = 46.0 if level.historical else 54.0
	_event.position.y = 141.0 if level.historical else 154.0
	if level.historical:
		_fit_card_line(_matchup, 25, 20)
	else:
		_matchup.add_theme_font_size_override("font_size", 21)
	_fit_card_line(_event, 19, 15)
	_fit_card_line(_venue, 18, 16)
	var look := _look(level)
	_lighting.visible = not look.is_empty()
	_lighting.text = "Rooftop lighting: " + look if _lighting.visible else ""
	var progress: Dictionary = _campaign.chapter_progress(level.chapter_id)
	var chapter_name: String = CHAPTER_SHORT.get(level.chapter_id, "ROUTE")
	_progress.text = "LEVEL %d  •  %s  •  %s %d/%d" % [number, "CLEARED" if _campaign.is_cleared(id) else ("AVAILABLE" if unlocked else "LOCKED"), chapter_name, int(progress.get("cleared", 0)), int(progress.get("total", 0))]
	var names := {"win": "Last result: Win", "tie": "Last result: Tie", "loss": "Last result: Loss"}
	var prompt: String = str(geo.get("prompt", "")) if is_tour else level.prompt
	_status.text = str(names.get(_campaign.last_outcome(id), prompt)) if unlocked else "Clear Level %d to unlock" % (number - 1)
	var complete: bool = number == Campaign.FINALE_LEVEL and _campaign.is_cleared(id)
	if complete: _status.text = "Campaign complete: 200/200"
	var stars: int = _campaign.best_stars(id)
	_best_stars.visible = stars > 0 and not complete
	_best_stars.text = ("Best: %d %s" % [stars, "star" if stars == 1 else "stars"]) if _best_stars.visible else ""
	_status.size.x = 152.0 if _best_stars.visible else 260.0
	_fit_card_line(_status, 16, 12)
	_action.disabled = not unlocked or (selected and not _runtime_ready)
	_action.text = "Locked" if not unlocked else ("Select " + city if not selected else ("Start chase" if _runtime_ready else "Chase not connected"))
	var selector := _stop_button(id)
	_action.focus_neighbor_left = _action.get_path_to(selector)
	if focus_action:
		if not _action.disabled:
			_action.grab_focus()
		else:
			selector.grab_focus()

func _fit_card_line(label: Label, preferred: int, minimum: int) -> void:
	var font := label.get_theme_font("font")
	var size := preferred
	while size > minimum and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > label.size.x:
		size -= 1
	label.add_theme_font_size_override("font_size", size)

func _on_action() -> void:
	if not _campaign.is_unlocked(_current) or not _levels.has(_current):
		return
	if not _selected:
		_select(_current, true, true)
	elif _runtime_ready:
		launch_requested.emit(_current)

func _place(parent: Control, node: Control, rect: Rect2, decorative := true) -> void:
	parent.add_child(node)
	node.position = rect.position
	node.size = rect.size
	if decorative:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _panel(rect: Rect2, fill: Color, border: Color, radius: int, parent: Control = self) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", U.sbox(fill, border, radius, 1))
	_place(parent, p, rect)
	return p

func _text(text: String, rect: Rect2, font_size: int, color: Color, display := false, parent: Control = self) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", U.F_HEAD if display else U.F_BODY)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(parent, label, rect)
	return label

func _button(text: String, rect: Rect2, accent: bool, parent: Control = self) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", U.F_BODY)
	b.add_theme_font_size_override("font_size", 20)
	var fg := DARK if accent else CREAM
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, fg)
	b.add_theme_color_override("font_disabled_color", SOFT)
	b.add_theme_stylebox_override("normal", U.sbox(GOLD if accent else Color("263d4c"), Color("708c98"), 10, 1))
	b.add_theme_stylebox_override("hover", U.sbox(Color("ffe1a1") if accent else Color("375465"), CREAM, 10, 2))
	b.add_theme_stylebox_override("pressed", U.sbox(Color("eba550") if accent else Color("172d3a"), CREAM, 10, 2))
	b.add_theme_stylebox_override("disabled", U.sbox(Color("182a37"), Color("4b6573"), 10, 1))
	var focus := U.sbox(Color.TRANSPARENT, Color("fcf4df"), 11, 2)
	focus.draw_center = false
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		focus.set_expand_margin(side, 3.0)
	b.add_theme_stylebox_override("focus", focus)
	_place(parent, b, rect, false)
	return b
