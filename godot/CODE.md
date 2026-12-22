# Dead Perimeter (Godot) — Code Documentation

Developer reference for the Godot port. The React code in `src/` is the
behavioural reference: a ported module keeps the React names (`C.acc`,
`gs.wave`, `hashOf`) so the two can be read side by side. Each stage
extends this file.

1. Layout · 2. Screen and resolution · 3. Core services · 4. Drawing
5. Screens · 6. Tests and tools · 7. Web build · 8. Porting rules · 9. Stages
10. Cinematics · 11. Audio · 12. Siege · 13. Command center · 14. Sortie
15. Small screens and touch · 16. Whole runs and parity

---

## 1. Layout

```
godot/
├── project.godot        Compatibility renderer, 900×530 canvas_items stretch, autoloads
├── export_presets.cfg   Web (nothreads) → ../dist/godot, Linux
├── core/                autoloads: settings.gd, i18n.gd, game.gd; web_hooks.gd, rng.gd,
│                        react_import.gd
├── data/                palette.gd (C), world.gd, balance.gd; d_*.gd (helpers of
│                        src/data/*.js) over tables/*.gd (generated, do not edit)
├── i18n/                translations.json — generated from src/i18n, do not edit
├── render/              gfx.gd, vec_canvas.gd, sprite_cache.gd, paint.gd,
│                        live_paint.gd, decals.gd,
│                        humanoid.gd, people.gd, weapons.gd, zombies.gd, portrait.gd,
│                        background.gd, base.gd, siege_fx.gd, siege_view.gd, fx.gd,
│                        lighting.gd, prewarm.gd, actor/postfx .gdshader,
│                        scenery.gd, skyline.gd, street_art.gd, places.gd,
│                        building_art.gd, gap_art.gd, room_art.gd, furniture.gd,
│                        props.gd, surface/scenery_tex/premult .gdshader (§4.2)
├── ui/                  style.gd, plate.gd, cmd_ui.gd, motion.gd, ui_art.gd,
│                        icons*.gd, rich*.gd, hud.gd, hud_kit.gd, mission_hud.gd,
│                        scene_page.gd, title_scene.gd, logo.gd, title_screen.gd,
│                        siege_screen.gd, command_screen.gd, expedition_screen.gd,
│                        end_screen.gd, city_map.gd, touch_pad.gd, phone_hud.gd, … (§5, §12-15)
├── scenes/              main.tscn / main.gd (screen switcher, wave flow)
├── sim/                 siege.gd, siege_events.gd, entities.gd, radio.gd, report.gd,
│                        command.gd, quests.gd, faction.gd, volunteers.gd
├── audio/               audio.gd (autoload Audio), sounds.json, sfx/ and music/ (Ogg,
│                        rendered by tools/audio/render.mjs — do not edit)
├── cine/                cinematics: Cine autoload, CineStage, the five scenes, Canvas2D (lettering)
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
| `Settings` | `core/settings.gd` | `lang`, `sound`, `music`, `graphics` in `user://settings.cfg`; `changed(key)` |
| `I18n` | `core/i18n.gd` | `t(text, params)`, `t_if_any`, `set_lang`, `langs`, `lang_changed` |
| `Game` | `core/game.gd` | `state` (the React `gs` durable fields), `new_game/save_game/load_game/peek_save/clear_save` |

`user://` is a folder on desktop and IndexedDB in the browser (the
engine syncs it some frames after a file is closed: a page closed within
half a second of a change lost it). So whoever writes settings, run or
records also calls `WebStore.keep(path)` (`core/web_store.gd`), a copy in
localStorage that is there before the call returns, and `drop(path)` when
the file goes; `restore(path)` brings the file up to its copy at start.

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
  keeps an `ImageTexture` (LRU, 1300 frames, cleared when the screen
  scale changes) and `blit(ci, frame, xf)` draws it with any transform
  (lane scale, facing flip). Works headless, so tests and tools can
  render without a GPU.
- **`Paint`** (`paint.js`): `limb`, `blob`, `shape`, `detail`, `line`,
  `shade`, `mix`, and `tube`, `contour`, `plate`, `folds` (§4.1).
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

The actors no longer copy the React look (§4.1), so the comparison of
`tools/compare/compare.mjs` shows the two styles side by side; it is not
a pixel check any more.

### 4.1 Actors, light and effects

**Figures.** One dark contour around the whole body, thin half
transparent lines inside (`Paint.tube`, `contour`, `INNER`), matt painted
shading: strong light comes from the scene. `Humanoid.human_look` keeps
what the React seed decides (skin, hair, shirt, headgear) and adds build
and kit from a second hash of the same seed. `Humanoid.paint_upper /
paint_fore` paint an arm in bone space; `LivePaint.arm(ci, G, arm, look,
back, xf)` places the two cached pieces on the joints (pass `xf`, or the
arm is lit as if level). Zombies: `WOUNDS` and `GAITS` per walker
variant, proportions per type (`limbK, bulk, hunch, neckK, dims`), a
painted fall (`People.fall_rig`, `FR.fall`) that ends in one of three
lying poses. `SpriteCache.ready_frame` lets one unprepared zombie frame
be painted per tick and reuses the nearest painted one for the rest.

**A soldier in the field** is assembled from cached pieces placed live:
trunk (`People.trunk_frame`: legs, torso, neck, one per pose), head
(`head_frame`: one per look and mood, `Humanoid.MOODS` = calm, aim, shout,
shut, blink), arms, hands (`hand_frame`), and the gun in up to three pieces
(`gun_frame`, `gun_part_frame` = slide, bolt or pump, `mag_frame`). So the
head turns, the action cycles and the chest breathes without new frames.
`People.armed_pose(s, now)` works out everything (pose, joints, where the
gun is, what each hand holds) without drawing, and is what the tests check;
`draw_soldier_body` draws it. Hands are painted in the space of what they
hold (`Humanoid.paint_hand`: palm, wrap, fore, cup, fist, open), not at the
end of the forearm. `Humanoid.Arm.root` is where an arm starts when that is
not the rig's shoulder. `body_frame` is still the whole body in one frame
(roll, fall).

Poses: `idle` in one of four `STANCES` (look `stance`), with `idle_life`
(looking over the weapon, looking around, shifting weight, blinking) seeded
per person; `aim` is the same for everybody, so shots leave from one place;
`melee`, `brace` (reload), `throw`, `hurt` bring the whole body in.

**Faces.** `human_look` draws a third hash of the seed for the face: eye
colour, brow, age, beard style, scar, paint, plaster, grime, hair cut
(`Humanoid.HAIR`: outline and locks), plus kit, squad patch and rank. The
radio portraits build the look with the same call, so they show the same
person; at 32 px and below they crop closer (`Portrait.CROP_SMALL`).

**Guns** (`Weapons`): `paint` draws the gun without its moving part,
`paint_moving` that part, `paint_mag` the magazine; `action(w, since_shot)`
is how far back it is, `BOLT` / `bolt_reach` send the hand to the bolt of
the rifles worked by hand. `WPOINTS.fore` must stay within reach of a bent
arm (`test_hands_stay_on_the_gun`).

