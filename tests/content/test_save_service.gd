extends GutTest

## Service integration tests for persistence (Sections 19.1–19.4): real files in
## `user://`, real JSON, real slot metadata.

const PROBE_SLOT: String = "7"


func before_all() -> void:
	ContentDB.load_corpus()


func before_each() -> void:
	GameStateService.new_game()
	SaveService.delete_slot(PROBE_SLOT)


func after_all() -> void:
	SaveService.delete_slot(PROBE_SLOT)


func _slot_entry() -> Dictionary:
	for slot: Dictionary in SaveService.list_slots():
		if String(slot.get("slot", "")) == PROBE_SLOT:
			return slot
	return {}


func test_save_writes_a_slot_that_reports_its_metadata() -> void:
	GameStateService.state.add_playtime(75.0)
	assert_true(SaveService.save(PROBE_SLOT), "the save was written")

	var entry: Dictionary = _slot_entry()
	assert_true(bool(entry.get("exists", false)), "the slot shows up in the panel listing")
	var meta: Dictionary = entry.get("meta", {})
	assert_eq(
		meta.get("room_display_name"),
		"Calle del Bar",
		"the panel gets already-localized Spanish (19.1)"
	)
	assert_almost_eq(float(meta.get("playtime_sec", 0.0)), 75.0, 1.0)
	assert_eq(int(meta.get("schema_version", 0)), GameState.SCHEMA_VERSION)
	assert_eq(String(meta.get("game_version", "")), SaveService.GAME_VERSION)


## Success criterion 1.7.3, through the real file path this time.
func test_round_trip_through_disk_is_lossless() -> void:
	(
		GameStateService
		. enqueue_effects(
			[
				{"op": Ops.SET_FLAG, "name": "street.knows_password", "value": true},
				{"op": Ops.ADD_ITEM, "item_id": "item_flyer"},
				{"op": Ops.SET_ENTITY_STATE, "entity_id": "obj_bench", "state": "gum_taken"},
			],
			"test.setup"
		)
	)
	assert_true(SaveService.save(PROBE_SLOT))
	# The saved payload is the reference: playtime keeps ticking in the live
	# state, so comparing against it would race the clock, not the round-trip.
	var saved: Dictionary = SaveService.read_slot(PROBE_SLOT)["state"]

	GameStateService.new_game()
	assert_false(GameStateService.queries.has_item("item_flyer"), "a fresh game, as expected")

	assert_true(SaveService.load_slot(PROBE_SLOT))
	assert_eq_deep(GameStateService.state.to_dict(), saved)
	assert_true(GameStateService.queries.has_item("item_flyer"))
	assert_eq(GameStateService.queries.get_entity_state("obj_bench"), "gum_taken")


func test_loading_publishes_game_loaded_for_presentation_to_resync() -> void:
	SaveService.save(PROBE_SLOT)
	var seen: Array[Dictionary] = []
	var handler: Callable = func(payload: Dictionary) -> void: seen.append(payload)
	EventBus.subscribe(Events.GAME_LOADED, handler)
	SaveService.load_slot(PROBE_SLOT)
	EventBus.unsubscribe(Events.GAME_LOADED, handler)

	assert_eq(seen.size(), 1)
	assert_eq(String(seen[0]["slot"]), PROBE_SLOT)


func test_missing_slots_report_empty_rather_than_failing() -> void:
	assert_false(SaveService.load_slot(PROBE_SLOT), "nothing to load")
	var entry: Dictionary = _slot_entry()
	assert_false(bool(entry.get("exists", true)))
	assert_false(bool(entry.get("corrupt", true)))


## A corrupt slot is shown as «Dañada» and never auto-deleted (19.3).
func test_corrupt_slots_are_reported_not_destroyed() -> void:
	SaveService.save(PROBE_SLOT)
	var path: String = SaveService.state_path(PROBE_SLOT)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{ this is not json")
	file.close()

	assert_true(bool(_slot_entry().get("corrupt", false)), "the panel can label it «Dañada»")
	assert_false(SaveService.load_slot(PROBE_SLOT), "loading it refuses cleanly")
	assert_true(FileAccess.file_exists(path), "the player's file outlives our bugs")


## Manual saving is only offered from a settled state (19.2).
func test_saving_is_blocked_while_a_dialogue_is_open() -> void:
	assert_true(GameStateService.can_save())
	GameStateService.dialogue_active = true
	assert_false(GameStateService.can_save())
	GameStateService.dialogue_active = false


func test_autosave_is_debounced() -> void:
	SaveService.delete_slot(SaveService.AUTO_SLOT)
	SaveService.autosave_debounce_sec = 0.0
	SaveService.autosave()
	SaveService.autosave_debounce_sec = SaveService.AUTOSAVE_DEBOUNCE_SEC
	var first: Dictionary = SaveService.read_slot(SaveService.AUTO_SLOT)
	assert_false(first.is_empty(), "the first autosave wrote")

	SaveService.delete_slot(SaveService.AUTO_SLOT)
	SaveService.autosave()
	assert_true(
		SaveService.read_slot(SaveService.AUTO_SLOT).is_empty(),
		"the second one inside the debounce window did not"
	)


func test_settings_persist_outside_saves() -> void:
	SettingsStore.set_value("volume_music", 0.42)
	SettingsStore.load_settings()
	assert_almost_eq(float(SettingsStore.get_value("volume_music")), 0.42, 0.001)
	SettingsStore.set_value("volume_music", 0.8)


func test_migration_leaves_current_saves_untouched() -> void:
	var current: Dictionary = GameStateService.state.to_dict()
	assert_eq_deep(SaveService.migrate(current.duplicate(true)), current)
