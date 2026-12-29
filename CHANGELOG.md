# Changelog

## 0.103.0

/reload is enough.

- **Sessions attended, on every roll.** In the pinned Loot to hand out window, each player's roll now has a Sessions cell next to their loot: how many sessions of each raid group they were at, as "1+3". The numbers are in the order of your raid groups, the same for every player, so two rolls compare number by number.
- **Hover it** for the list: each raid group with "3 of 5", and a tick or a cross for every session, oldest first. The last line says when they last raided with you.
- A player who was at no session at all has the numbers in orange.
- The Loot master tab's list of rolls has the same numbers after each roll, and the same list when you hover a roll.
- It counts the sessions of the phase each raid group is in, like the loot next to it. With more than one phase, the hover has the total over all phases too. Pick-up runs aren't counted.
- The pinned window is a little wider to make room.

## 0.102.0

/reload is enough. Everybody in the raid who runs LootLedger should update: an older version doesn't know about unassigned loot.

- **Unassigned loot.** What the master looter takes from a boss is no longer written down as the master looter's own loot. It is "Unassigned" until it is handed out, and it is in nobody's loot count.
- **Where it shows:** an Unassigned line under the players in the group summary and in a session's grid, over Disenchanted. Click the summary's line to list the drops, each with who is holding it.
- **It becomes somebody's loot** when the loot master names a winner on the Loot master list (a roll, Give, or the loot master keeping it), when a Gargul award names somebody, or when it is moved to a player from the drop's menu. Taking a decision back makes it unassigned again.
- **By hand:** a drop's right-click menu has "Mark as unassigned" and, for an unassigned drop, "Mark as <holder>'s loot".
- **Between ledgers:** the other players' ledgers show the same drops as unassigned, and follow the loot master's decisions as before.
- **Items already waiting** on your Loot master list are marked unassigned the first time each character logs in with this version.
- Search: "unassigned" lists these drops. They aren't under the holder when you search a name or class.
- The spreadsheet has them as "Unassigned", in a block of their own.

## 0.101.0

/reload is enough.

- **Search lists players.** Type a class or a player's name in the Loot history search and it lists those players, each on their own line with their loot under it. "mage" shows every mage.
- A mage with no loot is listed too, marked "no loot". Players come from the group's member list, plus anyone who has loot in the sessions listed.
- A player's line shows the class and how many drops. Click it to fold that player's loot away.
- Drops the words find some other way (a tier token mages can use, an item with the word in its name) follow under "Other drops".
- A word that names no player gives the plain list of drops as before: "mage cloak", "token warlock".
- What was disenchanted is nobody's loot: the disenchanter's name still finds it, their class doesn't.

## 0.100.0

/reload is enough.

- **Search by class.** Type a class in the Loot history search to list what players of that class have: "warlock", "priest".
- It works with the other words: "mage cloak", "warrior molten core", "priest off spec".
- A class word still finds the tier tokens that class can use, so "warlock" lists both. "token warlock" lists the tokens alone.
- The class is the one saved with the drop, the same one that colours the player's name in the list. A drop the loot master is still holding counts under the loot master's class.

## 0.99.0

/reload is enough.

- **Search finds tier tokens.** Type "token" or "tier" in the Loot history search to list the tokens that dropped, such as Corrupted Helm of the Harbinger.
- **By class too:** a token is also found by the classes it is for, so "token warlock" lists the tokens a warlock can use.
- What counts as a token: an item the game files under Miscellaneous that only some classes can use (the "Classes:" line in its tooltip). Nothing is listed by hand, so later raids' tokens are found the same way.

## 0.98.0

/reload is enough.

- **Search by what an item is.** The Loot history search now also finds drops by slot and type: "back", "chest", "feet", "trinket", "cloth", "plate", "sword", "shield", "weapon", "recipe".
- The slot, type and kind are the game's own words for the item, so anything the game calls it works ("two-hand", "held in off-hand", "trade goods").
- **Other names for a slot work too:**
  - head: helm, helmet, hat
  - neck: necklace, amulet
  - shoulder: shoulders, pauldrons
  - back: cloak, cape
  - chest: chestpiece, body (and robe for robes)
  - wrist: wrists, bracers
  - hands: gloves, gauntlets
  - waist: belt
  - legs: pants, leggings
  - feet: boots, shoes
  - finger: ring
  - weapons: weapon, 1h, 2h, main hand, off hand, mh, oh, ranged, staff
- Words combine as before: "blink cape" finds the cloaks Blink got, "plate feet" the plate boots.
- A word is found anywhere in a name, so "hand" finds gloves and main hand weapons alike; "hands" or "gloves" finds only gloves.

## 0.97.0

/reload is enough.

- **Search on the Loot history tab.** Type in the Search box next to Show and the right side lists every drop that matches, newest first: the item, the day, the instance and boss, who got it and how.
- **What it looks at:** the item's name, the player, the boss, the instance, how it was given ("main spec", "need", "master loot"), the Disenchant and Trash holder marks, "off spec", and the group's name. Several words narrow it down: "blink crystal" finds Blink's crystals.
- **Where it looks:** the sessions listed under Show. Pick "All" to search every group.
- A drop in the results works like anywhere else: hover for its tooltip and rolls, right-click for its menu, Shift-click to link it. Click it to pick its session on the left.
- Clear, Esc in the box, or clicking a session ends the search.
- Drops below Show quality aren't listed; the line over the results says how many more there are.

## 0.96.0

/reload is enough.

- **The Gear and Materials headings fold.** In a group's summary, under Disenchanted, click "Gear" or "Materials" to fold its list down to the heading and its count; click again to list it. Each heading has a + or - in front.
- Folded headings stay folded through Expand all and Collapse all, until you click them again or reload.

## 0.95.0

/reload is enough.

- **Like materials are one line.** In a group's summary, under Disenchanted > Materials, every drop of the same material is now one line with the total ("Nexus Crystal x7"), whichever day or boss it came from. Next to it: how many drops over which days, and who holds them.
- The most of a material comes first.
- Click a material's line to list its drops as before, each with its date, source and who it went to. Click again to fold them. Shift-click links the item.
- Expand all leaves the materials folded.

## 0.94.0

/reload is enough.

- **The layout shows who is around.** On the Groups tab, each filled slot of a group of five has a bar down its left edge in the colours of the member list's status column: green for in your group, dark green for in your group and disconnected, red for online and not in your group, grey for offline or not known. A placeholder's slot stays orange with no bar.
- Hovering a slot says it in words ("Online, not in the group").
- The bars follow the guild and friends lists and the group as they change, like the status column.
- Compare groups has the same bars on both groups' slots.

## 0.93.0

/reload is enough. Everyone who should see the same loot needs this version.

