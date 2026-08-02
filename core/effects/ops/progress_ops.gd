class_name ProgressOps
extends RefCounted

## Quest, puzzle, trigger and timer ops (Section 8.3).
##
## Quest and puzzle ops delegate their *rules* (transition legality, step
## activation) to the engines; this module only marshals parameters, so the
## rules live in exactly one place.


static func set_quest_stage(
	ctx: EffectContext, quest_engine: QuestEngine, effect: Dictionary
) -> void:
	if quest_engine == null:
		ctx.warn("set_quest_stage: no quest engine wired")
		return
	quest_engine.set_stage(String(effect["quest_id"]), String(effect["stage"]))


static func start_quest(
	ctx: EffectContext, quest_engine: QuestEngine, effect: Dictionary
) -> void:
	if quest_engine == null:
		ctx.warn("start_quest: no quest engine wired")
		return
	quest_engine.start(String(effect["quest_id"]))


static func complete_quest(
	ctx: EffectContext, quest_engine: QuestEngine, effect: Dictionary
) -> void:
	if quest_engine == null:
		ctx.warn("complete_quest: no quest engine wired")
		return
	quest_engine.complete(String(effect["quest_id"]))


static func set_puzzle_step(
	ctx: EffectContext, puzzle_engine: PuzzleEngine, effect: Dictionary
) -> void:
	if puzzle_engine == null:
		ctx.warn("set_puzzle_step: no puzzle engine wired")
		return
	puzzle_engine.set_step_status(
		String(effect["puzzle_id"]), String(effect["step_id"]), String(effect["status"])
	)


static func start_puzzle(
	ctx: EffectContext, puzzle_engine: PuzzleEngine, effect: Dictionary
) -> void:
	if puzzle_engine == null:
		ctx.warn("start_puzzle: no puzzle engine wired")
		return
	puzzle_engine.start(String(effect["puzzle_id"]))


static func set_trigger_enabled(
	ctx: EffectContext, effect: Dictionary, enabled: bool
) -> void:
	var trigger_id: String = String(effect["trigger_id"])
	if not ctx.corpus.triggers.has(trigger_id):
		ctx.warn("trigger '%s' does not exist" % trigger_id)
		return
	ctx.state.set_trigger_disabled(trigger_id, not enabled)


static func start_timer(ctx: EffectContext, effect: Dictionary) -> void:
	ctx.state.set_timer(String(effect["timer_id"]), float(effect["seconds"]))


static func cancel_timer(ctx: EffectContext, effect: Dictionary) -> void:
	ctx.state.cancel_timer(String(effect["timer_id"]))
