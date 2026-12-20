# Dead Perimeter (Godot) — Code Documentation

Developer reference for the Godot port. The React code in `src/` is the
behavioural reference: a ported module keeps the React names (`C.acc`,
`gs.wave`, `hashOf`) so the two can be read side by side. Each stage
extends this file.

1. Layout · 2. Screen and resolution · 3. Core services · 4. Drawing
5. Screens · 6. Tests and tools · 7. Web build · 8. Porting rules · 9. Stages
10. Cinematics

---

## 1. Layout

```
godot/
├── project.godot        Compatibility renderer, 900×530 canvas_items stretch, autoloads
├── export_presets.cfg   Web (nothreads) → ../dist/godot, Linux
├── core/                autoloads: settings.gd, i18n.gd, game.gd; web_hooks.gd
├── data/                tables and constants: palette.gd (C), world.gd, balance.gd
├── i18n/                translations.json — generated from src/i18n, do not edit
├── render/              vec_canvas.gd, sprite_cache.gd, paint.gd, humanoid.gd,
│                        people.gd, weapons.gd, zombies.gd
├── ui/                  style.gd, icons.gd, title_screen.gd, stage_screen.gd, …
├── scenes/              main.tscn / main.gd (screen switcher)
├── sim/                 simulation (siege, sorties…) — stage 2+
├── audio/               synthesized sound and music files — stage 6
├── cine/                cinematics: Cine autoload, Canvas2D, the five scenes, stand_in/
├── tests/               in-house runner + test_*.gd
├── tools/               dev scripts run with -s (not exported)
├── web/shell.html       HTML page around the web build
└── fonts/               Liberation Mono, DejaVu Sans Mono (+ licences)
```

Dependency direction, as in `src/`: `data` → `core` → `render` / `sim`
/ `audio` → `ui` → `scenes`. Scripts are typed: `untyped_declaration`
is an error, so every variable, parameter and return has a type.

## 2. Screen and resolution

The viewport is the React canvas: **900×530 logical pixels**
(`World.CW`, `World.CH`), so every coordinate in `src/` means the same
here. Stretch mode **`canvas_items`**, aspect **`keep`**:

- 2D is drawn at the window's real resolution (not rendered at 900×530
  and upscaled), so vector shapes and text stay sharp at any size and on
  high-density screens (`allow_hidpi`). The unused band left by `keep`
  is the page colour.
- `viewport` stretch would blur everything (one 900×530 bitmap
  stretched); `expand` would show more or less world depending on the
  window, changing the siege layout. Neither suits a 1:1 port.
- Code-drawn sprites are rasterised at `res × screen scale`
  (`SpriteCache.set_screen_scale`, called by `main.gd` on resize, in
  quarter steps) — the same rule as the React cache (`res × DPR`), so
  they are as sharp as the React ones.

## 3. Core services (autoloads)

| Autoload | Script | What |
| --- | --- | --- |
| `Settings` | `core/settings.gd` | `lang`, `sound`, `music` in `user://settings.cfg`; `changed(key)` |
| `I18n` | `core/i18n.gd` | `t(text, params)`, `t_if_any`, `set_lang`, `langs`, `lang_changed` |
| `Game` | `core/game.gd` | `state` (the React `gs` durable fields), `new_game/save_game/load_game/peek_save/clear_save` |

`user://` is a folder on desktop and IndexedDB in the browser (the
engine syncs it after each file is closed).

**i18n.** Same rules as `src/i18n/index.js`: English text is the key;
missing translation → English; `{name}` placeholders (unknown ones stay
as written, whole numbers print without `.0`); `ctx|Word` keys drop the
context when there is no translation. The first language is the saved
choice, else the system / browser language if it is one of ours, else
English. Translate at display time only. Dictionaries:
`src/i18n/it/*.js` → `tools/i18n-to-godot.mjs` → `i18n/translations.json`
(sorted, `--check` in CI). Strings that exist only in the Godot build go
in `src/i18n/it/ui.js` under "Godot build".

