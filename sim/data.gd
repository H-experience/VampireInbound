class_name Data
## Every unit and weapon. Names and roles are real, numbers are arcade.
## Distances are in map units (a screen is about 20 wide), speeds in units per second, times in seconds.

const WEAPONS := {
	# Anti-ship missiles. One hit stops any of them. evade: percent of the interceptors and gun bursts that would have hit but lose it,
	# because it is very fast, jams and swerves, or hides in the waves. skim means it flies low and is spotted late.
	"granit": {"name": "P-700 Granit", "kind": "asm", "range": 60.0, "speed": 1.5, "dmg": 175, "evade": 50, "skim": false},
	"moskit": {"name": "P-270 Moskit", "kind": "asm", "range": 14.0, "speed": 1.6, "dmg": 100, "evade": 30, "skim": true},
	"bazalt": {"name": "P-500 Bazalt", "kind": "asm", "range": 40.0, "speed": 1.6, "dmg": 110, "evade": 0, "skim": false},
	"kh22": {"name": "Kh-22", "kind": "asm", "range": 27.0, "speed": 2.0, "dmg": 124, "drop": 1.1, "evade": 50, "skim": false},
	"harpoon": {"name": "Harpoon", "kind": "asm", "range": 15.0, "speed": 1.0, "dmg": 77, "drop": 0.7, "evade": 30, "skim": true},
	# Ship-launched defence. pk_msl: chance in percent to hit a missile. Aircraft are always killed, unless they shake it off:
	# shake is the chance in percent that a fighter manages that with a well flown defence.
	"sm2": {"name": "SM-2", "kind": "sam", "range": 18.0, "speed": 3.0, "pk_msl": 72, "shake": 42},
	"sparrow": {"name": "Sea Sparrow", "kind": "sam", "range": 5.0, "speed": 2.6, "pk_msl": 60, "shake": 50},
	"s300f": {"name": "S-300F", "kind": "sam", "range": 10.0, "speed": 3.2, "pk_msl": 54, "shake": 42},
	"uragan": {"name": "Uragan", "kind": "sam", "range": 7.0, "speed": 2.8, "pk_msl": 42, "shake": 50},
	"kinzhal": {"name": "Kinzhal", "kind": "sam", "range": 4.5, "speed": 2.6, "pk_msl": 48, "shake": 50},
	# Air-to-air. ir: follows heat, so flares fool it. Everything else follows radar, so chaff does.
	# drop: seconds it falls from the aircraft before its motor lights. Those on wingtip rails light at once.
	# led: the shooter must keep lighting up the target. If it is shot down, the missile is lost.
	# agile: how fast it turns right after launch. cone: how far off the nose it can be fired.
	"phoenix": {"name": "AIM-54 Phoenix", "kind": "aam", "range": 20.0, "speed": 3.4, "pk_msl": 65, "shake": 46, "drop": 0.8, "agile": 10, "cone": 120},
	"amraam": {"name": "AIM-120 AMRAAM", "kind": "aam", "range": 12.0, "speed": 3.4, "pk_msl": 55, "shake": 32, "drop": 0.5, "agile": 30, "cone": 170},
	"aim7": {"name": "AIM-7 Sparrow", "kind": "aam", "range": 9.0, "speed": 3.2, "pk_msl": 35, "shake": 50, "drop": 0.5, "agile": 24, "cone": 130, "led": true},
	"sidewinder": {"name": "AIM-9 Sidewinder", "kind": "aam", "range": 4.0, "speed": 2.7, "pk_msl": 20, "shake": 34, "agile": 60, "cone": 130, "ir": true},
	"r27": {"name": "R-27ER", "kind": "aam", "range": 13.0, "speed": 3.3, "pk_msl": 40, "shake": 58, "drop": 0.5, "agile": 20, "cone": 150, "led": true},
	"r27t": {"name": "R-27ET", "kind": "aam", "range": 9.0, "speed": 3.2, "pk_msl": 25, "shake": 48, "drop": 0.5, "agile": 20, "cone": 130, "ir": true},
	# Torpedoes. pk_msl: percent against a submarine, which has decoys and dives away.
	"mk48": {"name": "Mk 48 torpedo", "kind": "torp", "range": 8.0, "speed": 0.75, "dmg": 460, "pk_msl": 70},
	"type65": {"name": "53-65K torpedo", "kind": "torp", "range": 9.0, "speed": 0.72, "dmg": 420, "pk_msl": 50},
	"mk46": {"name": "Mk 46 torpedo", "kind": "torp", "range": 4.0, "speed": 0.65, "dmg": 60, "pk_msl": 65},
	"umgt": {"name": "UMGT-1 torpedo", "kind": "torp", "range": 4.0, "speed": 0.62, "dmg": 60, "pk_msl": 50},
	# Carry a small torpedo to where the submarine is.
	"asroc": {"name": "VL-ASROC", "kind": "rocket", "range": 5.5, "speed": 1.8},
	"rpk6": {"name": "RPK-6 Vodopad", "kind": "rocket", "range": 7.0, "speed": 1.8},
	# Rocket launchers. pk_msl: percent against a torpedo.
	"udav": {"name": "RBU-12000 Udav", "kind": "rbu", "range": 2.2, "speed": 1.5, "pk_msl": 45},
	"rbu6000": {"name": "RBU-6000", "kind": "rbu", "range": 1.8, "speed": 1.5, "pk_msl": 22},
	"rbu1000": {"name": "RBU-1000", "kind": "rbu", "range": 1.2, "speed": 1.5, "pk_msl": 22},
	"r73": {"name": "R-73", "kind": "aam", "range": 5.0, "speed": 2.8, "pk_msl": 20, "shake": 32, "agile": 110, "cone": 250, "ir": true},
}

