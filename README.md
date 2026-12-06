# Vampire Inbound (working title)

Free, MIT licensed (see `LICENSE`). A fan project, not affiliated with or endorsed by any manufacturer, navy, armed force or government; names of real ships, aircraft and weapons only describe the real hardware.

**1v1 carrier battles for lazy admirals.** USA against Russia in the late 1990s, real hardware, arcade rules.
You never order a single ship or jet, you only decide where the fleet goes, what the jets do, what to buy and when to strike.
The skill is the timing: R plans a strike with everything that reaches, R again launches it, and the ships hold their missiles until the bombers fly past, so it all lands as one wave.

- **Quick match:** a 1v1 against a stranger from the main menu, no lobby, no accounts. Fight the computer while you wait; the game asks when somebody is found. USA, Russia or RANDOM: different wishes are kept, otherwise the server draws.
- **Also:** the computer on Easy, Normal and Hard, a tutorial, private battles with a code from 1v1 to 4v4.
- **Play:** [itch.io](https://hexperienced.itch.io/vampire-inbound) in the browser, or the downloads for Windows, Linux and macOS under [Releases](https://github.com/H-experience/VampireInbound/releases).

    godot --path .                                              play
    godot --headless res://tests/run_tests.tscn                 checks
    godot --headless res://tests/run_tests.tscn -- --load       how many missiles it can handle
    python3 tests/balance.py 60 "normal normal" "passive easy"  AI battles, USA level first. "normal normal 4": four fleets on each side
    python3 qa/record.py [clip ...]                             record the QA clips into build/qa

    godot --resolution 1600x900 res://tests/input.tscn          clicks through a whole game with real input, needs a screen
    godot --headless res://tests/usage.tscn                     how often each weapon and decoy is used in a battle
    godot --headless res://tests/damage.tscn                    what a number of hits does to each ship
    godot --disable-vsync --fixed-fps 60 res://tests/fps.tscn   how long a frame takes with 0, 300 and 1000 missiles (-- --play=90: a battle and its slowest frames)
    godot --resolution 1600x900 res://qa/teams.tscn -- --size=4   pictures of a battle with several fleets on each side, see qa/teams.gd
    godot --headless res://tests/same.tscn                      plays six battles and prints their fingerprints, to compare two versions
    godot --headless --fixed-fps 60 --disable-vsync res://tests/tutorial.tscn     plays the tutorial through on both sides
    godot --headless res://tests/touch.tscn                     a battle with fingers only

The unit pictures are rendered from models written in Python (`art/ships.py`, `planes.py`, `missiles.py`). After a change:

    blender -b --python art/make.py -- b52h slava     without names it renders everything
    python3 art/pack.py && godot --headless --import .

Sounds and music are written by `tools/make_sounds.py` and `tools/make_music.py` (needs ffmpeg). The battle music is two layers that run in step, the game fades the hot one in. After a change:

    python3 tools/make_sounds.py hit granit && godot --headless --import .      without names it writes all of them
    python3 tools/check_sounds.py hit_1 far_hit_1                               measures them and draws their spectra into build/tmp/sounds.png
    python3 qa/record.py listen                                                 every kind of hit from close by and from high above

Who plays: `Sfx.play()` is for the interface, `Battle.sound()` (`Sfx.at`) for whatever has a place. `KINDS` in `game/sfx.gd` says how many variations a sound has, its rank, how many play at once and how close together. Each file has the loudness written in `make_sounds.py`, so the volumes in the calls only say what matters more. Far sounds are files of their own (`far_hit_1`), because the browser has no effects on sounds; `at` mixes them in by distance, and the height of the camera is part of that. Big sounds push the smaller ones and the music down, the end of a ship a moment before it is heard. Whatever repeats itself becomes quieter (`TIRED`), so the first missile of a salvo stands out. Four times the speed means fewer sounds, slow motion lower ones. `game/ears.gd` does the rest: sea, wind, fires, groaning hulls, alarm bells, rotors, and what flies past the camera. In the browser pausing a sound starts it anew, so that only happens when something changes.

Air combat in short: missiles drop, then light. Any direct hit kills a fighter; splinters from a near miss (`SHRAPNEL`) or a few cannon rounds may only damage it. A fighter can notch a radar missile (turn it to its side, dive, chaff) or break and throw flares against a heat-seeker; `shake` in `sim/data.gd` is the chance for each missile. Bombers only have chaff and flares, and sometimes limp home with an engine out, a leak, a fire or damaged controls. Guns come out when merged and out of heat-seekers.

Anti-ship missiles: one hit stops any of them. `evade` is how many percent of the hits it slips away from.

Damage: there are no hit points. `sim/hull.gd` models a ship as sections from the bow that flood and burn, with systems in them that break. The crew works by itself and three times as fast on the ship the admiral looks after. What is destroyed needs new parts: buy them or go home. The crew leaves when nothing speaks for staying (`_decide`). How much a ship takes is `stand`, how fast its crew works is `hands` in `sim/data.gd`.

Jets on deck: every parked jet has a place (`Data.PARK`, `_deck` in `sim/sim.gd`). Nobody aims at them, but a hit on the carrier burns or damages what stands near it (`_deck_blast`), and armed jets blow up and take their neighbours with them.

Submarines: `sim/deep.gd` is everything under water, `game/depths.gd` draws it. `Sim.subs` is a list of its own, so radar, guns and anti-ship missiles can't touch a submerged boat. There is one order for all of them, hunt or guard (key G). They fire torpedoes on their own; their missiles are a row in the strike plan, and firing gives them away. They are found by sonar of ships and of other boats, by the sonar that helicopters lower into the water, and by their own noise (`noise` in `sim/data.gd`). A hit opens sections and breaks systems like on a ship (`Hull.crush`), but the pressure lets the water in much faster (`PRESS`). A boat that floods blows its tanks and comes up, where its crew can get out and everybody can shoot at it. `skin` is what the outer hull keeps away, `sinks` how much of the boat may be under water.

Sailing: `sim/helm.gd` gives every ship her place in the formation and a free course to it, around wrecks and other ships. Wrecks stay in `Sim.wrecks` as long as `game/sinking.gd` can show them. `-- --sail` runs only the checks for that. A submarine at the surface does the same; before it comes up it moves out from below whatever floats there (`Helm.room`, for `Deep.WAIT` seconds at most). Life rafts (`game/rafts.gd`) drift away from hulls.

A sound ship is a sprite. As soon as she takes on water, `game/sinking.gd` puts her 3D model in the same place, which wears the sprite (`look`), so nobody sees the change. `ShipView.lean` says how she lies; small lists are drawn larger than they are. Only one model is drawn anew in a frame. When she is lost, `begin` carries on from there with a script. Jets on such a deck are models too: the battle keeps them in their places, only a burning one slips and a burnt-out one slides overboard. Smoke of the kind `Puffs.PLUME` leans with the wind.

Jets on a leaning or sinking deck are 3D models, whole and in pieces. After a change to an aircraft: `blender -b --python art/jets.py -- su33 && godot --headless --import .`

Strikes: `plan_salvo` in `sim/sim.gd` takes targets with shares and a number of missiles for each kind of shooter. `plan_strike` is the quick version behind Q, E and R, which the computer player also uses. Bombers wait behind the carrier (`_hold`). `Fleet.op` and `strike_state` say how far a strike is, the order `now` ends the waiting (`_fire_now`). A B-52 fires from further away (`reach`) than a ship with the same missile.

Wrecks: `art/wrecks.py` cuts the aircraft models into pieces and films them tumbling, `art/pack_wrecks.py` packs them. After a change to an aircraft:

    blender -b --python art/wrecks.py -- su33     without names it renders all of them
    python3 art/pack_wrecks.py && godot --headless --import .

Aircraft pictures come in poses (nose up or down, rolled); `poses()` in `art/planes.py` says which, `_attitude` in `game/battle.gd` picks one.

Blasts: fireballs, water columns and the dome above a torpedo are filmed from simulated gas and water. `art/fluid.py` is the solver and the camera, it runs on the graphics card without a window (`art/gpu.py`, OpenGL 4.5 through EGL, no Blender); `art/blasts.py` says what burns and where it is thrown. The gas carries a pattern along with it (`grain`), which puts soot and cooler folds into the fire that are finer than the cells. All of it takes about a minute, so trying another seed is cheap. Sunlight, skylight, heat and cover are separate channels, so `shaders/blast.gdshader` can light the smoke by the time of day while the fire keeps its brightness (`ramp` in `shaders/fire.gdshaderinc` has the colours of everything that burns), and stored motion makes 30 frames look smooth in slow motion. `air` in a film says how the wind takes it, how it rises and how soon the ship below can be seen again. `game/blasts.gd` puts the layers together (flash, fireball, pieces, spray, light on the waves, what cooks off later, burning oil) in three draw calls. 466 frames: about 59 MB on the graphics card, 13 MB to download. After a change:

    python3 art/blasts.py --look hit_side      without names it films everything; --look also writes the frames on water into build/art
    python3 art/pack_blasts.py && godot --headless --import .
    godot --resolution 1600x900 res://qa/lab.tscn -- --clip=blasts --mood=night      or --clip=magazine

`game/wrecks.gd` decides how an aircraft comes apart (a wing, the back, or everything) and lets the pieces fall. `game/pilots.gd` gets the crew out: seats that fire up or down, doors where there are no seats, and how well that goes.

The kill log is `_log` in `game/battle.gd` and `_kill_log` in `game/hud.gd`. Nameplates are `_names` in `game/battle.gd`. Both only tell what the player can know.

The bar at the bottom is `game/command.gd`. FLEET: what the fleet does (Z silent, X radar, C go home), a card for each ship with its damage and missiles, and the submarines (G). AIR: a lane for each job with the real aircraft in it, their colour says whether they fly, are ready, rearm or are repaired. Plus and minus, dragging jets between lanes or the wheel move two at a time, and U, I, O and P are ready-made plans (`PLANS`). It all ends in the order `air` with percentages; `shifted` finds those that really move two jets. Radar aircraft and helicopters work on their own.

Watching: `game/director.gd` is the film camera (K, "Watch a battle", and the source of shots for the small action window in `game/peek.gd`). `game/reel.gd` is the button "Best moments" in the debrief: it plays the battle again from the seed and the orders in the journal, without pictures up to each moment, then puts a battle scene around that Sim. It only works with battles of the same version of the game (`Journal.head.game`). `godot res://qa/reel.tscn -- --seed=501 --out=build/tmp/reel` shows one without playing; with `--clean=1` the pictures have no bars, that is how those behind the main menu (`assets/scenes`) were made.

Windows for tests and recordings: `python3 tools/aside.py <arguments for godot>` instead of `godot ...` opens them on the screen the mouse is not on, and they don't take the keyboard.

The loading screen: `game/loading.gd` goes from the menu to the battle. It loads pictures in threads and lets the driver compile one shader after the other; it only shows a page if that takes longer than 0.3 s. A battle works without it, so tests, the lab and "Fight again" start `battle.tscn` directly. `user://shaders.txt` remembers which shaders were compiled before.

The tutorial: "Tutorial" in the main menu starts `game/tutorial.gd`, a `Guide` that goes through its steps one after the other (`T`, `_done`, `line`) in a panel above the bar. The enemy is a small fleet (`"small"` in the players of `Sim.new`: one escort, half the wing, no submarine) without a computer admiral; the tutorial orders it to wait east of the middle and to fire one salvo after FIND, so DEFEND has something to show. Those orders go through `Sim.order()`, so the journal plays it again. `tests/tutorial.tscn` plays it through, the lab clip `tutorial` shows it.

Touch screens work, but nothing is made for them: Godot turns one finger into the left mouse button, `game/touch.gd` (an autoload) makes a long press a right-click and a pinch the wheel, and a finger dragged over the sea moves the view (`_grab` in `Battle._unhandled_input`). Keys without a button have one: MENU beside the top bar is Esc, a right-click or long press on the top bar pauses.

Licenses: `game/licenses.gd` puts the notices together (this game, DejaVu, Godot and everything Godot is made of) for the page in the menu, and `tools/notices.gd` writes the same text as `LICENSES.txt` beside every build (release workflow and `tools/itch.sh`). Pictures, models, sounds and music are all made by the code in `art/` and `tools/`, so the fonts and the engine are the only things from outside. Names of real hardware are only used to describe it; the menu and the itch.io page say that the game is not affiliated with anybody.

The first steps: `game/guide.gd` shows a new player six things to do once, in any order, in one row above the line with the tips (`Hud._hint`), and the view stays with the fleet until the player looks somewhere else. Only a battle from the main menu has them (`Battle.config.first`), never one over the network. Once done or closed they stay away (`Sfx.level.first`), a box beside the sliders brings them back. The last side and level are kept in the same file (`Sfx.last`); a new player starts with easy.

The career: `game/career.gd` books every battle that reached its end (`Battle.career()`, called when the debrief opens): experience for fighting it out, winning, ships, carriers and aircraft this fleet destroyed and missiles it stopped (the journal's `by` says whose unit it was, so a friend's kills don't count), times 0.5 on Easy, 1.5 on Hard or against a human. Eleven ranks with US and Soviet names, drawn as sleeve stripes, and twelve medals. It only shows: no rank makes a ship stronger, so battles against people stay fair. Kept in `user://career.json`, never with `Sfx.keep` or `Journal.keep` off (tests use `Career.reset(another file)`). The rank goes to the others as the wish `rank` and is part of every place (`Match.seats`); the public list puts its short form before the host's name. The menu shows it top left, `game/ranks.gd` is the whole career, the debrief has a Career tab.

The debrief: `game/journal.gd` reads the events after every tick and writes down every shot, hit, failure, loss, purchase and order, without touching the battle. `game/tally.gd` adds it up and puts it into words, `game/debrief.gd` shows it after the battle. The newest 20 battles stay in `user://battles/` as JSON lines (the format is explained at the top of `journal.gd`); the main menu opens them under "Last battles", and `Journal.read(file).replay()` plays one again from its seed and orders. Tests and the lab write nothing there (`Sfx.keep` or `Journal.keep`). A new event in `sim/` needs a line in `Journal._event` and one in `Tally.say`. Pictures of all pages:

    godot --resolution 1600x900 res://qa/debrief.tscn -- --side=usa --seed=501 --out=build/tmp

Multiplayer: every computer plays the whole battle itself and only orders travel (`net/match.gd`). The host collects them and says which order belongs to which of the 20 steps a second, so all battles stay the same; fingerprints every five seconds prove it, and a player whose battle differs plays it again from the start. About 2 KB a second for each player. Who loses the connection can come back, after 45 seconds the computer takes over. One team is American, the other Russian, 1 against 1 to 4 against 4. All need the same version (`Match.build`). Lines: `net/line.gd` is UDP, port 41337, and finds games in the home network; `net/relay.gd` goes through `tools/relay.py` on a server, then guests only type a code and the browser version can play too. The address of such a server belongs into `application/config/relay` in `project.godot` (the environment variable `VAMPIRE_RELAY` overrides it, empty means none); while it is empty there are no codes and no quick matches.

Public games: a host chooses in the lobby whether the game is on the list of the server (`Match.public`, remembered as `Net.public`); `Match.listing()` goes to the server as `info` through `Relay.info`, `Seek` fetches the list (`list`) while the JOIN page is open and hears how many wait (`open`) for the line under Multiplayer. Quick matches are never listed. In the lobby the host sets every place but their own with a small list (open, a computer of some level, or closed, `Lobby._choices`); new places start open. A closed place (`Match.Who.CLOSED`) has no fleet, so teams can be uneven and place numbers differ from fleet numbers after it: `Match.fleet()` and `Match.seat_of()` translate, `Match.players()` leaves closed places out, and each side needs a fleet (`Match.both_sides()`). The Multiplayer page has the quick match too.

Quick match: `net/seek.gd` (autoload `Seek`) keeps a line to the same server and searches for a stranger for a 1v1, from the main menu, the debrief or in the middle of a battle against the computer. Such battles ask once after 25 seconds whether to search (three times "No thanks" and it stops asking; the setting "Quick match" searches in every battle). The server pairs players of the same build at once; the sides they chose in the menu count when they differ (RANDOM is no wish), otherwise it draws. Both have 20 seconds to accept; then it makes a game with a code, the one who waited longer hosts it, and both go straight into the battle. In a quick match every player has three pauses of at most a minute (`Match.duel`). The server runs on the Hetzner VM at `wss://91-98-144-86.sslip.io` (sslip.io turns the name into the address, no domain needed): `tools/server/` has the systemd unit, the Caddyfile for TLS and `setup.sh`, which also updates it:

    scp tools/relay.py tools/server/* root@SERVER:/root/vampire/ && ssh root@SERVER sh /root/vampire/setup.sh

    godot --headless res://tests/net.tscn       whole battles over a bad network that only exists in memory
    python3 tests/duo.py [plain|pause|crash|spoil|many|find] [seconds]      real games against each other, pictures in build/tmp/duo
    python3 tools/relay.py 41399 127.0.0.1 & godot --headless res://tests/relay.tscn      two players through the relay
    python3 tests/quick.py                      the quick match of the server: pairing, sides, versions, no, too late, gone
    python3 tests/games.py                      the list of public games on the server
    python3 tests/seek.py [secs] [--live]       two real games find each other, one of them in a battle against the computer

Fires and missiles: `game/pyro.gd` draws what burns and what is fired (fires by section with the crew's hoses, burning oil, launches, boosters, close-in guns, falling pieces, flares, chaff, burners), `game/exhaust.gd` motors, trails and wakes. Flames are put down anew in every frame (`game/flames.gd`), smoke and trails only once, the shaders move them. One draw call for each kind. The flames and puffs are filmed from simulated gas:

    python3 art/fires.py --look                   films them into build/art
    python3 art/pack_fires.py && godot --headless --import .

The lab shows them in the clips `fires` and `launches`, also with `--mood=night` and `--zoom=0.4`.

Time of day and weather: `game/mood.gd` picks one of five from the seed. It is only light, so it changes nothing in the battle. Whatever the sky lights is tinted by a `CanvasModulate`; fire, smoke and texts are drawn unshaded.

Releases: `tools/release.sh` builds Windows, Linux, macOS and the browser version, `tools/itch.sh` also uploads them to itch.io (`butler login` once). A tag `v0.10.0` does the same on GitHub (`.github/workflows/release.yml`).

- `net/` multiplayer, `net/net.gd` keeps the connection while scenes change.
- `sim/` the battle in whole numbers, without graphics. Everything, also the AI, acts through `Sim.order()`, so a seed and the order log replay exactly. That is the base for multiplayer.
- `sim/data.gd` every unit and weapon.
- `sim/deep.gd` submarines, torpedoes, sonar and helicopters.
- `sim/admiral.gd` the computer player. It only looks at what its own side has spotted.
- `game/sfx.gd` sounds, music and the saved settings (`user://settings.cfg`). `game/ears.gd` what there is to hear besides single events.
- `game/` everything on screen. It reads the simulation and never changes it.
- `qa/lab.gd` stages the clips.