**The dead.** `Zombies.BODIES` gives eight builds (thin and tall, fat,
hunchback, broken neck...) by variant number, so any day's pool of eight
has each of them once; `BOSS_BODIES` does it for the bosses. `Zombies.face(eye, o)` paints over the skull outline
of looks with `dead = true`; `o` picks what makes a face its own (scream,
tusk, acid, mask, nojaw, skull...). Marks of a type are look keys read by
`paint_zombie`: `spine`, `boils`, `sac`, `gorget`, `flayed`, `extra` (what a
boss carries).

Standing (`idle_frame`): six poses picked by a clock of each zombie's own,
over a live sway. Dying: `FALLS` = back, back in another pose, face down;
`way_of(z)` picks one per zombie and `_lying_xf` turns and stretches the
body a little, so corpses of one look differ. `death_jobs` lists the frames.
Anything picked from an id goes through `Humanoid.scatter`: `hash_of` of
neighbouring ids differs by one and would pick in step.

**Raiders** (bandit, knifeman, gunman): `Humanoid._raider` dresses the
kind's colours in street clothes and scrap (`gear`, `shoulder`, `taped`,
`print`, `jeans`).

**Blast** (`SiegeFx._d_blast`): a few unequal masses (`_blast_masses`), each
stamped once per layer of `FIRE_LAYERS`, coolest first, so they melt into
one fire; smoke behind and, later, in front.

**Painting time.** Recording a frame costs more than rasterising it. Paths
already outlined are filled again with `VecCanvas.use_path`, the shades of a
colour are written once (`Paint._tones`), and pieces that do not change
between frames (skull, bones of an arm) are recorded once and placed with
`VecCanvas.stamp(key, painter)`; a look needs its `key` for that.

**Relief → normal maps.** While a painter runs, the shaded primitives
also record a height map (`VecCanvas.relief_volume / relief_flat`, part
height `T.z` in logical units). `SpriteCache.frame(..., lit = true)`
trims the frame to what was painted and derives a half-size RG8 normal
map from it, stored as a `CanvasTexture`. `Frame.rect()` is then the
trimmed box, so always draw with it. Only items with the material of
`LivePaint.shader_material()` light such frames.

**Light.** `Lighting.apply(mat, scene, now)` every frame, with `mat =
null` when the screen pass is off. The lights are drawn once into a
226×133 light map (`lightmap.gdshader`); the screen pass multiplies the
picture by it, and `actor.gdshader` multiplies bodies by the ratio
between the light on their surface and on a flat one, plus a cold rim
from the moon. Scene key `moon` (0..1, 1 if missing): moonlight, its
shadows and rim; 0 indoors. Bright (> 0.62) unlit pixels keep their
brightness as lamps; lit frames are capped below that, except saturated
colours (eyes).

Close to a flash the light on a body goes through a shoulder and loses
part of its tint (`actor.gdshader`, `over`), so faces and cloth keep
their detail; the haze in `postfx.gdshaderinc` has one too. The moon's
rim is nearly as strong on dark hide as on cloth, and `d_zombie` puts
pale air behind tanks, brutes and bosses.

**Shadows.** `Fx.cast_shadow(ci, frame, xf)` draws a frame's silhouette
on the ground from the moon and from the strongest light nearby
(`Lighting.caster_at`). `SiegeView.d_soldier / d_zombie / d_human` do it
for every actor, in sorties too.

**Effects** (`SiegeFx`): functions of the effect's age and a hash of it,
no particle nodes, so they pause and replay with the clock.
`SiegeFx.d_fx(ci, view, e, now, ground)` draws blood, casings, sparks,
slashes and blasts for the siege and the sorties
(`MissionFront.draw_shared`), from painted frames where shape matters
(`Fx.splat_frame`, `fire_frame`, `smoke_frame`, `flash_frame`); `leave_mark` hands blood and casings to
`Decals`, a ring of ground marks drawn as one batch (`Decals.reset()`
when a world view or a room starts).

**Graphics levels** (`Gfx.level`): high, medium, low. `Settings.graphics`
is "auto" (default: starts high, one level down per 1.5 s of frames over
34 ms), or a fixed level through `Settings.set_graphics(id)`. High: bloom
from the screen's mip levels, 8 lights per body, grain. Medium: a blended
light overlay without a copy of the screen, 4 lights. Low: no pass and no
normal maps, painted shading and moon shadows. A world screen calls
`Gfx.settle()` when it opens and `Gfx.adapt(frame_ms)` every frame, and
shows its pass while `Gfx.screen_pass()`. New effects scale their count
with `Gfx.particles()`.

Judging the painting: `godot/tools/actor_sheet.gd` (large sheets drawn by
the live calls; `heads`, `portraits`, `life`, `effects` for the new parts), `siege_shot.gd --fight 200 --quality high`,
`tools/web-smoke.mjs --perf 20 --only perf --quality medium --port 8791`.

### 4.2 Scenery

**Baking.** `Scenery.bake(key, rect, k, painter, clear)` runs a painter
once through a `Scenery.Pen` into a viewport that renders one frame and
then only is a texture; it can be drawn in the same frame. The pen has
shapes, gradients, soft spots (`glow`, added or covering), text, and
`surf(kind, ...)`: a wall, floor or roof whose material (concrete, brick,
plaster, tiles, asphalt, planks, sheet, wallpaper, floors, steel) is
computed per pixel by `surface.gdshader`, at bake time only. Shapes
outside the layer are skipped, so a chunk of a street runs the whole
street's painters. Painters take randomness from their own seeded
generator (`Skyline.rng`) and must not depend on the chunk. Layers with a
clear background hold premultiplied colour: draw them on an item with
`Scenery.premult()` (there alpha 0 adds light: `Scenery.light`) or with
Canvas2D's "premul". `release(prefix)` frees, `memory(prefix)` counts.
Density: the screen's, at most 2 / 1.5 / 1.25 texels per unit on high /
medium / low (`max_k`).

**Moving textures** (`live_tex`, computed once by `scenery_tex.gdshader`):
16 looping frames of fire (`Scenery.flames`), a rising smoke column
(`Scenery.smoke`), clouds, mist.

**Siege** (`Background`, `Base`): sky, far, mid, near rows at parallax 0 /
0.14 / 0.30 / 0.50 and the street at 1. Rows and clouds are composed into
one opaque texture when the camera moves and up to 10 times a second (on
medium every 1.5 s, and mist only in fog). A caller that keeps the whole
backdrop in its own texture passes `cached = false`.
`CITY_FIRES` and `STREET_FIRES` are the only places where something
burns: buildings, wrecks and barrels are painted under them, and
`Lighting.siege_lights` lights them. Wave conditions choose the sky
(`VARIANTS`); on the moonless night there is no moon and the floodlights
are off (`Base.d_base(..., lamps)`). `Base.beam_angle` moves the beams and
their light together. The fort has three textures by HP.