## cells: watertight sections, counted from the bow. parts: [kind, name, section]. mags: sections with a magazine. hands: work the crew does in a second.
## stand: a hit of this much damage at once would finish the ship for sure. Everything else is decided by sim/hull.gd.
## sonar: how far it hears a submarine of average noise. towed: percent of the torpedoes that follow its decoy. rocket, rbu: what it has against submarines.
## gun: range, damage of a shell, shells in a salvo, seconds between salvos.
## sam: [weapon, rounds, seconds between shots]. ciws: percent chance per burst, five bursts a second.
const SHIPS := {
	"nimitz": {"name": "Nimitz class", "role": "Aircraft carrier", "tons": 97000, "cells": 16, "hands": 36, "mags": [4, 11], "stand": 8800, "size": 3.2, "asm": [], "sam": [["sparrow", 24, 0.8]], "ciws": 7,
		"parts": [["cats", "Bow catapults", 3], ["cats", "Waist catapults", 7], ["radar", "Island and radar", 10], ["control", "Damage control", 8], ["power", "Forward reactor", 6], ["power", "Aft reactor", 9], ["engine", "Forward engine room", 7], ["engine", "Aft engine room", 10], ["hangar", "Hangar", 8], ["wires", "Arresting wires", 13], ["sam0", "Forward Sea Sparrow", 2], ["sam0", "Aft Sea Sparrow", 14], ["ciws", "Forward Phalanx", 1], ["ciws", "Aft Phalanx", 15], ["rudder", "Steering gear", 15]],
		"deck": 42, "launch": 1.3, "rearm": 30.0, "sonar": 2.5, "towed": 35, "names": ["USS Theodore Roosevelt", "USS Nimitz", "USS Abraham Lincoln", "USS Carl Vinson", "USS Harry S. Truman", "USS Dwight D. Eisenhower", "USS George Washington", "USS John C. Stennis"]},
	"ticonderoga": {"name": "Ticonderoga class", "role": "Air defence cruiser", "tons": 9800, "cells": 10, "hands": 13, "mags": [2, 8], "stand": 1000, "size": 2.1, "asm": ["harpoon", 8], "sam": [["sm2", 60, 0.45]], "ciws": 6, "gun": [5.5, 17, 2, 1.3],
		"parts": [["gun", "Forward gun", 1], ["sam0", "Forward launch cells", 2], ["radar", "Bridge and Aegis radar", 3], ["control", "Damage control", 4], ["power", "Forward generators", 4], ["engine", "Forward engine room", 5], ["ciws", "Phalanx guns", 5], ["engine", "Aft engine room", 6], ["power", "Aft generators", 7], ["sam0", "Aft launch cells", 8], ["asm", "Harpoon launchers", 9], ["rudder", "Steering gear", 9]],
		"sonar": 5.5, "towed": 35, "rocket": "asroc", "names": ["USS Leyte Gulf", "USS Vella Gulf", "USS Normandy", "USS Anzio", "USS Vicksburg", "USS Monterey", "USS Antietam", "USS Bunker Hill", "USS Philippine Sea", "USS Princeton", "USS San Jacinto", "USS Hue City", "USS Mobile Bay", "USS Shiloh", "USS Yorktown", "USS Valley Forge"]},
	"burke": {"name": "Arleigh Burke class", "role": "Destroyer", "tons": 8400, "cells": 10, "hands": 13, "mags": [2, 8], "stand": 800, "size": 1.9, "asm": ["harpoon", 8], "sam": [["sm2", 40, 0.7]], "ciws": 6, "gun": [5.5, 17, 1, 0.9],
		"parts": [["gun", "Gun", 1], ["sam0", "Forward launch cells", 2], ["radar", "Bridge and Aegis radar", 3], ["ciws", "Forward Phalanx", 3], ["control", "Damage control", 4], ["power", "Forward generators", 4], ["engine", "Forward engine room", 5], ["engine", "Aft engine room", 6], ["asm", "Harpoon launchers", 6], ["power", "Aft generators", 7], ["ciws", "Aft Phalanx", 7], ["sam0", "Aft launch cells", 8], ["rudder", "Steering gear", 9]],
		"sonar": 5.5, "towed": 35, "rocket": "asroc", "names": ["USS Arleigh Burke", "USS Barry", "USS Stout", "USS Mitscher", "USS Laboon", "USS Ramage", "USS Carney", "USS Cole", "USS Gonzalez", "USS John Paul Jones", "USS Curtis Wilbur", "USS Fitzgerald", "USS Russell", "USS Stethem", "USS Benfold", "USS Hopper", "USS Ross", "USS Mahan", "USS Decatur", "USS Higgins", "USS Porter", "USS Milius", "USS McFaul", "USS Donald Cook"]},
	"kuznetsov": {"name": "Kuznetsov class", "role": "Aircraft-carrying cruiser", "tons": 58000, "cells": 14, "hands": 18, "mags": [3, 10], "stand": 5700, "size": 3.0, "asm": ["granit", 12], "sam": [["kinzhal", 64, 0.6]], "ciws": 8,
		"parts": [["cats", "Ski jump and deck", 1], ["asm", "Granit silos", 3], ["radar", "Island and radar", 8], ["control", "Damage control", 7], ["power", "Forward generators", 5], ["power", "Aft generators", 9], ["engine", "Forward boiler room", 6], ["engine", "Aft boiler room", 8], ["hangar", "Hangar", 7], ["wires", "Arresting wires", 11], ["sam0", "Forward Kinzhal", 2], ["sam0", "Aft Kinzhal", 12], ["ciws", "Forward Kortik", 2], ["ciws", "Aft Kortik", 12], ["rudder", "Steering gear", 13]],
		"deck": 24, "launch": 2.0, "rearm": 34.0, "sonar": 4.0, "towed": 15, "rbu": "udav", "names": ["Admiral Kuznetsov", "Admiral Gorshkov", "Ulyanovsk", "Riga", "Tbilisi"]},
	"kirov": {"name": "Kirov class", "role": "Nuclear missile cruiser", "tons": 25000, "cells": 12, "hands": 12, "mags": [3, 4, 10], "stand": 1900, "size": 2.6, "asm": ["granit", 20], "sam": [["s300f", 60, 0.5], ["kinzhal", 48, 0.8]], "ciws": 8, "gun": [5.5, 12, 2, 0.8],
		"parts": [["asm", "Granit silos", 4], ["sam0", "S-300F drums", 3], ["sam1", "Kinzhal", 1], ["radar", "Bridge and radar", 5], ["control", "Damage control", 6], ["power", "Reactor", 6], ["power", "Aft generators", 8], ["engine", "Forward engine room", 7], ["engine", "Aft engine room", 8], ["ciws", "Forward Kortik", 2], ["ciws", "Aft Kortik", 9], ["gun", "Gun", 10], ["rudder", "Steering gear", 11]],
		"sonar": 5.5, "towed": 20, "rocket": "rpk6", "rbu": "udav", "names": ["Pyotr Velikiy", "Admiral Nakhimov", "Admiral Lazarev", "Admiral Ushakov"]},
	"slava": {"name": "Slava class", "role": "Missile cruiser", "tons": 11500, "cells": 10, "hands": 9, "mags": [3, 7], "stand": 1300, "size": 2.25, "asm": ["bazalt", 16], "sam": [["s300f", 64, 0.6]], "ciws": 8, "gun": [5.5, 12, 2, 0.8],
		"parts": [["gun", "Gun", 0], ["asm", "Bazalt launchers", 3], ["radar", "Bridge and radar", 4], ["control", "Damage control", 5], ["power", "Forward generators", 4], ["engine", "Forward engine room", 5], ["engine", "Aft engine room", 6], ["power", "Aft generators", 6], ["ciws", "Forward AK-630", 1], ["ciws", "Midships AK-630", 5], ["sam0", "S-300F drums", 7], ["rudder", "Steering gear", 9]],
		"sonar": 4.5, "towed": 20, "rbu": "rbu6000", "names": ["Marshal Ustinov", "Varyag", "Moskva", "Chervona Ukraina"]},
	"sovremenny": {"name": "Sovremenny class", "role": "Destroyer", "tons": 7900, "cells": 10, "hands": 9, "mags": [2, 8], "stand": 850, "size": 1.9, "asm": ["moskit", 8], "sam": [["uragan", 48, 0.8]], "ciws": 8, "gun": [5.5, 11, 4, 1.5],
		"parts": [["gun", "Forward gun", 1], ["sam0", "Forward Uragan", 2], ["asm", "Moskit launchers", 3], ["radar", "Bridge and radar", 3], ["control", "Damage control", 4], ["power", "Forward generators", 4], ["engine", "Boiler room", 5], ["engine", "Turbine room", 6], ["power", "Aft generators", 7], ["ciws", "AK-630 guns", 4], ["sam0", "Aft Uragan", 8], ["gun", "Aft gun", 8], ["rudder", "Steering gear", 9]],
		"sonar": 4.0, "towed": 20, "rbu": "rbu1000", "names": ["Nastoychivyy", "Bespokoynyy", "Besstrashnyy", "Rastoropnyy", "Gremyashchiy", "Boyevoy", "Bezuprechnyy", "Bystryy", "Otlichnyy", "Osmotritelnyy", "Okrylyonnyy", "Burnyy", "Vedushchiy", "Stoykiy", "Sovremennyy", "Otchayannyy", "Bezboyaznennyy"]},
	# Submarines. noise: percent of the normal range at which a sonar hears it. tubes: torpedoes ready to fire.
	# first: missiles of the boat that is there from the start, so that the first strike does not end the battle.
	# skin: percent of a hit that stays outside, in the space between the two hulls. sinks: percent of the whole boat that may be under water.
	"losangeles": {"name": "Los Angeles class", "role": "Attack submarine", "tons": 6900, "cells": 8, "hands": 7, "mags": [], "stand": 600, "size": 1.5, "asm": ["harpoon", 12], "sam": [], "ciws": 0, "sinks": 18,
		"parts": [["sonar", "Sonar sphere", 0], ["asm", "Missile tubes", 1], ["tubes", "Torpedo room", 2], ["control", "Control room", 3], ["tanks", "Ballast tanks", 4], ["power", "Reactor", 5], ["engine", "Turbines", 6], ["rudder", "Propeller and rudders", 7]],
		"sub": true, "sonar": 6.5, "towed": 0, "noise": 58, "tubes": ["mk48", 4], "skin": 25,
		"names": ["USS Los Angeles", "USS Dallas", "USS Greeneville", "USS Cheyenne", "USS Topeka", "USS Annapolis", "USS Houston", "USS Chicago", "USS Norfolk", "USS Key West", "USS Pasadena", "USS Boise", "USS Toledo", "USS Tucson", "USS Santa Fe"]},
	"oscar": {"name": "Oscar II class", "role": "Cruise missile submarine", "tons": 19400, "cells": 10, "hands": 8, "mags": [], "stand": 1200, "size": 1.95, "asm": ["granit", 24], "first": 8, "sam": [], "ciws": 0, "sinks": 30,
		"parts": [["sonar", "Sonar", 0], ["tubes", "Torpedo room", 1], ["tanks", "Ballast tanks", 2], ["control", "Control room", 3], ["asm", "Forward Granit tubes", 3], ["asm", "Aft Granit tubes", 5], ["power", "Forward reactor", 6], ["power", "Aft reactor", 7], ["engine", "Turbines", 8], ["rudder", "Propellers and rudders", 9]],
		"sub": true, "sonar": 5.0, "towed": 0, "noise": 72, "tubes": ["type65", 4], "skin": 10,
		"names": ["Omsk", "Tomsk", "Smolensk", "Orel", "Tver", "Voronezh", "Kursk", "Irkutsk", "Chelyabinsk", "Krasnodar", "Krasnoyarsk"]},
}

