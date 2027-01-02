# Changelog

## v0.9.3

### Changed
- **Each character gets its own profile**, named after it (e.g. *Rage Problem*) and copied from Default the first
  time it logs in with this version. Picking Leveling on an alt no longer changes your main.
  Pick Default (or any profile) in Settings to share one again.

## v0.9.2

### Changed
- The item browser's **Up to my level** checkbox (was "Usable at my level") is on by default
  and remembers if you turn it off.

### Added
- The item browser has a **Slot** filter, like Coverage's slots: pick *Stamina* with the type
  *Elixir* to see only Stamina elixirs. It reads what an item gives from its preset, the built-in
  stat table, or its tooltip.
- **Leveling elixirs**: the lower ranks of Arcane, Fortitude, Mageblood, Cleric's, Spirit,
  Intellect, Strength and Troll's Blood elixirs, and *(for your level)* rows for spell damage,
  Fortitude, Mageblood, Cleric's, Spirit and Troll's Blood. New casters start with the spell damage
  row, tanks with Fortitude, healers with Cleric's and Mageblood. Coverage now has something to
  suggest for these slots while you level.
- **Coverage suggests from the whole item database**, not just the built-in presets: every
  consumable usable at your level that gives a slot's stat (scrolls, leveling food, spell oils,
  imbue scrolls, rogue poisons, ...), read from its tooltip. Each slot shows the few strongest that
  beat what it already has, food only for stats your spec uses, stones only for physical specs,
  spell oils only for casters, poisons only for rogues, one rank per poison. Nothing bound on
  pickup (except rogue poisons), no combat potions, no damage or protection items. Click one to
  add it to your list, in its slot.

### Fixed
- Coverage lists each suggestion once (not the "(for your level)" row and its item), and hides
  ranks you've outgrown.
- The item browser shows the item tooltip over the name too, not only the icon.
- Coverage suggestions include food the game files under "Other" (level 55 Forever food) and
  teas that give Healing Power. Wrong guesses can be fixed by item ID (never / always suggest).

## v0.9.1

### Added
- **Readiness**: items ticked only in this raid's list (not in General) are marked `*` and
  "(this raid only)"; right-click an item to untick it for this raid, or use *Untick N raid-only*
  next to the footer to untick them all.
- **Prepare**: a small reset icon next to "N changes from General" puts the raid back on your
  General list (same as *Reset to General*).

### Changed
- Prepare's bottom bar: **Edit** is a pencil icon (a tick while editing), and the add buttons are
  **+ Item** and **+ Category**. Both need edit mode (their tooltips say so).
- **Hide empty categories**, under *Hide unticked items* in Prepare's footer: categories with
  nothing to show aren't listed (in edit mode they stay, to drag items into).
- The Readiness footer says what's counted: bags, bank, mail and your other characters.

### Fixed
- The stats panel no longer gives warriors and rogues mana from Intellect.
- The Readiness footer no longer wraps over the gold totals.
- New screenshots in the README and on CurseForge.

## v0.9.0

### Added
- **Coverage is now a slot list**: your slots in a column on the left, ranked by how much they
  matter (flask, food and your main stats first; school damage, Chili, Gift of Arthas and alcohol
  last), each with what fills it and how many you have. Pick one to see every consumable for it
  on the right (ticked first, then what you own, then the rest of your list and what you could
  add), with its effect, how many you have and a click to tick or untick it. Group buffs that
  fill the slot are listed at the top. It replaces the buff bar and slot table.
- Food is grouped by the stat it gives; the five spell schools share one **Spell school damage**
  slot, with a section per school; a dual wielder's weapon slot has **Main hand** / **Off hand**
  tabs (no oils on the off hand); Elixir of Brute Force is listed under Strength and Stamina
  instead of having a slot of its own.
- Stacking with a group buff shows in **green** (a brighter green border, "+ Battle Shout" in
  green). +1 physical damage, Dragonbreath Chili and Gift of Arthas share one **Extras** slot
  (a section each), and alcohol (Rumsey Rum, Gordok Green Grog) is a section of the Stamina slot.
