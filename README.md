No Focus Mode is a REFramework script for Monster Hunter Wilds that removes Focus Mode aiming from melee weapons while keeping Focus Strikes.

- With a melee weapon drawn, L2 alone no longer enters Focus Mode and the focus reticle stays hidden.
- L2 + R1 still performs a Focus Strike. It turns the way a normal attack turns, never towards the camera, and follows the game's own timing for buffered presses.
- R1 alone keeps its normal use, unless "R1 alone does the Focus Strike" is on.
- Monster wounds are highlighted while L2 is held, or all the time with "Always show wounds" on.
- Players who use the game's Focus Mode toggle (Options, Controls, Aim/Focus Mode Controls, Melee Weapons) can play with it too: a tap turns the Focus Strike on until the next tap. The wounds lighting up show that it is on, so keep "Always show wounds" off.
- With an Insect Glaive, L2 + B during the charged attack with all three extracts still does the Rising Spiral Slash.
- The Gunlance's Wyvern's Fire can be aimed upwards again, as in earlier games. By default the left stick tilts the gun up and down while it charges, with no Focus Mode. The "Wyvern's Fire aiming" menu also offers a Rise style choice, where the camera turns behind the hunter and the blast follows the camera, or Off.
- Ranged weapons and a sheathed weapon keep the game's behavior.

Every switch is in the REFramework menu under "No Focus Mode" and is saved to reframework/data/NoFocusMode.json. The menu is in English or Japanese ("Language / 言語"), by default the game's text language. "Mod enabled", below the language, turns the whole mod off without removing it and hides the other switches.

Install REFramework, then copy reframework/autorun/NoFocusMode.lua into the game folder at the same path, or install the zip from Releases with Fluffy Mod Manager.

Credits, with what each one contributed listed at the top of the script.

- Bimmr, MHWS-Weapon-Swapper and MHWS-Buffer, https://github.com/Bimmr
- DerKleineLi, MHWs-MIGGA, https://github.com/DerKleineLi/MHWs-MIGGA
- kmy0, HudController, https://github.com/kmy0/HudController
- lingsamuel, Smart Focus Attack, https://www.nexusmods.com/monsterhunterwilds/mods/75

Licensed under the GNU General Public License version 3 or later, see LICENSE.