- **LootLedgers in a group keep each other up to date.** Until now only the loot master's ledger knew who an item was handed to, and everybody else's showed the loot master as having taken everything. Now a decision made in one ledger goes to every other LootLedger in the party or raid: who got the drop, the roll and what it was for, the disenchant and trash holder marks, main or off spec, and the boss a drop was moved under by hand.
- **Whose decisions count:** the master looter, the group leader and a raid's assistants. Their ledgers send, and everybody's ledger takes what they send. Anyone else's changes stay in their own ledger.
- **Catching up.** A ledger asks for the decisions when you log in, reload, enter the instance or join the group, and the master looter's ledger sends the whole evening again (the leader's, when there is no master looter). That includes what was handed out before the update. `/ll sync` does the same by hand.
- **Covers every way of deciding:** the Loot master list (rolls, Give, the disenchanter, taking a decision back), Move to player and the marks in a drop's right-click menu, and Gargul awards you make yourself.
- A drop your ledger never saw picked up (you were out of range, or joined later) is written down from the loot master's ledger once it is decided.
- A drop changed this way says "Synced from Name." in its tooltip. With chat lines on, each one is said in chat; a whole evening arriving at once is one line.
- The rolls you saw in chat for a loot master's roll are kept on the drop, so its tooltip lists them as the loot master's does.
- Settings has **Sync loot decisions with the group's other LootLedgers**, on to begin with.
- Not sent: deleting a drop, and drops nobody has decided anything about (everybody's ledger wrote those down from chat already).

## 0.92.1

/reload is enough.

- **Invite all leaves placeholders out.** It invites the players in the layout who have a character behind their name. The chat line says how many placeholders were not invited, and the button's tooltip says they aren't. A placeholder can still be invited by hand from its right-click menu, for a name you believe is a real player.
- A raid group's party becomes a raid when the players invited make it more than five. Placeholders no longer count towards that.

## 0.92.0

/reload is enough.

- **Placeholders on a group's list.** A name with no character behind it: somebody you were told about and can't find in the game yet, or a seat you are keeping. On the Groups tab, type the name in the Add box and click **Add "name" as a placeholder** under the matches. The name is kept as you typed it.
- **A placeholder's line and its slot in the layout are filled orange**, in the member list, the layout and the compare view, and its status reads "placeholder".
- **Class and spec for a placeholder.** Click it: the menu starts with **Class**, which you pick by hand. With a class picked the menu comes back with that class's specs, and the placeholder counts in the roles, classes and buffs like anybody else.
- **Replace with a character.** Right-click a placeholder and pick it: the Add box asks "Who is ...?", and the player you pick or type there takes the placeholder's place, with its slot. A name nobody has renames the placeholder. Escape stops asking.
- A placeholder also becomes the player by that name when they join your party or raid, as a name typed by hand did before. A name that /who couldn't find and Enter kept "as typed" is a placeholder now: same thing, new look.
- Placeholders are left out of the phase summary, and a removed one isn't kept as a former member.
- **Fixed: undelivered loot showed on every character.** The Loot master list was saved for the whole account, so an alt saw the main's items as "not in bags". The list is each character's own now. Items already on it go to the character whose session they dropped in, the first time that character logs in.
- **Fixed: a player's gear could land on the wrong roll.** Gear sent with a roll was matched by the item's number on the list, and every loot master's list counts from 1. It is matched by the roll itself now.

## 0.91.1

/reload is enough. A pass over how much work the addon does; nothing looks or behaves differently, except the fix at the end.

- **A drop the quality setting hides no longer redraws the windows.** Every grey and white used to repaint everything open. With "Show" on Epic that is nearly every drop in a raid.
- **The Loot history tab is only drawn while it is the tab showing.** It used to be rebuilt behind the Groups, Loot master and calendar tabs on every change.
- **Session drop counts are remembered** between redraws. They were counted again from every drop of every listed session each time; that was most of the cost of the sessions list folded into days.
- **A gear inspect recolours its square** by the name and nothing else. A full raid scan used to repaint everything about forty times.
- **Opening a corpse as loot master** no longer reads the whole raid again for every candidate of every item.
- **The Groups tab** doesn't go through the guild for the suggestion list while the Add box is empty, and doesn't work out buff coverage again when the players and specs are the same.
- **Phase summary:** opening a player's line or changing the order no longer adds the whole phase up again.
- Three game events the addon listened to and did nothing with (target, mouseover, nameplates) are no longer listened to.
- Smaller ones: the raid lockout being told again, the calendar's instance list, roll types, the login tidy-up of recent sessions, a phase import's progress line, answering a link clicked twice, opening the window (drawn once, not twice).
- On the saved data of a real character (39 sessions, 6,360 drops), a change with the Loot history open went from about 1.8 ms of Lua to 0.8, and with ten times the sessions from about 10 ms to 2.3. A hidden drop went from 2.5 ms to nothing.
- **Fixed:** changing the quality setting on the Loot history tab left the loot counts on the roll lines at the old quality until something else changed.

## 0.91.0

/reload is enough.

- **Groups tab: the status column shows online or offline.** It used to say "here" or "not here", which the colour already told you. The colour still says whether they are in your group: **green** in your party or raid, **red** online but not in it, **grey** offline.
- The game only says who is online for your party or raid, your guild, your friends list and the last /who. Anyone else reads **unknown**, in grey.
- A group member who disconnects reads "offline" in green.
- The guild and friends lists are asked for again every 15 seconds while the Groups tab is open, so the column keeps up.
- The line above the list now says "in group" where it said "here".

## 0.90.0

/reload is enough if you have restarted the game since 0.88.0. Sender and receiver both need 0.90.0 for a phase link.

- **A whole phase in one link.** In a raid group's session list, shift-click the **Summary** line while typing in chat, or pick it and press **Link in chat**. The link is for the phase the summary is showing: the current one, an older one, or all phases.
- **Clicking a phase link** opens the import window on the list of that phase's sessions: date, name, raid or dungeon, drops. Tick the ones you want and press **Import**. They are fetched and imported one after another, and each line says how it went.
- **What is ticked to begin with:** everything you don't have yet. A session you imported or merged before is left unticked.
- **Raids you have a session of yourself are merged into it**, as with a single session's link (the lockout number, or the kills and drops). The list says which ones up front. **Where they differ keep** applies to all of them. Each merge can be undone from that session's right-click menu.
- **Dungeons are always sessions of their own.**
- **Right-click a line to look that session over first**, in the same view a single session's link opens. **Back to the list** returns without importing it.
- New sessions get the tag picked at the bottom; your group with the same name as the sender's is picked for you.
- Clicking the link again later asks for the list afresh, so sessions added since show up.
- If the sender doesn't answer for one session, the rest are not waited for. Press Import again when they are back.

## 0.89.0

/reload is enough if you have restarted the game since 0.88.0. Sender and receiver both need 0.89.0: a session sent from 0.89.0 can't be read by 0.88.0, which says to update.

- **A raid you already have can be merged.** When a raid session someone sends is one you have a session of yourself, the import window offers **Merge into my session** instead of adding a second one.
- **How it knows it is the same raid:** the game's lockout number, which is now sent along with a session. The same number is the same raid; two different numbers are never merged, whatever else is alike. When one side has no number (a session sent from 0.88.0), a player in both and a boss that died at the same moment in both say so, or the same drop to the same player at the same moment.
- **What merging does:** drops you don't have are added, in among yours by time. So are kills you missed, with their drops under them, and players who weren't in your roster. The window says the numbers before you press Merge: how many it adds, how many are in both, how many are written down differently.
- **Drops both have but differently** (who got it, how it was won, its mark, main or off spec, its boss): hover the line in the window to see them. **Where they differ keep** is yours to set: mine (nothing of yours changes) or theirs (those drops become as the sender has them). This is the one to use when the sender was the loot master and you only saw them pick everything up.
- **Undo:** right-click the session, **Undo the merge from** that player. What was added goes and what was changed is back as you had it. The session's tooltip lists what was merged in, and a merged-in drop says so in its own tooltip.
- Merging the same session again only adds what is new since.
- Not while it is being recorded: a session you are inside the raid for can be merged once you are out.
- **Dungeons are never merged.** A dungeon run someone sends is always a session of its own, with no warning about your own run of it.
- **Imported sessions stand out in the list:** their date and time are in the blue of the link.

## 0.88.0

A new file: restart the game for this one, /reload is not enough. Both players need 0.88.0 or later.

- **Send a session to another LootLedger user.** Link a session in chat; whoever has LootLedger clicks the link, looks the session over and imports it into their own loot history.
- **Linking:** Shift-click a session in the Loot history list while you are typing a chat line, or use **Link in chat** (the button under the session, or the session's right-click menu), which opens a chat line with it. It works in any chat: whisper, party, raid, guild, a channel.
- The chat line reads `[LootLedger: Hyjal Summit, 21 Dec 20:14 - k3f9a2xw]`. Players with LootLedger see it as a blue link; others see the text.
- **Clicking a link** opens a window and asks the player who wrote the line for the session. It comes over in pieces: a dungeon run in a second or two, a long raid night in up to 20 seconds. The window counts them.
- **Looking it over:** the window shows the session as the loot history draws it, players by boss, with its bosses, drops, players, who recorded it and the group it was tagged with there. Nothing is saved yet.
- **Importing:** pick the group to tag it with (a group of yours with the same name is picked for you) and press Import. It goes into the loot history at its own date, with every drop, who got it, how it was won, the rolls and passes, main spec or off spec, and the marks set by hand. It counts in that group's summary like a session of your own.
- An imported session says who it came from in its tooltip. Nothing is ever recorded into it.
- Importing the same session again replaces the earlier copy, so the sender can fix something and send it once more.
- If you were in that raid yourself and have your own session of it, the window says so before you import: the loot would count twice.
- A session can only be fetched by somebody who has its link, and only while the player who linked it is online. The sender gets a chat line each time it is sent.
- Addon messages don't go through during a boss fight. A link clicked then says so; a session being sent waits for the fight to end.

## 0.87.1

/reload is enough.

- **Traded items leave the Loot master list reliably.** An item could stay on the list after you had traded it, mostly when the other player opened the trade. Three faults were behind it:
  - The addon read what was in the trade window each time it changed, also while the window emptied as the trade went through, and then had nothing to go by. It now keeps what was in the window when you accepted.
  - When someone else opens the trade the game doesn't always have their name at once. Without it nothing was put in and nothing was counted. The name is asked for again, and read from the trade window if need be.
  - An item traded to someone other than the player you had named was ignored. It now leaves the list, and the log names who you traded it to.
- **A second check on your bags.** For a few seconds after a trade closes the addon looks at your bags: an item of the list that is no longer there was traded, whatever the game reported.
- A cancelled trade leaves the item on the list, and so does taking the item out of the window before trading.

## 0.87.0

/reload is enough.

- **Loot to hand out: each roller's loot this phase.** A roll's line in the pinned list now names the raid groups that player has loot from in the current phase, with the loot count under each name. It sits between the roll and what they have on.
- **Hover a group** for that loot: the items, newest first, with the date and "off spec" where it was one.
- The count is the summary's Loot number: off spec is in it only while Count off spec is ticked. What was disenchanted or is held by the trash holder is not the player's loot and is left out.
- A player with nothing says "no loot this phase".
- Two groups fit. With more, the second cell is "N other groups" with their loot added up, and its tooltip lists each.
- The window is 200 wider to make room.
- Pick-up runs are no raid group's and are not shown.

## 0.86.0

/reload is enough.

- **Trading with the disenchanter puts every disenchant item in.** Open a trade with the disenchanter and everything on the Loot master list that is marked to disenchant goes into the window, up to the six places a trade has. Before, only one went in.
- The items go in one after another, a fifth of a second apart. They used to be put in all at the same instant, and the game took the first only.
- An item sent to disenchant before you changed the group's disenchanter goes along too, and the log gets the name of who received it.
- The same for any player: everything on the list that is theirs goes into one trade.
- With more than six, chat says how many are left: trade again for the rest.

## 0.85.1

/reload is enough.

- **Trade works for items put back on the Loot master list.** The Trade button was switched off for a drop that came back from the loot history. It is on now once a winner is named, as for any item.
- When the player who got the item trades it back to you, the list notices it in your bags: the line stops saying "<name> has it", shows the item's own trade time, and Trade puts it in the trade window for the winner. Once traded it leaves the list.
- Trade pressed while the item is still with the other player opens the trade and says in chat that the item isn't in your bags yet.

## 0.85.0

/reload is enough.

- **Send a drop back to the Loot master list from the loot history.** For loot that group loot handed out before you could deal with it your way. Right-click a drop:
  - **Put back on the Loot master list** puts it on the list and opens the pinned list. Roll it, give it or send it to the disenchanter from there, as with any item on the list.
  - **Re-roll this item** does the same and starts its roll at once.
- The menu is the same one everywhere a drop is listed: the Loot history tab, the grid, the summary and the Loot history window.
- **The item is still with whoever got it.** The list says "<name> has it", and when you name a winner the group is told "<winner> gets it. <name> has it: please trade it." There is no Trade button for an item you don't hold.
- The log follows the roll: the winner you name is who the drop is listed under. Take the decision back and it is listed as it was before.
- If the player who has it wins, it stays with them and leaves the list.
- Otherwise it stays on the list until you remove it (right-click, Remove from this list): the addon can't see two other players trade.
- The time shown is 2 hours from when the item was looted, as a guide to how long it can still be traded.

## 0.84.0

/reload is enough.

- **Sessions list: every day is a day line.** A day with one session now folds into a "+ 18 Dec, 1 session" line like the days with several, so the list reads the same all the way down. Click the line to see the session. Before, a lone session sat in the list as its own line between the folded days.
- Today's line still starts open, and a line you opened or closed by hand stays that way.
- The same in the Loot history window with Show all ticked.

## 0.83.0

/reload is enough. Each player's own LootLedger closes their window, so raiders need this version to see the change.

- **The roll window closes once you have answered.** Click Main spec, Off spec (or any other kind of roll) or Pass and the window goes away at once. Before, it stayed up with its buttons greyed out until the roll ended.
- Typing /roll in chat while the window is open closes it too.
- Your roll shows in chat as before, and the loot master sees it on the Loot master tab.
- A window you don't answer stays until a few seconds after the roll ends, as before.

## 0.82.0

/reload is enough.

- **Compare groups: copy a player to the other group.** Hold Ctrl while you drop them on the other group and they are added there and stay where they were, with class, spec and role. The name you are dragging shows "copy" while Ctrl is held over the other group.
- The player menu has **Copy to** next to Move to.
- Copied onto a taken slot, whoever stood there goes to that group's bench (nobody swaps, since nobody leaves).
- A player who is already in the other group is not copied again.

## 0.81.0

/reload is enough.

- **Compare groups: add a player from there.** Over each bench is an "Add a player" box. It works like the one on the group's own page: type a few letters for friends, guild and group, click a name or press Enter, and an unknown name is looked up with /who to pick from. The player is added to that side's group and lands on its bench.
- The bench lists moved down a little to make room for the box.

## 0.80.0

/reload is enough.

- **Compare groups.** A new button on the Groups tab, next to Delete group, shows two groups side by side. Each has its layout, its bench, its role and class counts, and how many raid buffs and boss debuffs it brings (hover that line for what is missing).
- **Drag players between the two.** Drop a player on a free slot of the other group and they move there. Drop them on a taken slot and the two players swap groups. Drop them anywhere else on the other group and they go to its bench. Class, spec and role go along.
- Inside one group dragging works as on the group's own page: onto a slot places or swaps, onto the bench takes them out of the layout.
- Click a player for a small menu: move to the other group, take out of the layout, or put in the first free slot. Click an empty slot to pick from that group's bench.
- Each side has a dropdown for its group. Pick the group the other side shows and the two change sides. Close compare goes back to the left group's page.
- A player moved out of a group stays in its history as removed, like any removed member. A player who is already in the other group is not moved.

## 0.79.0

/reload is enough.

- **Add a player: the /who results are listed to pick from.** Type a name nobody on your friends list, guild or group matches and press Enter: the players /who finds with that in their name show in the list under the box, each with their level. Click one to add them with their class. Before, the typed text was added to the list straight away and /who only filled it in when exactly one player fitted.
- Hover one for level, class and zone. Typing more letters narrows the list like any other name.
- Type a whole name that /who finds and Enter adds that player without a pick.
- If /who finds nobody, the box says so, and Enter again keeps the name as typed (matched when they join your group, as before). The same when /who gives no answer.

## 0.78.0

/reload is enough.

- **Invite all goes by the layout.** It invites the players placed in a group slot and leaves the bench out. Before, it invited the whole member list. The chat line says how many on the bench were not invited. `/ll invite Name` does the same.
- With nobody placed in the layout at all, it still invites the whole member list, and says so.
- The Invite all button has a tooltip that says who it invites.

## 0.77.0

/reload is enough.

- **A player removed from a group keeps their history.** The summary still lists them, with their sessions and loot, and **removed** next to the name. Before, a removed player was only listed if they had loot, so one with sessions and no loot disappeared.
- A removed player with no session and no loot in the phase shown isn't listed. So a name added by mistake and removed again leaves nothing behind.
- Add them to the group again and they are a member again, with the same history and class.
- This starts with removals made from 0.77.0 on. The addon didn't record earlier removals; those players are still listed where they have loot, as **not a member**.

## 0.76.0

/reload is enough.

- **Disenchanted: gear first, then materials.** The Disenchanted line's list now has two parts, each under a heading with its count: **Gear** (the pieces that were disenchanted) and **Materials** (what came out of them, counted by how many, so a stack of 3 is 3). The line itself has the gear count under Disenchanted and the material count next to it.
- Gear is any weapon or armour, by the game's own item type. Everything else marked as disenchanted is a material. Nothing is listed by hand.
- **Off spec drops are tinted.** In a player's list of drops in the summary, an off spec drop has a faint blue wash behind it, so main spec and off spec are apart at a glance.
- **Spreadsheets:** By player and Players by boss have a Disenchanted block (gear) and a Disenchant materials block after it. The Disenchant and trash sheet lists gear first and says Material for the rest. This needs the game to have loaded 0.76.0 once, since that is where each saved drop gets its type.

## 0.75.0

/reload is enough.

- **Disenchanted loot has its own line in the summary.** It was listed under the disenchanter, mixed in with what that player won. Now a player's line and their list of drops hold only their own loot, and a **Disenchanted** line under the players has the count. Click it to list the drops, each with who it was handed to.
- A player who was only handed things to disenchant no longer shows up as someone who got loot.
- The Disenchanted heading no longer sorts the players, and "Most disenchanted" is gone from Order players by: the players have no such number any more.
- Expand all and Collapse all open and close the Disenchanted line too.
- **Spreadsheets:** the By player sheet does the same. Disenchanted drops are a block of their own at the end, each with who it went to, not under the disenchanter.

## 0.74.0

Spreadsheets only; nothing changes in the game window.

- **Players by boss: one drop per cell.** A player who got several drops from one boss now has them in cells under each other, where they used to share a cell. The player's name, class and Loot count are one tall cell each across those rows.
- Each drop's cell is filled in the colour of its spec (main spec orange, off spec blue), so a cell never needs "(off spec)" written in it. Disenchanted drops and held trash loot have no colour.
- The Disenchanted block at the bottom works the same way: a cell per drop under its boss.
- Each drop in the grid links to its item page, as on the other sheets.

## 0.73.1

Spreadsheets only; nothing changes in the game window.

- **Main spec and off spec by colour:** main spec is orange and off spec is blue.
  - Players by boss: a player's cell is filled in the colour of its drops. A key above the grid says which colour is which. A cell that holds both kinds has no colour, and its off spec drops say "(off spec)".
  - Loot by boss and By player: the Spec cell is filled in the same colours, main spec too now. The words stay in it, so the column can still be filtered and reads in a black and white print.
- **Disenchanted drops, a row each:** at the bottom of Players by boss, every disenchanted drop has its own row under its boss. The first row has the name Disenchanted and the count. They used to share one cell per boss.

## 0.73.0

/reload is enough for the game window. The spreadsheets read what the game saved, so /reload or log out before running Make spreadsheets.bat.

- **Spreadsheets say main spec or off spec:**
  - Loot by boss has a Spec column next to Roll: Main spec or Off spec for each drop, with off spec shaded blue. It is empty for a drop that was disenchanted or held as trash loot.
  - By player has Main spec and Off spec counts next to Loot, and the same Spec column per drop. Loot is main spec plus off spec, or main spec only when Count off spec is unticked in the game window. The line under the title says which.
  - Players by boss marks off spec drops with "(off spec)", and its Loot count follows the same setting.
- **How names the roll type:** a drop won on a loot master's roll now reads "Main spec roll", "Off spec roll" or your own roll type's name, where it used to say "Won roll". In the spreadsheets and in the copied table.
- **Copy run and Copy night:** the table has a Spec column. It is the last column, so the columns before it are where they were.

## 0.72.1

/reload is enough.

- **Summary columns:** Loot, Main spec and Off spec are three columns now, always shown. Loot is what counts: main spec plus off spec with **Count off spec** ticked, main spec only with it unticked. The Loot heading no longer changes its name.
- Click the Main spec heading to sort by it ("Most main spec" in Order players by).

## 0.72.0

/reload is enough.

- **Main spec and off spec in a raid group's summary:** a new Off spec column next to Loot shows how much of a player's loot was off spec. Click its heading to sort by it.
- **Count off spec** (ticked to begin with, next to Combine): untick it and off spec loot no longer counts as a player's loot. The Loot column becomes Main spec, "Most loot" and "Least loot" order by it, and the line over the list says how much off spec loot is left out. Everything is still listed: the Off spec column, and each drop when you click a player.
- The grid follows the same setting: with off spec not counted, a player's Loot shows the count and the off spec drops beside it in blue (1 +1).
- What makes a drop off spec:
  - It was won on a roll type that is for off spec. Settings, "What a /roll means", has a new Main spec tick box per roll type; untick it for off spec rolls. "Off spec" starts unticked, everything else ticked.
  - Gargul awarded it as off spec.
  - You marked it: a drop's right-click menu has "Mark as off spec" and "Mark as main spec".
- The game's own Need and Greed rolls and loot given without a roll don't say which they are, so they count as main spec until you mark them.
- A drop's tooltip says when it is off spec, and when that was set by hand.

## 0.71.0

/reload is enough.

- **Move to player:** a drop's right-click menu has a new entry that lists the session's players by name, in their class colours, with the one who has the drop marked. Pick one and the drop is theirs. It works in the grid, the by-boss list, the Loot history popout and a group's summary.
- How the drop was got (the roll, master loot, Gargul) and its boss stay as recorded. The tooltip adds "Moved by hand from" and the name of who had it; give it back and that line goes.
- The marks follow the new player: a trash drop given to the trash holder is marked as held by them, and a drop marked as disenchanted is the player's once it is given to one.
- A drop still on the Loot master tab's list is shown there as given to that player. Nothing is said to the group.
- Gargul repeating an award leaves a drop you moved where it is. Gargul naming a different player, or a new decision on the Loot master tab, replaces the move.
- The tooltip of a drop moved to a boss by hand now says "Moved to its boss by hand." or "Moved to Trash by hand.".

## 0.70.0

/reload is enough.

- **Move to boss:** a drop's right-click menu has a new entry that lists the session's killed bosses and Trash, with the drop's current place marked. Pick one and the drop is filed there. It works in the grid, the by-boss list, the Loot history popout and a group's summary.
- This is the fallback for a drop the addon files wrongly. Which boss a drop belongs to still comes from the corpse and the loot lists (0.69.2).
- A drop moved by hand stays where you put it: its tooltip says "Moved by hand.", and the check of Trash drops at login leaves it alone.

## 0.69.2

/reload is enough.

- **Boss loot filed under Trash (Hyjal Summit's first boss).** WoW Forever tells an addon when a player dies, never when a creature does. A player dying in a boss fight was taken for the boss's death being seen, and the boss's own corpse then counted as trash. A player's death is ignored now.
- **A boss's corpse is recognised when you open it:** by its creature in Dungeon Journal's boss list, or by its name when it is your target or under the mouse. No time limit: looting ten minutes after the kill, or after a /reload, still files the drop under the boss.
- **Fight names with a title:** the game calls Hyjal's first fight "Bandalar, Summit Guardian", Dungeon Journal and the creature are "Bandalar". The two count as the same boss, for the loot lists (also when someone else loots) and for the portrait over the column.
- A boss Dungeon Journal lists under a name the game uses for no fight has its corpse filed under the newest kill the Journal has no boss for. From then on that boss's loot list counts for the fight too.
- A Journal boss the game has no encounter for (a rare spawn, a boss summoned for a quest) gets its column when you open its corpse. Before, that waited for a death the game never reports.
- **Drops already under Trash are checked again** at login and /reload, for sessions of the last 16 hours: one seen on a corpse with a kill's name, or that a loot list places under a boss that was dead by then, moves to that boss. A chat line says how many moved.

## 0.69.1

/reload is enough.

- **Roll window: no text outside the frame.** The "Loot master" line ran past the window's right edge on a test roll. Every line of the window now ends at its edge and is cut short there if it is too long. This is the same window for real rolls.
- A test roll says so in the title ("Test roll") and on a grey line of its own under the countdown bar. The grey line with the loot master's name is only the name again.
- **Roll window buttons:** a label is one line inside its button; "Main spec" no longer breaks into two. A kind of roll with a long name is cut short, and the button's tooltip has the whole name and what it rolls.
- The same right edge for the lines that had none in the trade panel, the Loot master tab, the master loot setup window and the death roll window.

## 0.69.0

/reload is enough. Players who should see "(test roll)" in their roll window need this version too; on an older one the roll window opens like for any roll.

- **Test roll with group:** a test item rolled with the players in your group, not made-up ones. Everyone running the addon gets the roll window, and /roll works for those without it. Start it with the new button in the Settings tab's Testing section, with **Test roll with the group** in a test item's right-click menu, or with `/ll test roll`.
- It runs for your normal roll time and is announced in group chat like a real roll, headed **TEST ROLL**. The roll window says "(test roll: nothing is handed out)".
- The item stays a test item: naming a winner is not announced, nothing is recorded and nothing is traded. Remove test items ends the roll and takes it off the list.
- **Simulate a roll** is as before: made-up players, shown to you only, nothing sent.

## 0.68.0

/reload is enough.

- **Loot history popout, grid view:** a View dropdown switches it between the list of drops and the players by bosses grid from the Loot tab. As a grid, the window is as wide as the pinned list, with one line per session over the grid; click a line to show that session. A dungeon group gets a short grid, a raid a taller one that scrolls.
- **Show all tick box:** unticked, which is how it starts, the popout has today's loot only. Ticked, it has every session of the group. This replaces the seven days of 0.67.0.
- **Days, months and years:** with Show all ticked the sessions are under date lines, as in the main window's sessions list. A night with two or more sessions has a day line, everything before this month a month line, everything before this year a year line. Click a line to open or close it, shift-click for all of them. Today's starts open, the rest closed.
- A session that ran over several nights is listed under each night with that night's drops.

## 0.67.0

/reload is enough.

- **The popout is called Loot history**, not Loot tonight, and it no longer empties in the morning: it goes back seven days.
- **A header line for each instance:** its name, how many drops it has and when the last one was. It has a lighter back and a line over it, so one instance's loot is set apart from the next. The instance looted in last is on top.
- **Collapse an instance:** click its header and it shrinks to that one line; click again to open it. Shift-click a header to collapse or open all of them. What you collapsed or opened is remembered.
- Instances from before tonight start collapsed, with their date in place of the time.
- A session that went on into a second instance has a header for each.

## 0.66.0

/reload is enough.

- **Quality filter in the Loot history popout:** a dropdown in its title bar sets the lowest item quality shown. It is the Loot tab's "Show quality" setting, so changing it in one place changes the other. Nothing is dropped from the log: lower qualities are only hidden.
- With drops tonight that are all below the quality picked, the popout says "Nothing of this quality tonight."

## 0.65.0

The game has to be restarted: there is a new file.

- **Loot history** button on the pinned list. It opens a small window under it with tonight's loot for the group being recorded for, newest first: the item, who got it, how it was won and when. It grows with the list, up to fourteen lines.
- It reads the session's log, so it is the same with master loot and with group loot or need before greed. A drop still with the loot master says "to hand out", and one that has a winner but hasn't been traded says so.
- Hover a line for the drop's tooltip with its rolls, right-click for the same menu as on the Loot tab, shift-click to link the item. **Full history** opens the Loot tab.
- `/ll loot` opens it without the pinned list. Click the button again, X or Esc closes it, and it closes with the pinned list.

## 0.64.0

/reload is enough.

- **Scan gear** button on the Groups tab and the Loot tab: inspects everyone in your party or raid, one after the other, the ones not read today first. It works without a session. Players out of range are skipped, and a chat line at the end says how many were read and who wasn't reached. While it runs the button says Stop with how many are left.
- **Who has been scanned:** a small square by a player's name in the Groups tab's member list and in the loot grid. Green: read today. Amber: read before today. None: never. The name's tooltip says when.
- **Gear window:** click a player in the loot grid and their gear opens at the main window's left, slot by slot like the character window, with when it was read and a **Refresh** button that inspects them again. Click the same player again to close it. A player in your group who wasn't read today is inspected when it opens. Your own character shows what you have on now.
- **Groups tab:** right-click a member has **Inspect**, with when they were last read next to it. It opens the same gear window.
- The Disenchanter and Trash holder dropdowns on the Groups tab are a little narrower, to make room for the button.

## 0.63.0

/reload is enough.

- **Players are inspected once a day, not on every roll.** While a raid group's session is on, LootLedger inspects each player in the party or raid once a day: one every few seconds, when they are close enough, out of combat, and not while you have the game's inspect window open. Everything they wear is kept, so a roll's line in the pinned list shows what that player has on without inspecting them again. Its tooltip says when it was read.
- A roller who wasn't seen today is still inspected for the roll, once. A roller with LootLedger still sends theirs with the roll.
- **Trade:** when a worn item goes in your side of the trade window, the other player is inspected again and a panel at the trade window's right shows what they have on in that slot, for each such item.
- Nobody is inspected in a pick-up run or outside a session, apart from that roll and that trade. "Inspect the group once a day" on the Loot master tab switches the daily ones off.
- An item the game has no link for yet when the inspect answers is read again a few times, where it used to count as nothing on.
- What a player wore is dropped after 30 days.

## 0.62.1

First release.

- **Loot log:** who got which drop in dungeons and raids, by boss and trash, as a players-by-bosses grid or a list.
- **Raid groups:** a group editor with invite-all, a summary per group and phase, and a raid calendar.
- **Loot master:** rolls for main spec and off spec, a pinned list of what is left to hand out, and a death roll. Works next to Gargul.
- **Spreadsheets:** one file per raid night, made by `Make spreadsheets.bat` in the addon's `tools` folder.

- **Its own icon:** a leather-bound book, on the minimap button, in the addon list and in the DrangedAddons app. The note it had is GearList's icon.

## 0.62.0

/reload is enough.

- **The window opens on Loot history inside a dungeon or raid**, and on Groups anywhere else. A window that is already open stays on its tab.
- **Pinned list: small when there is nothing to hand out.** It shrinks to a short bar with Full list, Death roll, "Nothing to hand out." and the X. The title, the disenchanter and the list come back when loot arrives. Its top left corner stays where you put it.

## 0.61.0

/reload is enough.

- **Grid: several of the same item are one icon with a count.** When a player got the same item more than once from one boss or from trash, the cell shows it once with the number in the icon's top left corner. The number is how many of the item, so one drop of three also shows 3.
  - Only drops that match are put together: the same item, won the same way, marked the same. A need and a greed of one item stay two icons.
  - The tooltip says how many drops and between which times. Right-click works on the latest of them.
  - The Loot column still counts every drop.

## 0.60.0

/reload is enough.

- **Raid calendar: clicking works differently.**
  - Click a day: its events are listed on the right and the form is ready for a new event. It no longer opens the day's first event.
  - Click an event, in a day or in the day's list: it is selected and the form shows its details to change. It no longer jumps to the Groups tab. The selected event is marked in its day.
  - A selected event has **Open group** (its raid group on the Groups tab) and **Open in Loot history** under Save changes and Remove.
  - **Add event**, next to the day's name, starts a new event on that day. "Plan another" is gone.
  - A line above the form says what it is for: "New event" or the selected event.
- **Each raid has its own icon.** Barrow Deeps had the plain raid icon, which looks much like Onyxia's. The game has no icon or loading screen for Barrow Deeps, so the calendar now uses the Dungeon Journal addon's picture of it, for the icon and behind the day. The same goes for any raid or dungeon the game has no icon for and that addon has a picture of. Without that addon those keep the plain icon.
- A raid no longer borrows another instance's picture because the file names start alike (Nightmare Grove, Scarlet Enclave). Those have no picture in the game or in the Dungeon Journal addon and show the plain raid icon.
- A raid's note is matched to raids first: "Barrow" on a raid is The Barrow Deeps, not the dungeon Starfall Barrow Den, whose loading screen it showed before.

## 0.59.1

/reload is enough.

- **Raid calendar: the Raid list was empty apart from Placeholder.** Two faults:
  - The group finder's raids were looked for under the retail client's category number. Forever's client uses another one. The raids' category is now found by what the game itself calls it, whatever its number.
  - The Dungeon Journal addon's raids (Barrow Deeps, Hyjal Summit, Onyxia's Lair at the moment) were not read as raids. They are in the Raid list now, and no longer in the Dungeon list.
- A raid picked from the list that the game's files have no pictures for, like Hyjal Summit, gets the same art a placeholder with that name in its note had.
- "The Barrow Deeps" and "Barrow Deeps" count as one name in the list.
- Art data regenerated from game build 1.60.1.71346. Nothing in it changed but the build number.

## 0.59.0

/reload is enough.

- **Recipes follow "Show quality" now.** They used to show at any quality, which let a green class book through with the filter on Epic. The game's recipe class has the class spell books (grimoires, codexes, tomes) in it as well as patterns and plans.
- **A tick box next to Show quality: "Recipes follow the quality setting".** Ticked to start with. Unticked, a **Show recipes from** dropdown appears beside it with a quality of its own for recipes, Poor (all of them) to begin with.
- The spreadsheet goes by the same two settings.

## 0.58.0

/reload is enough.

- **Death roll: an optional wager.** Three boxes under "Start from": gold, silver, copper. Left empty, there is no wager.
  - With one, chat gets "The wager is 12g 50s: the loser pays the winner." with the rules, and "Bob owes Alice 12g 50s." with the result.
  - The window shows the wager while the game runs and what was won at the end.
  - It is words only: the players pay each other themselves.

## 0.57.1

/reload is enough.

- **Death roll: a roll that counts is no longer repeated in chat.** The game's own "rolls 337 (1-344)" line is enough. Chat still gets the start, a roll that doesn't count (with what to roll instead), and the result. The window still shows whose turn it is and every roll.

## 0.57.0

A new file: restart the game once. /reload won't load it.

- **Death roll.** A **Death roll** button next to **Full list** on the pinned list (`/ll deathroll` opens it too). Pick the two players out of your party or raid and the number to start from, then Start.
  - Group chat gets a header, one line on how to play, and who goes first. Who goes first is picked at random.
  - The players type their own /roll. LootLedger reads each one and tells the other player what to roll next.
  - A roll that doesn't count is pointed out: the wrong number (told to roll again, with the right /roll) or a roll out of turn.
  - Whoever rolls 1 loses, and chat names the winner.
  - The window shows whose turn it is and every roll so far. **Cancel game** calls it off.
  - A /roll for an item being rolled on at the same time is left alone.
- **A test roll's chat lines show in every chat tab set to show raid chat** (and its warnings in every tab set to show raid warnings). They went to the General tab only.
- **Rows of dashes in a roll's chat lines.** One above the header and one under the how-to-roll line, and one each side of the closing line. The death roll's start and result are set off the same way.

## 0.56.0

/reload is enough.

- **Three of a roll's lines are raid warnings**, for the sound and the line across the screen: the header when the roll starts, the first line of the countdown, and the closing line. The rest stay in raid chat. A raid warning needs raid leader or assistant; without it, or in a party, those three go to group chat like the others. With "Count down from" off there are two: the start and the close.
- **Test rolls show the same lines and warnings on your screen only.** The chat window gets them in raid chat's and raid warning's colours, and the three warnings also show in the raid warning frame with its sound. Nothing is sent to anyone; a chat line says so when the test roll starts.

## 0.55.0

/reload is enough.

- **A roll's chat lines have a header.** Group chat gets `{star} ROLL: [item] {star}` (the star raid marker either side of the item's link), then a line with what each /roll stands for and how long there is.
- **The last seconds are counted down in chat**, one line a second: "5 seconds left to roll." down to "1 second left to roll." A roll ended early stops the count.
- **Count down from** (Loot master tab, top right, and the Master loot setup window): Off, 3, 5 or 10 seconds. 5 to start with.
- **A closing line** when the roll's time is up or you end it: `{cross} ROLL CLOSED: [item]. Highest: Name (Main spec, 87).` Players level at the top are all named as a tie; a roll nobody rolled on says so.
- All of it follows "Say rolls and winners in group chat". Test rolls still say nothing.

## 0.54.0

/reload is enough.

- **Groups tab, member list: the role's symbol stands between the number and the name** (tank, healer, melee, ranged), from the player's main spec. Main and Offspec stay the class spec icons.
- A player with a role but no spec has the role's symbol in front and a dash under Main, in place of the same symbol twice.

## 0.53.0

/reload is enough.

- **Groups tab: the member list is numbered.** A grey number in front of each name counts the lines, 1 to 20 for a full 20-man. The numbers follow the sort order; they don't belong to a player.
- **Offline players keep their class colour** in the matches under Add a player. The line still says "offline". The Invite line of a member's menu shows the name in its class colour too.

## 0.52.0

/reload is enough.

- **Groups tab: the member list shows 21 players without scrolling** (it was 15).
- **The box of friends and guild members under it is gone.** Type in Add a player and the matches drop down under the box, narrowing with every letter. Click a name to add it; the box is ready for the next name straight away. Up to ten matches show at once, the rest scroll.
- Enter still adds the name typed, and looks up a name nobody matches with /who. Escape or a click anywhere else puts the matches away.

## 0.51.0

/reload is enough.

- **DE stands left of the spec icons.** In the layout's slots and the summary it no longer pushes a player's spec icon out of line with the others. In the member list its place is now left of Main and Offspec too.
- **Disenchanter and Trash holder lists: class colours, A to Z.** Every list of players to pick from for those two (Groups tab, the pinned list, master loot setup) is in alphabetical order with each name in its class's colour. The box shows the picked player in their colour too.

## 0.50.0

/reload is enough.

- **The sessions list folds into days, months and years.** Two or more sessions on the same night sit under a day line with the date, the number of sessions and their loot. Click the line to open or close it. Today's line starts open; every other one starts closed and stays how you leave it.
- Everything before this month is under a line for its month, and everything before this year under a line for its year, with the months inside.
- A night with one session stays a single line. A raid that runs past midnight counts as the evening's night.
- Closing a line doesn't change the session shown on the right.
- Settings has "Fold the sessions list into days, months and years" to turn it off.

## 0.49.0

/reload is enough.

- **Settings, roll types: drag handles in place of the arrows.** Each line has a handle next to its priority number. Hold it and drag the line up or down; the other lines move out of the way as you go, and the line in hand is lit.

## 0.48.0

/reload is enough.

- **Tab order: Groups, Loot history, Loot master, Raid calendar.** Settings sits on its own at the right end of the tab row.

## 0.47.0

/reload is enough.

- **Fixed: the Group name box kept the old group's name after another group was picked.** The box now always shows the name of the group on screen. A name still being typed when you switch groups is dropped; it is never saved onto the group you switched to.
- **No two groups can have the same name.** Renaming a group to a name another group has is refused with a chat line, and the box goes back to the group's own name. Capitals and spaces around the name don't make it a different name. A new group whose name is taken gets a number after it.

## 0.46.0

/reload is enough.

- **Disenchanted loot has its own line in the grid.** What is sent to the disenchanter is no longer in that player's row: it is on a "Disenchanted" line under the players, in the boss's column, with the number of items next to the name. The line stays last in every sort order. An item's tooltip still says who it went to.
- Marking a drop as disenchanted from its menu moves it to that line; "Not for disenchanting" puts it back in the player's row.
- The spreadsheet's Players by boss sheet has the same row, each item with the name of who it went to.

## 0.45.0

/reload is enough.

- **Groups tab, member list: a Main and an Offspec column.** Each holds one class spec icon, under its own heading. The role icon next to the spec icon is gone, here and in the layout slots and the summary. A player whose class isn't known still shows the role picked for them.
- **Sorted by role, a role's players are grouped by main spec** (then by name). The offspec never moves a player. Role is now the order a new install starts with.
- The spec menu and the player tooltip say Main and Offspec.
- **Master loot setup: Show quality is gone from it.** It is a view setting of Loot history.
- **Master loot setup: Done starts the session.** The group tag picked in the window is set when you click Done: that group's run starts, or the run is a pick-up run for No group. Closing the window with the X leaves things as they were.

## 0.44.0

/reload is enough.

- **The window opens on the Groups tab.**
- **Disenchanter and Trash holder moved to the Groups tab**, in its bottom bar next to Invite all, Start group run and Arrange raid. They are gone from Loot history, which now has Show, Show quality and View. Both can still be set in the master loot setup window, and the disenchanter at the top of the pinned list.

## 0.43.0

/reload is enough.

- **Groups is the first tab.** New group, Edit group, Invite group and Start group run are gone from Loot history: making a group, editing it, inviting it and starting its run are all on the Groups tab (New group, Invite all, Start group run).
- Loot history keeps what is about loot: which sessions to show, the disenchanter and trash holder, the quality shown and the view.

## 0.42.0

/reload is enough.

- The "Picked session's group tag" dropdown at the top right is gone: the Tag column shows a session's group, and its right-click menu changes it. After tagging, the window goes to that group so the session stays on screen, and a chat line says what was done.

## 0.41.0

/reload is enough.

- **Drag groups into order.** On the Groups tab the group dropdown's list has a handle at the left of each group: drag it up or down and the group moves as you go, with the list staying open. The two arrow buttons next to the dropdown are gone. The order is still the one every list of groups uses.

## 0.40.0

/reload is enough.

- **Master loot setup.** When you become the master looter a window opens with what to set for the run: the session's group tag, the disenchanter, the trash holder, the game's loot threshold (leader only), the lowest quality shown, how long a roll lasts, and whether rolls are said in chat and every item is taken by you. They are the same settings as elsewhere, put in front at the right moment. It waits until a fight is over, doesn't open for how things stood at login, and can be switched off in the window itself.
- **Testing section on the Settings tab.** Every test button is there now: Add a sample run, Remove sample runs, Add test items, Simulate a roll, Remove test items, and Show master loot setup. They are gone from the Loot master tab.

## 0.39.0

/reload is enough.

- **The sessions list is in columns**: Date, Time, Instance, Loot and Tag, each starting at the same place on every line, with their names over the list. A long instance name is cut short; the tooltip has it in full.
- **Tag column.** It names the raid group a session is tagged with, in gold, in every view. A pick-up run has none.
- "Move to" is now tagging: right-click a session for **Tag as** a group or **Remove the group tag**. The dropdown at the top right is "Picked session's group tag".
- **Notes.** Right-click a session for **Add a note**: a line of your own, up to 60 letters, shown in the Tag column after the group and in full in the tooltip. Works on several selected sessions at once.
- The window is wider to make room for the list, and the Loot master tab's list with it.

## 0.38.0

/reload is enough.

- The Winner button (the coins) is gone from an item's line. Click a player's roll to make them the winner: on the lines under the item in the pinned list, or in the roll panel on the Loot master tab. An item's line now has roll, trade, disenchant and give.

## 0.37.1

/reload is enough.

- Shorter tooltips on an item's buttons. Roll: "Click to start roll." and "Click again to end roll early." The others are one line each.

## 0.37.0

/reload is enough.

- **The disenchanter is at the top of the pinned list**, in a dropdown: it says who an item's Disenchant button sends to, and picks someone else from the players here and the group's members. It is the same disenchanter as on the Loot history tab, for the group being recorded for.
- Disenchant and Give have swapped places on an item's line: roll, winner, trade, disenchant, then give at the right end. The full list on the Loot master tab has the same order.

## 0.36.0

/reload is enough.

- **What a roller has on** is at the right end of their roll's line in the pinned list: the item they wear where the rolled item would go (both rings, trinkets or hands where there are two), with its tooltip. Shift-click one to link it. Your own is read directly; a roller who has LootLedger sends theirs with the roll; anyone else is inspected, which the game only allows when they are close by. One that couldn't be read says "not seen".
- **A drop's roll history is in its tooltip.** When you name a winner, the rolls and passes go on the drop's log entry. Hover the drop in the grid or the list: LootLedger's box comes first with who got it and how, where it dropped, and every roll (name, roll type, number, best first, the winner marked). The item's own tooltip follows right under it, filled by the game and your other addons as usual. With no room above, LootLedger's box sits to the left of the item's tooltip instead. Test items aren't logged, so a simulated roll leaves no history.
- **Rolls of the first priority are lightly highlighted** in the pinned list, and every roll type is written in its colour.
- **Roll types have a priority and a colour.** On the Settings tab the lines now have a Priority column with arrows to move a roll type up or down, and a colour to pick. Priority is the order of the lines, whatever their numbers are: any roll of a type higher up beats every roll of a type below it.
- **Loot won on a roll type is marked with it in the grid**: its corner mark is in that roll type's colour (a dice, or the square), and the legend above the grid names your roll types after Need, Greed, Master looted and Disenchant roll. Master looted stays for what is handed out without a roll.
- **Lines between the blocks** when the grid is ordered by role, class or party, and between the classes in a raid group's summary too.
- "Kept" is now **Loot**: the grid's and the summary's column, the orders Most loot and Least loot, and the spreadsheet's column.
- Wording: Add Roll Type, Reset to default.
- Simulate a roll picks a test item that is worn when it can; the made-up players show what your own character has on, since there is nothing else to read.
- The pinned list is wider, for the gear.

## 0.35.0

/reload is enough.

- **Rolls open under the item in the pinned list.** Start a roll there and lines open under the item as the rolls come in: the player, what they rolled for, and the number. The better kind of roll is first (main spec over off spec), then the higher number. Players who passed or didn't roll aren't listed. Click the item to fold the rolls away or open them again. When the roll has ended, click a player's line to make them the winner.
- **What a /roll means** is yours to set, on the Settings tab: a line for each number players roll with and what it stands for. It starts as /roll 100 for Main spec and /roll 99 for Off spec; add your own, say /roll 99 for a small upgrade and /roll 98 for off spec, up to six. A higher number is the better claim. A /roll with a number that isn't listed isn't counted.
- The line in group chat that opens a roll lists your numbers, and the roll window of players who have LootLedger gets a button for each of them.
- The log names the roll as you named it: "Small upgrade roll 60".
- **Simulate a roll**, a button on the Loot master tab and next to the roll settings: it adds the test items when there are none, opens the pinned list and starts a roll on a test item. Made-up players roll over the next seconds, each for one of your kinds of roll. Nothing is sent.
- The pinned list's lines are a little lower, so more of them fit: up to fourteen before it scrolls.

## 0.34.0

/reload is enough.

- **Order players by is over a raid group's summary too**, in the same place as over the grid. It is one choice for both: pick Role in one and the other follows. The summary's list has three more of its own: Most sessions, Most disenchanted, Most held.
- Clicking a heading in the summary still sorts by that column and the dropdown follows. Kept is most first; click it again for least first. By role and by party there is a line between the roles or parties.
- The summary now starts by role, like the grid, where it used to start by most kept.
- Fixed: in the pinned list the trade time ran under the roll button. The time now ends where the buttons begin, in both lists, and the pinned list is a little wider.

## 0.33.0

/reload is enough.

- **Pinned list.** The loot master's list can sit on screen in a small window of its own, so the main window can stay closed. Open it with Pin the list on the Loot master tab or `/ll pin`. Every item keeps its actions and its trade time. Drag it where you want it; it stays there, comes back after /reload, and Esc doesn't close it. It is as tall as its items, up to eight, then it scrolls. An item's rolls are in its tooltip and in its Winner menu. Full list opens the tab.
- **The pinned list opens by itself** when an item lands on the list. A setting on the tab, on to begin with.
- **Icons for the actions** in place of the text buttons: the dice for a roll (the red circle while one runs, to end it), gold coins for the winner, a handshake for the trade, a gift for giving by hand, the game's disenchant symbol for the disenchanter. Hover one for what it does. One that can't be used yet is greyed out.
- **Order players by**, a dropdown over the grid's top right corner: Role (tanks, healers, melee, ranged, then players without one), Name, Class, Party in the layout, Most loot kept, Least loot kept. Role is what it starts on. By role each name has its role's icon in front, by party its party's number. Roles and parties are the session's group's; a pick-up run has neither, so it is by name.

## 0.32.0

Needs a full restart of the game, not /reload: there is a new file.

- **Loot master tab.** For a master looter who takes the loot and hands it out afterwards. What you loot as the group's master looter is listed there until it is handed out. Each item has: Roll (Re-roll once rolled, End roll while one runs), Winner (pick from the players who rolled), Trade, Give (to anyone, no roll) and DE (to the group's disenchanter). Right-click an item to take a decision back or remove it.
- **Trade time left** is shown on each item, read from the item itself: orange under half an hour, red under ten minutes.
- **Rolls are the game's /roll.** 1-100 is main spec, 1-99 is off spec. Players with LootLedger get a roll window with Main spec, Off spec and Pass; players without it type /roll, and a line in group chat tells them how. One roll is open at a time. The roll decides nothing by itself: you name the winner.
- **The rolls of the item you pick** are listed on the right, best first, with each player's spec. Click a player there to make them the winner.
- **Trade** opens a trade with the winner and puts the item in; you accept it yourself. When the trade completes the item leaves the list. An item you trade to someone without a decision goes down as given to them.
- **The log follows.** A winner's line reads "Main spec roll 57" or "Off spec roll 40"; one given by hand reads as master loot. Only what is sent with DE is marked as disenchant, so what the disenchanter wins for themself stays apart from what they hold to disenchant.
- **As loot master, every item of a corpse that has to be handed out goes to you** when you open it. A setting on the tab, on to begin with.
- Settings on the tab: how long a roll lasts (20 seconds), and whether rolls and winners are said in group chat (on).
- **Add test items** puts made-up items on the list. A roll on one runs on your screen only, with made-up players; nothing is sent, traded or logged.
- Not built yet: the disenchanter's side (what came out of each item), replacing the game's Need/Greed window, reserves and +1.