- **Weapons per hand**: on the Main hand / Off hand tabs, a click puts a stone or oil on that
  hand or takes it off that hand only (one item per hand; off both hands, it's unticked), and
  the amount to buy follows: one weapon's worth per hand.
- Coverage shows a slot's "don't stack" rule only when two items you ticked there really don't
  stack.
- The sidebar has two tabs: **For your spec** and **Others**. Others holds only the slots that
  surely do nothing for your class and spec (Intellect, Spirit and spell power for a warrior or
  rogue, Strength, Agility and attack power for casters and healers, spell damage for healers,
  poisons for everyone but rogues...); anything you tick there still counts. It replaces
  *Show every slot*.
- A **coverage bar** under "Your slots": green for your consumables, blue for your group's buffs,
  with the percentage covered; hover it for what the colours mean and how many slots each has.

### Fixed
- The stats panel next to the character sheet no longer covers the sheet's side tabs
  (Reputation, PvP and the rest): it sits clear of them.

### Changed
- The character sheet's ConsumePrep button is now a **ConsumePrep** tab (with the icon) hanging
  below the sheet's bottom-right corner, like WowSims' button, and placed beside other addons'
  buttons there instead of over them.

## v0.8.3

### Changed
- Only items whose tooltip says they work in some places only are limited to raids: the four
  Natural flasks (Barrow Deeps and Hyjal). Juju Ember and Greater Fire / Nature Protection
  Potions work everywhere now. New lists tick fire protection in Onyxia's list and nature
  protection in Barrow Deeps' and Hyjal's (unticked in General); on existing lists, where they
  were ticked they stay ticked for the same raids.

## v0.8.2

### Changed
- Flask of the Titans, Distilled Wisdom, Supreme Power and Chromatic Resistance work in every
  raid: they're no longer limited to Onyxia (existing lists are updated). In Barrow Deeps and
  Hyjal a Natural flask you ticked wins (one flask at a time); tick the other one in that raid's
  list to use it there instead.
- In the General list, an item planned only for some raids is greyed and says where, for example
  "(Ony only)" or "(BD/Hyjal only)", and its tooltip says why: the Natural flasks only work in Barrow Deeps and Hyjal;
  fire and nature protection are just planned for the raids that need them.

### Fixed
- Check → Raid: in a raid your own row now updates as soon as you eat or drink (it kept the old
  time left), and the time left on every row counts down instead of freezing between reads.

## v0.8.1

- The CurseForge links (Settings → About, the update notice, the bug-report form) use the new
  address, curseforge.com/wow/addons/consumeprep.

## v0.8.0

### Added
- **Class buffs from your group** in Check → Me and the ready-check chat line: Fortitude, Mark of
  the Wild, Arcane Intellect, Divine Spirit, Battle Shout (the whole raid in Forever), one blessing per paladin,
  and a healthstone when there's a warlock, each with who to ask. Mana and melee buffs only for
  those who use them.
- **Coverage** tab: a stats panel next to the window (like the character sheet; *Show stats*
  hides it) shows your Strength, Agility, attack power, health, mana, crit, spell damage and more
  without buffs and with your plan. The same panel opens next to the character sheet (C); the ConsumePrep button in the
  sheet's bottom-right corner shows or hides it. *Your buffs on the pull* shows the end
  result as a buff bar (one icon per slot: gold + where your consumable and a group buff stack,
  green your consumable, blue your group, red two that don't stack, grey empty) with a progress bar and a verdict (*Fully covered*, *2 empty*), then
  every buff slot your role can fill
  (flask, food, each stat, crit elixir, weapon buffs...), with what your list gives, what your
  group gives and the result. Click a slot to toggle it, right-click to choose its items; flasks show their
  raid, and two items that don't stack are flagged. Tick the group buffs you'll have, *Copy my
  group*, or *Follow my group* (reads the classes live, one blessing per paladin): consumables
  they replace (Intellect, Spirit and Stamina scrolls and elixirs) are listed as not needed, aren't
  bought, and *Untick them* takes them off your list.
- **Share in chat** (Settings → Import / Export, or `/cprep share`): a link other ConsumePrep
  users click to import your setup, after a confirm. It's sent only when someone clicks, while
  you're online.
- **WoWSims builds** in the Prepare list menu (Survival melee hunter, pre-BiS protection warrior),
  and **pasting a WoWSims export** (JSON or .siml) into Import applies its consumables.
- **Your other characters without Syndicator**: their bags, bank and mailbox as ConsumePrep last
  saw them, mail sent to one of your characters included. With Syndicator installed both are
  combined (each character once, the higher count). On by default for new profiles.
  **Bag space** in the Send window.
- **Jujus need the Cache of Mau'ari**: tooltips, Check and Readiness say so when it's not in your
  bags.

### Changed
- **Default lists follow WoWSims**, the WoW Forever simulator: each spec's ticked flasks,
  elixirs, food, Juju and zone buffs, weapon buffs, combat potions and explosives are what its
  preset simulates with (Fury: Mongoose instead of Grizzly, Juju Might instead of Firewater,
  Bogling Root, R.O.I.D.S. and Dragonbreath Chili; rogues: Natural Precision flask and
  Deadly Poison on the off hand; healers: Soaring Pamplona; casters: Demonic Rune). What you
  had ticked stays as it is: new items are added unticked, and *Reset* gives you the new
  defaults. Healing and protection potions, reagents and leveling rows are unchanged.
- **New items**: SAF-T Clever Dynamite, Ez-Thro Dynamite II, EZ-Thro Dark Bomb, Holy Hand
  Grenade of Alterac, Scroll of Greater Cryoblast (explosives share a 1-minute cooldown),
  Bogling Root, Elixir of Minor Force, Elixir of the Whale, Elixir of Sages, Dragonbreath Chili,
  Soaring Pamplona, Bat Hachee, Gordok Green Grog, Deadly Poison IV, Scroll of Imbue Precision.
- The raid **Guide** lists WoWSims' picks for your spec, and item tooltips say when an item is
  one.
- Two poisons or stones on a dual wielder (one per hand) are no longer flagged as a clash.
- Described as a **consumable planner** (raids first, plus dungeons, PvP, the open world and
  leveling) in the window title, addon list and docs.

## v0.7.0

### New
- **One raid for everything**: the raid you pick on any tab or on the tracker is used by Prepare,
  Readiness, Check, the tracker and Send. Inside an instance it's picked for you; another pick
  made inside wins until you leave. Send names the raid it sends for.
- **Tracker options**: show it always, in instances and groups, or only when something is
  missing; hide it in combat. It follows the window Size.
- **Dual wield**: each hand gets its own row in Check and the quick check (1/2 on the tracker).
- **Weaker version fallback**: if you're out of the ticked item, Use offers a weaker version you
  carry (Dense → Solid Sharpening Stone).
- **Any client language**: raids by instance ID (`/cprep where` shows it), and localized buff,
  tooltip and profession names.
- **Export setup** (CSV) keeps per-hour amounts, raid limits and your own items. Import takes a
  setup or a plain list.
- **Ready check**: when one starts, a chat line tells you what you're missing (click the
  tracker for Use buttons). When you start it, you see who has no flask, elixir or food (or post it to
  the group: Settings > Notifications). `/cprep report` posts it any time.
- **Ready check button** in Check > Raid (leader or assist; `/cprep readycheck` for macros). The
  buff report follows it and is posted to the group by default; the checkbox *Post the buff
  report after my ready check* next to it switches that to just you.
- **Expiry warnings**: a message and sound 3 minutes before a flask, elixir, food or weapon buff
  runs out, in instances and groups.
- **Usage log**: what you used per raid night, counted from your bags inside instances
  (Settings > Usage log, `/cprep usage`). Item tooltips show what you used on your last nights.
- **Buy the cheapest version**: Send can buy whichever version of an item is cheapest right now
  (Great instead of Mighty Rage Potion), and the fold-out under an item marks the cheapest.

### Changed
- **The item database ships with ConsumePrep**: 781 WoW Forever consumables from a full scan (leveling buff food included),
  so Add item finds them without scanning first. Plain food and drink with no buff, permanent
  enchants, armor kits, scopes, fishing gear, writs, marks of honor, crates, keys, engraving
  runes, pets, toys and leveling potions are left out, also from what the addon learns as you
  play (and from what earlier versions learned).
- **Add item** works without Edit mode. Counts say "ticked"; *Hide unticked items*.
- Raiding is the first choice in the setup.
- **Dual wield**: stones and oils share your two hands, and poisons share them separately (a
  poison stacks with a stone in WoW Forever). One ticked item counts x2, two count x1 each; an
  oil only goes on the main hand.
- **Stacking follows Wowhead's WoW Forever guide**: one +2% crit group (Mongoose, Grizzly, Owl,
  Sages), Intellect and Spirit groups (elixirs, Cunning, scrolls), one Blasted Lands buff at a
  time (it stacks with elixirs), healthstones share the rune cooldown.