**Saves.** `user://save.json`, JSON with `v` (format version, now 1) and
`savedAt` (unix ms), written to a temp file and renamed. `Game.migrate`
upgrades older versions step by step; newer, unversioned or broken files
are ignored (no CONTINUE). Bump `SAVE_VERSION` and add a migration step
whenever the shape changes. Saved: between waves only, as in React.

## 4. Drawing

The React painters draw with Canvas 2D (gradients, curves, clipping) and
cache each animation frame. Godot has no such API, and redrawing vectors
every frame in GDScript would be far too slow on the web. So:

- **`VecCanvas`** — a Canvas 2D work-alike (`save/restore`, transforms,
  `move_to/line_to/quad_to/bezier_to/arc/ellipse/rect`, `fill/stroke/
  clip`, `fill_rect`, linear and two-circle radial gradients,
  `global_alpha`, line caps/joins). It records SVG; the engine's own
  rasteriser (`Image.load_svg_from_string`, ThorVG) turns it into an
  anti-aliased image on the CPU. Painters port line by line: `g.fillStyle
  = 'rgba(0,0,0,.5)'` → `g.fill_style = Paint.rgba(0, 0, 0, 0.5)`,
  `[x, y]` → `Vector2`, a quad point `[cx, cy, x, y]` → `Vector4`.
- **`SpriteCache`** — `frame(key, box, painter, res)` draws once,
  keeps an `ImageTexture` (LRU, 900 frames, cleared when the screen
  scale changes) and `blit(ci, frame, xf)` draws it with any transform
  (lane scale, facing flip). Works headless, so tests and tools can
  render without a GPU.
- **`Paint`** (`paint.js`): `limb`, `blob`, `shape`, `detail`, `line`,
  `shade`, `mix`. The normal-map pass for the lighting layer is not
  ported yet; painters keep the `T.normal` checks so it slots in.
- **`Humanoid`** (`humanoid.js`): rig, IK, part painters, headgear,
  poses, `hash_of`; looks: **recruit only** so far (others fall back to
  it with a warning).
- **`People`** (`people.js`): soldier body frame + an **arms-and-weapon
  frame** keyed by the quantised gun tilt (0.02 rad), recoil (0.5 px)
  and aim. React draws arms live each frame; here they are cached
  frames too. Ported: armed idle / aim / shoot / walk. Not yet: reload,
  melee, roll, death, civilians, hostiles.
- **`Weapons`** (`weapons.js`): all nine guns, `WSCALE`, `WPOINTS`, `wpt`.
- **`Zombies`** (`zombies.js`): face and torn-clothes painters only.
- **`C`** (`data/palette.gd`) is `C` of `src/constants.js`.

Checked against React: `node tools/compare/compare.mjs` draws the same
soldier with both painters at 6× and writes `side-by-side.png` (mean
pixel difference ≈ 0.1/255 for the idle rifleman).

## 5. Screens

`scenes/main.gd` swaps one full-rect `Control` at a time:
`TitleScreen` (`ui/title_screen.gd`, port of `scr === 'menu'`) and the
temporary `StageScreen` (where BEGIN / CONTINUE lead until the siege
exists). Screens are built in code from `Style` (`ui/style.gd`: `btn`,
`mbtn`, `panel_box`, `hr`, fonts with CSS letter-spacing) and rebuild on
`I18n.lang_changed` and on window resize (their icon textures follow
the screen scale).

**Text and glyphs.** UI font: Liberation Mono (metric-compatible with
the Courier New the React CSS asks for, and what browsers on Linux draw
for it), with DejaVu Sans Mono as fallback for arrows, stars and
dingbats. The web build has no system fonts and no emoji font, so a
leading emoji in a string (`🍺 Buy me a beer`) is split off with
`Icons.split()` and drawn by `ui/icons.gd`. Emoji with no icon yet are
dropped with a warning, never shown as boxes. `tests/test_glyphs.gd`
checks every title-screen string; when porting a screen, add its strings
there and draw the icons it needs (symbols still missing in both fonts:
⌛ ⏩ ⏱ ⏸ ⛓, plus ~50 emoji used by later screens).

