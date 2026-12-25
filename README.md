# Dead Perimeter

> A 2D side-scrolling **zombie siege survival** game made in Godot, played in the browser.
> Hold **Fort Omega** for **30 waves**. Every third day, send squads into
> the ruined city to scavenge, take jobs from the survivors at the fort, deal
> with — or wipe out — a rogue military faction, and finally carry the
> vaccine out in a playable three-act finale.

![Engine](https://img.shields.io/badge/engine-Godot%204.7.1-blue) ![License](https://img.shields.io/badge/license-MIT-green)

**▶ [Play in the browser](https://mastercruelty.github.io/DeadPerimeter/)** — no install needed. Progress is saved in your browser.
The first visit downloads about 17 MB; it needs a browser with WebGL 2.

![Title screen](docs/screenshots/title.jpg)

| | |
| --- | --- |
| ![Siege](docs/screenshots/siege.jpg) | ![City map](docs/screenshots/city-map.jpg) |
| **Siege** — three lanes, radar, wave conditions, radio events | **City map** — 17 places that remember infestation and loot |
| ![Sortie](docs/screenshots/sortie.jpg) | ![Room](docs/screenshots/room.jpg) |
| **Sortie** — a street with depth: line up to hit, loot, get back to the van | **Rooms** — press E at a door: apartments, clinics, storage, armories |
| ![Compound assault](docs/screenshots/assault.jpg) | ![Command center](docs/screenshots/command-center.jpg) |
| **Assault on the Northgate Compact** — soldiers, not zombies | **Command center** — survivors' jobs, main story, journal |
| ![Italian title screen](docs/screenshots/italian-menu.jpg) | ![Italian sortie](docs/screenshots/italian-sortie.jpg) |
| **English / Italiano** — pick the language on the title screen | **Fully translated** — HUD, missions, story and radio voices |

---

## The game

Every day has two halves: **the siege** at night, and **the command
center** during the day, where you spend resources and skill points
before the next wave. Squads go into the city only on **sortie days**:
the first after wave 1, then every 3 waves (before waves 2, 5, 8 … 29).
The days in between are for the fort: build, research, heal, repair the
wall, craft, recruit, call the evac and trade with the Compact. The
command center shows when the next sortie window opens.

### Ways to play
- **Campaign**: thirty waves, then the vaccine run.
- **Endless**: opens once you clear wave 30. Start it from the title, or
  stay at the wall with the squad you have instead of leaving with the
  vaccine. Past the thirtieth wave the dead get tougher every night.
- **Daily challenge**: ten waves with three rules set by the date, two
  against you and one in your favour, the same for everybody. It keeps
  the best score of the day.
- **Starting bonuses**: one per run, opened by what you have done over
  all your runs (waves cleared, kills, silent kills, medals, a finished
  campaign or challenge).

Each mode has its own save.

The first run opens with a **training**: the orders of the first wave one
at a time, then the command center and the first sortie. Every step can
be skipped, and the manual starts it again.

**Medals**: twelve challenges, such as a wave without damage to the wall
or a sortie without a shot. The first time you get one it is kept over all
your runs, and some starting bonuses open with a number of them.

### The siege
- Hold the wall across **three depth lanes** with up to 6 soldiers, a
  rooftop sniper, machine-gun turrets and barricades. Zoom in on the
  fight with the mouse wheel.
- Waves come in surges with short lulls. **Wave conditions** change the
  night: fog, moonless night, runner stampede, heavy assault, spitter
  pack.
- The waves come in fives: a quiet one, three that grow, then the peak
  with the boss.
- Three of the dead do not just walk up to the wall. The **climber**
  (from wave 4) goes over barricades and up the wall, where only men
  close to it can shoot him down. The **bomber** (from wave 6) blows up
  whatever is around it, the other dead included. The **digger** (from
  wave 8) passes under the barricades and comes up at the wall; mines
  and spike pits find it below.
- A wall that wears down, a bomber or a digger leave a **breach**: the
  wall loses HP as long as it is open and what gets in eats supplies.
  `B`, or a click on it, sends a man to close it with 4 materials.
- A named **boss** shows up every 5th wave, each with a move of its own
  and a way to beat it: the Butcher throws a hook down his lane, Goliath
  charges through barricades, the Warden hides behind a shield, Mother
  calls the dead until she is hit in the belly, the Ox runs at the wall
  and a barricade brings him down. Get it right and the boss is stunned.
  The command center tells you how the day before.
- **Traps** to lay before the wave: barbed wire, spike pits, mines and
  floodlights that cancel fog and night on their stretch of road.
- **Orders** to the selected soldier or to everybody: hold (they stay
  put and fire only at close range, for 30% more damage), focus fire on
  one enemy, fall back to the wall.
- **Radio events** mid-wave: cover a survivor running for the gate, or
  send someone out for a parachuted supply crate.
- From wave 4, every 5 waves, **armed survivor gangs** attack instead of
  the dead. The command center warns two days ahead. A barricade stops
  most of a bullet, and a **smoke canister** hides the squad from gunmen
  and spitters for a few seconds.
- The rooftop sniper goes for bosses, brutes, tanks, spitters and gunmen
  first, and keeps the last rounds for them.
- **Fort upgrades**, three levels each: wall plating, turret mounts,
  gunsmith, a ward where the wounded recover overnight and the **store
  room**. The store has a limit for everything: what does not fit is lost.
- Three **difficulty levels**, chosen on the title screen: Recruit,
  Soldier, Veteran.
- Ammo, food and wall HP carry over: the run is an economy as much as a
  shooter. Holding the wall burns more ammo than Command sends after
  most waves, so the stash only grows if you go out and get it. On days
  without sorties a **Command convoy** adds half the wave's ammo again,
  25 food and 10 materials — still short of what a wave burns.

### Sorties into the city
- A **city map** of 17 places in five districts. Each keeps its
  **infestation** (it grows; killing thins it), **loot left** (what you
  take stays taken) and whether you've **discovered** it yet. Far places
  cost more food and take two sortie slots.
- A sortie day has **3 sortie slots** (4 with the radio room); the other
  days have none. Places keep changing every day, so after three days
  the dead have spread a little and the shelves have restocked a bit.
- A sortie is a **side-scrolling mission** played live with up to 5
  soldiers (the others follow as AI). The street has **depth**, like a
  beat-'em-up: walk across it with `W` / `S`. Shots, bites and blows
  only land when lined up, and wrecked cars stop bullets. The street
  has 2–4 buildings with upper floors, stairs and searchable
  containers; the squad takes the stairs after you and lines up on the
  floor. Doors in their back
  walls lead to **rooms** (press `E`): apartments, offices, clinics,
  storage and arms lockers, each with its own dead and better loot.
  Some streets are blocked by a **chained barricade**: find bolt cutters
  or tear it down (loud — it draws a pack). There's no finish line:
  **walk back to the van** when you've had enough. Deeper means richer
  loot — and a longer way home.
- The longer you stay, the more the street **wakes up**, and shots make
  it faster. There are four stages: at each one what you pick up is worth
  20% more, and larger groups keep coming.
- Civilians don't go on sorties. When fewer than two soldiers are fit
  to go, **ask for volunteers**: each civilian in the squad says yes or
  no (same answer all day, a new chance the next). Volunteers keep
  their civilian HP, aim worse and tire sooner.
- Armed survivors and Compact soldiers react like soldiers: they wake
  up when you come within their range, answer fire when shot from afar
  and alert each other.
- **Sneak** (`X`): the sleeping dead look one way and turn round now and
  then. Stay out of their sight and a blade from behind kills without a
  sound; a shot wakes the street.
- Leave **right away or at night**: in the dark there are more of them
  and more to take, and you set out already sneaking.
- Some jobs run against the clock: a street about to be **bombed**, a
  **supply crate** others are coming for.
- Daily twists: night raids, hordes, picked-over places, side objectives
  (crack a military cache, burn a nest, answer an SOS), car alarms,
  traders and bandits.
- The lead soldier can **roll** out of a bite (a moment of
  invulnerability, costs stamina; across the street too), throw
  **grenades** (two per sortie, more in containers and storerooms;
  `W` / `S` lob them toward the back or the front; the blast wakes the
  street),
  **reload** by hand, sling the gun for the **melee** weapon and swing
  it at will. Hits land with a short freeze, guns kick the camera and a
  boss going down slows time for a moment.
- Ammo on a sortie is the magazines you packed. When a gun runs dry the
  soldier switches to a melee weapon or the knife — and swinging costs
  **stamina**.
- The HUD lists the **objectives**: the main goal, the job you took at
  this place and the side objective, with live counters (garrison left,
  SOS time left) and a check mark when one is done.
- Every sortie ends with a **report**: time against par, kills,
  accuracy, damage taken, losses, side objective, loot, and a grade
  from S to C. The best grade for each place is kept as a record. Each
  siege wave and the finale get a grade too.

### Soldiers and gear
- Rescued **civilians** join the reserve and are there to be brought to
  safety: call the **helicopter evac** from the command center once
  three are waiting, for supplies in return. Civilians moved into the
  squad help hold the wall.
- **Found guns** (AK-47, MP5, .357 Revolver, Hunting Rifle, Double
  Barrel) and **melee weapons** that wear out (bat, machete, fire axe).
  Spares go to the **armory**.
- Soldiers who fight side by side become **mates**, then brothers in arms,
  and hit harder when close to each other. **Morale** moves aim and reload
  a little: a death weighs on everybody, most of all on the mates.
- Every soldier has a **role** with an ability to use in sieges and on
  sorties: the **medic** heals who is close by, the **engineer** mends the
  wall and opens barricades, the **gunner** suppresses, the **scout** marks
  the worst enemies. Arm band and pack show the role; its helmet or hat
  comes at level 3 and the full kit at level 5, at the fort and on sorties.
- Soldiers earn **XP and levels** (up to 10) and spend skill points on
  Marksman, Fast Hands, Toughness, Brawler and Endurance.
- A **workbench** (per-soldier perks, crafting) and a **research lab**
  (fort-wide upgrades) are built with materials. Past the common research
  the lab takes one of two ways, **firepower** or **fortification**: the
  first project started closes the other for the rest of the run.

### Survivors and story
Three survivors at the fort — **Dr. Elena Reyes**, **Sgt. Marcus Hale**
and **Jun Park** — hand out jobs: recover an item, rescue someone, clear
a place, hand over supplies. Their **six-step main story** unlocks
permanent upgrades: an infirmary, a radio room (+1 sortie on sortie
days), a generator, faster research, a veteran rifleman, and a better
shot at the finale. The **journal** keeps track.

Some mornings bring a **decision**: a stranger with a bandaged arm, a
convoy asking for ammunition, a family at the gate. What you choose costs
something now and may come back days later.

### The Northgate Compact
The radio room's first catch is a broadcast from **National Guard
deserters** who walled off a depot and declared their own government,
led by **Col. Adaeze Voss**. They're neutral, and the only place to buy
guns.

- **Trade**: any day, from the command center or the expedition screen.
  The first purchase of the day sends an envoy: he eats 4 food on the
  road but takes no sortie slot. Buying raises your standing: better
  stock, then a discount. Everything you pay ends up in their treasury,
  which also grows on its own.
- **Assault**: hit the compound with a squad, on a sortie day. Kill Voss or most of the
  garrison and their armory and treasury are yours — and they're gone
  for good. Fail, and they raid the fort every few days.

The longer you trade, the bigger the prize, and the more you lose by
ending it.

### The finale
Survive wave 30 and the vaccine has to leave the city: **Highway 17 →
Central Hospital → Rooftop evac**, played back to back, with a carrier
who drops the case on death and four endings depending on what (and
who) makes it out. Each act starts with a **checkpoint**: if the squad
is wiped or the vial is lost, retry the act from where it began or
accept the outcome. Retries count against the finale's grade.

From wave 21 the command center can get the run ready, at a high price in
supplies: plates for everybody, care between two legs, more ammunition and
a scouted route.

### Presentation
- **English and Italian**: pick the language on the title screen or in
  the command center (it follows the browser's language the first time).
  Everything is translated, and the radio voices are recorded in both
  languages.
- **Night lighting**: muzzle flashes, flashlights, fires, searchlights and
  the moon light figures and scenery. Four graphics settings (auto, high,
  medium, low) on the title screen and in the command center.
- **Weather**: clear, rain with the fires mirrored in the wet road, or
  snow, at the fort and in the city on the same day. Each cleared wave
  ends at dawn.
- The **fort changes**: cracks and then breaches as the wall gives way,
  and what you bought or built stands on it (plating, guns, ward,
  workbench, lab).
- The **five districts** each have their own lights, shop signs, street
  furniture and landmark on the skyline.
- The dead fall according to what hit them and from where. A leg wound
  makes them stumble, or crawl from then on.
- Everything is drawn by the game's own code: no image files. Dozens of
  outfits for civilians, soldiers and the dead, and every named boss has
  its own look. Each soldier keeps the same face at the wall, on sorties,
  on the radio and in the squad and reserve lists. Every place in the city
  has its own front, rooms and furniture, laid out differently each day.
  Raiders and Compact troopers have human voices, not the zombies'.
- The guns of the title screen's fight are heard under its music, after
  the first click (browsers start audio only then).
- Opening, transmission, evacuation and game-over **cinematics**.
- **Sounds from real recordings**: each gun has its own report and echo,
  in the street and indoors, and a reload that follows the real steps
  (mag out, mag in, charging handle, bolt, pump). Bullets sound different
  in flesh, bile, steel, wood and stone; knife, machete, bat and axe each
  cut or break in their own way. Every kind of zombie has its own voice
  to moan, attack, take a hit and die. Footsteps, doors, fires and wind
  are synthesized by our code.
- **Radio**: every line shows up in a radio panel with the speaker's
  portrait — Reyes, Hale, Jun, Voss, Command or the soldier who's
  talking. Reyes, Hale, Jun, Voss and Command each have their own voice;
  the soldiers share five, three men's and two women's. The lines are
  recorded with Piper, acted to fit the moment (a shout, a wound, a
  loss), and play offline. The
  last messages stay in the radio log (command center and pause).
- **Music**, synthesized by our code: strings, brass, choir, piano and
  drums around one theme. It follows the fight (a surge, a boss on the
  field, the wall about to fall, a chase on a sortie), and every
  cinematic has a score written to its timeline.
  Separate MUSIC switch next to SOUND.
- Auto-save between waves, pause anywhere, touch controls on phones,
  upright or sideways, and a gamepad.

---

## Quick start

Requires [**Godot 4.7.1**](https://godotengine.org/download/archive/4.7.1-stable/)
(standard version).

```bash
git clone https://github.com/MasterCruelty/DeadPerimeter.git
cd DeadPerimeter
godot --path godot            # play; or open godot/project.godot and press F5
```

Tests:

```bash
godot --headless --path godot --import                    # once, on a fresh checkout
godot --headless --path godot -s res://tests/runner.gd    # add `-- test_siege` for one file
```

### Web build

```bash
tools/export-web.sh                     # → dist/ (needs the 4.7.1 web export templates)
python3 -m http.server -d dist 8000     # http://localhost:8000
node tools/web-smoke.mjs                # walks through dist/ in Chromium (Playwright)
```

Every push to `main` runs the tests, exports the game and publishes it on
GitHub Pages (`.github/workflows/pages.yml`). One-time setup in the
repository: **Settings → Pages → Build and deployment → Source: GitHub
Actions**.

### Docker

```bash
docker compose up -d                    # builds and serves it → http://localhost:8080
```

The first build downloads Godot and its export templates (about 1.3 GB).

---

## Controls

**Command center and siege**

| Action | Input |
| --- | --- |
| Select a soldier | Click them, or `1`–`9` |
| Move the soldier / the whole squad | Click a spot in a lane |
| Pan the camera | `←` `→` / `A` `D`, or click the radar |
| 2× speed | `F` |
| Hold / focus fire / to the wall | `H` / `T` or click an enemy / `B` |
| Close a breach | `B` or click it |
| Ability of a soldier | `E` |
| Smoke canister | `G` or the smoke button |
| Zoom | Mouse wheel, `+` / `−` or the 🔍 buttons |
| Pause | `Esc` |
| Place a barricade, turret or trap | Build button, then click a valid spot |
| Skip a cinematic | `Space`, `Esc` or `SKIP →` |

**Sorties**

| Action | Input |
| --- | --- |
| Move along the street | `←` `→` / `A` `D` |
| Move in depth (toward the buildings / the kerb) | `↑` `↓` / `W` `S` |
| Climb stairs or a ladder / go down | `E` at the foot (from the back of the street) or at the top |
| Jump (costs stamina) | `C` |
| Fire | Hold `Space` or the left mouse button (keep holding to back off while shooting) |
| Melee | `F` (automatic when the gun is dry and an enemy is close) |
| Dodge roll (hold a direction, `W` `S` included) | `Shift` |
| Grenade (`W` `S` held: toward the back / the front) | `G` |
| Reload | `R` |
| Swap gun / melee weapon | `Q` |
| Sneak | `X` |
| Ability of the soldier in front | `V` |
| Search a container | Stand next to it until the ring fills |
| Enter / leave a room | `E` at the door (or the 🚪 E button) |
| Get past a barricade | Stand at it to tear it down (loud) — or bring bolt cutters |
| Leave | Walk back to the van |
| Trade dialog | `Y` / `N` |
| Pause | `Esc` |

**Gamepad** (Xbox names)

| Button | Siege | Sortie |
| --- | --- | --- |
| Left stick | Cursor | Move, also in depth |
| Right stick | Pan | |
| `A` | Click: move there, pick a target or a button | Jump |
| `B` | Hold | Dodge roll |
| `X` | Ability | Melee |
| `Y` | Focus fire | Doors, stairs, ladders |
| `LB` / `RB` | Soldier before / after | Grenade / reload |
| `LT` / `RT` | To the wall / smoke | Ability / fire |
| D-pad | Up, down: zoom. Right: 2× speed | Up: swap weapon. Down: sneak |
| `Start` | Pause | Pause |

In the menus the left stick moves the cursor, the D-pad jumps from button
to button, `A` presses and the right stick scrolls. The hints on screen
show the pad's buttons while you use it.

On phones the command center scrolls with a finger, and siege and sorties
have large buttons under the picture, or beside it when the phone is held
sideways. On sorties, touch the left / right third of the picture to walk
and the centre to fire.

---

## For developers

```
godot/
├── core/      settings, languages, saves
├── data/      tables: weapons, zombies, city, quests, faction, rewards, balance
├── sim/       rules: siege, sorties, quests, faction, reports
├── render/    painters of figures, places and effects, lighting
├── cine/      cinematics
├── ui/        screens, HUD, icons, touch controls
├── audio/     player and sound files
├── i18n/      Italian dictionary
├── scenes/    main scene and the flow between screens
└── tests/     tests and the scripted player
tools/         web export, browser checks, sound rendering
```

The rules run in fixed steps on plain dictionaries, apart from drawing, so
whole campaigns can be played and checked without a window. Figures and
scenery are painted by code once, kept as textures and lit on the GPU.
Sounds are rendered from `tools/audio/` into the files the game plays.

See [`CODE.md`](./CODE.md) for the reference: how each part works and how
to change it.

Version 1 was written in JavaScript (React, Canvas 2D). Runs saved with it
carry over.

### Third-party files

| What | Licence |
| --- | --- |
| [Godot Engine](https://godotengine.org/license) 4.7.1, in the web build | MIT |
| Liberation Mono (`godot/fonts/LiberationMono-*.ttf`) | SIL OFL 1.1, `godot/fonts/LICENSE-Liberation.txt` |
| DejaVu Sans Mono (`godot/fonts/DejaVuSansMono*.ttf`) | Bitstream Vera licence, `godot/fonts/LICENSE-DejaVu.txt` |

| Radio lines (`godot/audio/voices/`), recorded with [Piper](https://github.com/OHF-Voice/piper1-gpl) | see below |

The voices, from the [Piper catalogue](https://huggingface.co/rhasspy/piper-voices), and the recordings behind them:

| Voice | Recordings |
| --- | --- |
| Italian: Paola | OHF-Voice, CC0 |
| Italian: Serena | committa/serena-synthetic-it-27h, CC BY 4.0 |
| Italian: Riccardo | LibriVox, from the M-AILABS speech dataset, © 2017-2019 the original creators @ M-AILABS |
| English: Joe, Mike, Kathleen | OHF-Voice, CC0 |
| English: John, Norman, Kristin | LibriVox, public domain |
| English: Bryce | Bryce Beattie, public domain |
| English: LJ Speech | Keith Ito, public domain |
| English: Cori | LibriVox, public domain |

Paola and Kathleen were trained starting from the Hi-Fi Multi-Speaker English TTS Dataset (NVIDIA, CC BY 4.0). The lines were changed: tone, pace, melody and a radio's sound.

The sounds of guns, impacts, melee and zombies are cut and layered from recordings released under CC0 on OpenGameArt:

| Author | Recordings |
| --- | --- |
| Ben Jaszczak et al. | [the-free-firearm-sound-library](https://opengameart.org/content/the-free-firearm-sound-library) |
| artisticdude | [zombies-sound-pack](https://opengameart.org/content/zombies-sound-pack), [swishes-sound-pack](https://opengameart.org/content/swishes-sound-pack) |
| Darsycho | [zombie-moans](https://opengameart.org/content/zombie-moans), [hungry-ghoul](https://opengameart.org/content/hungry-ghoul), [big-scary-troll-sounds](https://opengameart.org/content/big-scary-troll-sounds) |
| EmoPreben | [zombie-moans-01-by-emopreben](https://opengameart.org/content/zombie-moans-01-by-emopreben) |
| ianzazz | [zombie-noises-and-moans](https://opengameart.org/content/zombie-noises-and-moans) |
| ArcadeParty | [zombie-skeleton-monster-voice-effects](https://opengameart.org/content/zombie-skeleton-monster-voice-effects) |
| saturn91 | [zomby-sfx-pack](https://opengameart.org/content/zomby-sfx-pack) |
| AntumDeluge | [undead-moans](https://opengameart.org/content/undead-moans), [bear-growls](https://opengameart.org/content/bear-growls), [thwack-sounds](https://opengameart.org/content/thwack-sounds) |
| rubberduck | [80-cc0-creature-sfx](https://opengameart.org/content/80-cc0-creature-sfx), [80-cc0-creture-sfx-2](https://opengameart.org/content/80-cc0-creture-sfx-2), [75-cc0-breaking-falling-hit-sfx](https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx) |
| StarNinjas | [16-monster-growls](https://opengameart.org/content/16-monster-growls), [20-sword-sound-effects-attacks-and-clashes](https://opengameart.org/content/20-sword-sound-effects-attacks-and-clashes) |
| BMacZero | [gun-reload-sound-effects](https://opengameart.org/content/gun-reload-sound-effects), [metal-impact-sounds](https://opengameart.org/content/metal-impact-sounds) |
| SpringySpringo | [gun-reload-sounds](https://opengameart.org/content/gun-reload-sounds) |
| zer0_sol | [handgun-reload-sound-effect](https://opengameart.org/content/handgun-reload-sound-effect), [shotgun-reload-sound-effects](https://opengameart.org/content/shotgun-reload-sound-effects) |
| qubodup | [37-hitspunches](https://opengameart.org/content/37-hitspunches), [impact](https://opengameart.org/content/impact), [12-wet-towel-hittingfallingpunching-floor-sounds](https://opengameart.org/content/12-wet-towel-hittingfallingpunching-floor-sounds), [swish-bamboo-stick-weapon-swhoshes](https://opengameart.org/content/swish-bamboo-stick-weapon-swhoshes), [35-wooden-crackshitsdestructions](https://opengameart.org/content/35-wooden-crackshitsdestructions), [8-wet-squish-slurp-impacts](https://opengameart.org/content/8-wet-squish-slurp-impacts), [punch](https://opengameart.org/content/punch) |
| Eldritch Grim | [ripping-into-meat](https://opengameart.org/content/ripping-into-meat) |
| EZduzziteh | [squish-sounds-effects](https://opengameart.org/content/squish-sounds-effects) |
| Zane Little Music | [fleshy-bone-breaksnap-sfx](https://opengameart.org/content/fleshy-bone-breaksnap-sfx), [deep-bone-crackbreak-sfx](https://opengameart.org/content/deep-bone-crackbreak-sfx) |
| LFA | [equipment-clicks-ii](https://opengameart.org/content/equipment-clicks-ii), [equipment-clicks-iii](https://opengameart.org/content/equipment-clicks-iii) |

Everything else is made for this game.

## Support

If you enjoy the game, you can [buy me a beer](https://paypal.me/mastercruelty) 🍺.

## License

[MIT](./LICENSE) © 2026 MasterCruelty.
