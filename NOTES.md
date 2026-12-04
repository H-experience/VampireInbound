# Where this is

- Rounds 1 to 9 are approved and on `main`. Round 10 (multiplayer, times of day and weather, guided first battle, exports, page on itch.io) is on the branch `round10`, waiting for QA. The QA page is "Vampire Inbound QA"; notes are in its collection `notes_round10`.
- https://hexperienced.itch.io/vampire-inbound is a draft. The admiral has to log butler in (`butler login`), then `tools/itch.sh` uploads, and has to type the password of the page.
- The relay (`tools/relay.py`) works but runs nowhere yet.
- Every change ends with a new QA round: clips from `qa/lab.gd`, recorded by `qa/record.py`, and `qa/page.html` with `ROUND` and `CLIPS` changed.

# What the admiral (the user) wants

- Macro only, never an order for a single unit. Names and looks strictly real, mechanics arcade.
- Strong hits, subtle shake, shaders, colourful icons, no hit point bars.
- Controls have to be clear without a tooltip. Every event is written down and the debrief explains the battle: a new event needs a line in `Journal._event` and one in `Tally.say`.
- 1 against 1 and up to 8 against 8 stay possible: `sim/` is deterministic, whole numbers only, everything goes through `Sim.order()`.
- Run the game silently in tests (`PULSE_SERVER=/nonexistent`) and never touch the saved settings.

# Decided

- The colours belong to the nations: Russia is red, also for the player. Own ships are round symbols, enemy ships diamonds.
- The bomber is the B-52H (five people, no tail gun), because the game plays in the late 1990s.
- Polish first, then 1 against 1 over the network.
- Multiplayer is lockstep with the host as the one who orders the steps. No dedicated server; a relay at most.
- Several fleets on a side: own ships have a green ring and filled symbols, those of friends empty ones. Nobody commands the ships of a friend. Who loses the carrier keeps the other ships, aircraft in the air go to the closest friend, and the side loses with its last carrier. Russia gets 9% more points there (Data.TEAM_INCOME), in a duel nothing.

# Known and left

- A submarine at the surface is still a flat picture until it sinks, only ships lean.
- On the very first start on a machine the loading bar stands still for about a second, while the driver compiles two large shaders.
