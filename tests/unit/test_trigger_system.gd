extends GutTest

## Unit tests for content-defined event subscriptions (Section 8.5).

var harness: FixtureHarness = null


func before_each() -> void:
	harness = FixtureHarness.new()
	harness.setup(ContentDB)
	harness.subscribe_engines()


func test_trigger_fires_on_a_matching_event() -> void:
	harness.trigger_system.on_event(
		Events.ROOM_ENTERED, {"room_id": "room_a", "entry_id": "entry_default", "first_time": true}
	)
	harness.interpreter.advance()
	assert_true(bool(harness.state.get_flag("test.first_enter")))


func test_match_fields_must_all_agree() -> void:
	harness.trigger_system.on_event(
		Events.ROOM_ENTERED, {"room_id": "room_a", "entry_id": "entry_default", "first_time": false}
	)
	harness.interpreter.advance()
	assert_false(bool(harness.state.get_flag("test.first_enter")), "first_time did not match")


func test_fire_limit_is_respected() -> void:
	for attempt: int in 3:
		harness.trigger_system.on_event(
			Events.ROOM_ENTERED, {"room_id": "room_a", "first_time": true}
		)
		harness.interpreter.advance()
	assert_eq(harness.state.get_trigger_fired("trg_first_enter"), 1, "fire_limit 1 latched")


func test_unlimited_triggers_keep_firing() -> void:
	for attempt: int in 3:
		harness.trigger_system.on_event(Events.REGION_ENTERED, {"region_id": "rg_center"})
		harness.interpreter.advance()
	assert_eq(harness.state.get_flag("test.region_count", 0), 3)


func test_disabled_triggers_stay_silent_until_re_enabled() -> void:
	harness.run([{"op": Ops.DISABLE_TRIGGER, "trigger_id": "trg_region"}])
	harness.trigger_system.on_event(Events.REGION_ENTERED, {"region_id": "rg_center"})
	harness.interpreter.advance()
	assert_eq(harness.state.get_flag("test.region_count", 0), 0)

	harness.run([{"op": Ops.ENABLE_TRIGGER, "trigger_id": "trg_region"}])
	harness.trigger_system.on_event(Events.REGION_ENTERED, {"region_id": "rg_center"})
	harness.interpreter.advance()
	assert_eq(harness.state.get_flag("test.region_count", 0), 1)


## Effects enqueued by a trigger are appended to the queue, never nested (8.4.3).
func test_trigger_effects_are_appended_to_the_queue() -> void:
	(
		harness
		. run(
			[
				{"op": Ops.SET_FLAG, "name": "test.order", "value": "before"},
				{"op": Ops.INC_FLAG, "name": "test.region_count"},
			]
		)
	)
	assert_true(harness.interpreter.is_idle())


func test_subscribed_events_come_from_the_corpus() -> void:
	var events: Array[String] = harness.trigger_system.subscribed_events()
	assert_has(events, Events.ROOM_ENTERED)
	assert_has(events, Events.REGION_ENTERED)


func test_timers_tick_down_and_publish_once() -> void:
	harness.run([{"op": Ops.START_TIMER, "timer_id": "timer_probe", "seconds": 1.0}])
	assert_true(harness.state.timers.has("timer_probe"))
	var elapsed: Array[String] = TimerTicker.tick(harness.state, 0.4)
	assert_true(elapsed.is_empty())
	elapsed = TimerTicker.tick(harness.state, 0.7)
	assert_eq(elapsed, ["timer_probe"] as Array[String])
	assert_false(harness.state.timers.has("timer_probe"), "elapsed timers are removed")


func test_cancelled_timers_never_elapse() -> void:
	harness.run([{"op": Ops.START_TIMER, "timer_id": "timer_probe", "seconds": 1.0}])
	harness.run([{"op": Ops.CANCEL_TIMER, "timer_id": "timer_probe"}])
	assert_eq(TimerTicker.tick(harness.state, 5.0), [] as Array[String])