## hp: how many missiles it takes at the same time to be sure. Every hit kills, only a big bomber may limp on.
## cm: salvos of flares and chaff.
## see: how far it spots ships, aircraft and high missiles, sea-skimmers.
const PLANES := {
	"f14b": {"name": "F-14B Tomcat", "role": "Long-range fighter", "hp": 1, "speed": 1.25, "turn": 9, "aam": [["phoenix", 4], ["aim7", 2], ["sidewinder", 2]], "asm": [], "cm": [4, 4], "see": [10.0, 18.0, 8.0], "stay": 110.0, "cost": 60},
	"fa18c": {"name": "F/A-18C Hornet", "role": "Strike fighter", "hp": 1, "speed": 1.1, "turn": 11, "aam": [["amraam", 2], ["sidewinder", 2]], "clean": [["amraam", 6], ["sidewinder", 2]], "asm": ["harpoon", 4], "cm": [4, 4], "see": [10.0, 14.0, 8.0], "stay": 80.0, "cost": 55},
	"e2c": {"name": "E-2C Hawkeye", "role": "Radar plane", "hp": 1, "cm": [2, 4], "speed": 0.6, "turn": 6, "aam": [], "asm": [], "see": [25.0, 32.0, 17.0], "stay": 240.0, "cost": 120, "aew": true},
	"su33": {"name": "Su-33", "role": "Air superiority fighter", "hp": 1, "speed": 1.25, "turn": 12, "aam": [["r27", 6], ["r27t", 2], ["r73", 4]], "asm": [], "cm": [5, 4], "see": [10.0, 15.0, 8.0], "stay": 120.0, "cost": 55},
	"ka31": {"name": "Ka-31", "role": "Radar helicopter", "hp": 1, "cm": [3, 2], "speed": 0.4, "turn": 8, "aam": [], "asm": [], "see": [20.0, 25.0, 13.0], "stay": 240.0, "cost": 80, "aew": true},
	"sh60": {"name": "SH-60F Seahawk", "role": "Anti-submarine helicopter", "hp": 1, "cm": [3, 2], "speed": 0.5, "turn": 9, "aam": [], "asm": [], "torp": ["mk46", 2], "sonar": 6.0, "see": [5.0, 4.0, 2.0], "stay": 220.0, "cost": 45, "asw": true},
	"ka27": {"name": "Ka-27PL", "role": "Anti-submarine helicopter", "hp": 1, "cm": [3, 2], "speed": 0.5, "turn": 9, "aam": [], "asm": [], "torp": ["umgt", 2], "sonar": 5.0, "see": [5.0, 4.0, 2.0], "stay": 220.0, "cost": 45, "asw": true},
	"tu22m3": {"name": "Tu-22M3", "role": "Long-range bomber", "hp": 2, "speed": 1.35, "turn": 5, "aam": [], "asm": ["kh22", 2], "cm": [6, 8], "see": [12.0, 10.0, 4.0], "stay": 9999.0, "cost": 55, "raid": true},
	"b52h": {"name": "B-52H Stratofortress", "role": "Heavy bomber", "hp": 2, "speed": 0.95, "turn": 4, "aam": [], "asm": ["harpoon", 8], "reach": 21.0, "cm": [8, 10], "see": [12.0, 10.0, 4.0], "stay": 9999.0, "cost": 115, "raid": true},
}

