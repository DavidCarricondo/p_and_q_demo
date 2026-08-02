class_name SentenceLine
extends Label

## The live sentence («Usar moneda con portero») and the home of hover names —
## there are no floating tooltips over the room (Section 18.1).
##
## Sentences are composed from per-verb pattern keys, never by concatenating
## words in code, so word order survives translation (20.3).


func _init() -> void:
	add_theme_font_size_override("font_size", UiTheme.FONT_SIZE_SENTENCE)
	add_theme_color_override("font_color", UiTheme.COLOR_TEXT)
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER


## Renders the sentence for an armed verb, a carried item and a hovered target.
## Any of them may be empty.
func compose(verb: String, item_id: String, target_id: String) -> void:
	var target_name: String = _display_name(target_id)
	var item_name: String = _display_name(item_id)
	if verb.is_empty() and item_id.is_empty():
		text = target_name
		return
	# A carried item always reads as «Usar X con Y», whatever verb is armed —
	# the same rule the resolver applies to the intent itself (11.2 form 2).
	var effective_verb: String = Verbs.USE if not item_id.is_empty() else verb
	if not item_name.is_empty():
		text = LocalizationHelper.t_format(
			"ui.verb.%s.pattern_with" % effective_verb, {"a": item_name, "b": target_name}
		)
		return
	text = LocalizationHelper.t_format(
		"ui.verb.%s.pattern" % effective_verb, {"a": target_name}
	)


func clear_sentence() -> void:
	text = ""


## Exits have no display name of their own: they borrow the name of the room
## they lead to, so the sentence reads «Ir a El callejón» (10.2).
func _display_name(id: String) -> String:
	if id.is_empty():
		return ""
	if ContentDB.corpus.exits.has(id):
		var exit_def: ExitDef = ContentDB.corpus.exits[id]
		return LocalizationHelper.t(ContentDB.get_display_name_key(exit_def.target_room))
	var key: String = ContentDB.get_display_name_key(id)
	return LocalizationHelper.t(key) if not key.is_empty() else ""
