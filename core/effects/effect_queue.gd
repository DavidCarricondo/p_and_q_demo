class_name EffectQueue
extends RefCounted

## The FIFO of effect lists that makes execution order deterministic
## (Section 8.4).
##
## Each queued list is a *frame* with its own cursor and context. Effects
## enqueued by event subscribers are appended as new frames — never nested — so
## cascades run flat and loggable; `if` and `run_sequence` instead splice their
## ops into the running frame, keeping a sequence one atomic list.

## Array of { ops: Array, index: int, label: String, context: Dictionary }.
var frames: Array[Dictionary] = []


## Appends a list to the back of the queue.
func enqueue(ops: Array, label: String = "", context: Dictionary = {}) -> void:
	if ops.is_empty():
		return
	frames.append(
		{"ops": ops.duplicate(true), "index": 0, "label": label, "context": context.duplicate()}
	)


## Splices `ops` into the running frame, immediately after the current op.
func splice_into_current(ops: Array) -> void:
	if frames.is_empty() or ops.is_empty():
		return
	var frame: Dictionary = frames[0]
	var target: Array = frame["ops"]
	var at: int = frame["index"]
	for offset: int in ops.size():
		target.insert(at + offset, ops[offset])


## The next op to execute, advancing the cursor. Returns `{}` when the queue is
## exhausted; finished frames are dropped as they are encountered.
func next_op() -> Dictionary:
	while not frames.is_empty():
		var frame: Dictionary = frames[0]
		var ops: Array = frame["ops"]
		var index: int = frame["index"]
		if index >= ops.size():
			frames.pop_front()
			continue
		frame["index"] = index + 1
		var op: Variant = ops[index]
		if op is Dictionary:
			return op
		Log.runtime_warning("EffectQueue", "skipping non-object effect in '%s'" % frame["label"])
	return {}


## Context of the running frame (variant counters, origin metadata).
func current_context() -> Dictionary:
	return frames[0]["context"] if not frames.is_empty() else {}


func current_label() -> String:
	return String(frames[0]["label"]) if not frames.is_empty() else ""


func is_empty() -> bool:
	for frame: Dictionary in frames:
		if int(frame["index"]) < (frame["ops"] as Array).size():
			return false
	return true


func clear() -> void:
	frames.clear()
