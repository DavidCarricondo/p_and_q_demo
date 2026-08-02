class_name ReferenceCollector
extends RefCounted

## Gathers every cross-reference found while validating individual files, so the
## cross-reference pass (Section 9.4) can check them all at once against the
## fully loaded corpus.

## Reference kinds. `entity` accepts objects, actors, hotspots and items — the
## resolver treats "anything addressable in the world" uniformly.
const KIND_ROOM: String = "room"
const KIND_ENTITY: String = "entity"
const KIND_ACTOR: String = "actor"
const KIND_OBJECT: String = "object"
const KIND_ITEM: String = "item"
const KIND_DIALOGUE: String = "dialogue"
const KIND_QUEST: String = "quest"
const KIND_PUZZLE: String = "puzzle"
const KIND_TRIGGER: String = "trigger"
const KIND_SEQUENCE: String = "sequence"
const KIND_SOUND: String = "sound"
const KIND_MARKER: String = "marker"
const KIND_SPEAKER: String = "speaker"

## Array of { kind, id, ctx }.
var id_refs: Array[Dictionary] = []
## Array of { key, ctx, variants } — `variants` is "" for plain keys and the
## selection mode when the key is used in numbered `.1 … .n` form (20.2).
var key_refs: Array[Dictionary] = []
## Array of { name, ctx } — flags appearing in conditions.
var flag_reads: Array[Dictionary] = []
## Array of { name, ctx } — flags written by effects.
var flag_writes: Array[Dictionary] = []
## Array of { quest_id, stage, ctx } — quest stages named anywhere.
var quest_stage_refs: Array[Dictionary] = []
## Array of { puzzle_id, step_id, ctx }.
var puzzle_step_refs: Array[Dictionary] = []
## Array of { dialogue_id, node_id, ctx } — dialogue node visit counters.
var dialogue_node_refs: Array[Dictionary] = []


func add_id(kind: String, id: String, ctx: String) -> void:
	if id.is_empty():
		return
	id_refs.append({"kind": kind, "id": id, "ctx": ctx})


func add_key(key: String, ctx: String, variants: String = "") -> void:
	if key.is_empty():
		return
	key_refs.append({"key": key, "ctx": ctx, "variants": variants})


func add_flag_read(name: String, ctx: String) -> void:
	flag_reads.append({"name": name, "ctx": ctx})


func add_flag_write(name: String, ctx: String) -> void:
	flag_writes.append({"name": name, "ctx": ctx})


func add_quest_stage(quest_id: String, stage: String, ctx: String) -> void:
	quest_stage_refs.append({"quest_id": quest_id, "stage": stage, "ctx": ctx})


func add_puzzle_step(puzzle_id: String, step_id: String, ctx: String) -> void:
	puzzle_step_refs.append({"puzzle_id": puzzle_id, "step_id": step_id, "ctx": ctx})


func add_dialogue_node(dialogue_id: String, node_id: String, ctx: String) -> void:
	dialogue_node_refs.append({"dialogue_id": dialogue_id, "node_id": node_id, "ctx": ctx})
