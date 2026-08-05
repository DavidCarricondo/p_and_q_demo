extends Node

## Typed publish/subscribe hub for every game event (Section 8.1).
##
## Dispatch is synchronous and ordered: `publish` calls subscribers immediately,
## in subscription order. Subscribers must not mutate `GameState` — if they need
## consequences they enqueue effects, which is what keeps ordering deterministic.

## Event name -> Array[Callable].
var _subscribers: Dictionary = {}
var _dispatch_depth: int = 0


## Subscribes `handler` — `func(payload: Dictionary) -> void` — to `event_name`.
func subscribe(event_name: String, handler: Callable) -> void:
	if not Events.ALL.has(event_name):
		Log.runtime_warning("EventBus", "unknown event name '%s' (catalog 8.2)" % event_name)
		return
	if not _subscribers.has(event_name):
		_subscribers[event_name] = []
	(_subscribers[event_name] as Array).append(handler)


## Subscribes to `event_name` but only for payloads matching every key of
## `filter` (Section 8.1). Returns the wrapper Callable — pass it to
## `unsubscribe` when the subscriber leaves the tree.
func subscribe_filtered(event_name: String, filter: Dictionary, handler: Callable) -> Callable:
	var wrapper: Callable = func(payload: Dictionary) -> void:
		if not handler.is_valid():
			return
		for key: String in filter.keys():
			if payload.get(key) != filter[key]:
				return
		handler.call(payload)
	subscribe(event_name, wrapper)
	return wrapper


func unsubscribe(event_name: String, handler: Callable) -> void:
	if not _subscribers.has(event_name):
		return
	(_subscribers[event_name] as Array).erase(handler)


## Publishes `event_name`. Subscribers run immediately, in order.
func publish(event_name: String, payload: Dictionary = {}) -> void:
	_dispatch_depth += 1
	for handler: Callable in (_subscribers.get(event_name, []) as Array).duplicate():
		if handler.is_valid():
			handler.call(payload)
	_dispatch_depth -= 1


## True while a dispatch is in flight (used by assertions in tests).
func is_dispatching() -> bool:
	return _dispatch_depth > 0


## Drops every subscription — used between tests and on returning to the menu.
func clear() -> void:
	_subscribers.clear()
