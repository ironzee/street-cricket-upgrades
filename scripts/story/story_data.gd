extends RefCounted
## Keep raw authoring fixtures usable in the editor; release exports ship a compact bundle.

const PACK_PATH := "res://story/data_pack.bin.gz"
const MAX_DECODED_BYTES := 8 * 1024 * 1024
static var _pack: Dictionary = {}
static var _checked := false

static func read_json(path: String) -> Variant:
	if FileAccess.file_exists(path):
		return JSON.parse_string(FileAccess.get_file_as_string(path))
	return read_packed_json(path)

static func read_packed_json(path: String) -> Variant:
	if not _checked:
		_checked = true
		if not FileAccess.file_exists(PACK_PATH):
			push_error("Story data pack missing. Build it before exporting Web.")
			return null
		var compressed := FileAccess.get_file_as_bytes(PACK_PATH)
		var decoded := compressed.decompress_dynamic(MAX_DECODED_BYTES, FileAccess.COMPRESSION_GZIP)
		var parsed: Variant = JSON.parse_string(decoded.get_string_from_utf8())
		if not parsed is Dictionary or not parsed.has("res://story/manifest.json"):
			push_error("Story data pack could not be decoded.")
			return null
		_pack = parsed
	var item: Variant = _pack.get(path)
	# Authored reads produce fresh objects; keep the same semantics for callers.
	return item.duplicate(true) if item is Dictionary or item is Array else item