**Links.** `Links.open(url)`: `window.open` on the web (from the click,
so pop-up blockers allow it), the system browser elsewhere.

## 6. Tests and tools

- `tests/runner.gd` — in-house runner (no addon). `TestCase` gives
  `check`, `eq`, `before_each`, `after_each`; files `tests/test_*.gd`,
  methods `test_*`. Tests write only to `user://tests/` and point the
  `Settings` autoload there.
- `godot/tools/render_actor.gd` — renders an actor to PNG headless.
- `godot/tools/render_icons.gd` — all icons on one sheet.
- `godot/tools/screenshot.gd` — runs the game in a window (xvfb-run
  works with software GL) and saves a screenshot, optionally after
  pressing buttons.
- `tools/compare/` — React vs Godot side-by-side of an actor.
- `tools/web-smoke.mjs` — browser smoke test of the exported build. It
  reads `window.dpState` (`core/web_hooks.gd`: current screen, language,
  button centres), which is how it finds what to click on the canvas.

## 7. Web build

Preset "Web": no threads (no SharedArrayBuffer → no COOP/COEP headers,
which GitHub Pages can't send), no GDExtension, Compatibility renderer
(WebGL 2), canvas resize policy *adaptive*, own HTML shell
(`web/shell.html`: CRT-style loading screen, errors shown in place).
`tools/export-web.sh` exports headless, removes the engine's splash
picture and strips text chunks from the exported icons. `.json` files
are exported through the preset's include filter (`i18n/*.json`);
`tests/` and `tools/` are excluded.

CI (`.github/workflows/pages.yml`): React lint + build as before, then
the dictionary check, Godot 4.7.1 + web templates (checksummed, cached
by version), the Godot tests, the export into `dist/godot/`, and one
Pages artifact with both builds.

Size: `index.wasm` 39.5 MB (≈10 MB gzipped), `index.pck`
≈1 MB, `index.js` 0.3 MB.

## 8. Porting rules

- Keep React names and structure; note the source file at the top of
  each ported script.
- Everything drawn or synthesized by our code; the only outside files
  are the fonts above. A new third-party file needs its licence checked
  and a row in `README.md`.
- No per-frame vector drawing: cache frames (`SpriteCache`), quantise
  what animates continuously, and say so in the module header.
- Strip metadata from generated PNG / WAV files before committing.

## 9. Stages

1. ✅ Project, core services, drawing foundation, title screen, web
   export, CI.
2. Siege (lanes, wave flow, soldiers, zombies, turrets, barricades,
   HUD, lighting).
3. Command center (management panels).
4. City map and sorties (depth band, rooms, floors / stairs, moves).
5. Survivors, the Compact, quests, radio, cinematics, finale, reports.
6. Audio (synthesized at build time into files, with variations; radio
   voices through `DisplayServer.tts_speak`) and parity; then the Godot
   build replaces the React one at the site root.


## 10. Cinematics

`Cine` (`cine/cine.gd`) plays the five cinematics of the React build on
its own canvas layer: `Cine.play(name, params, on_done)`.

| name | React source | duration | params | ends |
| --- | --- | --- | --- | --- |
| `intro` | `render/intro.js` | 50 s | — | key, SKIP → |
| `defeat` | `render/defeat.js` | 36 s | — | key, SKIP → |
| `transmission` | `render/transmission.js` | data `durMs` | `{wave}` (10, 20, 25) | key, click anywhere |
| `evac` | `render/evac.js` | 5.4 s | `{civCount, baseHp, baseMaxHp, reward}` | key, SKIP → |
| `extraction` | `render/extraction.js` | 21 s | `CineExtraction.mk(gs, result, party)` | key, click anywhere |

Keys are Space / Enter / Esc. The evac's SKIP is drawn in the corner
(React had an HTML button under the canvas). `on_done` runs once, after
the frame, with no argument or with `{name, skipped}` (+ `wave`,
`supplyDrop` for a transmission). Game-state effects stay with the
caller, as in `DeadPerimeter.jsx`: `Transmissions.apply_drop(gs, wave)`
(`data/transmissions.gd`) does what `finishTransmission` did; the evac
rewards and the victory / game-over routing are the screen's. When a
cinematic ends the loops it may have started stop (`heliStop`,
`windStop`, `cityHumStop`, `staticStop`) and `Audio.stop_speech()` is
called if Audio has it. Sounds go to `Audio.play` with the React soundQ
events; radio lines to `Audio.speak(line, params, {pitch, urgent, npc})`;
transmission lines are also sent on `Cine.radio_logged` for the radio
log. While a cinematic plays, the current scene is hidden (it is
covered, and drawing it costs GPU time).

**Canvas2D** (`cine/canvas2d.gd`) is the immediate-mode twin of
VecCanvas: the same Canvas 2D names, drawn every frame straight into
canvas items. Paths are flattened (circles, arcs and curves by one
native transform of cached unit shapes) and triangulated; strokes are
polylines (dashes, round caps); gradients are exact through a 1-pixel
colour strip and `canvas2d.gdshader` (linear: along the axis; radial:
by distance); `multiply` / `lighter` composites and rect clips switch to
a new segment item; text uses DejaVu Sans Mono (what the browser's
`monospace` is) at screen resolution, with shadow glow from outlines;
inline emoji come from `CineIcons`. The compatibility renderer has no
2D MSAA, so fill edges get a feathered outline (always in retained
drawing, every frame only below 1.75 screen px per logical px).

Three ways to keep the per-frame work down, all keyed by what they draw:
`ctx.blit(SpriteCache frame)` for actors; `ctx.group(key, painter)` for
static pieces (recorded once, re-placed each frame; one retained copy
per use in a frame); `ctx.baked(key, rect, painter)` for the big
backdrop layers (rendered once into a SubViewport texture at screen
resolution, then one quad). A solid circle or ellipse fill is a placed,
tinted retained disk.

**Porting.** The scene files are line-by-line ports (names in
snake_case, comments kept); `Js` (`cine/js.gd`) supplies the JS
semantics they lean on (`Js.g` for a key that may be missing, `Js.nz`
for `??`, `Js.or_` for `||` on values, slices, spreads).

**Stand-ins** (`cine/stand_in/`, until the siege stage lands its ports
in `render/`; same names and inputs as React, so the swap is
mechanical): `CineBg.d_bg` (+ `d_decor`, `SIEGE_DECOR`), `CineBase.d_base`,
`CineActors` (`draw_soldier_body` with every look, knife, reload and
death; `draw_zombie_body` with walker / runner / spitter / tank / brute;
`d_soldier`, `d_zombie`, `d_contact_shadow`, `human_look`,
`zombie_look`, `sprite_at` = intro/defeat `dSpriteAt`), `CineRadio`
(`push_radio`, `d_radio_subtitle`, `d_portrait`; the clock is passed
in).

Tests: `tests/test_cine.gd` (every cinematic to its end with no script
error and one `on_done`; skips; extraction tiers; supply drop).
Tools: `tools/cine_capture.gd` saves a frame every N ms of a cinematic
(`--name --every --out --params --lang`); `tools/cine_canvas_check.gd`
draws a Canvas2D test card. In the web build `?cine=<name>&at=<ms>`
plays a cinematic on load and publishes `window.dpCine`
(`{fps, t, cpu}` = frame rate, clock, ms of script per frame).
