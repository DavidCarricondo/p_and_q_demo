class_name EffectValidator
extends RefCounted

## Validates effect lists against the closed op catalog (Section 8.3) and
## records the references each op makes.
##
## The catalog below is the single machine-readable mirror of the Section 8.3
## tables: `req` lists required parameters, `opt` optional ones, and `refs` maps
## a parameter to the kind of ID it must resolve to.
const CATALOG: Dictionary = {
	Ops.SET_FLAG: {"req": ["name", "value"], "opt": []},
	Ops.INC_FLAG: {"req": ["name"], "opt": ["by"]},
	Ops.SET_ENTITY_STATE: {"req": ["entity_id", "state"], "opt": []},
	Ops.SET_ENTITY_VAR: {"req": ["entity_id", "key", "value"], "opt": []},
	Ops.INC_ENTITY_VAR: {"req": ["entity_id", "key"], "opt": ["by"]},
	Ops.MOVE_ENTITY: {"req": ["entity_id", "room_id"], "opt": ["position", "facing"]},
	Ops.ADD_ITEM: {"req": ["item_id"], "opt": []},
	Ops.REMOVE_ITEM: {"req": ["item_id"], "opt": []},
	Ops.SET_QUEST_STAGE: {"req": ["quest_id", "stage"], "opt": []},
	Ops.START_QUEST: {"req": ["quest_id"], "opt": []},
	Ops.COMPLETE_QUEST: {"req": ["quest_id"], "opt": []},
	Ops.SET_PUZZLE_STEP: {"req": ["puzzle_id", "step_id", "status"], "opt": []},
	Ops.START_PUZZLE: {"req": ["puzzle_id"], "opt": []},
	Ops.ENABLE_TRIGGER: {"req": ["trigger_id"], "opt": []},
	Ops.DISABLE_TRIGGER: {"req": ["trigger_id"], "opt": []},
	Ops.START_TIMER: {"req": ["timer_id", "seconds"], "opt": []},
	Ops.CANCEL_TIMER: {"req": ["timer_id"], "opt": []},
	Ops.SAY_LINE: {"req": ["speaker_id", "text_key"], "opt": ["variants", "duration_sec"]},
	Ops.PLAY_ANIM: {"req": ["entity_id", "anim"], "opt": ["wait"]},
	Ops.PLAY_SFX: {"req": ["sfx_id"], "opt": []},
	Ops.PLAY_MUSIC: {"req": ["music_id"], "opt": ["fade_sec"]},
	Ops.STOP_MUSIC: {"req": [], "opt": ["fade_sec"]},
	Ops.SET_AMBIENT: {"req": [], "opt": ["amb_id", "fade_sec"]},
	Ops.MOVE_ACTOR: {"req": ["actor_id"], "opt": ["marker_id", "position", "wait"]},
	Ops.FACE_ACTOR: {"req": ["actor_id"], "opt": ["direction", "target_id"]},
	Ops.WAIT: {"req": ["seconds"], "opt": []},
	Ops.CHANGE_ROOM: {"req": ["room_id", "entry_id"], "opt": []},
	Ops.START_DIALOGUE: {"req": ["dialogue_id"], "opt": []},
	Ops.RUN_SEQUENCE: {"req": ["sequence_id"], "opt": []},
	Ops.SHOW_TEXT: {"req": ["text_key"], "opt": ["variants"]},
	Ops.IF: {"req": ["condition", "then"], "opt": ["else"]},
	Ops.RANDOM_ONE_OF: {"req": ["lists"], "opt": []},
}


## Validates a whole effect list.
static func validate_list(
	report: ValidationReport, refs: ReferenceCollector, ctx: String, value: Variant
) -> void:
	if value == null:
		return
	if not (value is Array):
		report.error(ctx, "effects must be an array of ops")
		return
	var index: int = 0
	for effect: Variant in value as Array:
		validate(report, refs, "%s[%d]" % [ctx, index], effect)
		index += 1


## Validates one op.
static func validate(
	report: ValidationReport, refs: ReferenceCollector, ctx: String, value: Variant
) -> void:
	if not (value is Dictionary):
		report.error(ctx, "effect must be an object")
		return
	var effect: Dictionary = value
	var op: String = String(effect.get("op", ""))
	if op.is_empty():
		report.error(ctx, "effect is missing its 'op' field")
		return
	if not CATALOG.has(op):
		report.error(ctx, "unknown op '%s' (catalog: Section 8.3)" % op)
		return

	var spec: Dictionary = CATALOG[op]
	var op_ctx: String = "%s op '%s'" % [ctx, op]
	var allowed: Array[String] = ["op"]
	allowed.append_array(spec["req"] as Array[String])
	allowed.append_array(spec["opt"] as Array[String])
	Schema.check_fields(report, op_ctx, effect, allowed)
	for required: String in spec["req"] as Array[String]:
		if not effect.has(required):
			report.error(op_ctx, "missing required parameter '%s'" % required)

	_collect_refs(report, refs, op_ctx, op, effect)