## 0.31.0

- **Arrange raid.** A new button on a group's page, next to Start group run. It moves everyone who is in the raid to the party your layout has them in, and sets each player's role in the game (tank, healer, damage) from their main spec. You need to be the leader or an assistant. It works one move at a time, about half a second apart, and says in chat what it did.
- "Invite all" does not arrange by itself: click Arrange raid once people have joined, and again for latecomers. Players who are in the raid but not placed in the layout stay where they are unless their spot is needed.
- The place inside a party is not set. The game has no way for an addon to do that.
- For a dungeon group the button reads "Set roles" and only sets the roles.

## 0.30.0

- **A missing buff says who could bring it.** Hover a red row in the group's buff table (a buff, a debuff, a utility or cooldown at 0) and the tooltip lists the classes that bring it, with the spec and its icon where it takes one: "Druid: Balance" for Insect Swarm, "Priest (any spec)" for Fortitude. A row that takes two players and has one lists them too.

## 0.29.0

Needs Dungeon Journal installed: it is where the list of bosses beyond the game's own encounters comes from.

- **Gyth's loot is under Warchief Rend Blackhand.** The game counts the two as one fight (one encounter, named for Rend), so there was never a Gyth column; a drop from Gyth that your character didn't see on the corpse could land in trash or under a guess. It now goes under Rend, from the corpse or from Gyth's loot list.
- **The same for the other bosses that share a fight:** Ruuzlu under Chief Ukorz Sandscalp, Ogom the Wretched under Jammal'an the Prophet, Scarlet Commander Mograine under High Inquisitor Whitemane, Sneed's Shredder under Sneed, and the Ring of Law's challengers under Ring of Law.
- **The summoned quest bosses are in.** Isalien (Dire Maul East), Mor Grayhoof (Lower Blackrock Spire), Jarien and Sothos (Stratholme) and Theldren (Blackrock Depths) have no encounter in the game, so they were never listed or recorded. They are now columns of their dungeon, greyed out until killed like any skipped boss, and the kill is recorded when the creature dies. Kormok and Lord Valthalak were already there. Death Knight Darkreaver (Scholomance, the paladin mount quest) is treated the same.
- A boss's tooltip says "0.5 Quest Event" where Dungeon Journal calls it that, in place of "Rare spawn".
- **Rare spawns the game has no encounter for are recorded when they die**, as a boss column after the dungeon's listed ones. They are still not listed as skipped.

