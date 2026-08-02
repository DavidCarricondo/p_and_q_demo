class_name Events
extends RefCounted

## Closed event-name catalog (Section 8.2).
##
## Every event published on the EventBus carries a payload dictionary whose
## shape is documented next to its constant. Ad-hoc event names are forbidden:
## adding an event means adding it here and to Section 8.2.

const FLAG_CHANGED: String = "flag_changed"  ## name, old, new
const ENTITY_STATE_CHANGED: String = "entity_state_changed"  ## entity_id, old, new
const ENTITY_VAR_CHANGED: String = "entity_var_changed"  ## entity_id, key, old, new
const ENTITY_MOVED: String = "entity_moved"  ## entity_id, from_room, to_room
const ITEM_ADDED: String = "item_added"  ## item_id, source
const ITEM_REMOVED: String = "item_removed"  ## item_id, reason
const ITEMS_COMBINED: String = "items_combined"  ## item_a, item_b, result_item
const INTERACTION_PERFORMED: String = "interaction_performed"  ## verb, target_id, item_id
const INTERACTION_BLOCKED: String = "interaction_blocked"  ## verb, target_id, item_id, reason
const ROOM_ENTERED: String = "room_entered"  ## room_id, entry_id, first_time
const ROOM_EXITED: String = "room_exited"  ## room_id
const REGION_ENTERED: String = "region_entered"  ## region_id, actor_id
const REGION_EXITED: String = "region_exited"  ## region_id, actor_id
const DIALOGUE_STARTED: String = "dialogue_started"  ## dialogue_id
const DIALOGUE_ENDED: String = "dialogue_ended"  ## dialogue_id
const DIALOGUE_LINE_SHOWN: String = "dialogue_line_shown"  ## dialogue_id, node_id, speaker_id
const DIALOGUE_CHOICE_MADE: String = "dialogue_choice_made"  ## dialogue_id, node_id, option_id
const QUEST_STARTED: String = "quest_started"  ## quest_id
const QUEST_COMPLETED: String = "quest_completed"  ## quest_id
const QUEST_STAGE_CHANGED: String = "quest_stage_changed"  ## quest_id, old_stage, new_stage
const PUZZLE_STEP_CHANGED: String = "puzzle_step_changed"  ## puzzle_id, step_id, old, new
const PUZZLE_SOLVED: String = "puzzle_solved"  ## puzzle_id
const TIMER_ELAPSED: String = "timer_elapsed"  ## timer_id
const SEQUENCE_STARTED: String = "sequence_started"  ## sequence_id, skipped
const SEQUENCE_ENDED: String = "sequence_ended"  ## sequence_id, skipped
const GAME_LOADED: String = "game_loaded"  ## slot

const ALL: Array[String] = [
	FLAG_CHANGED,
	ENTITY_STATE_CHANGED,
	ENTITY_VAR_CHANGED,
	ENTITY_MOVED,
	ITEM_ADDED,
	ITEM_REMOVED,
	ITEMS_COMBINED,
	INTERACTION_PERFORMED,
	INTERACTION_BLOCKED,
	ROOM_ENTERED,
	ROOM_EXITED,
	REGION_ENTERED,
	REGION_EXITED,
	DIALOGUE_STARTED,
	DIALOGUE_ENDED,
	DIALOGUE_LINE_SHOWN,
	DIALOGUE_CHOICE_MADE,
	QUEST_STARTED,
	QUEST_COMPLETED,
	QUEST_STAGE_CHANGED,
	PUZZLE_STEP_CHANGED,
	PUZZLE_SOLVED,
	TIMER_ELAPSED,
	SEQUENCE_STARTED,
	SEQUENCE_ENDED,
	GAME_LOADED,
]
