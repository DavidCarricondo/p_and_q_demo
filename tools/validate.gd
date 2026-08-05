extends SceneTree

## Headless corpus validation entry point (Sections 9.5, 29.1):
##
##     godot --headless --script tools/validate.gd -- [--notes]
##
## Exit code 0 means the corpus is clean. Warnings are the Section 9.4.6 lints
## and are CI-fatal, so a green run here is the gate every content change passes.
##
## Autoload singletons are reachable as nodes but not as global identifiers in a
## `--script` main loop, so the services are fetched from the scene root.


func _initialize() -> void:
	var show_notes: bool = OS.get_cmdline_user_args().has("--notes")
	var content_db: Node = root.get_node_or_null("ContentDB")
	if content_db == null:
		printerr("ContentDB autoload is missing; run with the project's project.godot")
		quit(2)
		return

	var report: ValidationReport = content_db.call("load_corpus")
	print(report.format_report(show_notes))
	var corpus: Corpus = content_db.get("corpus")
	print(
		(
			(
				"corpus: %d rooms · %d objects · %d actors · %d items · %d dialogues · "
				+ "%d quests · %d puzzles · %d triggers · %d sequences · %d locale keys"
			)
			% [
				corpus.rooms.size(),
				corpus.objects.size(),
				corpus.actors.size(),
				corpus.items.size(),
				corpus.dialogues.size(),
				corpus.quests.size(),
				corpus.puzzles.size(),
				corpus.triggers.size(),
				corpus.sequences.size(),
				corpus.locale_keys.size(),
			]
		)
	)
	var failed: bool = report.has_errors() or report.has_warnings()
	print("VALIDATION FAILED" if failed else "VALIDATION OK")
	quit(1 if failed else 0)