- **New items**: Major Healthstone (planned, never bought), Elixir of Greater Intellect, Scrolls
  of Intellect, Spirit and Stamina IV, Blessed Wizard Oil.
- **Oils**: Brilliant Wizard and Mana Oil aren't out in WoW Forever yet. Casters now get
  Wizard Oil and healers Lesser Mana Oil (lists that had a Brilliant oil ticked swap over).
- The font and style picker is gone; Size still scales the whole window.
- Send follows *Subtract what I already own*.
- Defaults: sharpening stones for Feral cats (they scale feral attacks in WoW Forever) and
  Enhancement (they stack with Windfury); mana potions and Dark Rune listed for cats; bears
  use Mighty Rage instead of Juju Power; corrected durations and food notes.
- Leveling rows: Elixir of Greater Strength from level 48, Elixir of Wisdom from 10 (levels
  from the game).
- **What's new** also opens when you open ConsumePrep, and a small icon next to the title shows
  there's something you haven't read (it stays even with the pop-up switched off).
- The Auction House tab shows the ConsumePrep icon.
- **Update notice**: when a guild or group member runs a newer ConsumePrep, you get one chat
  line per session and a small green arrow next to the title (click it for the CurseForge
  link). Settings > Notifications can switch it off.

### Fixed
- The Add item list no longer shows writs and other items from another addon's item list
  (SharedForeverUI2).