## Places for jets on deck: metres forward, metres to starboard, which way they face.
const PARK := {
	"nimitz": [[152, 13, 2.5], [139, 14, 2.5], [126, 15, 2.5], [113, 16, 2.5], [100, 18, 2.5], [84, 20, 2.5], [24, 26, 2.2], [-62, 25, 2.4], [-76, 24, 2.4], [-108, 25, 2.4],
		[-121, 22, 2.4], [-134, 18, 2.4], [66, 16, 2.6], [52, 14, 2.6], [10, 12, 2.8], [-4, 12, 2.8], [-18, 13, 2.8], [80, 2, 3.1], [-146, 14, 2.4], [38, 12, 2.6]],
	"kuznetsov": [[86, 18, 2.5], [72, 22, 2.5], [38, 27, 2.3], [-34, 27, 2.4], [-70, 27, 2.4], [-84, 25, 2.4], [-98, 24, 2.4], [-112, 21, 2.4], [-126, 17, 2.4], [88, -16, -2.5],
		[74, -18, -2.5], [60, -22, -2.5], [46, -25, -2.5], [60, 12, 2.6], [-44, 13, 2.7], [-58, 13, 2.7]],
}
## Length in metres, for what happens on deck.
const LONG := {"nimitz": 333, "kuznetsov": 306}
const CLEAR := 25.0            ## Seconds until the deck crew has pushed a burnt-out jet over the side.

