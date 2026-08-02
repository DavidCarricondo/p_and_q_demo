class_name TimerTicker
extends RefCounted

## The timer half of Section 8.6, kept in L1 so it is deterministic and
## headless-testable: time is injected, never read from the wall clock (7.1.5).
##
## Timers live in `GameState.timers`, so they survive save/load by construction.
## Deciding *when* the clock runs (not while paused, not mid-dialogue) is the
## service's business; counting down is this.


## Decrements every timer by `delta` and removes the ones that reached zero.
## Returns the elapsed timer IDs in a stable order, for the caller to publish.
static func tick(state: GameState, delta: float) -> Array[String]:
	var elapsed: Array[String] = []
	var timer_ids: Array = state.timers.keys()
	timer_ids.sort()
	for timer_id: String in timer_ids:
		var entry: Dictionary = state.timers[timer_id]
		var remaining: float = float(entry.get("remaining_sec", 0.0)) - delta
		entry["remaining_sec"] = remaining
		if remaining <= 0.0:
			elapsed.append(timer_id)
	for timer_id: String in elapsed:
		state.cancel_timer(timer_id)
	return elapsed
