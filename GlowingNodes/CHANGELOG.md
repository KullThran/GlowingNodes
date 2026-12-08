# Glowing Nodes Changelog

## 1.6.2 (2026-12-08)
- The database's spots (the maps' faint veins and herbs, and the arrow) no longer show veins and herbs where Forever moved them: in Mulgore, Feralas, Felwood, Silithus and the Eastern Plaguelands the nodes gathered in Forever mostly had no 1.12 spot of theirs anywhere near. What you gather there still goes on the maps, and fishing pools stay.
- One spot taken out of the database: an Ooze Covered Gold Vein by Sen'jin Village, alone and out of place in Durotar.
- The arrow gives up on an empty vein or herb sooner: within 20 yards, with the spot ahead of you and no node picked for 2.5 seconds, it goes on to the next one (it used to wait till you stood within 8 yards, 4 seconds). The game picks nodes by 13 to 15 yards, so nothing picked by then means nothing is there now; further off it can't tell. Within 8 yards it counts whichever way you face, and once it has started, turning round to look or walking past the database's other spots of the same vein (copper, tin and silver listed where one vein grows) no longer starts it over; that is why it only moved on once you stood right on the spot.

## 1.6.1 (2026-12-04)
- Fixed: Switch Find Herbs and Find Minerals stopped switching. The game now lists town services (Mailbox, Repair, Innkeeper...) in the minimap's tracking, several of them on by default, and they were taken for a tracking you had picked yourself. Only tracking spells count now: herbs and minerals take turns again, and another tracking spell you pick (Find Treasure, Track Humanoids) is still left alone.
- Fixed: the arrow left a vein or herb for the next one before it could glow. It gave up on a spot after 4 seconds within 25 yards with no node picked, but the game often picks a node only at 13 to 15 yards. It now gives up only within 8 yards, about where you would gather it. Fishing pools are as before.
- /gn diag: the HereBeDragons line said no when the library was loaded.