**Sorties.** `Places.THEMES` gives each location its sign, materials,
street and interiors, `Places.INTERIORS` the wall, floor, furniture and
lamp of a room. `Places.plan_of(m)` lays the world out from the mission
(buildings from `segs`, what fills the gaps, lamps, fires); the painter
(`MissionBack`) and the lights (`MissionLights`) both read it, so light
falls where a lamp hangs. Doors, stairs, floors, ledges and entrances
take their place from the mission, never from the plan
(`tests/test_scenery.gd`). `BuildingArt` (facade above `CUT_Y`, front
torn open below), `GapArt` (shops, houses, alleys, sheds, highway),
`RoomArt` (rooms, the finale's rooftop), `Furniture` (pieces and wall
items; add the width to `WIDTH` / `WALL_WIDTH`). Streets are baked in
480 px chunks while "Deploying…" shows and one per frame after it, and
kept until the party leaves; going into a room keeps the street.
`Props` paints what the player uses or takes cover behind, as lit frames.
`MissionFront` adds shaded near things at parallax 1.28 under the street's
front edge (not on low).

A new place: a row in `THEMES`; a new interior: a row in `INTERIORS`.
Look at it with `tools/sortie_shot.gd --dest <id>`;
`tools/scenery_stats.gd` prints paint time per layer and memory.

## 5. Screens

`scenes/main.gd` swaps one full-rect `Control` at a time:
`TitleScreen` (`ui/title_screen.gd`, port of `scr === 'menu'`), the
management screens between waves (§13), and the `SiegeScreen` (§12). Screens are built in code from `Style` (`ui/style.gd`: `btn`,
`mbtn`, `panel_box`, fonts with CSS letter-spacing) and rebuild on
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

**The look.** A worn field terminal, green on black, built from few
parts so that every screen agrees:

- `Style.ink(color)` — every text colour goes through it: translucent
  colours become solid and are lightened until they reach 5:1 on
  `Style.PAPER` (WCAG AA asks 4.5). Quieter texts stay quieter.
- `Plate` (`ui/plate.gd`) — the surfaces: `card`, `section`, `note`, with
  cut corners and a coloured edge on the left. `CUI.section(box, icon,
  title, colour)` gives a titled one and returns its body.
- `UiArt` (`ui/ui_art.gd`) — guns, melee weapons, enemies and buildings of
  the game fitted into a box, from the painters of `render/`; `UiArt.icon`
  a single icon. Painted once per size.
- `Icons` — one finish for all: a dark contour round the shape, so that
  they read at 16-24 px on any surface. `IconsGear` holds the ones made
  for buttons and labels (walls, drill, reload, stairs, clock…), looked up
  by name; the others by emoji. 🔫 beside a number is rounds, 🟠 a belt.
- `Motion` (`ui/motion.gd`) — the sheet drawing apart after a screen
  change (`main.gd`), a panel coming up (`open`), numbers running to
  their new value (`Counter`). They only touch how things look: nothing
  waits for them and they never take the pointer. `prefers-reduced-motion`
  turns them off, `Motion.still` does in the tools.
- State is never told by colour alone: a word, a sign, a mark or a number
  goes with it.

**Title and end screens** are `ScenePage`s: the fort at night
(`TitleScene`) behind, a heading over the sky, a panel on the right, or
under the heading when the view is narrower than 600 px. `TitleScene` is
staged: soldiers, zombies and shots follow a script in a `gs` of its own,
drawn by the siege painters, with its own random generator; it touches
neither the run nor `Rng`. Modes: `hold` (title), `quiet` (briefing,
a run that lost the vaccine), `dawn` (gold and silver: weather `dawn` of
`Background` and `Lighting`, the sun up and the floodlights off), `fallen`
(game over). Headings stay above the watchtower: `EndScreen.two_lines`
finds the size at which a title takes two lines. It lives in a `SubViewport` redrawn about
30 times a second, whatever the page does; frames are painted a few per
frame before it fades in. A machine that is slow already with the menu
alone, or that asks for less motion, gets one held picture. `Logo` draws
the title's letters itself (stencil, barbed wire, claw marks).

**Links.** `Links.open(url)`: `window.open` on the web (from the click,
so pop-up blockers allow it), the system browser elsewhere.

## 6. Tests and tools

- `tests/runner.gd` — in-house runner (no addon). `TestCase` gives
  `check`, `eq`, `before_each`, `after_each`; files `tests/test_*.gd`,
  methods `test_*`. Tests write only to `TestCase.DIR`
  (`user://tests/<process id>/`, removed at the end, so runners can work
  side by side), where the runner also points the settings, the run and
  the records.
- `godot/tools/render_actor.gd` — renders an actor to PNG headless.
- `godot/tools/render_icons.gd` — all icons on one sheet, at the sizes
  they are used at.
- `godot/tools/screens_shot.gd` — a page at a prepared state (§13);
  `--css 390x844 --dpr 2` as a phone shows it, `--full 1` the whole page,
  `--press <button>`, `--save 1`, `--still 0`, `--quality`.
- `godot/tools/screenshot.gd` — runs the game in a window (xvfb-run
  works with software GL) and saves a screenshot, optionally after
  pressing buttons.
- `tools/compare/` — React vs Godot side-by-side of an actor;
  `siege-ref.mjs` writes the React reference numbers of the siege tests.
- `godot/tools/siege_shot.gd` — the siege at a given wave and moment
  (seeded), a fixed actor lineup, the placement view, or an fps count;
  `--clear <ms>` the wave-cleared band, `--touch 1` with touch buttons.
- `godot/tools/check_scripts.gd` — loads every script, lists the ones
  that do not compile.
- `tools/data-to-godot.mjs` — `src/data/*.js` → `data/tables/*.gd`
  (`npm run data:godot`; `--check` in CI).
- `tools/web-smoke.mjs` — browser smoke test of the exported build. It
  reads `window.dpState` (`core/web_hooks.gd`: current screen, language,
  button centres), which is how it finds what to click on the canvas.
- `tools/audio/` — the sound files and their checks (§10).
- `godot/tools/pan_check.gd` — plays a sound centred, left and right for
  a Movie Maker recording (`--write-movie out.avi`, under xvfb-run).

## 7. Web build

Preset "Web": no threads (no SharedArrayBuffer → no COOP/COEP headers,
which GitHub Pages can't send), no GDExtension, Compatibility renderer
(WebGL 2), canvas resize policy *adaptive*, own HTML shell
(`web/shell.html`: CRT-style loading screen, errors shown in place).
`tools/export-web.sh` exports headless, removes the engine's splash
picture and strips text chunks from the exported icons. `.json` files
are exported through the preset's include filter (`i18n/*.json`,
`audio/*.json`);
`tests/` and `tools/` are excluded.

CI (`.github/workflows/pages.yml`): React lint + build as before, then
the dictionary check, Godot 4.7.1 + web templates (checksummed, cached
by version), the Godot tests, the export into `dist/godot/`, and one
Pages artifact with both builds.

Size: `index.wasm` 39.5 MB (≈10 MB gzipped), `index.pck`
≈6 MB (4.6 MB of it sound), `index.js` 0.3 MB.

## 8. Porting rules

- Keep React names and structure; note the source file at the top of
  each ported script.
- Everything drawn or synthesized by our code; the only outside files
  are the fonts above. A new third-party file needs its licence checked
  and a row in `README.md`.
- No per-frame vector drawing: cache frames (`SpriteCache`), quantise
  what animates continuously, and say so in the module header.
