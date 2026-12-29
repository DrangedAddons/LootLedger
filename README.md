# LootLedger

Keeps a record of who got which drop in dungeons and raids on WoW Forever, and turns each raid night into a spreadsheet.

## What it does

- Writes down every drop: the item, who received it, and how (won by Need or Greed with the roll, handed out by the master looter, awarded through Gargul, or simply looted).
- Shows drops from green quality up. The "Show quality" box in the window changes that. Lower drops are still recorded. Recipes and patterns follow the same setting; untick "Recipes follow the quality setting" to give them a quality of their own.
- Knows which boss a drop belongs to from the loot tables of Dungeon Journal, Questie or ItemTree, if you have any of them installed.
- Starts a session the moment you zone into a dungeon or raid, with everyone in your party or raid on the list.
- Shows each session as a grid: players down the side, bosses across the top in the dungeon's own boss order, then trash loot. Bosses you skipped are there too, greyed out, and a rare spawn is added when you kill one. With Dungeon Journal installed, the bosses summoned for the dungeon set quests (Isalien, Mor Grayhoof and the like) are listed too, and a boss that is part of another's fight has its loot under that boss (Gyth under Rend). Each boss is shown by its portrait (hover for the name). A rare spawn's portrait has the silver dragon around it. Each cell holds what that player got from that boss: the icon's border is the item's quality, and a badge in its corner says how it was won (dice for Need, a coin for Greed, a bag for master loot). Settings can make the badge a small square of colour instead.
- Loot the master looter takes from a boss is **Unassigned** until it is handed out, so it never counts as the master looter's own.
- Lets you name a **disenchanter** and a **trash holder** for the raid. Loot sent to the disenchanter gets its own Disenchanted line in the grid, and trash drops the holder takes are marked, so neither counts as loot those players won.
- Files every session as a **pick-up run** by default, listed by date, time and instance.
- Keeps a separate history for each **group** you define, raid team or dungeon party. Start a group's run and its sessions go under that group.
- Has a **Groups** tab: build a member list from your friends, guild and current group, with name suggestions as you type. For anyone else, Enter looks the name up with /who and lists the players found to pick from. Give each member a main spec, and an offspec if they are flexible. Their role (tank, healer, melee, ranged) comes from the spec. Sort by role and the list is split into tanks, healers, melee and ranged.
- Lays a group out as **groups of five**: set it to Raid or Dungeon, pick the raid size, then drag players into slots. Counts the roles and classes of the layout. A bar on each slot shows whether that player is in your group (green), online and not in it (red), or offline (grey).
- **Compare groups** puts two groups side by side, each with its layout, bench, roles, classes and what it brings. Drag a player onto a slot or the bench of the other group to move them there; drop them on a taken slot and the two swap groups. Hold Ctrl while dropping to copy them instead, so they are in both.
- Shows **what the group brings** in a table: raid buffs, boss debuffs, interrupts, dispels and cooldowns, had or missing. Hover a row to see who brings it, or for a missing one, which class and spec could.
- **Loot master** tab: what you loot as master looter is listed until it is handed out. Start a roll on an item (players get a window with Main spec, Off spec and Pass, or type /roll), name the winner, trade it, give it to someone by hand, or send it to the disenchanter. Group chat gets a header with the item, how to roll, a countdown of the last seconds and a closing line with the highest roll; the start, the countdown's first line and the close are raid warnings when you lead or assist the raid. Test rolls show all of it on your screen only. The pinned list also has a **Death roll** button: pick two players, a starting number and, if you like, a gold wager, and LootLedger announces the game, picks who starts, follows the /rolls, points out a roll that doesn't count and names the winner. Each item shows how long it can still be traded. **Pin the list** (`/ll pin`) to keep it on screen in a small window of its own, where the rolls open under the item as they come in, each with what that player has on in that slot, the loot they have had from each raid group, and how many sessions of each raid group they were at ("1+3"; hover it for a tick or a cross for every session). Opening a trade shows the same for the item you are handing over. **Scan gear** on the Groups and Loot tabs inspects the whole group, and a click on a player in the loot grid opens their gear. The pinned list's **Loot history** button (`/ll loot`) shows today's loot in a small window, as a list or as the grid; tick Show all for every session. What each /roll number stands for (main spec, off spec, your own), its priority and its colour are set on the Settings tab.
- **Arrange raid** moves everyone in the raid to the party your layout has them in and sets their role (tank, healer, damage) from their main spec. The order inside a party can't be set.
- **Invites a whole raid group** with one button and turns the party into a raid.
- Put your groups in any order: open the group list on the Groups tab and drag a group by its handle.
- Gives each raid group a **summary**: every member with a running total of what they have been given this phase. Click a player to see each drop. Start a new phase when the totals should begin again. **Combine** adds what the same players got in your other raid groups.
- Has a **raid calendar**: plan a dungeon, raid, PvP or anything else for your raid groups, once or repeating every week or two. A placeholder keeps a slot for something not decided yet. The group's summary shows the raid that is on now or the next one.
- Shows the history in a window: pick All, the pick-up runs or one group, pick a session, see every boss and who got what. A by-boss list is there too, under View.
- **Everyone's LootLedger shows the same loot.** When the master looter, the raid leader or an assistant hands a drop out in their LootLedger, it goes to every other LootLedger in the group: who got it, the roll, and whether it was sent to be disenchanted. Someone who joins late or reloads is caught up on the whole evening.
- **Deciding a drop again:** right-click any drop in the loot history and choose **Put back on the Loot master list** or **Re-roll this item**, for loot that group loot handed out before you could roll it your way. The item stays with whoever got it until they trade it back to you; then you trade it to the winner from the list like any other. The log follows your decision.
- **Send a session to someone else:** Shift-click a session while typing in chat (or use Link in chat) to link it. Another LootLedger user clicks the link, looks the session over and imports it into their own loot history, tagged with one of their groups. Handy when a second raid group has its own loot master. A raid you have a session of yourself can be merged into it instead, and the merge can be undone. A raid group's whole phase can be linked the same way, from its Summary line: the other player ticks the sessions to import.
- Works with **Gargul** if you use it: items you award through Gargul are logged to the winner with the winning roll, and the two addons share the disenchanter. Only you need Gargul; nobody else in the raid needs anything.

