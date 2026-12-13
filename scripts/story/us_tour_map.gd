extends Control
## Story Play navigation only. Historical checkpoint state and scoring live in the runtime.

signal back_requested
signal launch_requested(scenario_id: String)

const U = preload("res://scripts/ui_util.gd")
const MAP = preload("res://art/story/us_lower48.svg")
const DALLAS := "usa-pak-2024-dallas"
const SAVE_PATH := "user://story_play_v1.cfg"
const SECTION := "outcomes"
const PASSED := "passed"
const OUTCOMES := ["win", "tie", "loss"]
const GOLD := Color("ffc775")
const CREAM := Color("fff0da")
const SOFT := Color("a9c2c6")
const DARK := Color("111e2b")

var _pin: Button
var _back: Button
var _action: Button
var _status: Label
var _card: Control
var _progress: Label
var _save := ConfigFile.new()
var _selected := false
var _runtime_ready := false

func _ready() -> void:
	U.load_fonts()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_save.load(SAVE_PATH) # Absent/damaged saves simply start with no progress.
	_build()

func show_tour(runtime_ready: bool, result: Dictionary = {}) -> void:
	_runtime_ready = runtime_ready
	var scenario: Variant = result.get("scenario_id", "")
	var outcome: Variant = result.get("outcome", "")
	if scenario is String and scenario == DALLAS and outcome is String and outcome in OUTCOMES:
		_save.set_value(SECTION, DALLAS, outcome)
		if outcome == "win" or outcome == "tie":
			_save.set_value(PASSED, DALLAS, true)
		if _save.save(SAVE_PATH) != OK:
			push_warning("Story Play progress could not be saved to this device.")
	_select((scenario is String and scenario == DALLAS) or _selected)
	_pin.grab_focus.call_deferred()

func _build() -> void:
	_panel(Rect2(13, 12, 828, 450), Color("111e2b"), Color("3b5061"), 20)
	_text("ROOFTOP XI / STORY PLAY", Rect2(134, 24, 466, 20), 15, GOLD)
	_text("U.S. Tour", Rect2(132, 49, 478, 52), 42, CREAM, true)
	_text("CHAPTER 01", Rect2(693, 30, 117, 27), 16, SOFT)
	_back = _button("Back", Rect2(32, 27, 82, 46), false)
	_back.name = "Back"
	_back.pressed.connect(func() -> void: back_requested.emit())

	_panel(Rect2(32, 113, 470, 304), Color("132a36"), Color("365564"), 14)
	var map := TextureRect.new()
	map.texture = MAP
	map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map.stretch_mode = TextureRect.STRETCH_SCALE
	_place(self, map, Rect2(41, 125, 451, 284))
	var pin_center := Vector2(41.0 + 451.0 * 479.34 / 975.0, 125.0 + 284.0 * 441.18 / 615.0)
	_panel(Rect2(pin_center - Vector2(36, 30), Vector2(72, 60)), Color("266b61"), Color("74b09b"), 21)
	_pin = _button("01", Rect2(pin_center - Vector2(25, 23), Vector2(50, 46)), true)
	_pin.name = "Dallas"
	_pin.tooltip_text = "Dallas, Texas"
	_pin.pressed.connect(func() -> void: _select(true, true))
	_text("DALLAS", Rect2(pin_center + Vector2(42, -13), Vector2(91, 27)), 19, CREAM)
	_progress = _text("01 / 01 STOP", Rect2(35, 429, 390, 19), 14, GOLD)

	_card = _panel(Rect2(520, 113, 301, 304), Color("213444"), Color("54717d"), 14)
	_text("01  /  TEXAS", Rect2(20, 17, 257, 26), 15, GOLD, false, _card)
	_text("Dallas", Rect2(19, 49, 253, 46), 34, CREAM, true, _card)
	_text("USA vs Pakistan", Rect2(21, 109, 260, 30), 25, CREAM, false, _card)
	_text("2024 T20 World Cup", Rect2(21, 146, 260, 23), 19, SOFT, false, _card)
	_text("Grand Prairie Stadium", Rect2(21, 172, 260, 23), 18, SOFT, false, _card)
	_status = _text("", Rect2(21, 214, 260, 24), 16, GOLD, false, _card)
	_action = _button("", Rect2(19, 244, 263, 46), true, _card)
	_action.name = "ChallengeAction"
	_action.pressed.connect(_on_action)
	_back.focus_neighbor_right = _back.get_path_to(_pin)
	_back.focus_neighbor_bottom = _back.get_path_to(_pin)
	_pin.focus_neighbor_left = _pin.get_path_to(_back)
	_pin.focus_neighbor_right = _pin.get_path_to(_action)
	_action.focus_neighbor_left = _action.get_path_to(_pin)
	_select(false)

func _select(selected: bool, focus_action := false) -> void:
	_selected = selected
	_progress.text = "01 / 01 STOP  •  CLEARED" if _save.get_value(PASSED, DALLAS, false) == true else "01 / 01 STOP"
	var last: Variant = _save.get_value(SECTION, DALLAS, "")
	var names := {"win": "Last result: Win", "tie": "Last result: Tie", "loss": "Last result: Loss"}
	_status.text = names.get(last, "Last two overs") if last is String else "Last two overs"
	_action.disabled = selected and not _runtime_ready
	_action.text = "Select Dallas" if not selected else ("Start chase" if _runtime_ready else "Chase not connected")
	if focus_action and not _action.disabled:
		_action.grab_focus()

func _on_action() -> void:
	if not _selected:
		_select(true, true)
	elif _runtime_ready:
		launch_requested.emit(DALLAS)

func _place(parent: Control, node: Control, rect: Rect2, decorative := true) -> void:
	parent.add_child(node)
	node.position = rect.position
	node.size = rect.size
	if decorative:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _panel(rect: Rect2, fill: Color, border: Color, radius: int) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", U.sbox(fill, border, radius, 1))
	_place(self, p, rect)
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