- Strip metadata from generated PNG / WAV / Ogg files before committing
  (`tools/audio/ogg.mjs` does it for the sound files).

## 9. Stages

1. ✅ Project, core services, drawing foundation, title screen, web
   export, CI.
2. ✅ Siege (lanes, wave flow, soldiers, zombies, turrets, barricades,
   HUD, lighting; §12).
3. ✅ Command center, expedition screen (city map), briefing, victory and
   game-over screens (§13).
4. ✅ City map and sorties (depth band, rooms, floors / stairs, moves; §14).
5. Survivors, the Compact, quests, radio, cinematics, finale, reports.
6. ✅ Audio (synthesized at build time into files, with variations;
   radio voices through `DisplayServer.tts_speak`, §10). Then parity,
   and the Godot build replaces the React one at the site root.

### Retiring the React build

Decided: once the port is complete only the Godot version stays. The
React code leaves the branch as the last step before the merge, after
the parity check has nothing left to compare. Until then it is the
reference and the source of the generated files.

| Depends on `src/` today | Before `src/` goes |
|---|---|
| `i18n/translations.json` (`tools/i18n-to-godot.mjs`) | becomes the edited source; the converter and its CI check go, the glyph and placeholder tests stay |
| `data/tables/*.gd` (`tools/data-to-godot.mjs`) | become hand-edited tables, "do not edit" headers removed; converter and CI check go |
| `audio/sfx`, `audio/music` (`tools/audio/render.mjs` runs `AudioEngine.js`, `music.js`) | both modules move to `tools/audio/engine/`, so sounds can still be re-rendered |
| `tests/fixtures/*_ref.json` (`tools/compare/*`) | fixtures stay as regression references; the scripts that produce them go |
| `package.json`, Vite, ESLint, `index.html` | only what `tools/` needs |
| `Dockerfile`, `docker-compose.yml`, `nginx.conf` | serve the Godot web export |
| `pages.yml` | exports to the site root, no React build |
| `README.md`, `CODE.md`, `PROJECT_STATE.md` | rewritten for Godot, new screenshots |

What stays: `core/react_import.gd`. Players' old runs live in the
browser's localStorage on the same origin, so CONTINUE keeps working
after the swap.

The last React version is kept as a tagged release made from `main`
right before the merge, with the built game attached.

## 11. Audio

The React build synthesizes every sound live with Web Audio
(`src/audio/AudioEngine.js`, `music.js`). Doing that in GDScript, on the
web's single thread, is out of the question, so the **same code renders
the sounds at build time** and the Godot build plays the files.