## Using it

- `/ll` opens the window.
- **Sessions list:** a night with several sessions folds into one day line; older months and years fold into their own lines. Click a line to open or close it. The minimap button does the same; right-click it for the Settings tab.
- **Groups:** the Groups tab. New group makes one; name it, set Raid or Dungeon and the size, and add its members. Click a member to set their spec. Drag a member onto a slot to place them, or click an empty slot to pick one from the bench.
- **Summary and phases:** pick a raid group under Show and it opens on its Summary. New phase starts the count again from now; the earlier phases stay in the dropdown next to it.
- **Main spec and off spec:** the summary has a Main spec and an Off spec column next to Loot. Loot is the two added up; untick **Count off spec** and Loot is main spec only. A drop is off spec when it was won on an off spec roll or Gargul awarded it as off spec; for anything else, right-click the drop and choose "Mark as off spec". The spreadsheets and the copied table say Main spec or Off spec for each drop too.
- **Calendar:** the Raid calendar tab at the top of the window, or `/ll calendar`. Click a day to see its events and add a new one: choose the raid group, the type and which one (or Placeholder), the start time and whether it repeats, then Add to calendar. Click an event to select it: change or remove it, open its group on the Groups tab, or open it in Loot history (what dropped if it was run, or the group's members to invite if it is still to come). Add event starts a new one on the same day. For a repeating event you choose whether the change is for that date, that date and later, or every date.
- **Running a raid group:** on the Groups tab, Invite all invites the players placed in its layout (the bench and placeholders are left out; everyone on the list when nobody is placed) and starts the group's run. Start group run does the same without inviting (`/ll start Name`). End group run or `/ll stop` goes back to pick-up runs; so does leaving the group.
- Set the disenchanter and trash holder at the bottom of the Groups tab (the disenchanter is also in each member's spec menu), or with `/ll de Name` and `/ll bank Name` (or target the player and type `/ll de`).
- Right-click a drop to mark it as disenchanted or delete it.
- **Search** on the Loot history tab finds drops by item, slot ("back", "cape", "boots") or type, boss or instance, across every session listed under Show. "token" lists the tier tokens. A player's name or a class ("mage") lists those players, each with their loot under the name.
- `/ll sync` sends the evening's loot decisions to the group again if you are the master looter, and asks for them if you are not. The Settings tab has a box to turn syncing off.
- A drop under the wrong boss? Right-click it and choose "Move to boss", then pick the boss it came from, or Trash.
- A drop under the wrong player, or traded on afterwards? Right-click it and choose "Move to player", then pick who has it.
- Don't want to see an item at all? Right-click it and choose "Ignore this item from now on". The Settings tab lists ignored items so you can bring one back.
- A session is tagged with a raid group, or with none (a pick-up run). Right-click it for "Tag as" or "Remove the group tag". The Tag column of the sessions list shows it.
- Right-click a session and choose "Add a note" to leave yourself a line about it.
- Right-click a session to copy or delete it.
- In a party or raid but not inside yet, the window shows the current group, so you can set the disenchanter and trash holder before the first pull.
- In the grid, the mouse wheel scrolls the players. **Order players by** above it sorts them by role, name, class, party or loot; a raid group's summary has the same dropdown and follows the same choice. A player's drops from one boss sit up to four to a line. If a session has more bosses than fit, a scroll bar appears along the bottom of the grid; Shift + wheel scrolls the bosses too.
- The Settings tab has a **Testing** section: a sample run, test items for the Loot master list, a simulated roll, a test roll your group can roll on, and the master loot setup window. `/ll test` and `/ll test clear` add and remove the sample run too.
- When you become the master looter, a setup window asks for the session's group, the disenchanter, the trash holder and the loot threshold. Done starts the session.

## Spreadsheets

Two ways:

- **Copy run** or **Copy night** in the window gives you a table to paste straight into Excel or Google Sheets.
- For a formatted file per night: type `/reload` (or log out), then run `Make spreadsheets.bat` in the addon's `tools` folder. It writes one `.xlsx` per group and night into `Documents\LootLedger` (pick-up runs in their own folder), with the players-by-boss grid, a sheet by boss, a sheet by player, and a sheet for what the disenchanter and trash holder were given. This needs Python with openpyxl (`python -m pip install openpyxl`).

## Good to know

- The calendar is yours alone: nobody else in the raid sees it, and it doesn't touch the game's own calendar. Times are your computer's local time.
- Recording happens only inside a dungeon or raid. Dungeons can be switched off in the settings.
- A session is one run of an instance. Leave and come back within half an hour and it carries on; after a reset, or when a boss you already killed is up again, a new session starts. A raid lockout counts as one session across its evenings.
- The raid calendar shows each planned raid's art: its loading screen behind the day, its icon on the line. A placeholder gets the art its note names ("Hyjal - 20man").
- Shift-click or Ctrl-click sessions to select several, then right-click for what you can do with all of them: combine, copy, move or delete. If one run ends up as two sessions, this is how you make them one. Sessions of different dungeons can be combined too: each dungeon gets a bracket over its bosses.
- Zone in and straight out again without seeing a mob, and nothing is kept.
- Forgot to start the group's run before zoning in? Start it inside: the session already open becomes that group's.
- Placeholders: on the Groups tab, type any name and click "Add as a placeholder" under the matches. It is a name with no character behind it, for somebody you were told about and can't find yet. Its line and its slot in the layout are filled orange. Click it to pick a class and spec, so the plan counts it. Right-click it and pick "Replace with a character" once you know who it is; it also becomes the player by that name when they join your group. Invite all leaves placeholders out.
- Boss or trash is read from the corpse when your character opens it. A drop your character never saw on a corpse is looked up in Dungeon Journal, Questie or ItemTree. If none of them knows it, it is placed by timing and shown with a `?`.
- In the Groups tab, hover a name to see level, class, guild rank and where that player is.
- In a raid group's summary, click a column heading to sort by it.