- Use buttons no longer break when combat starts during a refresh.
- Food and other items learn their buff only from a fresh buff you cast yourself.
- Auction House: Buy fills in its own item and amount; scans recover from throttling and stop
  when you search yourself; the tab is placed after late addon tabs.
- Window: dialogs are solid, close with Esc and grow with their text; the window fits small
  screens; the footer summary stays inside the window.
- Import of lists with `x10`, Windows line breaks and indented headers.
- Faster tracker and item search, and a much lighter raid buff check in big groups.
- Renaming a profile no longer drops it on your other characters.
- The item database only takes WoW Forever items.

## v0.6.4

- Shopping amounts count stones and poisons for both hands when you dual wield. Fury and rogues get x2 by default. For your own spec it follows what you have equipped. A multiplier you set yourself still wins.

## v0.6.3

- Fix: when you dual wield, the check now covers both hands. Use and Refresh put the stone or oil on the hand that needs it (the bare one first, else the one running out).

## v0.6.2

### New
- **Bug icon** next to the cogwheel: report a bug or suggest a feature in two clicks
  (still in Settings > Help & feedback and `/cprep bug`).

## v0.6.1

### Fixed
- Raid filter labels (BD, Hyjal, Ony) no longer show up over the text in a raid's list.

### Changed
- **Reset to General** moved to the footer in edit mode; the list name shows how many changes
  it has.

## v0.6.0

### New
- **Class reagents**: Ankh, totems, candles, Arcane Powder, feathers, Symbol of Kings, Rebirth
  seeds, Flash Powder and more in a new *Class Reagents* category, for your class and level.
- **Auction House tab**: set the raid's length and expected deaths right there, and change how
  many to buy with − / +.
- **What's new, by version**: after an update you see only the versions you haven't seen, each
  under its own heading. The *Versions* menu shows any single version or the whole history.

## v0.5.0

### New
- **Item browser**: *Add item* opens a searchable window of every consumable ConsumePrep knows,
  with type, level and buyable filters and one-click **Add**.
- **Own item database**: ConsumePrep learns consumables from your bags, bank and Auction House
  scans and keeps them on your account. No other addon needed.
- **ConsumePrep tab at the Auction House**: your shopping list for a raid or activity with
  have / need, prices and a **Buy** button that opens the game's buy page with the amount filled in.
- **Auction House scan**: *Scan consumables* on that tab, also in Settings > Item database
  (it tells you to open the Auction House first).
- **Weaker versions**: items like Mighty Rage Potion have a **+** to pick a cheaper version
  (Great Rage Potion, Rage Potion), for the General list or one raid.
- **Soulbound lock** on item icons everywhere, so you can see what the Auction House won't have.
- **Raid guides**: an ⓘ next to each raid in Readiness shows what to bring by role, with the
  Forever guides it's based on and an **Add** button for each item.

## v0.4.2

v0.4.0, v0.4.1 and v0.4.2 came out together, so this lists everything in all three.

### New
- **Settings redesigned** *(v0.4.2)*: a sidebar with General, Planning, Look & feel, Notifications,
  Import / Export, Help & feedback and About. Each section scrolls when it doesn't fit.
