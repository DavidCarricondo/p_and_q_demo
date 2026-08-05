class_name QuestEngine
extends RefCounted

## Advances quest stages and enforces the transition rules of Section 17.2:
## forward-only, declaration order (or any forward stage when `allow_skips`),
## with illegal transitions logged and skipped rather than crashing.

var queries: StateQueries = null
var corpus: Corpus = null
var context: EffectContext = null


func _init(state_queries: StateQueries, content: Corpus, effect_context: EffectContext) -> void:
	queries = state_queries
	corpus = content
	context = effect_context


## Starts `quest_id` at its first stage.
func start(quest_id: String) -> void:
	var quest: QuestDef = corpus.get_quest(quest_id)
	if quest == null:
		context.warn("start_quest: unknown quest '%s'" % quest_id)
		return
	if not queries.get_quest_stage(quest_id).is_empty():
		context.warn("start_quest: '%s' has already started" % quest_id)
		return
	set_stage(quest_id, quest.first_stage_id())


## Jumps `quest_id` to its terminal stage.
func complete(quest_id: String) -> void:
	var quest: QuestDef = corpus.get_quest(quest_id)
	if quest == null:
		context.warn("complete_quest: unknown quest '%s'" % quest_id)
		return
	for stage: QuestStageDef in quest.stages:
		if stage.terminal:
			set_stage(quest_id, stage.id)
			return
	context.warn("complete_quest: '%s' has no terminal stage" % quest_id)


## The single advancement path. Emits `quest_started` on the first stage,
## `quest_stage_changed` on every legal advance, and `quest_completed` when a
## terminal stage is entered.
func set_stage(quest_id: String, stage_id: String) -> void:
	var quest: QuestDef = corpus.get_quest(quest_id)
	if quest == null:
		context.warn("set_quest_stage: unknown quest '%s'" % quest_id)
		return
	var stage: QuestStageDef = quest.get_stage(stage_id)
	if stage == null:
		context.warn("set_quest_stage: '%s' has no stage '%s'" % [quest_id, stage_id])
		return

	var old_stage: String = queries.get_quest_stage(quest_id)
	var starting: bool = old_stage.is_empty()
	if not starting and not _is_legal(quest, old_stage, stage_id):
		context.warn(
			"set_quest_stage: illegal transition '%s': %s -> %s" % [quest_id, old_stage, stage_id]
		)
		return
	if old_stage == stage_id:
		return

	context.state.set_quest_stage(quest_id, stage_id)
	if starting:
		context.publish(Events.QUEST_STARTED, {"quest_id": quest_id})
	context.publish(
		Events.QUEST_STAGE_CHANGED,
		{"quest_id": quest_id, "old_stage": old_stage, "new_stage": stage_id}
	)
	if not stage.on_enter.is_empty():
		context.enqueue(stage.on_enter, "%s.%s.on_enter" % [quest_id, stage_id])
	if stage.terminal:
		context.publish(Events.QUEST_COMPLETED, {"quest_id": quest_id})


## Backward transitions are never legal; with `allow_skips` any forward stage is
## reachable, otherwise only the immediately next one (17.2.2).
func _is_legal(quest: QuestDef, from_stage: String, to_stage: String) -> bool:
	var from_index: int = quest.stage_index(from_stage)
	var to_index: int = quest.stage_index(to_stage)
	if from_index < 0 or to_index < 0:
		return false
	if to_index <= from_index:
		return false
	return quest.allow_skips or to_index == from_index + 1


## The stage summary the player character reports when looking at themself
## (17.3). Returns "" when the quest has not started.
func get_stage_summary_key(quest_id: String) -> String:
	var quest: QuestDef = corpus.get_quest(quest_id)
	if quest == null:
		return ""
	var stage: QuestStageDef = quest.get_stage(queries.get_quest_stage(quest_id))
	return stage.summary_key if stage != null else ""