## 0.28.0

- **Settings are a tab.** The settings window is gone; its contents are the fourth tab of the main window, after Raid calendar. `/ll config`, a right-click on the minimap button and the game's Options page all open that tab.
- The Settings button at the bottom of the loot history is gone with it.

## 0.27.0

- **Roll type as a colour, if you'd rather.** Settings has a new choice, "How a loot icon shows the way it was won": the icons as before (dice, coin, bag), or a small square of colour in the icon's bottom right corner. Green is Need, yellow Greed, cyan master loot, pink a disenchant roll, white a roll of a kind the game didn't say. The square has a black edge so it stands off the item's icon. The item's quality border is unchanged either way.
- The legend above the grid follows the setting.

## 0.26.0

- **Specs in place of roles.** A player's menu on the Groups tab lists their class's specs, each with its icon: "Spec: Arms", "Spec: Fury", "Spec: Protection". The role lines are gone. The role is the spec's: Protection is a tank, Holy a healer.
- **A second spec.** Once a player has a spec, the others are offered as "Second spec". It gives the second role, where that differs. Picking the second spec as the main one swaps the two; picking it again takes it off. "No spec" takes both off.
- **Spec icons.** The lists and the layout show the spec's icon next to the role's, and the second spec's smaller after them. The icons are the game's own talent tree icons; Feral has Cat Form's, Feral (Bear) the tree's bear paw.
- "Also: Disenchanter" is where it was.
- A role you set before this version still shows and counts until you give the player a spec. A player whose class isn't known has no specs to pick from and keeps the role lines.
- **No more "Move to" in a drop's menu.** Right-clicking a drop no longer offers moving it to trash loot or to another boss. The boss lists and loot lists place a drop.

