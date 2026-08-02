# 4. Technology Stack & Target Platforms

## 4.1 Engine and language

- **Engine:** Godot 4.x (Decision D-001).
- **Language:** GDScript exclusively. No C#, no GDExtension/native modules
  without a new Decision Log entry.
- **GDScript style:** static typing is REQUIRED everywhere it is expressible
  (`var count: int`, typed function signatures, typed arrays/dictionaries
  where practical). Untyped code is accepted only where the engine API forces
  it. Full conventions in Section 27.

## 4.2 Godot version policy

- The implementer pins the **latest stable Godot 4.x** available at
  implementation start and records the exact version (e.g., `4.x.y`) as a
  Decision Log entry (D-101, reserved).
- The pinned version is stored in `project.godot` (`config/features`) and in
  the README; CI uses the same version.
- Upgrades to newer minors are deliberate maintenance tasks, never done
  mid-feature.

## 4.3 Renderer profile

Godot 4 offers Forward+ (Vulkan), Mobile, and Compatibility (OpenGL)
rendering profiles. This is Decision **D-005** (options and recommendation
are presented in the review conversation; the outcome is recorded in
Appendix A). The choice does not affect any gameplay architecture in this
spec — only export reach and available visual effects.

## 4.4 Engine-level application structure

- **Bootstrap:** a single `main.tscn` is the project main scene. It loads
  configuration, initializes services, validates content data (Section 9),
  then hands control to the game flow controller (main menu → gameplay).
- **Autoload singletons (services):** the only autoloads permitted are the
  core services defined in Section 5 (e.g., `GameStateService`, `EventBus`,
  `SceneManager`, `DialogueService`, `AudioService`, `SaveService`,
  `LocalizationHelper`). Content code never adds ad-hoc autoloads.
- **Godot scenes vs. game scenes:** the word "scene" is overloaded. In this
  spec, **Room** refers to a gameplay location («game scene»), and *Godot
  scene* (`.tscn`) refers to the engine file format. Rooms are Godot scenes
  instantiated by the `SceneManager` from data definitions (Section 10).

## 4.5 Third-party dependencies

- **Default policy: zero third-party runtime plugins.** Godot built-ins
  cover navigation, audio, animation, translation, and serialization needs.
- **Testing framework** (GUT vs. gdUnit4) is the one anticipated dev-time
  dependency; it is selected in Section 30 as a Decision Log entry (D-102,
  reserved).
- Any future plugin (e.g., Steam integration) requires a Decision Log entry
  covering maintenance and licensing.

## 4.6 Data and asset formats

- **Game content data** (rooms, objects, NPCs, items, dialogues, quests,
  puzzles, triggers): text-based, schema-validated files. The exact format
  (JSON vs. Godot custom `Resource` `.tres`) is a major architectural choice
  decided in Section 9 (Decision D-006, reserved).
- **Images:** PNG. **Audio:** OGG Vorbis (music/ambient), WAV (short SFX).
- **Fonts:** TTF/OTF with full Spanish glyph coverage (á é í ó ú ü ñ ¿ ¡).
- Asset organization and size specs: Section 26.

## 4.7 Target platforms and display

- **Export targets (demo):** Windows x86_64, Linux x86_64. macOS is expected
  to work but is not a validation target (Section 1.6).
- **Base resolution:** 1920×1080. Stretch mode `canvas_items`, aspect
  `keep` — the game letterboxes on non-16:9 displays rather than revealing
  off-canvas areas (hotspot layouts assume a fixed canvas).
- **Frame rate:** uncapped with V-Sync on; logic uses delta time and MUST
  not assume a fixed FPS.

## 4.8 Input mapping

- All input goes through Godot's **InputMap actions** (e.g., `interact`,
  `alt_interact`, `open_inventory`, `skip_line`) — never raw key/button
  checks in gameplay code. This makes future remapping and controller
  support a configuration task.
- Demo bindings: mouse-first per Section 11; keyboard: `Esc` (menu/skip),
  `I` (inventory), `.` (skip dialogue line).

## 4.9 Audio architecture (engine level)

- Audio buses: `Master` → `Music`, `Ambient`, `SFX`, `Voice` (Voice is
  reserved for future voice-over; unused in demo).
- All playback goes through the `AudioService` (Section 5) referencing
  sounds by ID, so content data never contains raw file paths.

## 4.10 Localization mechanism (engine level)

- Godot's built-in `TranslationServer` with translation tables authored as
  text (format finalized with D-006 in Section 9 / Section 20).
- The game locale is `es` (Spanish, Spain-neutral wording). Engine locale
  auto-detection is disabled; the game explicitly sets `es` so behavior is
  deterministic. Adding languages later is a content task (Section 20).

## 4.11 Version control

- Git, hosted in this repository. `.godot/` (editor cache) is gitignored;
  all source, data, and spec files are versioned.
- Binary assets are committed directly while small; if total asset size
  grows past ~200 MB, migrate binaries to Git LFS (roadmap note, not a demo
  concern).
