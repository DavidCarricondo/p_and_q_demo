class_name TextVariants
extends RefCounted

## Resolves numbered localization-key variants (`key.1 … key.n`) into the key
## that should be spoken right now (Sections 11.3, 14.2, 20.2).
##
## `sequence` advances and then holds on the last variant — jokes escalate and
## land on a topper; `cycle` wraps; `random` uses the seeded RNG so playthroughs
## stay reproducible (30.2.3).


## Returns the concrete key for `base_key` given how many times this line has
## already been triggered.
static func resolve(
	locale_keys: Dictionary,
	base_key: String,
	mode: String,
	counter: int,
	rng: RandomNumberGenerator = null
) -> String:
	var count: int = variant_count(locale_keys, base_key)
	if count == 0:
		return base_key
	var index: int = 0
	match mode:
		Statuses.VARIANTS_CYCLE:
			index = counter % count
		Statuses.VARIANTS_RANDOM:
			index = rng.randi_range(0, count - 1) if rng != null else counter % count
		_:
			index = mini(counter, count - 1)
	return "%s.%d" % [base_key, index + 1]


## How many numbered variants exist for `base_key`.
static func variant_count(locale_keys: Dictionary, base_key: String) -> int:
	var count: int = 0
	while locale_keys.has("%s.%d" % [base_key, count + 1]):
		count += 1
	return count