**Rendering** (`tools/audio/render.mjs`, `npm run audio:render`, ~90 s):
bundles `tools/audio/page.js` with the React audio modules (esbuild; a
plugin exports music.js's private `Music` class), runs it in headless
Chromium (Playwright) and drives the engine on an `OfflineAudioContext`
at 32 kHz. Each sound is a call to the engine method the React
`processSounds` makes (`shot`, `melee`, `groan`…), made at 0.256 s on a
fresh engine with a seeded `Math.random`, rendered before the master
limiter; `setTimeout` callbacks (the explosion's crackle) run on the
offline clock. Variations differ by seed, as successive calls differ in
the game. Tricks that keep the React code untouched:

- gunshots: the report (gate forced to "no extras") and the extras
  (receiver clatter, pump, bolt cycle) as *full shot − report* with the
  same seed — the graph is linear, so the difference is exact; heavy
  fire then drops the extras as `_shotGate` does;
- reloads: one 20 s reload, cut at the moments its layers start
  (`RELOADS` in `jobs.mjs`: seconds + fraction of the reload time); the
  player starts layer *i* at `at + fraction × dur`, so any reload time
  sounds as in React;
- the siege's low-wall voice: track with − track without `low`;
- loops (heli, wind, radio static, city hum, the music-off drum bed and
  every music track): steady state, cut to whole periods of their LFOs
  and tones (music: whole bars from a 4-bar chord boundary, seed chosen
  so the chord before the end is the one before the start), the last
  0.2–0.4 s cross-faded into what preceded the start. On disk a loop
  starts with 4096 samples of its own end; `loop_offset` skips them, so
  only one stream edge (where Vorbis is least exact) meets the seam.

Encoding: peak-normalised to −1 dBFS (the gain is `db` in the index),
ffmpeg libvorbis (effects q2, music q0, mono unless the sound is
stereo: only gunshot tails are), then `tools/audio/ogg.mjs` rewrites the
comment header with an empty vendor string and no tags and gives the
stream a fixed serial. Short sounds share a file (*bank*: the
variations of one sound back to back, 60 ms apart; `at` = [start, len]),
since a Vorbis file spends ~3.5 KB on headers. Gunshots get one file per
variation: the web player copies the whole decoded file each time a
sound starts.

`godot/audio/sounds.json`: `banks` (file, db, ch, at), `events` (name →
its variations as [bank, index]: `shot.rifle.out`, `shotx.rifle`,
`reload.rifle.2`, `groan.walker`, `chatter.mid.4u`…), `shot` (voice
gate length per gun), `reload` (layer moments), `loop`, `music`
(per state and intensity step: `siege.0`…`siege.2b`, `siege.low.N`),
`sting` (victory, defeat). Total 4.6 MB: 238 effect files, 19 music.

Checks: `node tools/audio/render.mjs --check` renders again into a temp
folder and compares the decoded sound with the committed files (two
renders differ by float rounding — Chromium sums a node's inputs in no
fixed order — so it compares signal to difference, ≥ 25 dB);
`node tools/audio/compare.mjs` plays sounds live through the React
engine on a running AudioContext and checks their length and spectral
centroid against the files; `tools/audio/ogg.test.mjs` (CI) checks every
file is indexed, tag-free and valid. Rendering is not in CI (needs
Chromium); the files are committed.

**Player** (`audio/audio.gd`, autoload `Audio`):

- `play(e)` / `play_all(q)`: every React soundQ event kind (§ the list in
  `tests/test_audio.gd`). Throttles and limits as AudioEngine: gunshot
  gate (same gun within 16 ms once, extras only up to 8 live, nothing
  past 16), hit 85 ms, groans 0.65–1.15 s apart, two deaths per 90 ms
  (then a thud), melee three per 70 ms, clink 60 ms, roar 0.6 s,
  zombie attack 140 ms, shout 0.9 s, hurt 0.22 s. A random variation,
  never the same twice running. 32 voices (oldest stolen).
- Pan: `(x − listener_x) × listener_zoom / 450`, ×0.8 as the engine's
  panner. Web sample playback has no bus effects, so effects play on
  `AudioStreamPlayer2D`s placed against the autoload's own
  `AudioListener2D` (`panning_strength` cancels the project's 2D pan
  strength) and levelled so the louder side matches the engine's
  equal-power panner (checked with `tools/pan_check.gd`).
- Loops: `heliStart/Stop`, `windStart/Stop`, `staticStart/Stop`,
  `cityHum/cityHumStop` fade with the engine's time constants;
  `bed(on)` is `startBg/stopBg` (only while MUSIC is off).
- `set_music(state, intensity, flags)`: call ~4×/s like tickMusic; the
  intensity is smoothed the same way (×0.3 up, ×0.06 down) and picks a
  step with a little hysteresis (siege 0.3 / 0.7, sortie 0.22 / 0.65,
  finale 0.53); `flags.boss` switches to the boss version, `flags.low`
  fades in the low-wall voice. A new state fades in from the top (0.7 s)
  while the old fades out (0.45 s); a new step cross-fades at the same
  point of the phrase. Victory: the sting, then the title theme at
  6.5 s. Music and loops use *stream* playback (mixed by the engine):
  the web's sample playback loops by restarting a source, which leaves
  a seam. `audio/driver/output_latency.web` is 100 ms to ride out slow
  frames.
- `duck(on)`: music to 0.32 under a radio voice (12 s at most);
  `pause(on)`: everything to 0.18 (the pause menu).
- `speak(line, params, who)`: `DisplayServer.tts_speak` (Web Speech on
  the web; `audio/general/text_to_speech` is on) with radioVoice.js's
  rules: the line in the game language when the device has a voice for
  it, else the English line; natural voices first, novelty voices out,
  female for Reyes and Voss, a steady voice per speaker; pitch from the
  speaker; click + hiss around it, music ducked. No voice, or no start
  within 3 s: the procedural chatter (after two failures, chatter only).
- Settings: SOUND off mutes the master bus and stops speech; MUSIC off
  stops the music (and lets the drum bed play in a siege).
- Unlock: nothing plays before the first click, key or touch on the web
  (`unlocked`); the click also primes speech.

`tools/audio/web-check.mjs` checks the exported build in Chromium: no
sound before a click, sound at the output after it, the music in the
engine mixer, a four-second burst of automatic fire within the gunshot
gate and the 32-voice pool, frame times quiet vs burst, every kind
without console errors. It uses `window.dpAudio`, which exists only with
`?audiotest` in the address.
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

**Stage** (`cine/stage.gd`, `CineStage`). A shot is a few layers under one
camera, drawn with the painters of the game (`render/`) and lit by
`Lighting`, so it follows the graphics level like the siege does:

| call | what |
| --- | --- |
| `camera(centre, zoom, roll)`, `handheld`, `jolt` | the camera; `view(par)` is its transform at a depth |
| `back(cb, par)` | live scenery, premultiplied (alpha 0 adds light) |
| `plate(key, rect, painter, par)` | scenery baked once with a `Scenery.Pen`, freed 1.5 s after its last use |
| `act(cb, par, closeup)` | figures and props with the actor shader |
| `plain(cb, par)`, `top(cb)` | straight colours; over the light pass |
| `far(key, par)` ... `near()` | the layers between are composed into one texture every 62 / 100 / 150 ms |
| `siege(key, now, hp, mod)` | the siege's backdrop and fort as that distance |
| `light`, `cone`, `grade` | the shot's lights and grading |
| `hud` | a Canvas2D for text, fades and panels |

Callbacks run when the items draw: capture values, do not read the clock.
Text goes on `plain`, `top` or `hud`, never on a premultiplied layer.
Without the screen pass (low) the stage tints the picture and lays the
two strongest lights over it. Low also draws the distance coarser and
less often, no near smoke, single banks of haze and smaller crowds
(`CineAir.few`, `CineAir.smoke`). The world is clipped to the space
between the bars. `closeup` paints the figures at 2, 3
or 4.5 times their size in play (`SpriteCache.closeup`), so a face that
fills the screen is sharp; a negative value fixes it for a shot that
moves in.

`stage.siege` calls `Background.d_bg` with `cached = false`: its cache of
the skyline, inside the stage's own, would show a camera move late.

| file | content |
| --- | --- |
| `intro.gd` + `intro_city`, `intro_fall`, `intro_fort` | timeline, sounds and captions; shots 1-5, 6-10, 11-14 |
| `defeat.gd`, `evac.gd`, `extraction.gd`, `transmission.gd` | the others; `CineExtraction.MOODS` is the light of each tier |
| `cast.gd` | people and dead: `soldier`, `zombie`, `puppet` (a body posed limb by limb for acting), `runner`, `spurt` |
| `vehicles.gd`, `sets.gd`, `air.gd`, `titles.gd` | vehicles; streets and skies; rain, fire, smoke, dust; captions, cards, logo |
| `radio.gd` | the siege's radio panel on the clock of the cinematic |

**Rehearsal.** A new shot brings figures and plates nobody has painted.
`Cine._look_ahead` plays the scene up to 6 s ahead on a dry stage with a
copy of the state: missing frames (`SpriteCache.later`) and plates
(`CineStage.jobs`) are listed and painted, a few ms per frame and one
plate at most. Scene code that speaks checks `Cine.rehearsing`. Crowds
use few faces (`CineCast.crowd`) and every other frame of the walk.

**Opening.** The screen before calls `Cine.prepare(name, params)`
(`main.gd`, `_prepare_cine`: title and end screens the intro, command the
evacuation, a cleared wave its transmission; never during a fight, so
the defeat is not prepared). That compiles the shaders (`shader_warm.gd`) and paints the
first 3 s one job at a time, resting four times as long after each, with
at most about 28 MB of scenery; `forget_prepared` lets it go. It starts
once the title or end scene has been in view for a second (`settled()`)
and stops for 1.5 s after any input, so buttons and hover never wait for
a large picture. A page at
another scale than the cinematic (phones) paints on `SpriteCache`'s shelf,
taken over when the scale changes at `Cine.started`.

What is still missing at `play` is painted behind a dark screen with the
clock held: SKIP works from its first frame and after 0.4 s a radio dial
moves (`CineTitles.waiting`). Then the scene is drawn under the dark for
a few frames, so first uses of shaders and textures are not seen, and on
"auto" a machine too slow for the graphics level steps down there. After
`MAX_WAIT` (2.2 s) the picture comes up whatever is missing, and the rest
fills in (`CineStage.fill`).

`Cine` must not name `Prewarm`: that closes a circle of scripts which the
engine frees twice at exit.

**Canvas2D** (`cine/canvas2d.gd`) is the immediate-mode twin of
VecCanvas, for lettering and panels: the same Canvas 2D names, drawn
every frame into canvas items. Gradients go through a colour strip and
`canvas2d.gdshader`; `multiply` / `lighter` composites and rect clips
switch to a new segment item; text uses DejaVu Sans Mono at screen
resolution, with a glow from outlines and `letter_spacing`; inline emoji
come from `CineIcons`. `ctx.blit(frame)` and `ctx.group(key, painter)`
keep static pieces cheap.

Tests: `tests/test_cine.gd` (every cinematic to its end with no script
error and one `on_done`; skips; extraction tiers; supply drop; graphics
levels; opening, its cap and SKIP; preparation; plates released). They await frames, as the layers draw
at the end of one.
Tools: `tools/cine_capture.gd` saves a frame every N ms of a cinematic
(`--name --every --from --to --out --params --lang --quality`, `--run 1`
to play it and print the slow frames); `tools/cine_canvas_check.gd`
draws a Canvas2D test card. In the web build `?cine=<name>&at=<ms>`
plays a cinematic on load and publishes `window.dpCine`
(`{fps, t, level, black, cpu}`; cpu = ms of script per frame);
`?cinestats=1` publishes it for cinematics reached by playing.

## 12. Siege

**Game state.** `Game.state` is the React `gs`, field for field
(`Ent.mk_gs`, `sim/entities.gd` = `src/entities/*`). The save is the
React save object (persistence.js, `v: 3`): `Game.snapshot` /
`Game.restore` are `saveGame` / `loadGame`. `ReactImport` copies the
React build's localStorage (`dead-perimeter-save-v3`, `dp-records`,
`dp-lang`, `dp-music`) into `user://` once, on the web, when the Godot
side has none (same origin on GitHub Pages). New ids start past every
id of a loaded save (`Rng.bump_uid`); turrets loaded without `y` get
the emplacement height (the React load left it undefined).

**Data.** `tools/data-to-godot.mjs` turns every exported value of
`src/data/*.js` into a constant of `data/tables/<module>.gd`;
`data/d_<module>.gd` (`DWeapons`, `DDifficulty`, `DWaveMods`, …)
extends it with the module's functions ported by hand, so
`DWeapons.WPN` and `DWeapons.wbase()` sit side by side.

**Simulation** (`sim/siege.gd` = `update/siege.js` + the wave start and
siege controls of `DeadPerimeter.jsx` + `update/zoom.js`). It runs on
`gs.simNow` in fixed steps of 1000/60 ms (`Siege.step`): the React loop
moved bullets once per frame at 60 fps, so the numbers are the same.
2× = two steps per tick; pause = none. All randomness goes through
`Rng` (seedable, `Rng.seed(n, true)` also restarts ids) so a seeded wave
replays exactly; the radio picks its lines with its own generator and
runs its cooldowns on the wall clock, as React did. Sounds are the
React `soundQ` dicts (the screen hands them to `Audio.play_all`), radio
lines go through `Radio.push_radio` (`sim/radio.gd` = `audio/radio.js`,
voice by `Audio.speak`). Mid-wave events: `sim/siege_events.gd`; wave
report and records: `sim/report.gd`.

**Drawing.** `SiegeView.draw_world` keeps the React order (backdrop,
fort, per lane back to front: dead then live zombies, humans, soldiers,
barricades; turrets, effects, bullets, event, condition, marker).
Bodies, corpses, guns, melee weapons, zombies, the fort and barricades
are cached frames (`SpriteCache`); the arms of soldiers and survivors
are drawn live as in React (`LivePaint`: the limb and blob shading of
`paint.gd` done per pixel by `render/actor.gdshader`, outline as an
anti-aliased polyline), so a gun recoils, tilts for a reload or a blade
swings without rasterising anything per frame. Gradients of glows and
flashes are `GradientTexture2D`s made once (`Fx`). `Prewarm` spreads the
rasterising of a wave's frames over idle frame time (the command center
queues the next wave). Backdrop and fort: §4.2. Light, shadows,
effects and graphics levels: §4.1.

