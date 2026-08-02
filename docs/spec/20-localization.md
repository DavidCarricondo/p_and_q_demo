# 20. Localization Strategy

Spanish is the authored and only shipped language, but the game is built as
a localized product from day one: **no player-visible string exists outside
the localization table.** Adding a language later is a translation task with
zero code changes.

## 20.1 Mechanism

- Single authoring file `data/locale/es.csv` (Godot translation CSV):
  column 1 `keys`, column 2 `es`. Loaded into `TranslationServer`; locale
  hard-set to `es` (Section 4.10).
- `LocalizationHelper.t(key)` wraps `tr()`; in debug it logs and returns
  `¡¡key!!` for missing keys; validation (Section 9.4 rule 2) makes missing
  keys CI-fatal anyway.
- A future language = one more CSV column; per-language fonts/line-length
  QA are content tasks (Section 32).

## 20.2 Key naming convention (binding)

`<owner>.<field>[.<qualifier>][.<n>]`, all lowercase:

| Pattern | Example key | Example Spanish value |
|---------|-------------|------------------------|
| Entity name | `obj_bar_door.name` | «Puerta del bar» |
| Examine per state | `obj_bar_door.look.closed` | «Cerrada a cal y canto…» |
| Verb response | `obj_bar_door.open.blocked.2` | second escalation variant |
| Item field | `item_gum.name` | «Chicle fosilizado» |
| Dialogue node | `dlg_bouncer.intro.3` | third visit variant |
| Dialogue option | `dlg_bouncer.menu.opt_pass` | option label |
| Sequence line | `seq_intro_street.line1` | |
| Quest summary | `quest_find_friend.get_inside.summary` | |
| UI | `ui.verb.push`, `ui.menu.new_game`, `ui.toast.saved` | «Empujar», «Nueva partida», «Partida guardada» |
| Defaults | `default.look.1` … | global fallback lines (Section 11.4e) |

Numbered variants (`.1 … .n`) implement sequence/cycle/random selection
(Sections 11.3, 14.2). A key referenced without a number but present only
in numbered form (or vice versa) is a validation error.

## 20.3 Sentence-line composition

The sentence line (18.1) composes from per-verb pattern keys, never by code
concatenation: `ui.verb.use.pattern` = «Usar {a}», `ui.verb.use.pattern_with`
= «Usar {a} con {b}», `ui.verb.talk.pattern` = «Hablar con {a}»,
`ui.verb.pull.pattern` = «Tirar de {a}», etc. `{a}`/`{b}` are display names.
This survives languages with different word orders untouched.

## 20.4 Spanish style guide (authoring rules for all content)

- **Variety:** European Spanish (es-ES), *tuteo*, present-day colloquial;
  regionalisms allowed as characterization (Rufino may be florid; UI text
  stays neutral).
- **Register:** comedy through wording and timing, never through
  punctuation abuse — max one «¡…!» per line unless a character screams by
  design; correct «¿…?»/«¡…!» pairs always (with one deliberate exception:
  authored in-world typos like the flyer's, which are *content*, quarantined
  in their own keys and exempted from any future spellcheck lint via a
  `# lint:intentional` marker row in the CSV).
- **PC voice (Dani):** dry, self-aware, mild sarcasm; comments *to
  themself*, never to camera except in the intro/finale gags.
- **Length budgets:** subtitle lines ≤ 90 chars (two rendered rows max);
  option labels ≤ 60; toasts ≤ 40. Validator warns beyond budget.
- **Names:** sentence-case display names without articles where natural
  («Puerta del bar», «Portero»); the sentence line supplies articles via
  patterns when needed.

## 20.5 Voice-over readiness

Stable keys are the VO contract: a future recording of
`dlg_bouncer.intro.1` lives at `assets/vo/es/dlg_bouncer.intro.1.ogg`.
`say_line` will check for a matching VO asset and play it on the `Voice`
bus — a roadmap feature requiring no data changes now.

## 20.6 Extensibility analysis

- **Demo requirements:** complete `es.csv` covering Part V (~250–400
  keys), all six validation rules active.
- **Future requirements:** multiple languages, VO, text-size options,
  regional variants (es-419).
- **How the architecture supports expansion:** keys are the single
  currency; CSV columns scale; patterns isolate grammar; budgets keep UI
  layouts language-safe.
- **Known limitations:** no runtime language switching UI in the demo
  (mechanism supports it; menu entry is future); no plural/gender
  grammar engine (unneeded — all text is hand-authored per language).
- **Potential improvements:** pseudo-locale (accented-expanded strings)
  test pass; per-character style lint (line length by speaker); CSV →
  spreadsheet round-trip tooling for external translators.
