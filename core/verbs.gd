class_name Verbs
extends RefCounted

## Canonical verb vocabulary (Section 11.1).
##
## Verb IDs are English and appear in data, code, saves and events. Their
## Spanish labels live in the localization table under `ui.verb.<id>`.

const LOOK: String = "look"
const TALK: String = "talk"
const USE: String = "use"
const PICK_UP: String = "pick_up"
const DROP: String = "drop"
const OPEN: String = "open"
const CLOSE: String = "close"
const PUSH: String = "push"
const PULL: String = "pull"

## The nine grid verbs, in verb-grid reading order (Section 18.1).
const ALL: Array[String] = [LOOK, PICK_UP, USE, TALK, OPEN, PUSH, DROP, CLOSE, PULL]

## Pseudo-verbs used by the resolver but never shown in the grid.
const USE_ITEM: String = "use_item"  ## verb + item + target (Section 11.2 form 2)
const COMBINE: String = "combine"  ## item + item (Section 11.2 form 3)
const WALK: String = "walk"  ## implicit ground click (Section 12.1)

## Default-response buckets that are not verbs (Section 24.4).
const DEFAULT_BLOCKED: String = "blocked"
const DEFAULT_UNREACHABLE: String = "unreachable"


## Returns true when `verb` is one of the nine authorable grid verbs.
static func is_grid_verb(verb: String) -> bool:
	return ALL.has(verb)


## Returns the localization key holding the Spanish label of `verb`.
static func label_key(verb: String) -> String:
	return "ui.verb.%s" % verb