- **Font** and **Style** *(v0.4.2)*: plain, outline or thick outline, with a live preview;
  LibSharedMedia fonts appear too when another addon provides them.
- **Report a bug / Suggest a feature** *(v0.4.1)* in Settings > Help & feedback, or `/cprep bug` and
  `/cprep idea`: a link to a short GitHub form with your version and spec filled in.
- **As materials** in the Send to Auctionator window: send what an item is made from (herbs,
  oils, vials) instead of the item. Built-in recipes for common raid consumables; recipes from
  your own profession window are read too.
- **Soulbound items** (Juju, Blasted Lands buffs, ...) are never sent to Auctionator but still
  count in plans and checks. Blasted Lands buffs send their quest hand-in items instead.
- **All consumables I can use** view on Prepare: every built-in item for your level and
  professions; tick one to add it.
- **Drag and drop** items between categories, or to reorder them (Edit mode).
- **Setup CSV export / import** to share a spec's whole setup, including per-raid changes.
- **What's new** window once after each update; also in Settings and `/cprep news`.

### Changed
- **Size** *(v0.4.2)* replaces Text size and scales the whole window, 70 % to 200 %, so larger text
  no longer spills out of the window. Your old text size carries over.
- **What's new** *(v0.4.2)* lists everything since the last version you saw, and can be turned off
  in Settings > Notifications.
- Group buff report: one line per missing buff type (flask, elixir, food) with counts, wrapped
  to fit chat; says how many players were out of range.
- Export shopping list matches what Send would send.

## v0.3.1

- The source code moved to https://github.com/ragewowforever-glitch/ConsumePrep (bug reports and
  suggestions welcome as issues). No changes in the addon itself.

## v0.3.0

### New
- **Readiness tab** (was Raid Ready) with **World**, **Dungeons**, **Raid** and **PvP** sub-tabs.
  Each activity has its own list changes, time and expected deaths, and is picked automatically
  in dungeons, battlegrounds and arenas.
- **First-time setup**: pick Leveling, PvP, Raiding or Custom. Also in Settings (*I play* /
  *I prepare for*) and `/cprep setup`.
- **Guided tutorial** after setup, highlighting each part of the window (the buff tracker too).
  Replay it from Settings or `/cprep tutorial`.
- **Leveling**: items above your level are hidden; leveling rows (healing / mana potion, elixirs,
  stones) always show the best version for your level; a note after a level up lists what's new.
- **Camp**: campfire kits and every profession's camp objects, with Camp Benefits tracked on the
  Check tab and tracker. No extra addon needed.
- **Gold cost** from Auctionator's price scans: per raid / activity (to use, to buy) at the bottom
  of Readiness, per item, and the total in the Send window.
- **Search and category filters** on Prepare, Readiness and Check (Raid view: search by player),
  and a search box in the Send window. Untick a category to hide it; shift-click to show only one.
- **Measured buff durations**: the first time a buff is on you, ConsumePrep remembers how long it
  really lasts and plans with that.
- `/cprep tooltip <item>` shows how an item's tooltip is read; `/cprep debug` also shows the
  enchant on each weapon.

### Changed
- **Deaths instead of attempts**: each raid / activity has a *deaths* − / + (starting at 0), which
  replaces the attempts count and the *Deaths per hour* setting. Each death adds a re-buff for
  buffs lost on death and one more pull for per-attempt potions. Extra attempts you had set carry
  over as deaths.
- Prepare list menu: *General (everything)*, the activities, and a **Raids** submenu.
- Resetting a profile also resets the window size and position, tracker and minimap button
  positions, text size and display settings.
- Use buttons show a short "Use <item>, N in your bags" hint; the item tooltip is on the icon and
  name (now also in the quick check).
- `/cprep help` lists one command per line; an unknown command shows the list.
- Check tab: the selected view (Me / Raid) is highlighted instead of greyed out.
- The shared-cooldown marker is a pocket watch; the quick check is wider.
- Shorter status texts so they aren't cut off ("51% ready 3/10 short", "0 in bags").

### Fixed
- Flask and elixir durations: Forever's tooltips made them look like 4 hours, so too few were
  planned. Built-in durations are no longer overridden by unclear tooltip text.
- The weapon check named the first stone on your list whatever was on your weapon; it now reads
  the enchant on each hand and learns unknown ones when you apply a stone or oil.
