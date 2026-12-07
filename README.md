# SKQuests

A quest guide and journal for WoW Forever, by Scotskoogen-Chris. It's built in stages:

1. **Tracker** (this version): your tracked quests on dark rounded cards, under their zones, each zone
   with its quest count and a fold sign. Each quest shows its marker (dots in progress, "?" when
   done), "[level] title" coloured by difficulty, and its objectives; a finished quest says "Ready
   for turn-in" with a green tick. In a dungeon it lists that dungeon's quests; the swords switch to
   PvP quests.
   - Click a title to open the quest; shift-click to stop tracking it (or, with the chat box open, to
     link it). Click the marker to point the map arrow at the quest.
   - Hover a quest for everyone's progress on it in a group.
   - Timed quests count down (red and blinking in the last minute); failed quests say so.
   - Quest items are buttons on the quest's card; Spoken's Play buttons show when Spoken is installed.
   - The game's own tracker steps aside (see-through and click-through) while this one is on.
2. **Map marks** (needs the QuestieDB addon, its WoW Forever build): on the world map and the
   minimap, each on a soft dark smoke, with a tooltip of who and which quests:
   - the bee with a book: someone with a quest you can pick up now (your level, race and class, and
     the quests before it done; grey quests left out unless you ask for them),
   - the green bee with a tick: where to hand in a finished quest,
   - the bee: where your unfinished quests' targets are (creatures, objects, and who drops the
     items); spawns close together share one mark, in the middle of them.
   Each kind can be switched off on the Map marks tab, with sizes and the smoke's darkness.
3. The journal: quest chains, the next quest in each, and where to go.
4. A numbered route on the map.

The minimap button (the bee on a book, for SKTools' button box to gather): left-click opens the settings (as does `/skq`), right-click unlocks the tracker to drag it, and right-click again locks it. `/skq reset` puts the tracker back in its place; `/skq debug tracker` and
`/skq debug marks` print what they see.

Built so it can later become a tab of SKTools: the modules use the same services SKTools gives its
own (Host.lua stands in for them), and settings are stored the same way.

## Data and licence

GPLv3 (LICENSE.txt). The tracker comes from SKTools' own.

- Quest data: read live from **QuestieDB** by the Questie contributors
  (https://github.com/Questie/QuestieDB, GPLv3); nothing of it is copied into SKQuests.
- Minimap marks: **HereBeDragons** (by Nevcairiel), SKTools' minimap-only copy of its Pins part.

## Changes

0.3.2: Map marks' defaults: 24 px on the world map, 15 px on the minimap, targets grouped within 5% of the map, smoke 60%.
0.3.1: Fewer target marks: a target's spawns close together become one mark in the middle of them ("Group targets this close" on the Map marks tab). Quest givers are now the bee with a book, targets the bee.
0.3.0: Map and minimap marks from QuestieDB: quests to pick up (the bee), to hand in (the green bee with a tick) and your quests' targets (the bee with a book), on a Map marks tab. New files: Libs, Modules/Data, Modules/Marks, Media/MarkGiver, MarkHandIn, MarkObjective, Smoke.
0.2.11: Tracker tab: the card colour's label shortened (the how-to is in its tooltip) and the Default button moved clear of it.
0.2.10: The PvP swords a little lower, level with "Quests" and the count.
0.2.9: Quest title colours follow WoW Forever's bands: red 5+ above you, orange 3-4 above, yellow within 2, green 3-5 below (full experience), grey 6+ below.
0.2.8: Quest titles coloured by difficulty the classic way, worked out by the tracker (red, orange, yellow, green, grey): the game's own colour call gave no green. /skq debug tracker lists each quest's difficulty and your green range.
0.2.7: The cards' default background is black at 20% (Default on the Tracker tab puts it back).
0.2.6: "Ready for turn-in" (and a done quest's hand-in line) in green; the PvP swords in the middle of the title bar.
0.2.5: The cards' edge is now only a thin outline: before, it was a whole greyish box under the card, so no colour chosen could come out darker than grey (black was impossible). New file: Media/Ring.
0.2.4: Right-click the minimap button to unlock the tracker and drag it; right-click again to lock it.
0.2.3: The quest cards' background is chosen on the Tracker tab with the game's colour wheel and its opacity slider (Default puts back the starting colour).
0.2.2: The quest cards' background is #171A1F at 45%.
0.2.1: The minimap button only opens the settings (any click), and is no longer dragged: it is meant for SKTools' button box.
0.2.0: A minimap button (the bee on an open book): left-click shows or hides the tracker, right-click opens the settings, drag it round the minimap's edge. SKTools' button box gathers it. It can be turned off on the Tracker tab.
0.1.1: No dark background on hover any more (each quest has its own card); the cards darker and more see-through.
0.1.0: First version: the quest tracker.
