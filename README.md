# Vampire Inbound (working title)

A lazy naval RTS set in the late 1990s: USA against Russia, real hardware, arcade pace. You are the admiral.
You never order a single ship or jet, you only decide where the fleet goes, what the jets do, what to buy and when to strike.

    godot --path .                                              play
    godot --headless res://tests/run_tests.tscn                 checks
    godot --headless res://tests/run_tests.tscn -- --load       how many missiles it can handle
    python3 tests/balance.py 60 "normal normal" "passive easy"  AI battles, USA level first
    python3 qa/record.py [clip ...]                             record the QA clips into build/qa

    godot --resolution 1600x900 res://tests/input.tscn          clicks through a whole game with real input, needs a screen
    godot --headless res://tests/usage.tscn                     how often each weapon and decoy is used in a battle
    godot --disable-vsync res://tests/fps.tscn                  how long a frame takes with 0, 300 and 1000 missiles

The unit pictures are rendered from models written in Python (`art/ships.py`, `planes.py`, `missiles.py`). After a change:

    blender -b --python art/make.py -- b52g slava     without names it renders everything
    python3 art/pack.py && godot --headless --import .

- `sim/` the battle in whole numbers, without graphics. Everything, also the AI, acts through `Sim.order()`, so a seed and the order log replay exactly. That is the base for multiplayer.
- `sim/data.gd` every unit and weapon.
- `sim/admiral.gd` the computer player. It only looks at what its own side has spotted.
- `game/` everything on screen. It reads the simulation and never changes it.
- `qa/lab.gd` stages the clips.
