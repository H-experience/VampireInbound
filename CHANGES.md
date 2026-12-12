# Changelog

## [Unreleased]

## [0.15.0] - 2026-12-12

### Added
- A ladder for 1v1 quick matches: an Elo rating (everyone starts at 1000), and the top 10 always in the main menu, with your own place and how much the last match changed it
  - Both games report the result; only 1v1 quick matches between two internet addresses count. Leaving a quick match is a loss
  - When an opponent is found you see their rating
- Change name, under the career in the main menu. A name somebody else already has on the ladder stays theirs

### Changed
- The server keeps the ladder: your name, your rating and a hash of a random key your game made. No address, no account (see Licenses, Privacy)

## [0.14.2] - 2026-12-08

### Changed
- What a weapon does when its target is destroyed by something else first, now as real ones do:
  - Torpedoes only take another enemy ahead of them, inside their seeker's cone, never one behind. Otherwise they run on and fizzle out
  - Missiles with their own radar (Phoenix, AMRAAM) or infrared (Sidewinder, R-73, R-27ET) only lock on to another target in the cone ahead of their seeker and close by; they never turn back. Otherwise they fly on and blow themselves up
  - Missiles guided by an aircraft (Sparrow, R-27ER) take no other target
  - A ship's air defence missiles are sent to the next incoming missile by the ship's fire control, as before

## [0.14.1] - 2026-12-08

### Fixed
- A torpedo whose target was sunk by something else no longer vanishes: it runs on for a few seconds, takes on another enemy close ahead if there is one, and otherwise fizzles out. The second torpedo of a pair used to disappear the moment the first one sank the ship
- The same for air defence missiles: when their aircraft or missile is already destroyed and there is no other target near, they fly on and blow themselves up a moment later, with a puff. A Sparrow or R-27R still loses its way when the aircraft that guides it goes down

## [0.14.0] - 2026-12-06

### Added
- A career: every battle that reaches its end gives experience, more on Hard and against human admirals, less on Easy. Eleven ranks from Ensign to Fleet Admiral, with the Soviet names when you play Russia, drawn as gold sleeve stripes
- Twelve medals, from Graduate and First blood to Carrier killer, Sea wolf, Ace, Underdog and Duelist
- The debrief has a Career tab: what the battle was worth, the bar to the next rank, a promotion, new medals
- The main menu shows your rank top left; a click opens the whole career with both ladders, the medals and your numbers
- The lobby shows the rank of every player, and the list of open games the rank of the host
- Ranks and medals make no ship stronger: battles against people stay fair

## [0.13.0] - 2026-12-06

### Added
- Open games: a hosted game can go on a public list, and everybody with the same version sees it under MULTIPLAYER and joins with one click. Or keep it private: then only the code lets people in. The game remembers your choice, and the host can switch in the lobby
- The main menu shows how many open games are waiting for players
- Every place in the lobby has a list like in Warcraft III: open for a player, the computer on Easy, Normal or Hard, or closed
- Closed places: uneven battles such as 2 against 1 or 4 against 3. Each side needs at least one fleet
- The quick match is also on the MULTIPLAYER page

### Changed
- New places in a bigger game start open instead of as computers
- Licenses page: a public game shows its host's name in the list of open games

## [0.12.0] - 2026-12-06

### Added
- Quick match: a 1v1 against a stranger over the internet, from the main menu, after a battle, or while you fight the computer. When somebody is found you accept or decline, then you are in the battle without a lobby
- While you search, the menu reminds you that you can fight the computer meanwhile; the search goes on
- Battles against the computer ask whenever somebody is searching for a 1v1. "Not now" waits a minute, "Never ask again" lasts until you close the game. The setting "Quick match" searches in every battle
- Surrender in the menu, with a second click to be sure. Leaving a quick match counts as surrendering. In a team only the last fleet with a carrier decides
- In a quick match every player can pause three times, for at most a minute each
- Multiplayer works with a short code through the server, also in the browser
- R, E, Q and the three strike buttons no longer fire: they open a strike plan with all, half or a quarter of what reaches the target. R again or EXECUTE PLAN carries it out, and the STRIKE box then shows it forming up. FIRE NOW stays in the box but has no key any more
- On Normal and Hard the computer's strikes stack too: its ships wait for its bombers. On Easy it still fires in two waves
- RANDOM beside the two sides in the main menu. In a quick match your side is only a wish: you get it when the other player wants the other side or doesn't mind, otherwise the server draws
- Licenses page: what the server sees and that it keeps nothing
- Settings, "Start": how many jets scout and how many wait for a strike when a battle begins, and whether the submarines guard or hunt

### Changed
- Battles begin with two scouts, no jets on strike and all others on defence, and the submarines guard the fleet
- Strikes with aircraft, ALL AT ONCE: ships and submarines hold every missile until the strike aircraft have flown past them, then fire so that it all arrives as one wave. R, E and Q strike this way too, IN TWO WAVES keeps the old way. FIRE NOW lets everything go at once

### Fixed
- Clicking an enemy twice no longer fires the strike: the second click landed on FIRE when the strike plan opened under the mouse. Picking targets only plans, and the missiles leave when you press FIRE or R

## [0.11.3] - 2026-12-05

### Changed
- Nameplates are on from the start. Alt or the box in the menu still turns them off

## [0.11.2] - 2026-12-05

### Added
- Tutorial in the main menu: twelve steps against a small fleet, from the first order to a sunken carrier
- Licenses in the main menu, and LICENSES.txt beside every download: the game is free under the MIT license, and the notices of the Godot Engine and the DejaVu fonts come with it
- Touch screens: a long press sails there, one finger moves the view, two fingers zoom, MENU beside the top bar opens the menu, and a long press on the top bar pauses
- The menu says that the game is a fan project and not affiliated with any manufacturer, navy or government

## [0.11.1] - 2026-12-04

### Changed
- Clouds over a sea that nobody sees are dark, and they clear away when you zoom in

## [0.11.0] - 2026-12-04

### Added
- WATCH (K): the panels go away and the camera finds the action by itself
- "Watch a battle" in the main menu: two computers fight, and a new battle follows the last
- The action window shows hits and strikes while you look somewhere else. A click goes there
- Team battles: every player has their own alarms, kills and ships, friends are marked with their names, and losing your carrier no longer ends your battle
- Explosions filmed from simulated fire and water: hits, bursts in the air, burning fuel, magazines, near misses and torpedoes, with pieces that fall into the sea, shockwaves on the water and light on the waves
- Best moments: a button in the debrief shows the biggest hits of the battle again
- Pictures from battles behind the main menu
- New sounds: every weapon has its own, far away they are dull and late, ships groan, jets fly past, and there is sea, wind and rain
- Flames, smoke, launches, exhausts, tracers, flares and chaff are new, and fires light the water at night

### Fixed
- Clouds are broken and thinner and no longer hide the battle
- Friends in team battles no longer sail into each other
- The browser version runs twice as fast in big battles

## [0.10.0] - 2026-12-04

### Added
- The first version for testers: carrier battles, USA against Russia, alone against the computer
- Multiplayer over the home network or the internet, 1 against 1 up to 4 against 4, with computers in free places
- Day, dawn, dusk, night and storm
- First steps for new players: six things to try, shown in the first battle
- Versions for Windows, Linux, macOS and the browser. The browser version has no multiplayer