- A buff like Camp Benefits that appeared right after drinking an elixir could be taken for that
  elixir's buff (it's cleaned up automatically).
- Resizing the window no longer jumps to a much bigger size.

## v0.2.0

- Raid Ready: a reset arrow puts a raid's time and attempts back to the defaults.
- **Quick check**: clicking a tracker icon shows just that buff type, clicking the raid name shows
  all buffs. It opens as a compact check panel next to the tracker (below, or
  above when there is no room) with Use / Refresh buttons. Shift-click opens the full Check tab.
- The boss count is now **attempts** (boss pulls, wipes included). It starts at the number of
  bosses; per-boss items are now shown as "per attempt".
- **Resizable window** (drag the bottom-right corner; size is remembered) and a **Text size**
  setting (80-140 %) in Settings → Options.
- Raid time and boss count moved from Prepare to each raid's header on **Raid Ready**. Prepare
  now shows only *Plan* and *Have*; need and buy amounts are on Raid Ready and in the send window.
- The **Edit** button is in the Prepare footer. Edit mode also shows the edit / remove buttons on
  each item, and clicking an item opens its editor only in edit mode.
- **Edit mode**: category buttons (add, rename, move, delete) and *Add item* / *New category*
  are only available after clicking **Edit** above the Prepare list. "Hide unticked" is now
  "Hide unchecked buffs".
- **Per-boss planning**: potions, runes and explosives are now planned per boss (+ optional trash
  per hour) instead of per hour. Bosses per raid: Barrow Deeps 8, Hyjal Summit 13, Onyxia 1
  (editable). Buffs stay time-based. Saved per-hour amounts are converted.
- **Profession items**: items that need a profession (explosives, bandages, anything whose tooltip
  says "Requires *profession*") are hidden if your character doesn't have it. Can be turned off in Options.
- **Partly ready**: Raid Ready shows a percentage, a progress bar and a yellow "partly ready" state
  (also per item, in the minimap tooltip and in chat).
- **Collapse all / Expand all** on the Prepare tab.
- **Raid Ready** shows one raid at a time, picked from a dropdown (with each raid's readiness in the menu) instead of expandable sections.
- Item tooltips only show when hovering an item's icon or name, not the whole row.
- **Shared cooldowns**: potions (and Dark/Demonic Rune) are marked with what they share a cooldown
  with, and you're warned if the planned amounts are more than the cooldown allows.
- **Profiles**: named setups (lists, raid changes, categories, custom items, settings), chosen per
  character. Create, copy, rename, delete.
- **Reset menu** in Options: one raid's changes (this spec or all), one category, this spec's list,
  categories, the current profile, or everything.
- **Per-raid lists**: the Prepare tab has a General list plus a view per raid. Change ticks or
  amounts for one raid; everything else follows General. Raid Ready, Check, the tracker and the
  per-raid Auctionator lists use each raid's list.
- **Check tab**: see which buffs are on you right now, with time left, and use missing ones from your
  bags with one click. A **Raid** view shows flask, elixirs and food for everyone in your group, with
  a report to chat.
- **Buff tracker**: a small draggable bar (Flask 1/1, Elixirs 2/3, Food...). Hover to see what's
  missing. You can turn it on or off and lock it in Settings.
- **Minimap button** with the ConsumePrep logo.
- **Conflict warnings**: a warning icon on items that don't stack, naming what they clash with and why.
  Now also catches partial overlaps (e.g. Grizzly's Strength vs Elixir of Greater Strength) and ignores items
  used in different raids.
- **Send to Auctionator** now opens a window where you choose what to send and how many, including
  extra of items you already have enough of.

## v0.1.0

First release for WoW Forever (1.60.x).

- Consumable lists for every class and spec, with spec auto-detection from talents.
- Categories you can add, rename, reorder and delete; custom items in any category.
- Per-item on/off checkboxes for alternatives, with warnings for items that don't stack.
- Raid-time slider (1-10 h) that computes how many of each item you need.
- Bag and bank counts, plus alts through Syndicator (Baganator).
- One-click shopping list with quantities in Auctionator.
- Raid Ready tab for Barrow Deeps, Hyjal Summit and Onyxia's Lair.
- Text import / export.
- Collapsible Raid Ready sections (collapsed by default, state remembered), each with its own Send to Auctionator button.
- Settings: reset the whole addon to default.
