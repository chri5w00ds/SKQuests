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
2. **Map marks** (needs the QuestieDB addon, its WoW Forever build): see stage 4. Everything else is
   left to the game's own quest markers.
3. **Journal** (needs QuestieDB; left-click the minimap button or `/skq journal`): a guide and a
   diary. Kalimdor and the Eastern Kingdoms side by side, drawn from the game's own world map:
   scroll to zoom, drag to move, click a zone itself (lit gold under the mouse). The zone names show,
   all together, after a few steps of zooming in; a zone with every quest for you done is lit green.
   Each dungeon and raid is a round badge at its door (a key for a dungeon, a skull for a raid). It
   opens on the zone you are in.
   - Pick a zone or badge and a pane slides in over the other continent: the zone's quest chains as
     rounded buttons ("3/5" done) - Ready now (grouped by quest hub, the nearest first), In progress,
     Coming up (in the order they open) - then its single quests and its finished chains (greyed).
     Each chain stays whole, its steps in story order.
   - Pick a chain for its flowchart: a box for each step, branches side by side, each marked by
     shape - a tick (done, with the day, on pastel green), ">>" (a lead-in you went past), a grey cross (can't be done any more: a choice not taken, past its level, no giver), "?" (ready to hand in), dots (in your log), "!" (you can
     take it now) or a padlock (not yet, and why).
   - Pick a step for its story, who gives it and "Show on map" (the world map on that giver, their
     mark bigger, on top and pulsing five times until you close the map) along the bottom of the pane. Stories are kept
     once a quest giver has shown you the quest or it has been in your log, with the giver's words
     when you handed it in; for other quests, the text from LibQuestDB when installed (the QuestDB
     addon, optional), or else QuestieDB's short objectives line.
   - Along the top: search (quests, zones, dungeons and raids), Class, Professions and Here, each
     sliding a pane down over the map. Every quest for your race and class is in the journal, done
     or not; the diary (days and stories) is kept per character.
4. **The tracked chain**: press Track on a chain's flowchart in the journal (again to stop; one chain
   at a time) and its next five stops show on the world map and the minimap, each on a soft dark
   smoke with its step number, the next one pulsing, and a tooltip of who, what and which step:
   - the bee with a book: the chain's first giver,
   - the bee: a later step to pick up, or a step's targets (creatures, objects, and who drops the
     items; spawns close together share one spot),
   - the green bee with a tick: where to hand a step in.
   A finished chain stops being tracked by itself. Shift-left-click the minimap button hides or shows
   the marks; sizes and the smoke's darkness are on the Map marks tab.