## 0.25.0

- **Set a player's spec.** The menu you get by clicking a player on the Groups tab starts with "Spec: not set". Click it and pick one of the class's specs: Arms, Fury or Protection for a warrior, four for a druid (Balance, Feral (Bear), Feral, Restoration). "No spec" takes it off. The same line is in the menu of a group's summary.
- **The buff table goes by the spec.** A player with a spec is a tick or a cross for what hangs on it, never a question mark: Trueshot Aura for a Marksmanship hunter only, Power Infusion for a Discipline priest only, Thunder Clap for Arms and Protection. The spec goes before the role where the two disagree.
- A player with no role gets the spec's role when you pick it (Holy: healer, Feral (Bear): tank). A role you set yourself is left alone.
- The spec is in the player's tooltip, and it is saved with the group like the roles are.
- The specs and what each brings are the guildsforever.com raid planner's, read again on 7 Dec 2026 by placing each of its 28 specs on its own.

## 0.24.0

- **A buff another one covers is grey.** Some buffs and debuffs give the same thing under different names. When the group has one of them, the others it lacks are shown in grey with a grey tick, and the tooltip says "Not needed: Leader of the Pack gives the same". They are not counted as missing: the box's count is out of the ones the group has a use for.
- The two sets so far: Leader of the Pack and Moonkin Aura (both "Critical strike chance +3%" on Forever), and Demoralizing Shout, Demoralizing Roar and Vindication (the same attack power off the boss). Faerie Fire and Curse of Recklessness stay separate.