**Screen** (`ui/siege_screen.gd`): world, HD pass, HUD (`ui/hud.gd` =
`render/hud.js` + the event banner and radio panel), and the control
bar that sat under the React canvas (retreat / squad chips / advance /
pause / speed / zoom) in the bottom 30 px of the view. Placement of a
barricade or turret is the same screen in `mode = "placement"`.
`Hud` draws the bar on top, the radar, the radio panel, the wave-cleared
band, the pause overlay and the placement hints (`d_pause`, `d_placement`)
from the parts in `HudKit` (`ui/hud_kit.gd`: plates, bars, key caps,
icons, faces, the grade stamp), straight on the CanvasItem: plates are
style boxes and icons are cached textures, so a frame rasterises nothing.
Emoji in canvas text are drawn by `RichLine` with the icons of
`ui/icons.gd` / `ui/icons_siege.gd`.

**Flow** (`scenes/main.gd`): BEGIN → `Cine.play("intro")` → command;
DEPLOY → `Siege.start_wave(Game.state)` → `SiegeScreen`; its
`ended(phase)`: `"management"` → save → command (a queued transmission
plays first: `Cine.play("transmission")`, then
`Transmissions.apply_drop`); `"gameover"` → clear the save →
`Cine.play("defeat")` → title; `"vaccine-briefing"` (wave 30 cleared) →
saved, back to command until the finale stage takes it.

**Hand-off to the command center (stage 3).** Replace `CommandStub`
with the real screen: it reads and edits `Game.state` like the React
panels edit `gs`, and asks main.gd for `deploy_requested`,
`build_requested(kind)` (placement) and `title_requested`. Useful
helpers: `Siege.wave_intel(wave, mod)` (waveIntel),
`Siege.ensure_next_wave_mod(gs)`, `SiegeScreen.can_build(gs, kind)`,
`DQuests.turret_materials/heal_cost`, `Prewarm.queue_siege(gs)`. After a
wave the results are in `gs.lastWaveReport` (grade, wall damage, losses,
kills, time), `gs.lastFoodReport`, `gs.lastConvoy`, `gs.lastSupplyDrop`,
`gs.reserve` (survivors brought in) and the radio log
(`Radio.radio_log()`).

**Tests** (`tests/test_siege.gd`): spawn counts per wave and condition,
human waves, wave-clear ammo, perks / skills, XP and levels and the wave
report against the React modules (`fixtures/siege_ref.json`), rations,
determinism of a seeded wave, boss, raids, clicks / zoom, the save
round trip with the React shape and the React-save import.
`node tools/web-smoke.mjs` plays wave 1 in the exported build;
`--perf <wave> --only perf [--nofx 1]` measures a crowded wave
(`window.dpTest`).



## 13. Command center

The HTML screens of the React build around the canvas, as Control
pages: `CommandScreen` (`ui/command_screen.gd`, `scr === 'management'`
with RadioLog, CompactPanel, ReportCard, Face), `ExpeditionScreen`
(`ui/expedition_screen.gd`, the expedition screen with `CityMap` and the
sortie result panel) and `EndScreen` (`ui/end_screen.gd`: `briefing`
= vaccine-briefing, `victory`, `gameover`).

**Rules** live in `sim/`, React names kept: `Command` (the handlers of
DeadPerimeter.jsx: recruit, repair_wall, build_workbench, craft,
build_research_lab, start / cancel_research, bench_soldier,
activate_reserve, evac_plan / apply_evac, heal_soldier,
upgrade_soldier, equip_gun / equip_melee, learn_skill, ask_vols,
sortie_ammo_cost, and `launch_sortie` = the stash side of playMission),
`Quests` (update/quests.js), `Faction` (update/faction.js: trade,
envoy, assault_outcome), `Volunteers` (update/volunteers.js), and in
`data/`: `DCity.city_dests / today_of / apply_city_visit`,
`DQuests.side_job`. A handler returns whether it changed anything; the
screen then saves (`Game.save_game`) and rebuilds, as each React handler
called saveGame and setUi. `Report.report_rows` gives the rows of any
report (wave, sortie, campaign).