const NATIONS := {
	"usa": {
		"name": "USA", "carrier": "nimitz", "escorts": ["ticonderoga", "burke", "burke"], "subs": ["losangeles"],
		"wing": [["f14b", 10], ["fa18c", 16], ["e2c", 2], ["sh60", 4]],
		"shop": [
			{"id": "f14b", "n": 2, "cost": 110}, {"id": "fa18c", "n": 2, "cost": 100}, {"id": "b52h", "n": 2, "cost": 230}, {"id": "e2c", "n": 1, "cost": 120}, {"id": "sh60", "n": 2, "cost": 90},
			{"id": "burke", "n": 1, "cost": 450}, {"id": "ticonderoga", "n": 1, "cost": 650}, {"id": "losangeles", "n": 1, "cost": 600},
		]},
	"russia": {
		"name": "Russia", "carrier": "kuznetsov", "escorts": ["kirov", "sovremenny", "sovremenny"], "subs": ["oscar"],
		"wing": [["su33", 16], ["ka31", 2], ["ka27", 4]],
		"shop": [
			{"id": "su33", "n": 2, "cost": 110}, {"id": "tu22m3", "n": 4, "cost": 220}, {"id": "ka31", "n": 1, "cost": 80}, {"id": "ka27", "n": 2, "cost": 90},
			{"id": "sovremenny", "n": 1, "cost": 450}, {"id": "slava", "n": 1, "cost": 750}, {"id": "kirov", "n": 1, "cost": 900}, {"id": "oscar", "n": 1, "cost": 950},
		]},
}

