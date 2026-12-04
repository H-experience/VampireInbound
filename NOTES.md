# Where this is

- Rounds 1 to 7 are approved and on `main`. Round 8 (submarines, new command bar, journal and debrief, ships that steer around wrecks) is on the branch `round8`, PR #6, waiting for QA. The QA page is "Vampire Inbound QA"; notes are in its collection `notes_round8`.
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

# Known and left

- Surfaced submarines don't steer around ships themselves, ships steer around them.
- Jets on a carrier that only lists, without sinking, are still flat pictures.
