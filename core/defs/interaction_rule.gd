class_name InteractionRule
extends RefCounted

## One verb rule as authored on an entity, hotspot, exit or item (Section 11.3).
##
## `conditions` is a D-007 condition tree (validated declarative data) and
## `effects` / `blocked_effects` are effect lists from the Section 8.3 catalog.
## Both stay as plain arrays/dictionaries by design: they are the content
## language the core interprets, not records with fixed fields.

var conditions: Array = []
var effects: Array = []
var blocked_effects: Array = []
var has_blocked: bool = false
var pc_anim: String = ""  ## "" = engine default (Section 11.5), "none" = suppress
## Item ID -> InteractionRule, only populated for the `use_item` pseudo-verb.
var use_item: Dictionary = {}
## Where this rule came from, for debugging and lint reporting.
var origin: String = ""


## Builds a rule from validated data. `use_item` maps are handled by the caller
## because they nest one level of rules.
static func from_dict(data: Dictionary, origin_hint: String = "") -> InteractionRule:
	var rule := InteractionRule.new()
	rule.origin = origin_hint
	rule.conditions = ContentUtils.as_condition_list(data.get("conditions"))
	rule.effects = ContentUtils.as_array(data.get("effects"))
	rule.pc_anim = String(data.get("pc_anim", ""))
	var blocked: Variant = data.get("blocked")
	if blocked is Dictionary:
		rule.has_blocked = true
		rule.blocked_effects = ContentUtils.as_array((blocked as Dictionary).get("effects"))
	return rule


## Returns a rule that simply runs `effects` unconditionally.
static func from_effects(effects_list: Array, origin_hint: String = "") -> InteractionRule:
	var rule := InteractionRule.new()
	rule.origin = origin_hint
	rule.effects = effects_list.duplicate(true)
	return rule