**Pages.** `CUI.page(host, max_w)`: a scroll container, the column
centred, `max_w` its width. Around it, strips that do not scroll. In the
command center: on top the stash, the wave and the section tabs (a dot on
a tab: something waits there; left out below 480 px of height), at the
foot EXPEDITION and DEPLOY. Pieces (`ui/cmd_ui.gd`): `section`, `card`,
`note`, `grid`, `flow` (flex-wrap rows), `bar`, `btn` / `sbtn`
(`RichButton`: a Button whose face is a text block), `report_card`,
`radio_log`, `compact_panel`, `donate`; `fs()` and `touch_h()` give the
print and button sizes of a small page. Text with emoji is a `Rich` block
(`ui/rich.gd`, a RichTextLabel with the emoji as inline icons), plain text
a Label. `Face` (`ui/face.gd`) is the portrait with scanlines, a ring in
the state's colour and a tag. Icons of these screens:
`ui/icons_command.gd` (looked up by `Icons`; `Icons.id_of` ignores
U+FE0F; ⏱ ⏳ ⛽ are drawn as icons too).

**Rebuilds.** After an action the command center rebuilds only the
sections whose content changed: `_slot(id, shows, make)` keeps a hash of
everything the section shows and calls `make` when it differs. A new
value on a section must be added to its `shows`. What depends only on
the stash (can this be paid?) is a `_gate(button, can, tip)`, checked
again on every build without rebuilding. Scroll and focus stay. A rich
wave-7 page takes about 70 ms natively when all of it is rebuilt, 10-28 ms
after an action, 1 ms when nothing changed; `rebuilt` counts the sections
of the last build.

**City map** (`ui/city_map.gd`): places, districts and roads at the
coordinates of CityMap.jsx. The town under them (blocks, hills with
contour lines, river) is painted once per size; the rest is the Control's
draw list: roads, the way to the chosen place, the fort, places with risk
ring and pips, infestation halo, loot bar, visits, job markers. Names look
for a free spot around their place (`_label`, `labels`). Below 560 px the
map is almost square, so that the places stay a finger apart; a click
emits `picked(i)` (index into `city_dests`). The result of a sortie shows
the stretch around the place in `MapBand`, as high as the report leaves
room for.

**Flow** (`scenes/main.gd`): command → EXPEDITION → `ExpeditionScreen`
→ LAUNCH → `SortieBridge.start` → result panel → BACK; DEPLOY on either
→ siege; barricade / turret → placement; evac → `Cine.play("evac")` then
`Command.apply_evac`; wave 30 cleared (or a loaded save in
`vaccine-briefing`) → briefing → MOVE OUT → `SortieBridge.start_finale`
→ the save is cleared → `Cine.play("extraction")` → victory; defeat →
`Cine.play("defeat")` → game-over stats; TRY AGAIN / NEW OPERATION →
a new run (intro).

**Sortie hand-off** (`ui/sortie_bridge.gd`). When a class
`SortieScreen` exists: `SortieScreen.start(gs, party_ids, dest_id,
mags, opts)` (static, or an instance method) returns the screen,
`opts = {assault, dest (the city_dests entry), quests}`; the screen
emits `finished(result)` with finalizeMission's result (outcome, reward
{…, foodCost, returnedAmmo, lootLost, gear, levelUps}, recruit,
destName, discovered, compact, quests, report, record) and does the
stash side (`Command.launch_sortie`) and the bookkeeping
(`DCity.apply_city_visit`, `Faction.assault_outcome`,
`Quests.complete_after_sortie`, `Report.submit_record`, save) itself.
Likewise `FinaleScreen.start(gs)` → `finished(result)` (finishVaccine
Campaign + `report`). Until they exist the bridge plays stand-ins (a
quiet sortie with the real launch costs and bookkeeping; a gold finale).

**Tests** (`tests/test_command.gd`): every handler, the Compact
prices and purchases, volunteers, job offers / texts / delivery /
clearing, city destinations and a visit against the React modules
(`fixtures/command_ref.json`, `node tools/compare/command-ref.mjs`,
which runs the React modules and copies of the JSX handlers on one fixed
state); launch costs; every screen builds; the glyphs of every screen in
EN and IT; the screen flow through main.gd (workbench, lab, research
ticking and finishing across waves, crafting with its bonus, deploy and
back, expedition → result → command, evac, jobs and the journal, a
Compact purchase, game over → try again, briefing → victory).
`tools/screens_shot.gd` saves any of the screens at a prepared state
(`--state rich|late|new|save:<React save.json>`, `--dump` writes that state
as a React save for side-by-side shots). `tools/web-smoke.mjs` now walks
the command center in both languages, an expedition and its result, and
the three end screens (`window.dpTest.screen`), and logs the page build
time.

## 14. Sortie

The side-scrolling missions and the finale acts, ported from
`update/mission.js` (engine + render), `cityMission.js`, `rooms.js`,
`depth.js`, `levels.js`, `moves.js`, `missionExtras.js`,
`objectives.js`, `expedition/missionFinish.js`, `report.js` (sortie and
campaign parts), `vaccineCampaign.js`, the render modules of the same
names and the mission parts of DeadPerimeter.jsx.

**Simulation** (`sim/sortie/`, React names kept): `Mission` (mk_mission,
update_mission and its helpers, resolve_trade), `Depth` (the depth band,
fork median, cover, `at_depth`), `Levels` (followers and rescued
civilians on stairs and ladders), `Rooms`, `CityMission` (the seeded
street, barricades, the van), `Assault` (the Compact garrison and
armory), `MissionExtras` (conditions, cache / nest / SOS, car alarm),
`Moves` (roll, grenades, reload, swap, melee on demand, hitstop / slow
motion / shake), `Objectives`, `SortieReport` (stats, grade, records key,
campaign report, report rows), `MissionFinish` (finishMission and the
finalize chain: `DCity.apply_city_visit`, `Faction.assault_outcome`,
`Quests.complete_after_sortie`, `Report.submit_record`),
`VaccineCampaign` (acts, carrier, checkpoints and counted retries,
act failure, tier), `SortieWorld` (MISSION_W). A mission is a Dictionary
with the React fields; the screen steps it in fixed 1000/60 ms steps on
`m.simNow` (bullets move once per step, as once per frame at 60 fps),
scaled by `Moves.juice_step`. Objects are compared by identity
(`is_same`) where the React code compares references (ladders,
platforms). `Js.rnd` is Math.round (halves up). `Rng.seed_mulberry(s)`
makes `Rng.rand()` the mulberry32 stream that the reference script puts
in place of Math.random, so a seeded street lays out exactly as in React.

