# Recon for Mud and Blood

Lead a four-ranger patrol in Vietnam. Pick an operation from the commander's table, equip the squad, and decide how much contact you can afford before extraction. A patrol can bring home useful intelligence without firing a shot.

[Download Recon.zip](https://github.com/cheekistrelok/MudandBloodRecon/releases/latest/download/Recon.zip) | [Release notes](https://github.com/cheekistrelok/MudandBloodRecon/releases) | [QuarterMaster](https://gamiseus.github.io/)

## Installation

1. Install QuarterMaster for the Steam version of **Mud and Blood**. Recon declares game version **0.5.3 or later**.
2. Install **Recon** from the launcher's Browse tab when listed, or import the **Recon.zip** release asset. GitHub's automatic source archives contain the development project.
3. Enable Recon in your QuarterMaster profile and launch the game. The commander's table replaces the main menu.

**Saves are shared across vanilla profiles.** Recon stores its campaign in `reconSave.lua` in the game save directory. The first save of a session backs up the existing file to `reconSave_backup.lua`. Keep a separate copy before updating or resetting a campaign.

## End of tour

A tour lasts 365 days. Hover over the calendar to see your chance of another tour. Each point of Merit gives you one percentage point, up to 100%. The final patrol counts. Recon saves the decision when the calendar reaches zero, including when you load an older career that already has zero days left.

Read the general's orders after the patrol report and any card draw. Approval keeps your Rangers and campaign progress, advances the tour count, and starts another 365 days with zero Merit. **Acknowledging a denial resets the shared Recon career.** Your vanilla saves remain intact.

## Your first patrol

Open **Squad** and **Armory** to pick your team and equipment. Bring a radio if you plan to call for support, and pack smoke to mark friendly positions. Click a mission on the map, read the objective and bonus conditions, and choose your insertion point where available.

On patrol, use **M** for the map and **R** for the radio. Switch the radio on and request a **SITREP** through TOC to check coverage, objective status and the kill card bonus. Follow the briefing for extraction. Some missions use a map edge instead of a helicopter.

One real second advances the mission clock by one minute. Two in-game hours of support cooldown take two minutes of unpaused play.

Press **5** and left-click to scatter the patrol within 100 px on each axis around the destination. Press **6** and left-click to move the formation center while preserving spacing. Each Ranger needs another mobile Ranger within 600 px for formation movement. Isolated Rangers keep their previous orders. Right-click to cancel either move.

You can use patrol hotkeys and wheel zoom while the map and radio are open. Click exposed terrain to give orders. The wheel scrolls the comm log while the pointer is over its paper.

**Combat knife.** While covert, approach from behind on Hold Fire. Aim for 60 to 80 px away. Closer than 60 px, the enemy can spot you even from behind. A move order clears selection, so select the Ranger again and right-click when the takedown prompt appears. The hint marks a spotted target. A witness can still investigate the kill.

**C4** is available from the start. Each slot adds 4 bulk and two charges. Select a Ranger with more than 25 HP, press **X** or click the C4 icon, then click inside the 80 px ring. Right-click cancels targeting. Stay within 160 px until planting finishes (10 seconds minus one per Demo point). The 30-second fuse starts when armed. Nearby explosions can set charges off early. Each charge uses the game's TNT blast.

**Leave Recon ends the patrol.** Rangers left in the field go missing in action. For a normal pickup, request dust off and get everyone aboard before the Huey leaves.

![A village in the jungle, seen from above](docs/village.png)

## Operations

The mission board has 18 mission types. The main objective and the kill card condition are scored separately.

| Assignment | Missions |
| --- | --- |
| Reconnaissance | Recce, Scout, Surveillance, Deep Recon, Battle Damage Assessment |
| Combat and defense | Hunter/Killer, Attack, Defend, Village Defense, Operation Phoenix |
| Rescue | Pilot Rescue, POW Rescue, Rangers in Peril |
| Communications and infiltration | Radio Relay, Wire Tap, Screen, Dead Drop, Breach |

### In the field

- **Terrain and visibility.** Patrol generated jungle maps with roads, rivers, culverts, villages, trenches and firebases. Trees block sight and can be destroyed. Weather and time of day change during a patrol.
- **Tracking.** Spot helps rangers discover hidden objects and enemy tracks. Viet helps interpret those tracks. Noise and contact can alert enemy patrols and draw reinforcements.
- **Opposition.** Local, regional and main force VC fight alongside NVA soldiers, commanders, counter-LURPs and snipers. Campaign heat and enemy equipment status affect what you encounter. Each unit has its own uniform, so you can tell them apart in the field.
- **Photography.** Frame living enemies and intact military assets. Only your best photo counts toward the patrol XP bonus, at 10% per valid subject.
- **Casualties.** Treat wounded rangers, carry casualties and request medevac. A landed extraction Huey waits up to 45 seconds. At Captain, you can request a secondary pickup and mark a clear landing zone with smoke during the two-minute search.

### Radio support

Call Bird Dog for reconnaissance, Spectre for fire support or Fast Air for a Mk 82 bomb, cannon strafe or napalm. Cobra gunships make cannon and rocket passes for two minutes. **Pop smoke near the squad** to reduce the risk of a friendly-fire pass. Support calls have separate two-hour in-game cooldowns. Mission restrictions, signal conditions, radio power and the operator's Comms skill matter.

### Campaign and progression

- Train Combat, Medic, Demo, Spot, Stealth, Comms and Viet up to five points each. Develop your roster through promotions, individual medals and career ribbons.
- Customize weapons and unlock captured equipment, suppressors, extended magazines and grenade launchers. Manage ammunition, medical supplies and carried equipment.
- Review memos, pursue high-value targets and spend intel to reduce heat, add missions to the board, draw cards or earn merit. Check Tactical Situation in the intel folder to manage campaign modifiers.
- Review the patrol report for XP, casualties, awards and bonus objectives.

### Kill cards

Open the deck below the mission map to play cards, check permanent unlocks or return queued cards before deployment. Equipment unlocks apply automatically. Captured weapons include the DP-27, RP-46 and PU-scoped Mosin-Nagant. Each has its own permanent unlock card and armory briefing. Other cards roll Bronze, Silver, Gold, Ruby or Skull rarity. Multiple cards can apply to one mission.

| Card | Bronze through Skull | Timing |
| --- | --- | --- |
| Intel | 10 to 30 intel | Immediate |
| Detailed Paperwork | 5 to 25 merit | Immediate |
| Good Chow | 10 to 50 HP per living ranger, up to maximum health | Immediate |
| Field Experience | 5,000 to 25,000 profile XP | Immediate |
| Agent Orange | Remove 30% to 70% of trees | Next mission |
| Birddog Preflight | Reveal 2 to 10 available enemy assets | Next mission |
| Cobra Support | 1 to 5 gunships on arrival | Next mission |
| Radio Priority | +15 to +55 percentage points, capped at 100% success | Next mission |
| Mission Payoff | Multiply final XP by 1.5 to 3.5 after other bonuses | Next mission |

### Additional cards

These eight cards are available in the current release.

| Card | Bronze | Silver | Gold | Ruby | Skull | Effect |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| Range Day | +3 | +6 | +9 | +12 | +15 | CBT per deployed ranger for one mission |
| Jungle Training | +5% | +10% | +15% | +20% | +25% | Ranger movement speed for one mission |
| Air Superiority | 15% | 30% | 45% | 60% | 75% | Shorter air support cooldowns for one mission |
| Defector | 200 px | 300 px | 400 px | 500 px | 600 px | Scouting radius of an allied guide for one mission |
| Lay Low | 5 | 10 | 15 | 20 | 25 | Heat removed immediately |
| New Opportunities | 1 | 2 | 3 | 4 | 5 | Extra missions on the current board |
| Hearts and Minds | 1 | 2 | 3 | 4 | 5 | Percentage points removed from each tactical variable |
| Black Market | 1 | 2 | 3 | 4 | 5 | Additional draws, resolved immediately |

Each **Defector** brings an AI ally with an AK-47 and 10 to 30 CBT. The guide joins on foot, follows the selected ranger, obeys the squad's rules of engagement and marks visible enemies and traps. Hover over nearby tracks to read the guide's identification. Guides appear in cyan on the sector map and occupy no roster or helicopter seats.

Air Superiority stacks up to 100% cooldown reduction. It does not shorten pickup or flight times. If the board cannot fit the full New Opportunities draw, you keep the card. Lay Low and Hearts and Minds also stay in the deck when they would have no effect.

![Kill card deck with multiple cards queued](docs/deck.png)

## Controls

| Key | Action |
| --- | --- |
| M / R | Toggle map / radio |
| P | Ready the camera when equipped |
| G / C / B | Frag grenade / smoke grenade / mine |
| V | Fire an M203 round at the cursor. Requires an M16 with the M203 attachment and a 40mm HE pack (8 rounds, 5 bulk). Range is 960 px. |
| F / I / N / T | Dressing / IV / morphine / first aid |
| Double-tap a ranger's number | Center the camera on that ranger |

## Credits

- **Gamiseus** for QuarterMaster
- **Eastern Front dev team** for weapon sprites
- **NamNguyenNVN** for sprites

## Development

Edit the modules in [recon-dev/src](recon-dev/src) in this checkout. [MANIFEST.txt](recon-dev/src/MANIFEST.txt) sets their order. Run `python recon-dev/build.py --package` from the repository root to regenerate `Recon/recon.lua`, its line map and the installable `Recon.zip`. Use `python recon-dev/build.py --where 9800` to map a runtime line to its source file.

Keep the version in `Recon/mod.json`, `Recon/qm.toml` and the startup log in sync. Use Git commits for changes and release tags for versions. Attach the generated **Recon.zip** to each new release. The launcher reads [the publishing metadata](Recon/qm.toml) from the repository.

Recon is a community mod by **cheeki** for Mud and Blood, inspired by the original Flash Recon. It requires the game and QuarterMaster.
