extends Control
## In-game cosmetic shop. The campaign owns all prices, balances and writes.
signal close_requested
const U = preload("res://scripts/ui_util.gd")
const INK := Color("162732")
const CREAM := Color("fff0da")
const GOLD := Color("ffc775")
const KINDS := {"bat": "Bat", "ball": "Ball", "kit": "Jersey"}
const FEEDBACK := {
	"unknown_item": "That item is no longer offered.",
	"already_owned": "You already own that item.",
	"insufficient_funds": "You don't have enough coins for that item.",
	"not_owned": "Buy this item before equipping it.",
	"save_failed": "Could not save. Nothing changed.",
}
var _campaign: RefCounted
var _rows: VBoxContainer
var _balance: Label
var _status: Label
var _close: Button
var _pending := ""
var _confirm_price := 0
var _confirm: PanelContainer
var _question: Label
var _yes: Button
var _no: Button
var _scroller: ScrollContainer

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var veil := ColorRect.new()
	veil.color = Color("091421e6")
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", U.sbox(INK, Color("54717d"), 18, 1))
	panel.position = Vector2(136, 29)
	panel.size = Vector2(582, 417)
	add_child(panel)
	_at(panel, _label("Story Shop", 33, CREAM, true), Rect2(24, 10, 300, 48))
	_balance = _label("", 20, GOLD)
	_at(panel, _balance, Rect2(334, 16, 225, 34))
	_at(panel, _label("Spend earned Story coins on cosmetics.", 17, CREAM), Rect2(24, 62, 535, 27))
	_scroller = ScrollContainer.new()
	_scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroller.follow_focus = true
	_at(panel, _scroller, Rect2(24, 107, 534, 210))
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 8)
	_scroller.add_child(_rows)
	_status = _label("", 16, GOLD)
	_at(panel, _status, Rect2(24, 325, 535, 26))
	_close = _button("Back to map", false)
	_at(panel, _close, Rect2(24, 361, 176, 39))
	_close.pressed.connect(func() -> void: close_requested.emit())
	_confirm = PanelContainer.new()
	_confirm.add_theme_stylebox_override("panel", U.sbox(Color("243b48"), GOLD, 15, 2))
	_at(panel, _confirm, Rect2(22, 94, 538, 242))
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	_confirm.add_child(box)
	_question = _label("", 22, CREAM)
	_question.custom_minimum_size = Vector2(450, 90)
	_question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_question)
	var choices := HBoxContainer.new()
	choices.alignment = BoxContainer.ALIGNMENT_CENTER
	choices.add_theme_constant_override("separation", 14)
	box.add_child(choices)
	_no = _button("Cancel", false)
	_yes = _button("Confirm buy", true)
	choices.add_child(_no)
	choices.add_child(_yes)
	_no.pressed.connect(func() -> void: cancel_confirmation())
	_yes.pressed.connect(_confirm_purchase)
	_confirm.hide()
	hide()

func open(campaign: RefCounted) -> void:
	_campaign = campaign
	_status.text = ""
	_pending = ""
	_confirm.hide()
	_close.disabled = false
	_scroller.show()
	_refresh()
	show()
	_close.grab_focus()

func _refresh() -> void:
	_balance.text = "%d Story coins" % int(_campaign.coin_balance())
	for row in _rows.get_children():
		_rows.remove_child(row)
		row.queue_free()
	for item in _campaign.shop_catalog():
		var id: String = item.id
		var owned: bool = _campaign.owns_item(id)
		var equipped: bool = _campaign.equipped_item(item.kind) == id and owned
		var item_row := HBoxContainer.new()
		item_row.add_theme_constant_override("separation", 10)
		_rows.add_child(item_row)
		var state := "Equipped" if equipped else ("Owned" if owned else "%d coins" % int(item.price))
		var detail := _label("%s  •  %s\n%s" % [item.label, KINDS.get(item.kind, "Cosmetic"), state], 17, CREAM)
		detail.custom_minimum_size = Vector2(0, 56)
		detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item_row.add_child(detail)
		var action := _button("Equipped" if equipped else ("Equip" if owned else "Buy"), not owned)
		item_row.add_child(action)
		action.disabled = equipped or (not owned and int(item.price) > int(_campaign.coin_balance()))
		if action.disabled and not equipped:
			action.text = "Need more coins"
		if owned:
			action.pressed.connect(func() -> void: _equip(id))
		else:
			action.pressed.connect(func() -> void: _preview_purchase(id))

func _find(id: String) -> Dictionary:
	for item in _campaign.shop_catalog():
		if item.id == id: return item
	return {}

func _preview_purchase(id: String) -> void:
	if not _pending.is_empty(): return
	var item := _find(id)
	if item.is_empty() or _campaign.owns_item(id) or int(item.price) > int(_campaign.coin_balance()):
		_refresh()
		return
	_pending = id
	_confirm_price = int(item.price)
	_question.text = "Buy %s for %d Story coins?" % [item.label, _confirm_price]
	_scroller.hide()
	_close.disabled = true
	_confirm.show()
	_no.grab_focus()

func cancel_confirmation() -> bool:
	if _pending.is_empty(): return false
	_pending = ""
	_confirm.hide()
	_close.disabled = false
	_scroller.show()
	_close.grab_focus()
	return true

func _confirm_purchase() -> void:
	if _pending.is_empty(): return
	var id := _pending
	var item := _find(id)
	cancel_confirmation()
	if item.is_empty() or int(item.price) != _confirm_price:
		_status.text = "The shop changed. Review the item again."
	else:
		var status: String = _campaign.purchase_item(id)
		_status.text = "Purchased. Equip it when you're ready." if status == "ok" else str(FEEDBACK.get(status, "Purchase didn't go through."))
	_refresh()

func _equip(id: String) -> void:
	if not _pending.is_empty(): return
	var status: String = _campaign.equip_item(id)
	_status.text = "Cosmetic equipped." if status == "ok" else str(FEEDBACK.get(status, "Could not equip that item."))
	_refresh()
	_close.grab_focus()

func _at(parent: Control, child: Control, rect: Rect2) -> void:
	parent.add_child(child)
	child.position = rect.position
	child.size = rect.size

func _label(text: String, size: int, color: Color, heading := false) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_override("font", U.F_HEAD if heading else U.F_BODY)
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", color)
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return node

func _button(text: String, accent: bool) -> Button:
	var node := Button.new()
	node.text = text
	node.custom_minimum_size = Vector2(137, 40)
	node.add_theme_font_override("font", U.F_BODY)
	node.add_theme_font_size_override("font_size", 17)
	for state in ["normal", "pressed", "hover"]:
		node.add_theme_stylebox_override(state, U.sbox(GOLD if accent else Color("375768"), CREAM, 9, 1))
	node.add_theme_stylebox_override("disabled", U.sbox(Color("233744"), Color("66808a"), 9, 1))
	node.add_theme_color_override("font_disabled_color", Color("b8c7ca"))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(state, INK if accent else CREAM)
	return node
