extends SceneTree

## Localization round-trip report (Section 29.5):
##
##     godot --headless --script tools/loc_report.gd
##
## Lists keys the corpus references but `es.csv` lacks (already fatal in
## validation), rows `es.csv` carries that nothing references, and lines over the
## Section 20.4 length budgets.

const BUDGET_SUBTITLE: int = 90
const BUDGET_OPTION: int = 60
const BUDGET_TOAST: int = 40


func _initialize() -> void:
	var content_db: Node = root.get_node_or_null("ContentDB")
	var report: ValidationReport = content_db.call("load_corpus")
	var corpus: Corpus = content_db.get("corpus")

	print("— missing keys (validation errors) —")
	for error: String in report.errors:
		if error.contains("localization key"):
			print("  " + error)

	print("— unused rows —")
	var unused: ValidationReport = content_db.call("report_unused_keys")
	for warning: String in unused.warnings:
		print("  " + warning)

	print("— budget violations (20.4) —")
	var over: int = 0
	for key: String in corpus.locale_keys.keys():
		var text: String = String(corpus.locale_keys[key])
		var budget: int = _budget_for(key)
		if text.length() > budget:
			over += 1
			print("  %s: %d chars (budget %d)" % [key, text.length(), budget])

	print(
		(
			"%d keys · %d unused · %d over budget"
			% [corpus.locale_keys.size(), unused.warnings.size(), over]
		)
	)
	quit(1 if (over > 0 or unused.has_warnings()) else 0)


func _budget_for(key: String) -> int:
	if key.begins_with("ui.toast."):
		return BUDGET_TOAST
	if key.contains(".opt_"):
		return BUDGET_OPTION
	return BUDGET_SUBTITLE
