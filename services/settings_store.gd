class_name SettingsStore
extends RefCounted

## Player settings: volumes, fullscreen, language (Section 19.4).
##
## Settings are not saves — they live in their own file, are read at boot and
## written on change, and are independent of slots.

const PATH: String = "user://settings.json"

static var _values: Dictionary = _defaults()


static func _defaults() -> Dictionary:
	return {"volume_music": 0.8, "volume_ambient": 0.8, "volume_sfx": 0.9, "fullscreen": false}


static func load_settings() -> void:
	if FileAccess.file_exists(PATH):
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(PATH)) == OK and json.data is Dictionary:
			for key: String in (json.data as Dictionary).keys():
				_values[key] = (json.data as Dictionary)[key]
	apply()


static func save_settings() -> void:
	var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(_values, "  "))
	file.close()


## Pushes the stored values into the engine (audio buses, window mode).
static func apply() -> void:
	AudioService.set_bus_volume(Statuses.BUS_MUSIC, get_value("volume_music"))
	AudioService.set_bus_volume(Statuses.BUS_AMBIENT, get_value("volume_ambient"))
	AudioService.set_bus_volume(Statuses.BUS_SFX, get_value("volume_sfx"))
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(
		(
			DisplayServer.WINDOW_MODE_FULLSCREEN
			if bool(get_value("fullscreen"))
			else DisplayServer.WINDOW_MODE_WINDOWED
		)
	)


static func get_value(key: String) -> Variant:
	return _values.get(key, _defaults().get(key))


static func set_value(key: String, value: Variant) -> void:
	_values[key] = value
	apply()
	save_settings()