## 1.6.0 (2026-11-29)
- Your weapon and your fishing pole: a new card, Your weapon, on the Fishing tab's With a pole view. The swap button, an icon in a bronze ring on screen, puts your fishing pole on with one click and your weapon (and off-hand) back with another; it remembers, per character, what you wore before the pole and which pole you fish with. It works in combat, has its own key (Key Bindings > AddOns > Glowing Nodes) and moves with a right-drag. Show it while carrying a pole (the default), only with the pole on, or hidden (only the key). Hiding it is easy: its right-click menu has Hide the button (the chat says where it comes back), and on the card the button itself, small and live, sits before its option: a click shows or hides it, greyed while hidden.
- Weapon back: when you're done fishing, your weapon goes back on by itself as combat starts (the default), or also when you mount up, or never. Only with the pole on and the weapon in your bags.
- After fishing (a box on the Your weapon card, off by default): your weapon goes back on by itself when you haven't fished for the seconds you pick (10 s to 5 min, 15 s to start): no line out, no loot window, out of combat. It only counts once you have fished with the pole on, so walking to the water with it doesn't, and the chat says when it happens.
- Your weapon and pole, a window of its own: your weapon and your fishing pole turning in 3D (their icon in a bronze ring where the client can't show a lone item), and in the middle your character as it would look with one or the other (With the weapon / With the pole; drag it to turn it). A gold Worn tag marks what you have on. Under them, the after-fishing box with its countdown, and the swap (out of combat; in combat the swap button on screen and its key do it). Open it from the swap button's right-click menu, the big Weapon & pole button on the Fishing tab (under its two views, on both), or /gn weapon (/gn arma); Esc closes it and it remembers where you drag it.
- Pick from your bags: under the weapon and the pole in that window, pickers for the weapon, the off-hand and the pole the swap puts on, from what you have in your bags and on you (the best item level first; arrows, the mouse wheel, or a click for the list with icons). A pick stands until you put something else on yourself; the character in the middle tries it on.
- Round icons: the swap button's, the arrow's, the Weapon & pole button's and the window's sit round in their bronze ring, with no square corner showing past it.
- /gn's help line now lists /gn arrow and /gn weapon in every language (the arrow was missing in eight of them).

## 1.5.0 (2026-11-17)
- The bobber glows by default, as the nodes do (it started off); untick Make them glow on the Fishing tab to have it off.
- The Fishing tab has two views, switched under the preview: Glow and sound, and With a pole, which now has room for hearing the splash, casting and looting, and the lure. The one key for everything (the game's Interact) is set right there: click and press a key, or right-click to take it off. Putting the lure on with the key has its own box.
- The bobber is seen through its glow: every look (the swirl, the runes, the pillar...) gets a soft see-through hole where the bobber floats, as the glow is drawn over the world. Nodes keep their glow whole.
- Fish with one key (a box on the Fishing tab, off by default): with a fishing pole on, your Interact key casts when the line is in, loots the bobber when it's out and puts on the best lure from your bags when the pole has none. A node in reach is still gathered, and in combat the key is the game's. You press every time.
- /gn diag: a window with a text to copy when you report a problem: the client, the console variables the addon sets (and what they were before), the range the game really keeps, what the glow sees, the settings, the log, fishing and the other addons loaded, with warnings for what gets in the way (the Interact Key off, another addon that marks nodes). It never holds your character's or realm's name.
- Share your log: the Map page's options export this zone or everything as a text code, to keep as a backup or pass to another character or a friend, and import one back. An imported code joins what you have (the same spot is joined, never doubled; the same code twice changes nothing), and a code cut short or changed is refused.
- Fishing lure: with a fishing pole on, the chat (and the bobber's sound) tells you when its lure has 30 seconds left and when it has run out, once each. On by default; a box on the Alert tab.
- Fixed: the Map page showed only the zone's blank parchment, without the parts you explored; it now draws them as the game's world map does, and a part explored while it is open shows at once.
- Fishing: double right-click to cast. With a fishing pole equipped and out of combat, a double right-click on the world casts Fishing; a single right-click stays as it was (loot the bobber, talk, turn the camera). You always press: nothing is cast on its own. On by default, in the Fishing tab's With a pole view.
- Rare nodes stand out: silver, gold, truesilver, dark iron, rich thorium and Black Lotus get a bigger glow with its pillar of light, RARE in gold over the level, a sound of their own and a "Rare node!" alert. On by default; a box on the General tab turns it off.
- The arrow to a point you pick: click a vein, herb or pool on the world map, the minimap or the Map page and the arrow leads there, even with nearer nodes or above your skill, until you reach it (it turns on if it was off). Click the point again to let go. On the Map page a right-click still forgets your point.
- The maps' points: a vein or herb you gathered in the last 5 minutes is fainter on the world map, the minimap and the Map page, as it isn't back yet; then it is bright again.
- The maps' points: the level a node needs is now in the game's difficulty colour against your skill, as on the glow (red, orange, yellow, green, grey).
- Intensity now goes down to 0%: no glow at all, on any tab.
- Fishing: a new look for the bobber, Outline, now its default: a thin, faint, still ring on the water round it, its middle empty, so nothing covers the bobber and you see it move when a fish bites (no halo, no sparkles, no pulse). Every bobber is moved to Outline once, even if you had picked another look for it; you can pick that one again with the arrows under the preview, and it stays.
- Hear the splash: a new picker on the Fishing tab: Off, Balanced or Fishing only (the default). With a fishing pole equipped, sound effects go up to full (and the game's sound and effects come on if they were off) and the rest down: on Balanced, music, ambience and voices to 30 %; on Fishing only, they go silent and the sounds of pets, emotes and error voices go off. Take the pole off and your own settings come back 10 seconds later (a quick swap to your weapon and back doesn't flip them), also after a game closed while fishing. A setting you change meanwhile stays as you leave it, and your master volume is never touched. Spells, creatures and steps are effects like the splash and can't be told apart from it. It doesn't know when a fish bites: it only makes the game's own splash easier to hear.

## 1.4.0 (2026-11-15)
- The arrow: a leather and bronze arrowhead on screen that points to the nearest ore vein or herb you can gather, with the item's icon and the yards under it. Once you are there and the node glows, the arrow steps aside for the glow. A spot you reach and find empty is skipped for 10 minutes, and the arrow fades while nothing is left to lead to. It hides in combat, in instances, on flight paths and while dead. It is our own frame, not a map waypoint.
- Turn it on and off with a key (Key Bindings > AddOns > Glowing Nodes), with /gn arrow (or /gn flecha), or on the new Arrow tab, where you also pick ore, herbs or both, whether it uses the spawn database spots too, its size, and whether it can be dragged.
- "Also above my skill" on the Arrow tab (off by default): the arrow also leads to veins and herbs you can't gather yet, so you know where they are. Off, it leads only to what you can gather now.
- The points on the minimap, the world map and the Map page show the icon of what the node gives, cut round: Tin Ore, Silver Ore, Peacebloom, Silverleaf... no longer one bead per kind.
- A Catalog tab lists every ore and herb with its icon and level: switch one off and it no longer glows, shows on the maps or draws the arrow.
- Database spots are one switch for the maps and the arrow (off by default): turned on anywhere (the General tab, the Map page's options and filters, the world map's filters, Open Map's menu or the Arrow tab), the maps show the spots and the arrow uses them. If you had turned it on for the arrow only, the maps now show them too.
- "My gathered spots", on by default: switch off your own points (and hide areas) on the world map, the minimap and the Map page, to see only the database's spots, or both off for a clean map. It sits next to "Database spots" in the Map page's Options (now in two columns), in the map filters and in Open Map's menu. With your points off, a database spot you have gathered shows as the database's again. What you gather is still logged.
- Fishing: a new Fishing tab (off by default) puts a pale blue swirl on your bobber, turning on the water with sparkles, so it's easy to spot. Its colour, size, brightness, height and sound are yours to pick.
- Glow looks: each kind's tab now picks how it glows, with arrows under the turning 3D node: Ring, Swirl, Rune circle, Pillar of light, Spark shower, Flames, Fireflies or Aura. The preview shows each look as you browse; your colour, size, brightness and pulse apply to all of them.
- Fishing pools: they can't glow (the game never picks them), so they go on the maps instead: where pools can appear, from the 1.12 database (with "Database spots" on), under a "Fishing pools" filter, and the pools you fish yourself, also in Forever's new zones (when the game says where the catch came from), with what each one gives. With a fishing pole equipped and "Fishing pools" on in the Arrow tab, the arrow leads from pool to pool: fish at each one, and one where you don't cast for 10 seconds is skipped for 10 minutes.
- Dropdowns: click the value of any picker (sound, volume, channel, zone, profile, language) and its choices open in a list under it; long lists scroll. The arrows and the mouse wheel still work.

## 1.3.0 (2026-11-13)
- Profiles: a new Profiles tab. Each character can keep its own settings ("Own settings for this character") or use the shared ones, as before; you can also make named profiles, use another character's, copy settings from one profile to another, delete one, or reset the one in use. A new profile starts as a copy of the settings in use. What you have gathered, the levels learned and the language stay account-wide.
- "Glow lasts" on the Ore, Herbs, Skinning and Chests pages: how many seconds a node glows once it lights up (up to 60), after which the glow goes out softly. Back at the same node after half a minute, it glows again. "Always" (the default) keeps it as before: as long as the node is your interact target.
- Database spots, off by default: a switch in the map filters (and in Open Map's menu) shows where ore veins and herbs can spawn, from the 1.12 world database, on the world map, the minimap and the Map page. They are fainter and smaller than your own points, each spot only on its own zone's map, and a spot you have gathered shows as yours instead. Only the classic zones: Forever's new zones (Zephras Isle, the Riverglades, Shen'dralas, Mount Hyjal) are not in any open database, so there the maps show what you gather.
- Fixed: the "Window size" caption sat on the bottom tab (About).
- Fixed: the filters under the map cut their names short ("Ore veins ..."); each is now as wide as its name and count, in every language.

## 1.2.0 (2026-11-11)
- Skinning zones on the Map page: purple areas where skinnable creatures roam, outlined the way the game marks a quest's area, each with the skinning it needs (its colour: how hard it is for you). Hover the label for the creatures' level and how many there are. They come from the 1.12 world database, so Forever may differ here and there. They show on the game's world map too. Off by default: the Skinning filter under the map (or on the filter button) shows them along with your hide areas. Labels that would cover each other are left out until you zoom in.
- Switch what the maps show from the map itself: a button on the Map page and one in the top right corner of the game's world map open the same little panel with ore veins, herbs and skinning (and, on the world map, its master switch).
- Works with Open Map. Its menu gets a Glowing Nodes section with the same switches (on the world map, ore, herbs, skinning), and our corner button stays away from its buttons. On its stitched map, the zones around the one you are looking at show too: their beads, hide areas and skinning zones, each in its place on the stitched world and above its art.
- The map zooms: mouse wheel over it (about the pointer) or the + and - buttons; drag to move a zoomed map.
- Back: the button (or a right-click on the map) goes to the map you saw before, or up to the continent. A continent shows a badge on every zone with points, names the zone under the pointer, and opens it with a click.
- Search box on the Map page: zones, nodes, creatures and drops. Results list the zones and where each match is logged; picking one opens its map with the matches standing out. A number (a skinning level) lights the skinning zones that need it.
- Fixed: a dark streak above the window's top left corner (and stray marks round the glow) came from specks left on the edges of the glow textures.

## 1.1.2 (2026-11-08)
- Chests glow too: treasure chests, lockboxes and other things you open in the world, in gold, with their own tab and alert. No level or number on them.
- New option, off by default: "Switch Find Herbs and Find Minerals". With both professions, the minimap tracks herbs and minerals by turns every 3 seconds while you move. Not in combat, towns or instances, never over another tracking you picked, and its sound is muted.
- When Mining or Herbalism goes up, the chat names the nodes you saw but couldn't gather yet that you now can: what, its level, how many and in which zones. It can be switched off on the Alert page.
- Fixed: in dungeons, where the game hides a node's name, identity and your position, a herb or vein picked from afar stayed "Level too low" with a "?" even once you stood at it. Its cursor is now read again as you walk up, so the glow turns to "in reach". The alert says "Name and level hidden here" instead of a blank name, and the glow shows no "?". Where the tooltip is readable, the name (and so the level) comes from it.
- Each node remembers what it dropped (ore, stones, gems, rare herbs): the map tooltip lists it, most often first, in the item's quality colour.
- New option, on by default: "Keep the Interact Key on the node". The game moves the Interact Key to whatever you have selected (the mob you just killed, an NPC), and the node next to you lost its glow; now the key stays on what's nearest. Switched off, or with the addon off, your own setting comes back.
- The window size ruler zooms the window as you drag it, about the mouse, so the ruler stays under it. Before, nothing changed until you let go, and then the window grew from its centre and ran off from under the mouse. The mouse wheel on the ruler also zooms about the mouse.
- Sliders fill up to the knob's centre, no longer past it.
- Fixed: a node first seen from far off left a "rough" point beside the real one on the map. The game picks nodes up to about 40 yards away, and the rough spot only merged within 25; it now merges from 45.
- Fixed: one vein mined in several pulls counted as several gathers. Pulls of the same vein within a minute are one gather.
- The maps are no longer redrawn every time the Interact Key comes back to a node it just held; only when a point is added, moves or counts up.
- A node is only placed exactly on the map when the game says you're in reach of it.
- Fixed: "Requires Skinning 105" learned on one mob made every mob of that name show that level. A corpse's level now follows its own mob level.
- Minimap points follow you into caves and towns with a map of their own, not only into a new zone.
- The Map page says your filters hide the points, instead of "Nothing gathered here yet", when they do.
- The texts now give the real reach (about 40 yards, not 15 or 20), and the help and About page list /gn range and /gn debug.
- The warning about other addons that use the same nameplate is gone: Glowing Nodes works on its own whatever else is installed.
- Steadier with targets whose identity the game keeps secret, and with secret error messages.
- Fixed: a node found from afar could say "Level too low" (and glow grey) even with your level well above what it needs, such as a level 1 Silverleaf at Herbalism 68. The game greys its cursor on a node out of reach too, and that was taken for "too low". A node's known level now decides, and the cursor is read again as you walk up to it.

## 1.1.1 (2026-11-07)
- Fixed: the glow could jump and flash wildly, worse the longer you played. Its pulse and turning ring leapt whenever it changed between out of reach, in reach and too low a level; they now move smoothly.
- Fixed: standing at the edge of a node's reach, the glow flared over and over as the game kept changing its mind. A change now shows once it holds for a moment.

## 1.1.0 (2026-11-07)
- Gathering map: every node you mine, pick or skin is logged on the zone's map, like GatherMate2. A node gathered again counts up instead of adding a point.
- Nodes are logged as soon as the glow finds them, even if you walk past: first roughly, where you stood, then on the spot once you're in reach of it. Their tooltip says "Seen, not gathered yet" and the level needed.
- Points in each kind's colour on the world map and the minimap, with a tooltip (name, times gathered, last time).
- Hides are areas, not points: mobs wander, so skinning marks a purple area (60 yards round) where skinnable creatures roam. Skinning inside it adds to it and moves it towards where you skin; its tooltip lists the creatures skinned there.
- New Map page in the options: the zone's map with your points, your position, filters per kind, the latest gathers, and buttons to clear a zone or the whole log. /gn map opens it.
- Window size, as in KullThranUI: zoom the options window from 50 % to 150 % with the ruler under the tabs, the mouse wheel, a typed percentage, or Ctrl + mouse wheel over the window.
- Language selector on the window's cover: any of the ten languages, whatever your client's.
- New look for the options window, in the alert card's materials: brown pebbled leather with a cream running stitch, bronze corner caps, the title on a bronze-rimmed chevron plate, a darker sunk page, leather plaques for tabs and buttons, dark wells in bronze rims for the controls, gems for colours. Much more contrast: cream text, warm gold headings.
- The window is 38 % bigger at 100 %.
- The glow previews show the node itself in 3D, turning slowly under its glow: a Tin vein, a Bruiseweed bush, a dead Timber Wolf. The Alert page's sample uses what you gather (Tin Ore, Bruiseweed, Light Leather) instead of the professions' icons, with the herb's real name.
- Map page: the zone's map fills the page; the latest gathers and the map options open as panels over it.
- The glow keeps its full size, column of light included, on a node the game picks far off (up to about 40 yards, the game's own limit), whatever the game does with the nameplate's scale; only its drop to the ground follows perspective.
- The glow finds the node's nameplate among all the game's nameplates when the game doesn't hand it over by name.
- Far off, the game can drop a node and pick it again a moment later: the glow now comes straight back, without fading in from nothing each time.
- Fixed: the glow could stay off on a node the game had already picked (its outline showing) when something else, another addon or the game's options, closed the nameplate setting the glow needs. The setting is now read as it really is, not as last left.
- Fixed: "You're doing that too fast" every little while. The nameplate switch the glow needs is a setting the game keeps on the server; it is now written at most once a second and stays on a moment after the glow goes, instead of flipping as the Interact Key hops between mobs, corpses and nodes.
- Fixed: a "Lua Taint: GlowingNodes" error repeating near corpses. Corpses are read with the game's tooltip data only, never through a hidden tooltip.

## 1.0.1 (2026-11-06)
- First release for WoW Forever.
- Ore veins, herbs and skinnable corpses glow in the world, in a colour of your choice for each kind, with the profession level they need on top.
- A soft sound for each kind and a RareScanner-style alert card with the node's icon, name and level.
- Options window (/gn): colours, intensity, size, pulse, light pillar, sounds, alert, and a live preview.
- Learns the level of nodes it doesn't know yet from the game's own messages.
- Nine languages: English, Spanish, German, French, Italian, Portuguese, Russian, Korean and Chinese.