## 0.23.0

- **Cells are four icons wide before they wrap, always.** When a session's columns didn't all fit, the grid used to shorten the lines (three icons, two, one) so a player's drops from one boss ended up stacked on top of each other. It no longer does that.
- **A scroll bar for the bosses.** When the columns don't all fit, a scroll bar appears along the bottom of the grid, under the bosses. Drag it, click beside the thumb, or use Shift + mouse wheel; with every player on screen already, the plain mouse wheel scrolls the bosses too.
- The "Columns 1-19 of 20" text and its two arrows above the grid are gone.

## 0.22.1

- The menu you get by clicking a player on the Groups tab has rules between its parts: the roles, the second roles, "No role" with the disenchanter, then the rest (layout, invite, remove). The same menu in a group's summary has them too.

## 0.22.0

- **What a buff or debuff does.** Hover a row in Raid-wide buffs or Debuffs on the boss on the Groups tab and the tooltip's second line says what it is: "Stamina +70", "Boss armor -505", "Boss attacks 20% slower", "Attacks and spells on the boss can restore 59 mana to the attacker".
- The lines are cut down from the spell text the guildsforever.com raid planner shows for each one, with its numbers, read on 6 Dec 2026. They live in `Buffs.lua` next to the rules, and go stale the same way when Forever changes a spell.
- Utility, Single target and Cooldowns have no such line: the planner has no text for those.

## 0.21.0