The minimap button (the bee on a book, for SKTools' button box to gather): left-click opens the
journal, right-click the settings (as does `/skq`), shift-left-click hides or shows every map mark,
and shift-right-click unlocks the tracker to drag it (again to lock it). `/skq reset` puts the
tracker back in its place; `/skq debug tracker`, `/skq debug marks` and `/skq debug journal` print
what they see.

Built so it can later become a tab of SKTools: the modules use the same services SKTools gives its
own (Host.lua stands in for them), and settings are stored the same way.

## Data and licence

GPLv3 (LICENSE.txt). The tracker comes from SKTools' own.

- Quest data: read live from **QuestieDB** by the Questie contributors
  (https://github.com/Questie/QuestieDB, GPLv3); nothing of it is copied into SKQuests.
- Quest stories (optional): **LibQuestDB** (the QuestDB addon on CurseForge, MIT), read live when
  installed; nothing of it is copied into SKQuests.
- Minimap marks: **HereBeDragons** (by Nevcairiel), SKTools' minimap-only copy of its Pins part.

## Changes

0.9.17: Tracker: click a quest's circle to make it the active quest; click anywhere else on its card (its text included) to open it in the quest log. Shift-click its title still untracks it or links it in chat.
0.9.16: Tracker in a dungeon: its quests show even when the quest log files them under the zone they came from (The Stockade's under Stormwind, Westfall, Redridge...), going by the quest data's own place for each quest; dungeon names are matched loosely ("The Stockade" and "Stormwind Stockade").
0.9.15: Journal: clicking a step that is in your log also makes it the active quest (the map's arrow points at it), as well as showing its story.
0.9.14: Tracker: left-click anywhere on a quest's card makes it the active quest (the map's arrow points at it); right-click its title opens it in the quest log; shift-click still untracks it or links it in chat.
0.9.13: Tracker: the card under the mouse is filled more solidly (your card opacity plus 35 points, at most 85%) as well as its text turning white.
0.9.12: Map marks: click a bee to point the map's arrow at its quest, as a click on the game's quest circle does (for quests in your log).
0.9.11: Map marks: the bees now draw above the game's own quest circles on the world map, which covered them before.
0.9.10: Settings: the tabs sit side by side in one row (two rows only once there are more than six), and the tab content starts a row higher.
0.9.9: Tracker: the game's own quest tracker could come back into view when the world map opened; it is now kept see-through whatever makes it visible again. `/skq debug tracker` shows the game tracker's see-through level.
0.9.8: Tracker: the chain bees were cut off by the scrolling list; they now sit on their own layer over the tracker, pinned to their cards (hidden while a card is scrolled out of view).
0.9.7: Fixed: after a reload or login, the tracked chain (its map marks and the tracker's bees) only showed once the journal had been opened; the journal's chain list is now built in the background when a chain is tracked. `/skq debug tracker` shows the tracked chain and how many bees show.
0.9.6: Tracker: a bee just left of the card marks each quest in the chain you track in the journal.
0.9.5: Map marks: a "Stops shown ahead" slider (1 to 10, default 5) sets how many of the tracked chain's next stops are marked; 1 shows only where to go now.
0.9.4: Fixed a Lua taint error ("Auras cannot be accessed when secret while tainted by 'SKQuests'") from the game's objective tracker, seen on leaving a group. The journal no longer changes the quest log's selection to read a quest's story; it reads the story by the quest's place in the log. `/skq debug journal` shows whether this client supports that.
0.9.3: Journal: a wide chain's flowchart opens zoomed out to fit (down to half size), its boxes never squeezed below a readable width; drag empty space in a pane to move its content up, down and sideways; a chart wider than the pane opens on your current step.
0.9.2: Journal: shift + mouse wheel over a chain's flowchart zooms it (half to double size; the zoom is kept).
0.9.1: Journal: drag the story strip's top edge (the gold grip) up or down to resize it; the height is kept.
0.9.0: Stage 4, the tracked chain. The map marks no longer cover every giver, target and hand-in (the game's own quest markers do that); instead, Track a chain on its flowchart in the journal and its next five stops show on the world map and minimap, numbered by step, the next one pulsing: the bee with a book for the chain's first giver, the bee for later pick-ups and targets, the green bee for hand-ins. A finished chain stops being tracked by itself. The Map marks tab is cut down to match.
0.8.4: Quests you can never do any more count as finished, so they never keep a chain or a zone from done (green): the other side of a choice you made, a quest your level is now past, a quest no one gives, and anything that needs one of these. They show a grey cross and say why.
0.8.3: A zone's chains in a leveller's order, each chain kept whole: Ready now (next step to take or hand in, grouped by quest hub, the hub nearest you first), In progress, Coming up (in the order they open), then single quests and finished chains.
0.8.2: A lead-in (breadcrumb) quest you went past - its follow-up already taken or done - shows as skipped (">>") in the journal, counts as finished, and gets no map mark (the game no longer offers it). Done steps in a chain's flowchart are filled in SKTools' pastel health green.
0.8.1: Rolled back 0.8.0's zone detail (and `/skq journal mask`). The continent maps are drawn as the game's world map draws them (smooth scaling, not snapped to pixels), so zooming in looks softer rather than blocky.
0.8.0: Journal map: zoomed in, the zone open in the pane is drawn from its own map (several times the detail of the continent picture), cut to the zone's outline. `/skq journal mask` draws it without the cut, should the outline ever come out wrong.
0.7.6: Journal map: the zone names show after half as many zoom steps as before (still all together; a few run past their zone's edges), nudged up or down so no two overlap; the zoom goes up to 5 times again. Class and Professions close their pane when clicked again.
0.7.5: Journal: opening it no longer zooms the map; only Here (or the mouse wheel) does.
0.7.4: Journal: Here (and opening the journal) zooms the map in on the zone you are in; the continent names under the maps are gone (the map art names them).
0.7.3: Journal map: the zone names show all together, once you have zoomed in far enough for every zone to hold its name (never only some of them). Zooming in stops on that point on the way, and goes far enough for it.
0.7.2: The journal's title says SKQuests; its panes are in the window's navy.
0.7.1: "Show on map": the giver's mark pulses five times, once a second, then stays at its larger size.
0.7.0: Journal map: the zones themselves are clicked (lit gold under the mouse), no boxes on the names; scroll to zoom, drag to move; a zone's name shows once it is big enough on screen to hold it; a zone with every quest done is lit green.
0.6.1: Fixed an error when opening a chain in the journal (the quest colour passed one value too many).
0.6.0: The journal redrawn: both continents side by side from the game's world map, zones as parchment tags (green when done), dungeons and raids as badges at their doors, a pane that slides in with the zone's chains as rounded buttons, each chain as a flowchart with its branches, and the story along the bottom. Search for quests, zones and dungeons; Class, Professions and Here along the top. New file: Modules/Journal/Window.lua.
0.5.0: Quest stories from LibQuestDB (the QuestDB addon, optional): every quest's text, done ones included, where SKQuests has not kept the game's own. `/skq debug journal` says whether it is found.
0.4.2: Stories are also kept when a quest giver shows you a quest (taken or not), with the giver's words when you hand it in. A quest with no story kept shows QuestieDB's short objectives line instead, when it has one. `/skq debug journal` says whether QuestieDB has those lines.
0.4.1: The journal's zone list is grouped under headings: Zones, Dungeons, Raids, Class, Professions, PvP, Events and Other.
0.4.0: The journal (stage 3): quest chains and single quests zone by zone, every step marked by shape, who gives it and "Show on map", and each quest's story kept as a diary. Minimap button: left-click the journal, right-click settings, shift-left-click the map marks, shift-right-click the tracker. "Show the marks" switch on the Map marks tab. New file: Modules/Journal/Journal.lua.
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