**Drawing.** Three world layers over the camera: `MissionBack`
(Canvas2D: the baked scenery of §4.2, then flames, lamps, door lamps,
barricade gates, the goal beam, the flashlight's beam, hazards);
`MissionActors`
(a CanvasItem: corpses, then everything in the band sorted by depth;
actors through the siege painters placed by `Depth.at_depth`, props as
SpriteCache frames painted once by VecCanvas and keyed by what changes
their look; live arms as in the siege); `MissionFront` (Canvas2D:
effects including the grenade blast, bullets, grenades, prompts, the
SOS timer, the van sign). Then the HD pass (`MissionLights` =
missionLights, through `Lighting.apply`), the radio panel
(`Hud.d_radio_subtitle` at y 122), `MissionHud` (`HudKit` parts on a
layer of its own: the HUD bar,
route bar, objectives and toasts, moves panel, checkpoint banner, trade
dialog, end overlay with the grade box, pause panel; the radio log is
drawn over it while paused). Sortie emoji not covered by the other icon
sets: `ui/icons_sortie.gd` (🚐 🚪 🚨 🤸 ⛓; ⌛ uses the hourglass).
CineIcons falls back to the UI icons, so Canvas2D text shows every
emoji the UI knows.

**Screen** (`ui/sortie_screen.gd`). `SortieScreen.start(gs, party_ids,
dest_id, mags, opts)` = playMission: the stash side is
`Command.launch_sortie`; `dest_id` is a location id or `opts.dest` the
`city_dests` entry; `opts.free` (dev) skips the day's slots and
rations. It returns the screen or null, and emits `finished(result)`
with `MissionFinish.finalize`'s result (outcome, reward, recruit,
destName, discovered, compact, quests, report, record) after saving.
`SortieScreen.start_vaccine(gs, mags)` (and `FinaleScreen.start(gs)`,
what `SortieBridge.start_finale` calls) plays the three acts: the act
end shows ADVANCE / COMPLETE EXTRACTION / END CAMPAIGN, a failed act
(wiped, or the vial lost where it had to be kept) RETRY FROM
CHECKPOINT / ACCEPT THE OUTCOME; at the end `finished(result)` carries
finishVaccineCampaign's result + `report` + `party`, with gs.phase
"victory" (main.gd clears the save and plays the extraction). Input:
A/D, W/S, Space or mouse held (below the HUD bar), C, E, Shift, G, F,
R, Q, Y/N in the trade dialog, Esc pause; touch: the thirds of the view
(left / fire / right) and the button strip in the gutter under the
street (▲ ▼ C 🚪 🤸 💣 🔪 R ⇄ ⏸ 🔊). Shake is off when the browser asks
for reduced motion. Ambience: wind outdoors, room tone indoors.
Music: `sortie` / `finale` with sortieHeat. The first frames after a
start rasterise the street's frames (`Prewarm`), up to 1.5 s.

**Dev entry.** `?sortie=<location id>` in the web build's address (or
`compound`, `finale`) starts a new run straight into it with the first
three soldiers (`window.dpTest = {wake: true}` wakes every zombie;
`{hide: "back,actors,front,hud"}` hides layers for perf checks). The
page publishes `window.dpSortie` (fps, worst frame, script ms, state,
position, room, doors, ladders, grenades...). Natively:
`tools/sortie_shot.gd` (`--dest`, `--case <fixture case>`, `--steps`
JSON: hold keys for a time, teleport, wake, enter a room, go upstairs,
end; `--fps N` counts frames).

**Tests** (`tests/test_sortie.gd`): nine seeded setups (city streets of
each size with night / horde / SOS, the Compact assault, pool
destinations of each risk, the hospital and rooftop acts) against the
React modules, every field of the layout, the dead, pickups,
containers, rooms, hazards, survivors and the party
(`fixtures/sortie_ref.json`, `node tools/compare/sortie-ref.mjs`), and
the same scripted end through the report and the finalize chain
(resources, soldiers, reserve, city, armory, Compact, jobs); then depth
tolerances, cover, bites, roll i-frames, grenade fall-off, followers
climbing up and down, rooms in and out, leaving by the van, and the
finale's checkpoints, retries and vial rules. `tools/web-smoke.mjs`
plays a sortie out and back to the van.

**Numbers** (this container, software rendering): natively at
1800×1060 a woken street runs at 26 fps and the Compact assault at 20
(the wave-7 siege: 18) with 3.5–6 ms of script per frame; in Chromium
with SwiftShader at 1280×754, 15–16 fps (the siege in the same run:
13), 7 ms of script.

## 15. Small screens and touch

`ScreenFit` (`ui/screen_fit.gd`) decides the logical view; `main.gd`
applies it on every resize (deferred: the window is still applying its
own size) and screen change. Normally 900×530, scaled. On a window
smaller than that the pages (title, command, expedition, end screens)
get the window in CSS pixels as their view and reflow as the HTML did:
below 600 px headers stack, paddings shrink and `CUI.reflow` wraps lines
that would not fit. The siege and the sortie keep the canvas; when a
finger is the main pointer the view grows by the part of the window the
canvas leaves free, and `TouchPad` (`ui/touch_pad.gd`) puts the screen's
`touch_buttons()` there: under it in portrait, on both sides in
landscape. Every finger counts (walk with one, fire or press with
another). Without that room the bar inside the view stays.

Upright the picture is too small for its own HUD, so `TouchPad.panel`
gives `PhoneHud` (`ui/phone_hud.gd`) the room under it, 600 units or
more, when the buttons still get theirs (4 to 6 a row): wave, wall, ammo,
boss; place, road, health, rounds, objectives, party; the radio. The
screen is told with `hud_outside(on)` and leaves the band out of the
picture; banners in it are then drawn twice as large. Both views take
their texts from `Hud` and `MissionHud` (`night_text`, `radio_line`,
`route_at`, `ammo_text`, `objective_line`, ...).

On a small page the print is larger (`CUI.fs`) and buttons are at least a
finger high (`CUI.touch_h`). The key hints of the sortie are left out next
to touch buttons.

Pages scroll by dragging, also from a button. Keys go through
`ui/keys.gd`: the letter on the key as in React, its position on
layouts without Latin letters. Keys held when the window loses the focus
are let go. In placement ← → / A D move the ghost and Enter builds.
The graphics level (`Settings.graphics`) has a button next to MUSIC on
the title and in the command center: auto, high, medium, low.

## 16. Whole runs and parity

`tests/bot.gd` is a scripted player (styles: careful, reckless,
homebody, shepherd, escort, idle); `tests/campaign.gd` plays it on
`main.tscn` from BEGIN to an end screen and checks every day: numbers in
range, no broken text, the save loading back unchanged.
`godot/tools/campaign.gd` runs many of them (styles, seeds, language,
finale steered to a given ending, going on from a save) and reports what
was seen, script errors, strings without Italian and memory.

`tools/compare/campaign-ref.mjs` plays the same policy on the React
modules. With `--replay 1` both draw from the same random stream, and a
run agrees on every day in every number, kills and random draws
included, up to the ending. `--sorties N` compares single sorties;
`--trace` and `--siege` print the steps to find where two runs part. Keep it that way: a
change to the simulation that shifts a draw shows up in
`tests/test_play.gd` (`fixtures/campaign_ref.json`, written by
`--fixture 1`).

Where the Godot build differs from React on purpose:

- soldiers shoot the targets of their own lane first (the sign of the
  lane bonus in `siege.js` sends them to the other lanes);
- crate runners and the like are picked with a fair shuffle, not a sort
  on a coin toss;
- a transmission not yet seen and the briefing after wave 30 survive
  closing the page (React lost the supply drop, and the wave);
- the radio picks its lines with a generator of its own.

The runner awaits tests that need frames, and fails a test that leaves a
script or engine error behind (`expected_errors` lists wanted ones).
