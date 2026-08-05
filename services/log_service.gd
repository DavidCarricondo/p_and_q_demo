extends Node

## Ring-buffer debug log for events and effects (Section 8.1), plus the
## project's error-reporting conventions (Section 5.6).
##
## Content errors are fatal at startup in debug builds; runtime logic errors are
## logged loudly with full context and skipped so a comedy adventure degrades
## gracefully instead of crashing.

const RING_CAPACITY: int = 500

var _ring: Array[String] = []
var _content_errors: Array[String] = []


## Appends one line to the ring buffer, dropping the oldest entry when full.
func trace(category: String, message: String) -> void:
	_ring.append("[%s] %s" % [category, message])
	if _ring.size() > RING_CAPACITY:
		_ring.remove_at(0)


## Records a content-integrity violation (`file / id / field` context required
## by Section 5.6) and reports it through `push_error`.
func content_error(context: String, message: String) -> void:
	var line: String = "%s: %s" % [context, message]
	_content_errors.append(line)
	push_error("[content] " + line)
	trace("content_error", line)


## Records a recoverable runtime problem: logged with context, never fatal.
func runtime_warning(context: String, message: String) -> void:
	var line: String = "%s: %s" % [context, message]
	push_warning("[runtime] " + line)
	trace("runtime_warning", line)


## Every content error collected so far (empty means the corpus is clean).
func get_content_errors() -> Array[String]:
	return _content_errors.duplicate()


## The last `count` ring-buffer entries, oldest first.
func dump(count: int = RING_CAPACITY) -> Array[String]:
	var from: int = maxi(0, _ring.size() - count)
	return _ring.slice(from)


## Clears the ring buffer and the collected content errors (tests, hot reload).
func reset() -> void:
	_ring.clear()
	_content_errors.clear()