## The longer a battle lasts, the hotter it gets: DEFCON drops from 5 to 1, and points, launchers and
## rearming all speed up. Percent for each step.
const DEFCON_EVERY := 180.0
const DEFCON := [100, 130, 170, 230, 320]
## Countermeasures, in percent. Fighters turn sideways to a radar missile until it loses them between the waves
## (the notch), and break hard against a heat-seeker. Big aircraft can only throw out flares and chaff.
const NOTCH_CHAFF := 12      ## Chaff makes the notch better by this much.
const NOTCH_LATE := 40       ## A fighter that is not sideways in time only has this part of the chance.
const BIG_DECOY := 50        ## Bombers and radar planes: the whole chance.
const BOMBER_LIMPS := 30     ## A bomber survives its first missile, damaged.
const SHRAPNEL := 22         ## A missile that goes for the decoy and blows up this close still damages the aircraft.
const GUN_WOUNDS := 45       ## Any aircraft survives a burst from a gun, damaged.
const FOCUS := 300           ## Percent of the normal work a crew does while the admiral looks after the ship.
const SPARES := 8            ## Percent of the price of a ship for new parts, flown out to it.
const GUN_BURSTS := 5
const GUN_PK := 30
const SHIP_CHAFF_PK := 20
const SHIP_CHAFF := 8        ## Salvos a ship carries.
const MAX_ESCORTS := 8
const MAX_SUBS := 3
const MAX_HELOS := 8
const LOW := 50              ## Helicopters fly so low that they are seen at this percent of the distance.
const MAX_BOMBERS := 12
const START_POINTS := 200
const INCOME := 6.0        ## Points a second, always.
const ZONE_INCOME := 2.0   ## More for each sea zone held.
const TEAM_INCOME := {"usa": 100, "russia": 109}      ## Percent, only with several fleets on each side: there the many American missiles and jets are worth more than in a duel.


static func label(id: String) -> String:
	return (SHIPS[id] if SHIPS.has(id) else PLANES[id]).name


## What a ship costs in the shop. Carriers can't be bought.
static func worth(type: String) -> int:
	for n: Dictionary in NATIONS.values():
		for i: Dictionary in n.shop:
			if i.id == type:
				return i.cost
	return 1500
