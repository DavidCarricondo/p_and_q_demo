class_name Ops
extends RefCounted

## Closed effect-op catalog (Section 8.3).
##
## Effects are the only write path into GameState. Ops are either instant or
## blocking; blocking ops suspend their effect list until a completion signal
## arrives from the presentation layer (Section 8.4).

# --- State ops (instant) ---
const SET_FLAG: String = "set_flag"
const INC_FLAG: String = "inc_flag"
const SET_ENTITY_STATE: String = "set_entity_state"
const SET_ENTITY_VAR: String = "set_entity_var"
const INC_ENTITY_VAR: String = "inc_entity_var"
const MOVE_ENTITY: String = "move_entity"
const ADD_ITEM: String = "add_item"
const REMOVE_ITEM: String = "remove_item"
const SET_QUEST_STAGE: String = "set_quest_stage"
const START_QUEST: String = "start_quest"
const COMPLETE_QUEST: String = "complete_quest"
const SET_PUZZLE_STEP: String = "set_puzzle_step"
const START_PUZZLE: String = "start_puzzle"
const ENABLE_TRIGGER: String = "enable_trigger"
const DISABLE_TRIGGER: String = "disable_trigger"
const START_TIMER: String = "start_timer"
const CANCEL_TIMER: String = "cancel_timer"

# --- Presentation & flow ops ---
const SAY_LINE: String = "say_line"
const PLAY_ANIM: String = "play_anim"
const PLAY_SFX: String = "play_sfx"
const PLAY_MUSIC: String = "play_music"
const STOP_MUSIC: String = "stop_music"
const SET_AMBIENT: String = "set_ambient"
const MOVE_ACTOR: String = "move_actor"
const FACE_ACTOR: String = "face_actor"
const WAIT: String = "wait"
const CHANGE_ROOM: String = "change_room"
const START_DIALOGUE: String = "start_dialogue"
const RUN_SEQUENCE: String = "run_sequence"
const SHOW_TEXT: String = "show_text"

# --- Control ops ---
const IF: String = "if"
const RANDOM_ONE_OF: String = "random_one_of"

const ALL: Array[String] = [
	SET_FLAG,
	INC_FLAG,
	SET_ENTITY_STATE,
	SET_ENTITY_VAR,
	INC_ENTITY_VAR,
	MOVE_ENTITY,
	ADD_ITEM,
	REMOVE_ITEM,
	SET_QUEST_STAGE,
	START_QUEST,
	COMPLETE_QUEST,
	SET_PUZZLE_STEP,
	START_PUZZLE,
	ENABLE_TRIGGER,
	DISABLE_TRIGGER,
	START_TIMER,
	CANCEL_TIMER,
	SAY_LINE,
	PLAY_ANIM,
	PLAY_SFX,
	PLAY_MUSIC,
	STOP_MUSIC,
	SET_AMBIENT,
	MOVE_ACTOR,
	FACE_ACTOR,
	WAIT,
	CHANGE_ROOM,
	START_DIALOGUE,
	RUN_SEQUENCE,
	SHOW_TEXT,
	IF,
	RANDOM_ONE_OF,
]

## Ops that suspend the running effect list until presentation reports back
## (Section 8.3). `play_anim` and `move_actor` block only when their `wait`
## parameter resolves to true, so they are not listed here unconditionally.
const ALWAYS_BLOCKING: Array[String] = [
	SAY_LINE,
	WAIT,
	CHANGE_ROOM,
	START_DIALOGUE,
]
