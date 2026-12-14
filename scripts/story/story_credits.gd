extends RefCounted
## Match citations are optional UI navigation, never part of the chase.

const DATA_SOURCE := "https://cricsheet.org/licensing/"
const DATA_LICENSE := "https://opendatacommons.org/licenses/by/1-0/"
const MATCH_HOSTS := ["www.espncricinfo.com", "www.espn.com", "downloads.cricinfo.com", "archive.nzc.nz"]

static func match_url(value: Variant) -> String:
	if not value is String or not value.begins_with("https://"):
		return ""
	var slash: int = value.find("/", 8)
	if slash < 0 or slash == value.length() - 1 or not value.substr(8, slash - 8) in MATCH_HOSTS:
		return ""
	for code in value.to_ascii_buffer():
		if code <= 32 or code == 92 or code >= 127:
			return ""
	return value

static func make_link(caption: String, url: String, color: Color, font_size: int) -> LinkButton:
	var link := LinkButton.new()
	link.text = caption
	link.uri = url
	link.tooltip_text = url
	link.underline = LinkButton.UNDERLINE_MODE_ALWAYS
	link.add_theme_font_size_override("font_size", font_size)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		link.add_theme_color_override(key, color)
	return link

static func add_match_links(row: HBoxContainer, sources: Dictionary) -> void:
	var scorecard := match_url(sources.get("scorecard"))
	var deliveries := match_url(sources.get("ball_by_ball"))
	var links := [["Scorecard", scorecard], ["Ball by ball", deliveries], ["Cricsheet data", DATA_SOURCE], ["ODC-BY 1.0", DATA_LICENSE]]
	for entry in links:
		if entry[1].is_empty(): continue
		var link := make_link(entry[0], entry[1], Color("175857"), 14)
		link.custom_minimum_size.y = 32.0
		row.add_child(link)
