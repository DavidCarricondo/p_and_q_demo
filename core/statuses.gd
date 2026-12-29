class_name Statuses
extends RefCounted

## Closed vocabularies for the small enums that appear inside content data:
## puzzle-step statuses (16.2), dialogue node types (14.1), text-variant modes
## (11.3), facings (12.2) and item-flow reasons (8.2).

# --- Puzzle step statuses (Section 16.2) ---
const STEP_INACTIVE: String = "inactive"
const STEP_ACTIVE: String = "active"
const STEP_DONE: String = "done"
const STEP_ALL: Array[String] = [STEP_INACTIVE, STEP_ACTIVE, STEP_DONE]

# --- Dialogue node types (Section 14.1) ---
const NODE_LINE: String = "line"
const NODE_CHOICE: String = "choice"
const NODE_BRANCH: String = "branch"
const NODE_ALL: Array[String] = [NODE_LINE, NODE_CHOICE, NODE_BRANCH]
const NODE_END: String = "@end"

# --- Text variant selection modes (Sections 11.3, 14.2) ---
const VARIANTS_SEQUENCE: String = "sequence"
const VARIANTS_CYCLE: String = "cycle"
const VARIANTS_RANDOM: String = "random"
const VARIANTS_ALL: Array[String] = [VARIANTS_SEQUENCE, VARIANTS_CYCLE, VARIANTS_RANDOM]

# --- Facings (Section 12.2) ---
const FACING_LEFT: String = "left"
const FACING_RIGHT: String = "right"
const FACING_UP: String = "up"
const FACING_DOWN: String = "down"
const FACING_ALL: Array[String] = [FACING_LEFT, FACING_RIGHT, FACING_UP, FACING_DOWN]

# --- Animation slots (Section 12.2) ---
const ANIM_IDLE: String = "idle"
const ANIM_WALK: String = "walk"
const ANIM_TALK: String = "talk"
const ANIM_INTERACT: String = "interact"
## Slots every actor must declare for each of its facings (9.4).
const ANIM_REQUIRED: Array[String] = [ANIM_IDLE, ANIM_WALK]
## `pc_anim` value suppressing the implicit interact reach of 11.5.
const PC_ANIM_NONE: String = "none"

# --- item_added.source / item_removed.reason (Section 8.2) ---
const SOURCE_WORLD: String = "world"
const SOURCE_COMBINE: String = "combine"
const SOURCE_SCRIPT: String = "script"
const REASON_USED: String = "used"
const REASON_COMBINED: String = "combined"
const REASON_DROPPED: String = "dropped"
const REASON_SCRIPT: String = "script"

# --- Audio buses (Section 4.9) ---
const BUS_MUSIC: String = "Music"
const BUS_AMBIENT: String = "Ambient"
const BUS_SFX: String = "SFX"
const BUS_VOICE: String = "Voice"
const BUS_ALL: Array[String] = [BUS_MUSIC, BUS_AMBIENT, BUS_SFX, BUS_VOICE]

# --- Cursor forms (Section 18.2) ---
const CURSOR_DEFAULT: String = "default"
const CURSOR_EXIT_LEFT: String = "exit_left"
const CURSOR_EXIT_RIGHT: String = "exit_right"
const CURSOR_EXIT_UP: String = "exit_up"
const CURSOR_EXIT_DOWN: String = "exit_down"
const CURSOR_EXIT_DOOR: String = "exit_door"
const CURSOR_ITEM: String = "item"
const CURSOR_WAIT: String = "wait"
const CURSOR_DIALOGUE: String = "dialogue"
const CURSOR_ALL: Array[String] = [
	CURSOR_DEFAULT,
	CURSOR_EXIT_LEFT,
	CURSOR_EXIT_RIGHT,
	CURSOR_EXIT_UP,
	CURSOR_EXIT_DOWN,
	CURSOR_EXIT_DOOR,
	CURSOR_ITEM,
	CURSOR_WAIT,
	CURSOR_DIALOGUE,
]

# --- Entity ID kind prefixes (Section 6.1) ---
const PREFIX_ROOM: String = "room_"
const PREFIX_OBJECT: String = "obj_"
const PREFIX_PC: String = "pc_"
const PREFIX_NPC: String = "npc_"
const PREFIX_ITEM: String = "item_"
const PREFIX_DIALOGUE: String = "dlg_"
const PREFIX_QUEST: String = "quest_"
const PREFIX_PUZZLE: String = "puzzle_"
const PREFIX_TRIGGER: String = "trg_"
const PREFIX_SEQUENCE: String = "seq_"
const PREFIX_HOTSPOT: String = "hs_"
const PREFIX_REGION: String = "rg_"
const PREFIX_MARKER: String = "mk_"
const PREFIX_ENTRY: String = "entry_"
const PREFIX_EXIT: String = "exit_"
const PREFIX_TIMER: String = "timer_"
const PREFIX_SFX: String = "sfx_"
const PREFIX_MUSIC: String = "music_"
const PREFIX_AMBIENT: String = "amb_"