static func _collect_refs(
	report: ValidationReport,
	refs: ReferenceCollector,
	ctx: String,
	op: String,
	effect: Dictionary
) -> void:
	match op:
		Ops.SET_FLAG, Ops.INC_FLAG:
			refs.add_flag_write(String(effect.get("name", "")), ctx)
		Ops.SET_ENTITY_STATE:
			refs.add_id(ReferenceCollector.KIND_ENTITY, String(effect.get("entity_id", "")), ctx)
		Ops.SET_ENTITY_VAR, Ops.INC_ENTITY_VAR:
			refs.add_id(ReferenceCollector.KIND_ENTITY, String(effect.get("entity_id", "")), ctx)
		Ops.MOVE_ENTITY:
			refs.add_id(ReferenceCollector.KIND_ENTITY, String(effect.get("entity_id", "")), ctx)
			if effect.get("room_id") != null:
				refs.add_id(ReferenceCollector.KIND_ROOM, String(effect["room_id"]), ctx)
		Ops.ADD_ITEM, Ops.REMOVE_ITEM:
			refs.add_id(ReferenceCollector.KIND_ITEM, String(effect.get("item_id", "")), ctx)
		Ops.SET_QUEST_STAGE:
			var quest_id: String = String(effect.get("quest_id", ""))
			refs.add_id(ReferenceCollector.KIND_QUEST, quest_id, ctx)
			refs.add_quest_stage(quest_id, String(effect.get("stage", "")), ctx)
		Ops.START_QUEST, Ops.COMPLETE_QUEST:
			refs.add_id(ReferenceCollector.KIND_QUEST, String(effect.get("quest_id", "")), ctx)
		Ops.SET_PUZZLE_STEP:
			var puzzle_id: String = String(effect.get("puzzle_id", ""))
			refs.add_id(ReferenceCollector.KIND_PUZZLE, puzzle_id, ctx)
			refs.add_puzzle_step(puzzle_id, String(effect.get("step_id", "")), ctx)
			Schema.check_enum(
				report, ctx, String(effect.get("status", "")), Statuses.STEP_ALL, "status"
			)
		Ops.START_PUZZLE:
			refs.add_id(ReferenceCollector.KIND_PUZZLE, String(effect.get("puzzle_id", "")), ctx)
		Ops.ENABLE_TRIGGER, Ops.DISABLE_TRIGGER:
			refs.add_id(ReferenceCollector.KIND_TRIGGER, String(effect.get("trigger_id", "")), ctx)
		Ops.START_TIMER, Ops.CANCEL_TIMER:
			var timer_id: String = String(effect.get("timer_id", ""))
			Schema.check_id(report, ctx, timer_id, Statuses.PREFIX_TIMER, "timer_id")
		Ops.SAY_LINE:
			refs.add_id(ReferenceCollector.KIND_SPEAKER, String(effect.get("speaker_id", "")), ctx)
			refs.add_key(
				String(effect.get("text_key", "")), ctx, String(effect.get("variants", ""))
			)
			_check_variants(report, ctx, effect)
		Ops.PLAY_ANIM:
			refs.add_id(ReferenceCollector.KIND_ENTITY, String(effect.get("entity_id", "")), ctx)
		Ops.PLAY_SFX:
			refs.add_id(ReferenceCollector.KIND_SOUND, String(effect.get("sfx_id", "")), ctx)
		Ops.PLAY_MUSIC:
			refs.add_id(ReferenceCollector.KIND_SOUND, String(effect.get("music_id", "")), ctx)
		Ops.SET_AMBIENT:
			if effect.get("amb_id") != null:
				refs.add_id(ReferenceCollector.KIND_SOUND, String(effect["amb_id"]), ctx)
		Ops.MOVE_ACTOR:
			refs.add_id(ReferenceCollector.KIND_ACTOR, String(effect.get("actor_id", "")), ctx)
			if effect.has("marker_id"):
				refs.add_id(ReferenceCollector.KIND_MARKER, String(effect["marker_id"]), ctx)
			elif not effect.has("position"):
				report.error(ctx, "move_actor needs either 'marker_id' or 'position'")
		Ops.FACE_ACTOR:
			refs.add_id(ReferenceCollector.KIND_ACTOR, String(effect.get("actor_id", "")), ctx)
			if effect.has("target_id"):
				refs.add_id(ReferenceCollector.KIND_ENTITY, String(effect["target_id"]), ctx)
			elif effect.has("direction"):
				Schema.check_enum(
					report, ctx, String(effect["direction"]), Statuses.FACING_ALL, "direction"
				)
			else:
				report.error(ctx, "face_actor needs either 'direction' or 'target_id'")
		Ops.CHANGE_ROOM:
			refs.add_id(ReferenceCollector.KIND_ROOM, String(effect.get("room_id", "")), ctx)
		Ops.START_DIALOGUE:
			refs.add_id(
				ReferenceCollector.KIND_DIALOGUE, String(effect.get("dialogue_id", "")), ctx
			)
		Ops.RUN_SEQUENCE:
			refs.add_id(
				ReferenceCollector.KIND_SEQUENCE, String(effect.get("sequence_id", "")), ctx
			)
		Ops.SHOW_TEXT:
			refs.add_key(
				String(effect.get("text_key", "")), ctx, String(effect.get("variants", ""))
			)
			_check_variants(report, ctx, effect)
		Ops.IF:
			ConditionValidator.validate(report, refs, ctx + " condition", effect.get("condition"))
			validate_list(report, refs, ctx + " then", effect.get("then"))
			if effect.has("else"):
				validate_list(report, refs, ctx + " else", effect.get("else"))
		Ops.RANDOM_ONE_OF:
			var lists: Variant = effect.get("lists")
			if not (lists is Array) or (lists as Array).is_empty():
				report.error(ctx, "random_one_of needs a non-empty 'lists' array")
				return
			var index: int = 0
			for sub_list: Variant in lists as Array:
				validate_list(report, refs, "%s lists[%d]" % [ctx, index], sub_list)
				index += 1


static func _check_variants(report: ValidationReport, ctx: String, effect: Dictionary) -> void:
	if not effect.has("variants"):
		return
	Schema.check_enum(
		report, ctx, String(effect["variants"]), Statuses.VARIANTS_ALL, "variants"
	)
