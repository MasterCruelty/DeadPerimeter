# Dead Perimeter — Godot port

The game is being rebuilt in **Godot 4.7.1** (GDScript, Compatibility
renderer), stage by stage. The React game in `src/` stays the published
one until the port reaches parity; meanwhile every push to `main` also
publishes this build at **https://mastercruelty.github.io/DeadPerimeter/godot/**.

What works today: title screen (English / Italian, music switch, field
manual, donate link), the cinematics, the sound, save / continue (a save
of the React build at the site root carries over), and the siege: every
wave with its conditions, events, mini-bosses and raids, the HUD, the
HD light pass and barricade / turret placement, between waves a minimal
command center. The full command center, city, sorties and finale
follow in the next stages (see [`CODE.md`](./CODE.md)).

## Open and run

- Editor: open `godot/project.godot` with Godot 4.7.1 and press F5.
- Command line: `godot --path godot`

The window opens at 1800×1060; any size works (the 900×530 view scales
to fit, keeping its aspect).

## Test

```bash
godot --headless --path godot --import            # once, on a fresh checkout
godot --headless --path godot -s res://tests/runner.gd        # all tests
godot --headless --path godot -s res://tests/runner.gd -- test_i18n   # one file
npm run test:tools                                # the dictionary converter
node tools/web-smoke.mjs                          # the web build in Chromium
```

The runner prints `ok` / `FAIL` per test and exits with the number of
failures. The smoke test serves `dist/godot/` on localhost, boots it in
headless Chromium (SwiftShader WebGL2), clicks through the title screen
and fails on any console error; screenshots go to `smoke-out/`.

## Export

```bash
tools/export-web.sh            # → dist/godot/ (index.html, .wasm, .pck, .js)
python3 -m http.server -d dist/godot 8000   # play it at http://localhost:8000
```

Needs the 4.7.1 web export templates (`web_nothreads_*.zip`) installed.
The Web preset is single-threaded (no SharedArrayBuffer, so no special
headers: GitHub Pages can serve it) and uses the Compatibility renderer.
A desktop **Linux** preset exists too (needs the Linux templates).

## Translations

The dictionaries stay in `src/i18n/it/*.js`, shared with the React game.
After changing them run `npm run i18n:godot`, which rewrites
`godot/i18n/translations.json`; CI fails if it is stale.

## Third-party files

| File | What | Licence |
| --- | --- | --- |
| `fonts/LiberationMono-*.ttf` | Liberation Mono 2.1, the UI font (metric-compatible with Courier New) | SIL OFL 1.1, `fonts/LICENSE-Liberation.txt` |
| `fonts/DejaVuSansMono*.ttf` | DejaVu Sans Mono, fallback for symbols (arrows, stars, dingbats) | Bitstream Vera licence (DejaVu changes public domain), `fonts/LICENSE-DejaVu.txt` |

Everything else — characters, weapons, icons, backgrounds — is drawn by
our code. Emoji are not shipped as a font: `ui/icons.gd` draws them.