- **What the group brings is a table.** Four boxes under the class counts on the Groups tab, in the style of the group boxes: Raid-wide buffs, Debuffs on the boss, Utility, and Single target with Cooldowns. A buff or debuff has a tick (had), a question mark (depends on a player's spec) or a cross (missing), and the box's heading counts them, "10/12". Utility and cooldowns have the number of players who bring them. Hover a row to see who brings it, and how many it takes when that is more than one.
- **Loot icons show the item's quality again.** In the grid an icon's border is the item's quality colour: green, blue, purple. How it was won is a small badge in the icon's corner, the game's own roll buttons: dice for Need, a coin for Greed, the bag for master loot, the disenchant button for a disenchant roll. Before, the border was the roll type, and a row of Need wins looked like a row of greens.
- **Rare spawns have the silver dragon.** A rare spawn's portrait at the top of the grid sits in the target frame's silver dragon, and its tooltip says "Rare spawn". Which bosses are rare comes from Dungeon Journal's list; from now on the addon also notes it when the game calls a boss rare at the start of the fight.
- **Groups can be reordered.** Two arrows next to the Group dropdown on the Groups tab move the group shown up or down. The order is the same in every list of groups: Groups, Loot history's Show, the calendar.
- **Show starts on All.** Loot history lists every group's sessions until you pick one group under Show. Your pick is remembered. A character that had a group picked before this version starts on All once.

## 0.20.0

- **A click on a calendar event opens its group.** Click a raid in the day's list at the top right, or in a day's square, and the Groups tab opens on that raid's group: members and layout. It used to open the raid's page in Loot history.
- Right-click a raid to change it, in the day's list as in a day's square. The form then has **Open in Loot history** for what was recorded for it, or its roster while it is still to come.
- A left click in the day's list used to load the raid into the form, and a double click opened Loot history. Both are replaced by the above.

## 0.19.0

- **Art for a placeholder.** A placeholder on the calendar used to have the plain raid or dungeon icon and no picture, because it has no instance. Now its note says what the art is: "Hyjal - 20man" gets the Hyjal loading screen behind its day and the Hyjal icon on its line.
- How the note is read: an instance named in it in full ("maybe Molten Core"), else a word that only one instance has in its name ("Onyxia"), else the game's own loading screen and finder icon whose file is named after a word of the note. That last step is what covers a raid the game has no instance for yet. Words of five letters or more count, so "20man" and "raid" pick nothing.
- **Icons in the day's list.** The list of the picked day, top right of the calendar, has each event's icon in front of its line: the instance's own, or the plain raid, dungeon or battleground one.
- Both follow "Show raid and dungeon art on the calendar" in the settings.
- `tools/build_art.py` also writes the pictures by file name (`ART_SCREENS`, `ART_ICONS`) into `ArtData.lua`.

## 0.18.0

- **What the group brings.** Under the layout on the Groups tab are five lines: Raid-wide buffs, Debuffs on the boss, Utility, Single target and Cooldowns. Green is had, red is missing, yellow with a question mark depends on a spec the addon can't see (a hunter's Trueshot Aura, a healing priest's Power Infusion, a druid with no role set). Hover a line to see who brings what.
- Like the other counts, it is about the players in the layout, or the whole list while nobody is placed.
- The rules are the ones the raid planner at guildsforever.com uses, read on 6 Dec 2026, and they live in `Buffs.lua`. The game has no such list, so this file needs redoing when Forever changes a class.
- A role settles the spec where it can: a druid tank is a bear (Leader of the Pack, Demoralizing Roar), a ranged druid a moonkin, a melee paladin Retribution. Some things take more than one player: Grace of Air two shamans, Curse of the Elements two warlocks, Judgement of Wisdom two paladins and Judgement of Light three.
- **Role icons.** Roles are shown as icons in the member list, the layout and the summary: the game's tank, healer and damage icons. The game has one damage icon, so melee has it and ranged has a bow. A second role is a smaller icon after the main one. The role menu and the count line show the icon next to the word.
- The layout's boxes are named **Group 1**, Group 2 and so on, and the member list says **G1**.
- **Heads for bosses you haven't met.** The game only knows a creature's model once the server has told it about the creature, which is why a skipped boss had its name instead of its head. The addon now asks the server for each boss of the session on screen, then loads the head. A head that was found is kept.
- Fixed: the layout's text was in the default font under the EllesmereUI look until the window was reopened.

## 0.17.0

- **The Raid groups tab is now Groups, and it is a planner.** A group is for a **Raid** or a **Dungeon**: Type, next to the group's name. A raid has a **Size**, 10 to 40 in fives, and the page shows that many parties of five slots. A dungeon group is one party.
- **Placing players.** Drag a player from the member list onto a slot, or click an empty slot and pick from the bench. Drag between slots to swap two players. To bench someone, drag them back onto the list, or click them and choose "Take out of the layout". Right-click a benched player for "Put in the first free slot".
- **Place everyone** fills the empty slots from the bench: tanks first, then healers, melee and ranged. **Clear layout** empties it.
- The member list is narrower, shows each player's party ("P2") and can be sorted by party. The box that adds players is under it.
- Under the parties are the role counts and a count of each class, with the classes the group has none of in grey. They count the players in the layout, or the whole list while nobody is placed.
- Invite all no longer turns a dungeon group's party into a raid.
- **Show has "All"** on the Loot history tab: every group's sessions in one list, a group's sessions marked with the group's name. The disenchanter, the trash holder, Edit group and Invite group follow the session picked.
- Not in yet: the list of raid buffs a layout has and lacks. The game doesn't say which buffs a class brings, so that list needs a source first.

## 0.16.0

- **Art on the calendar.** A day with a raid or dungeon planned has that instance's loading screen behind it, dimmed, and each planned raid's line starts with the instance's icon. A day with several raids shows the first one's picture.
- Every instance in the game has a loading screen, the new Forever dungeons included. The icons are the dungeon finder's, which the classic raids and dungeons have; anything else gets the plain raid, dungeon or battleground icon.
- A placeholder has no picture, only its kind's icon.
- Settings has "Show raid and dungeon art on the calendar" to switch it off.
- `tools/build_art.py` rebuilds the art list after a game patch.

## 0.15.0

- **A second role.** A flexible player can have a main role and a second one (a tank who can heal). Click a member in the group editor, or right-click a player in the summary: under the four roles the menu now has "Second role" lines. Picking the second role as the main one swaps the two.
- The lists sort by the main role. The Role column shows both ("Tank/Heal"), and the count under the member list adds second roles after the main ones ("Healers 3+1").
- **Lines between the roles.** Sorted by role, the member list and the summary have a line between the tanks, the healers, the melee and the ranged.
- **Disenchanter is in the role menu** as "Also: Disenchanter". A player holds it on top of their roles, or without one, and the Role column shows it ("Healer DE").
- It is the same disenchanter as the dropdown above the sessions, `/ll de` and Gargul: a group has one, so giving it to a player takes it from whoever had it. Pick it again to take it off.

## 0.14.0

- **Bosses are in the dungeon's own order.** The grid, the list and the copied table show a session's bosses in the instance's boss order, whatever order you killed them in. The order is the game's own encounter list for each dungeon and raid.
- **Skipped bosses are shown.** A boss of the instance you haven't killed has its column too, with its portrait greyed out (or its name in grey). Its tooltip says "Not killed".
- A part of an instance you never touched is left out: an Upper Blackrock Spire run doesn't list the lower half as skipped. This needs Dungeon Journal, which is where the parts come from.
- **Rare spawns** are added when you kill one. They go after the listed bosses of their part, before Trash.
- **Sessions of different dungeons can be combined.** The combined session has a bracket over each dungeon's columns, and each dungeon keeps its own Trash column. The session is named for all of them ("Blackrock Spire + Stratholme").
- A bracket's tooltip counts kills out of the part's bosses ("3 of 9 bosses killed").
- The session being recorded can't be combined with one of another dungeon until it is over.
- `tools/build_encounters.py` rebuilds the boss order file after a game patch.

## 0.13.0

- **Select several sessions at once.** In the session list, Shift-click a second session to select every session from the first to that one. Ctrl-click adds or removes one. The heading says how many are selected.
- **Right-click a selected session for a menu about all of them:** combine them into one, copy them as a table, move them to another group, or delete them.
- Combining is in that menu now. The old "Combine with" list on a single session is gone; its menu has a line saying to Shift-click instead.
- Combine is greyed out with the reason when the selected sessions are from different instances.

## 0.12.1

- A Need roll's border is green now instead of red. Greed stays yellow.

## 0.12.0

- **Icon borders show how a drop was won.** In the grid, the border around each item is now:
  - red for a Need roll
  - yellow for a Greed roll
  - cyan for master loot (also an award through Gargul)
  - pink for a Disenchant roll, white for a roll the game didn't name
  - a thin dark line for something that was simply looted
- A legend above the grid names the colours. The tooltip still says how it was won, with the roll.
- The border no longer shows the item's quality; the colours were picked so none of them can be mistaken for one. Quality is still in the tooltip and in the list view.

## 0.11.0

- **Fixed: one run split into two sessions.** After a `/reload` or a trip out and back in, the addon could decide it was in a fresh copy of the instance and start a second session mid-run.
  - Cause: it told copies apart by two fields of a creature's ID, which elsewhere are the same for every creature in one copy. On WoW Forever they are different for every creature, so the check was meaningless and is gone.
  - A session now carries on when you are back inside within half an hour (dungeons), and a new one starts on the game's "has been reset" message or when a boss already killed in it is up again.
  - When a boss is up again, everything recorded since you last zoned in moves to the new session, so the trash on the way to that boss isn't left in the old run.
- **Combine sessions:** right-click a session and pick **Combine with** to fold it and another session of the same instance into one. The nearest ones in time are offered. A boss both have becomes one column. It asks first and can't be undone.
- Starting a raid group's run while inside now folds the open pick-up session into the group's recent session of that instance, as it did before by the copy check.
- The session tooltip no longer shows an "Instance" number.

## 0.10.0

- **Brackets for the parts of an instance:** a Blackrock Spire session that has both Lower and Upper bosses gets a bracket over each half in the grid, headed **LBRS** and **UBRS**. Hover a bracket for the full name and how many of its bosses were killed.
  - It is still one session: one line in the session list, one Kept total per player across both halves.
  - Each half's bosses sit together in kill order, the halves in the order they were started.
  - Which boss is in which half comes from Dungeon Journal, which lists Lower and Upper as separate dungeons. The same works for any instance it splits that way. Without Dungeon Journal there are no brackets.
  - A session with bosses from only one half gets no bracket. A boss Dungeon Journal doesn't have sits after the bracketed ones, without one.
  - The brackets take a line above the portraits, so those sessions show 17 player rows instead of 18.

## 0.9.0

- **Compact grid:** boss columns are now only as wide as what is in them, so far more bosses fit without scrolling sideways.
  - A boss nobody got two things from is one icon wide, with a smaller portrait (28 px) above it. Up to 20 columns fit at that width, where 8 did before.
  - A column is wider only where somebody got more than one thing from that boss, up to four icons to a line as before. Trash is usually the wide one.
  - If the columns still don't all fit, cells wrap a line sooner (three icons, then two, then one) and the rows grow instead. After that, columns headed by a name narrow to the same width as portrait ones and the name is cut short; the tooltip still has it.
  - Sideways scrolling is left only for a session with more columns than fit even then.
- A boss without a portrait still gets a wider column for its name while there is room.
- The grid's heading is back to its old height, so 18 player rows show again.

## 0.8.0

- **Boss portraits:** in the grid, a boss's column is headed by the boss's portrait instead of its name. Hover the portrait for the name, the kill time and the number of drops.
  - The portrait is the game's own, drawn from the boss's creature. The creature comes from Dungeon Journal when it has the boss, else from what the session recorded in the encounter.
  - A boss the addon can't match to a creature, or the game has no portrait for, keeps its name as before. Trash stays a word.
  - The first time a boss is shown the portrait can take a moment to appear; after that it is remembered. It is not looked up during combat.
  - Settings has "Show boss portraits above the grid's columns" to go back to names.
- The grid's heading is taller for the portraits, so it shows 17 player rows at once instead of 18.

## 0.7.0

- **Calendar to Loot history:** click a raid in a day of the calendar and the window goes to that raid in Loot history.
  - A raid that was run opens on its recorded session, so you see what dropped. The session is the group's own from that evening (two hours before the start time to eight after).
  - A raid still to come opens on its line in the group's session list with the members as the roster. Invite group and Start group run are right there. The next raid uses the "next" line; a later one gets a "planned" line of its own under it.
  - A past raid nothing was recorded for gets a grey "missed" line.
  - The extra line stays until the window is closed.
  - The same from the form: **Open in Loot history** under the buttons, or double-click the raid in the day's list.
- **Changing a planned raid:**
  - Right-click a raid in a day to load it into the form. Clicking a day that has a raid on it now opens that raid to change too, instead of an empty form; Plan another adds a second one.
  - Save changes on a repeating raid asks which dates the change is for: only that date, that date and every one after it, or every date. So a note (or a different time, type or pick) can go on one week without touching the others.
  - "Only that date" takes the date out of the series and makes it a one-off of its own. "That date and after" ends the old series the day before and starts a new one; dates already removed stay removed.
  - Changing a repeating raid to "Just this once" for every date keeps the date you were changing, not the first one.
- Fixed: a note typed into the form was lost if Save was clicked while the cursor was still in the note box. Save now takes what is in the box.
- The "which dates" menu (Save and Remove) is as wide as the form, so the longer choices are no longer cut off.

## 0.6.1

- A raid group's session list has a line for its next raid from the calendar, under Summary: "next", the date and time, and what is planned. Once the start time has passed it reads "now" in green, for five hours.
- Click that line to see the group's members as the roster for that raid. Right-click opens the calendar on that day.

## 0.6.0

- **Raid groups** is a tab now, between Loot history and Raid calendar. The group editor no longer opens as a window of its own. Pick the raid group at the top left of the tab; New raid group is there too. `/ll members <group>`, New raid group and Edit group all open this tab.
- **Roles:** each member of a raid group can be a Tank, Healer, Melee or Ranged.
  - In the Raid groups tab, click a member to set the role (right-click has it too, with invite and remove). "Sort by" switches the list between name and role. Under the list is a count of each role.
  - In a raid group's summary there is a Role column. Right-click a player to set the role.
  - The role is per raid group, so the same player can tank in one and heal in another.
- **Summary sorting:** click a column heading (Player, Role, Sessions, Kept, Disenchanted, Held) to sort by it. The choice is remembered.
- **Combined loot:** the summary's **Combine** button counts other raid groups along. Pick the groups, and each player's Kept becomes the total over all of them, for the dates of the phase shown, with the split per group next to it. Drops from another group are listed with that group's name. Only players already in this group's summary are counted; nobody is added from the other group.
- **Calendar, what is planned:**
  - Pick a type first: Dungeon, Raid, PvP or Other. Dungeon, Raid and PvP each have their own dropdown of what to pick.
  - Every type has **Placeholder**: it keeps the slot when it isn't decided, or when what you want isn't in the list yet.
  - A note can be added to anything. For Other, the note is the plan. A placeholder with a note shows as, say, "Raid: the new one".
  - The typed-name box is gone; a placeholder with a note does that job.
  - The lists come from the game's group finder (sorted by its own categories), the game's battleground list, Dungeon Journal, and what was recorded or planned before.
- The summary's next-raid line reads "Next:" and "Nothing planned." now, since it isn't always a raid.

## 0.5.1

- The window has tabs across the top: **Loot history** and **Raid calendar**. The calendar is a tab now and no longer opens as a window of its own.
- `/ll calendar` opens the window on the calendar tab. The Calendar button in a raid group's summary switches to it with that group picked. The separate Calendar button in the top row is gone.
- `/ll` while on the calendar tab goes over to the loot history.
- Calendar days are a little taller, to use the room.

## 0.5.0

- Raid groups open on a new **Summary**, the first line of the group's session list:
  - Every member of the group is listed, with sessions attended, drops kept, drops disenchanted and drops held as trash holder, and a count by quality. Most kept first.
  - Click a player to list everything they got: item, date, instance, boss and how. Expand all / Collapse all does it for everyone. Right-click and Shift-click work on those drops as elsewhere.
  - Someone who isn't on the member list but received loot is listed too, marked "not a member".
- **Phases:** the totals cover one phase. **New phase** starts the next one from now (the addon can't know when a phase begins); it can be undone from the same button. Earlier phases, and all phases together, are in the dropdown. Nothing is deleted.
- New **raid calendar** (**Calendar** button, or `/ll calendar`):
  - A month of days, each showing the raids planned on it. Click a day, pick the raid group, the dungeon or raid and the start time, and add it. It can be a one-off, or repeat every week or every two weeks.
  - The dungeon and raid names come from the game's group finder, from Dungeon Journal if installed, and from what has been recorded or planned before. Any other name can be typed.
  - Click a planned raid to change it. Removing a repeating raid asks: only that date, that date and every one after, or all of it.
  - The calendar is your own. Nobody else sees it and nothing goes to the game's calendar. Times are your computer's local time.
- A raid group's summary shows its raid that is on now (for five hours from the start time), or else the next one with how many days away it is.
- Deleting a raid group also removes its planned raids.

## 0.4.1

- Grid view: the icons in a cell are centred under the boss instead of starting at the left edge.
- Grid view: a cell holds four icons to a line. A fifth drop starts a second line, each line centred, and that player's row grows to fit. The "+N" stand-in for a fourth drop is gone.
- Boss columns are wider to hold the four icons, which also gives long boss names more room. Eight columns fit at once; Shift + mouse wheel scrolls to the rest.

## 0.4.0

- Which boss a drop came from is now looked up in the loot tables of other addons you have installed, in this order: Dungeon Journal, Questie, ItemTree. The first one that knows the item decides. A drop only falls back to timing when none of them knows it. The tooltip on a drop says which addon placed it. Switch this off in the settings ("Use loot databases to tell which boss a drop is from").
  - An item on the dungeon's trash list, or a world drop that a great many creatures carry, is filed under trash even when it is looted right after a boss dies.
  - An item that several bosses killed in the session drop goes to the one killed last and keeps its `?`.
  - ItemTree is only asked once its data is already loaded, so nothing heavy loads in the middle of a raid.
- Every drop is recorded now, whatever its quality. The quality box in the window is called "Show quality" and only decides what is shown: the grid, the by-boss list, the chat line, Copy run / Copy night and the spreadsheet all follow it. Change it and the table changes at once, also for sessions already recorded.
- Recipes, patterns, plans and other crafting recipes are always shown, whatever the quality setting.
- Right-click a drop > "Ignore this item from now on" hides that item everywhere, past sessions included. It is still recorded. The settings window lists the ignored items; pick one to show it again.
- Raid group editor: hovering a member or a suggested name shows level, class, whether they are a friend or guild member (with guild rank), whether they are online and where, and their note.
- Spreadsheet tool: `--all` writes every recorded drop, also the hidden ones.

## 0.3.4

- The lowest item quality that is written down is now set in the main window ("Lowest quality", next to the trash holder) instead of the settings window.

## 0.3.3

- Grid view: a light band behind every other boss column, from the boss's name down to the last player, so it is easy to see which boss a drop came from.

## 0.3.2

- Raid group editor: you are in the suggestions too, at the top and found by typing your name like anyone else. You are only on a group's list if you add yourself, since the group may be one you set up for somebody else.

## 0.3.1

- New dropdown at the top right, "Picked session is filed under": pick the pick-up runs or a raid group to refile the session you have selected. The window follows it. (Right-click on a session still offers the same.)
- Sessions that earlier versions put in Group 1, because there was nowhere else for them, are moved to the pick-up runs once on loading. Sessions in any other group are left where they are.
- The window opens on the pick-up runs unless a raid group's run is on.

## 0.3.0

- Every session is now a pick-up run unless you say otherwise. Pick-up runs have their own list ("Pick-up runs" in the Show dropdown), each shown as date, time and instance.
- A raid group's run is started by hand: **Start group run** in the window, or `/ll start <group>`. From then on sessions are filed under that group. It ends with **End group run**, `/ll stop`, or by itself when you are no longer in a party or raid.
- Starting a group's run while already inside hands the open session to that group. If the group already has a session for that copy or lockout, the two are joined.
- New raid group editor (**New raid group** / **Edit group**, or `/ll members <group>`): name the group and build its member list.
  - Start typing and matching names from your friends list, guild and current group are listed; click one to add it.
  - A name that matches none of them is looked up with /who. If /who finds nobody it is kept as typed and matched to the player when they join your group.
  - Add your target or everyone in your current group with one click. Right-click a member to invite or remove them.
- **Invite all** / **Invite group** (`/ll invite <group>`): invites every member who isn't in your group yet, turns the party into a raid when the list is bigger than five, and starts that group's run.
- Renaming and deleting a raid group moved into the editor. Any raid group can be deleted now; the pick-up list always stays.
- The disenchanter and trash holder dropdowns act on the group shown and also list its members. Roles set for a pick-up group are cleared when that group breaks up.
- Spreadsheet: pick-up runs are written to their own `Pick-up runs` folder.
- Saved data: sessions recorded before this version stay in the group they were in. Right-click a session to move it.

## 0.2.0

- A session now opens the moment you zone into a dungeon or raid, with everyone in your party or raid listed, before anything has dropped.
- The session locks to that copy of the instance as soon as the first mob is seen (the instance ID is read from it). Coming back to the same copy continues the session; a reset copy starts a new one. Raids with a lockout still tie their evenings together.
- Zoning in and straight back out, with no mob seen and nothing dropped, leaves no session behind.
- New default view: a grid with the players down the side and the bosses across the top, then Trash. Each cell shows the icons of what that player got there. The old by-boss list is still there under View.
- In a party or raid but not inside yet: the window shows "Current group" with the members, so you can check the list and set the disenchanter and trash holder before going in.
- Players who joined or left during the session stay on its list.
- Spreadsheet: new first sheet "Players by boss" with the same grid.
- "Runs" are called sessions in the window.

## 0.1.0

First version.

- Records drops in dungeons and raids: item, who received it, and how (Need or Greed with the roll, master loot, Gargul award, or looted).
- Boss loot and trash loot are kept apart; bosses are listed in kill order.
- A disenchanter and a trash holder per raid group; what they are handed is marked.
- Raid groups with their own history: add, rename, delete, and move runs between them.
- History window (`/ll`) with a run list and a by-boss view; right-click a drop or a run for options.
- Gargul: awards are logged to the winner with the winning roll, and the disenchanter is shared both ways.
- Copy a run or a night as a table, or run `tools\Make spreadsheets.bat` for a formatted .xlsx per group and night.
