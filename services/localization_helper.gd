extends Node

## Thin wrapper over `TranslationServer` (Section 20.1): key -> Spanish text,
## with missing-key reporting and the key inventory the validators need.

const LOCALE_PATH: String = "res://data/locale/es.csv"
const LOCALE: String = "es"
const MISSING_PREFIX: String = "¡¡"
const MISSING_SUFFIX: String = "!!"

var _keys: Dictionary = {}
## Rows marked `# lint:intentional` in the CSV are exempt from text lints (20.4).
var _lint_exempt: Dictionary = {}
var _missing_reported: Dictionary = {}


func _ready() -> void:
	TranslationServer.set_locale(LOCALE)
	load_keys()


## Reads `es.csv` directly to build the key inventory used by validation and by
## variant lookup. The engine loads the same file into `TranslationServer`.
func load_keys(path: String = LOCALE_PATH) -> void:
	var parsed: Dictionary = read_keys(path)
	_keys = parsed["keys"]
	_lint_exempt = parsed["exempt"]


## Parses a translation CSV without touching this singleton's state — the form
## tests and tools use when they need a second table (fixture corpora, 30.3).
## Returns `{ keys: Dictionary, exempt: Dictionary }`.
func read_keys(path: String) -> Dictionary:
	var keys: Dictionary = {}
	var exempt: Dictionary = {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		Log.content_error(path, "localization table could not be opened")
		return {"keys": keys, "exempt": exempt}
	var header: bool = true
	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		if row.is_empty() or row[0].strip_edges().is_empty():
			continue
		if header:
			header = false
			continue
		var key: String = row[0].strip_edges()
		if key.begins_with("#"):
			continue
		keys[key] = row[1] if row.size() > 1 else ""
		if row.size() > 2 and row[2].strip_edges() == "# lint:intentional":
			exempt[key] = true
	file.close()
	return {"keys": keys, "exempt": exempt}


## Spanish text for `key`. In debug, missing keys are reported once and render
## as `¡¡key!!` so they are impossible to miss on screen.
func t(key: String) -> String:
	if key.is_empty():
		return ""
	if not _keys.has(key):
		if not _missing_reported.has(key):
			_missing_reported[key] = true
			Log.runtime_warning("localization", "missing key '%s'" % key)
		return MISSING_PREFIX + key + MISSING_SUFFIX
	return tr(key)


## Formats `key` with `{placeholder}` substitutions (sentence patterns, 20.3).
func t_format(key: String, values: Dictionary) -> String:
	return t(key).format(values)


func has_key(key: String) -> bool:
	return _keys.has(key)


func is_lint_exempt(key: String) -> bool:
	return _lint_exempt.has(key)


## Every key in the table — the validator's source of truth.
func all_keys() -> Dictionary:
	return _keys


## How many numbered variants (`key.1 … key.n`) exist for `key`.
func variant_count(key: String) -> int:
	var count: int = 0
	while _keys.has("%s.%d" % [key, count + 1]):
		count += 1
	return count
