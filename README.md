<img src="docs/logo.png" alt="ConsumePrep logo" width="128" align="right">

# ConsumePrep

**Raid consumable planner for World of Warcraft: Forever.**
Pick your spec and raid, and ConsumePrep works out how many flasks, elixirs, potions and food you
need. It counts what you already own, sends the rest to Auctionator as a shopping list with
quantities, and checks your buffs before the pull.

- Ready-made lists for every class and spec, auto-detected from your talents
- Checkboxes to choose between alternatives (Distilled Firewater vs Juju Might, Titans vs a Natural flask)
- A General list plus per-raid changes for **Barrow Deeps**, **Hyjal Summit** and **Onyxia's Lair**
- Amounts from raid length and the deaths you expect, using the game's real buff durations
- Bag, bank and alt counts (alts through Syndicator / Baganator)
- One-click Auctionator shopping list, with extra amounts if you want to stock up
- Readiness checklist, buff check for you and your raid, and a small on-screen buff tracker
- Warnings for elixirs that don't stack and potions that share a cooldown
- Your own items and categories, profiles, and text import / export

Game version: WoW Forever 1.60.x (Interface 16001).

<!-- MEDIA: overview video. Upload the video by dragging it into this file in GitHub's web editor
     (it becomes a https://github.com/user-attachments/... link), or link a YouTube thumbnail:
     [![ConsumePrep overview](docs/screenshots/video-thumb.png)](https://www.youtube.com/watch?v=VIDEO_ID) -->

<p align="center"><img src="docs/screenshots/prepare.png" alt="The Prepare tab" width="760"></p>

---

## Contents

1. [Installation](#installation)
2. [Quick start](#quick-start)
3. [The window](#the-window)
4. [Choosing a class and spec](#choosing-a-class-and-spec)
5. [The Prepare tab](#the-prepare-tab)
6. [Leveling](#leveling)
7. [Camp](#camp)
8. [How amounts are calculated](#how-amounts-are-calculated)
9. [Editing and adding items](#editing-and-adding-items)
10. [Categories](#categories)
11. [Sending to Auctionator](#sending-to-auctionator)
12. [The Readiness tab](#the-readiness-tab)
13. [The Check tab](#the-check-tab)
14. [Buff tracker and quick check](#buff-tracker-and-quick-check)
15. [Minimap button](#minimap-button)
16. [Import / Export](#import--export)
17. [Settings](#settings)
18. [Slash commands](#slash-commands)
19. [Bugs and ideas](#bugs-and-ideas)
20. [FAQ and troubleshooting](#faq-and-troubleshooting)
21. [Development](#development)

---

## Installation

**CurseForge app:** search for *ConsumePrep* under WoW Forever and install.

**Manual:** download the latest zip from the [Releases](../../releases) page and extract it into

```
World of Warcraft/_forever_/Interface/AddOns/
```

so that you have `AddOns/ConsumePrep/ConsumePrep.toc`. Restart the game completely (a new addon
folder is only picked up after a full client restart, not a `/reload`).

**Optional addons that ConsumePrep uses if present:**

| Addon | What it adds |
|---|---|
| [Auctionator](https://www.curseforge.com/wow/addons/auctionator) | Shopping lists with quantities |
| [Syndicator](https://www.curseforge.com/wow/addons/syndicator) (comes with Baganator) | Counts items on your alts |

Without them ConsumePrep still works: it scans your own bags and bank itself, and you can export
the shopping list as text.

---

## Quick start

1. Type **`/cprep`** or click the ConsumePrep button on the minimap. The first time, it asks
   **what you play**: *Leveling* (open world + dungeons), *PvP* (open world + PvP), *Raiding*
   (raids only) or *Custom* (tick what you do). Then a short **guided tutorial** points at each
   part of the window; *Skip* ends it, and you can replay it from Settings.
2. Check the spec at the top left. It's detected from where your talent points are.
3. On the **Prepare** tab, look over the list. Untick what you don't want and tick alternatives you
   prefer. Tick the raids you're going to (**BD**, **Hyjal**, **Ony**) at the top.
4. **Open your bank once** so your bank items are counted.
5. On the **Readiness** tab, pick a raid and set its length and how many deaths you expect with the − / + buttons.
6. At the auction house, click **Send to Auctionator** in the raid's header, then open Auctionator's
   *Shopping* tab.
7. Before the pull, click the **buff tracker** (or open the **Check** tab) and use what's missing.

---

## The window

- Tabs at the top right: **Prepare**, **Readiness** and **Check**. The **cogwheel** next to them
  opens **Settings** (Options and Import / Export).
- Drag the title area to move the window. Drag the **bottom-right corner** to resize it. Position
  and size are remembered.
- **Settings → Look & feel → Size** makes the whole window larger or smaller (70 % to 200 %), text and
  layout together, so bigger text always fits. **Font** and **Style** (plain, outline, thick
  outline) are next to it; fonts from LibSharedMedia appear there too if another addon provides them.
- The window remembers the tab you were on.

---

## Choosing a class and spec

Click the spec button at the top left.

<p align="center"><img src="docs/screenshots/spec-menu.png" alt="Choosing a class and spec" width="620"></p>

- **Auto-detect from my talents** (default) picks the talent tree with the most points.
- Or choose **any class and spec** from the menu, for example to plan for an alt or another role.
  Item counts are still your current character's.

Each spec keeps **its own list**, so changes you make for Fury don't affect Protection.

Druids have two feral entries, *Feral (Cat)* and *Feral (Bear)*. Both use the same talent tree, so
pick the one you play once and auto-detect remembers it.

| Role | Specs |
|---|---|
| Tank | Protection Warrior, Protection Paladin, Feral (Bear) |
| Strength melee | Arms, Fury, Retribution, Enhancement |
| Agility melee | All Rogue specs, Feral (Cat) |
| Ranged physical | All Hunter specs |
| Caster DPS | Mage, Warlock, Shadow Priest, Elemental, Balance (with the right school elixir) |
| Healer | Holy/Discipline Priest, Holy Paladin, Restoration Shaman/Druid |

---

## The Prepare tab

This is where you choose **what** you use. How **many** you need depends on the raid, so amounts
are on the Readiness tab.

<p align="center"><img src="docs/screenshots/prepare-raid-menu.png" alt="Choosing the General list or one raid's list" width="480"></p>

### Search and category filter

Prepare, Readiness and Check have a **search box** and an **All categories** menu at the top right.
Type part of a name (e.g. *mongoose*) to show only matching items; searching opens the categories
that have matches. In the menu every category starts ticked: untick the ones to hide, **shift-click** one to show only
that one, and *Show all* resets it. On Check's
Raid view the search finds players by name. The Send to Auctionator window has a search box too,
and its All / None buttons then act on the items shown. Esc or the small x clears a search.

### General list and per-activity changes

The button at the top left picks **which list you're editing**: *General (everything)*, then
*Open world*, *Dungeons*, a **Raids** submenu (Barrow Deeps, Hyjal Summit, Onyxia's Lair) and *PvP*.

- **General** is your default list for everything: open world, dungeons, every raid and PvP. The **Raids** ticks next to it (BD / Hyjal / Ony)
  choose which raid-only items are shown.
- A raid (or Open world, Dungeons, PvP) shows that list. It starts as a
  copy of General. Anything you change here (a tick, or an amount in the editor) applies to **that
  raid only**. Everything you don't change keeps following General, so later changes to General
  still reach the raid.
  - Changed items get a blue `*` and a **reset arrow**. Click the arrow to follow General again;
    hover it to compare the raid's setting with General.
  - Next to the list name you see how many changes it has (*3 changes from General*). In edit
    mode, **Reset to General** in the footer removes every change for that raid.
  - Items added in a raid view go on the General list unticked and are ticked for that raid only.
  - Items limited to other raids start unticked, e.g. Natural flasks in Onyxia's Lair. You can
    still tick one for a raid if you want it there.
  - The menu shows how many items each raid has changed.

The Readiness tab, the Check tab, the buff tracker and each raid's Send to Auctionator all use the
raid's own list.

### All consumables I can use

The list menu (top left of Prepare) has **All consumables I can use**: every built-in consumable that
fits your level and professions, including the ones that aren't on your list yet (marked *not on
your list*). Tick one to add it to your General list.

### The list

Items are grouped by category. Click a category header to fold it; **Collapse all / Expand all**
next to the column titles folds them all.

**Drag and drop:** with **Edit** on, drag an item onto a category header to move it into that
category, or onto another item to place it just above that one.

| Column | Meaning |
|---|---|
| Checkbox | Ticked = you'll use it and buy it. Unticked = kept on the list as an alternative. |
| Consumable | Item name in its quality colour, followed by markers (see below) |
| Plan | How the amount is worked out: `60 min`, `2 / attempt`, `4 / h` or `5 / raid` |
| Have | How many you own (bags, bank, and alts if enabled) |

Unticked rows, and rows that don't apply to the raids you ticked, are dimmed.

**Hover** an item's icon or name for the item tooltip plus planning details and where your copies
are (bags, bank, alts). **Shift-click** links it in chat.

**Markers after the name**

- **Warning icon** (yellow `!`): doesn't stack with another ticked item in a raid you're planning
  for. Hover it to see what it clashes with and why, e.g. *Elixir of the Mongoose* and *Elixir of
  the Grizzly* both give +2% crit. Untick one, or limit them to different raids.
- **Info icon** (blue `i`): a **partial overlap**. The items share one stat, so only the higher of
  that stat counts, but their other effects still work. Example: Elixir of Brute Force (+18 Strength,
  +18 Stamina) with Juju Power (+30 Strength): Brute Force's Strength is wasted, its Stamina isn't.
  Items for different raids (a Natural flask for Hyjal, Flask of the Titans for Onyxia) never clash.
- **Pocket watch icon**: shares a cooldown. All potions (combat, mana, healing, protection) share one
  2-minute cooldown, and Dark Rune and Demonic Rune share another. Hover it for the other items in
  the group, how many per hour you've planned, and the most the cooldown allows (30 per hour). It
  turns **red** if you've planned more than you could ever use. Custom items with "Potion" in the
  name join automatically.
- **Blue `*`** (raid view): changed for this raid.
- **`[BD/Hyjal]`, `[Ony]`**: only needed in those raids. Natural flasks only work in Hyjal and
  Barrow Deeps; Greater Fire Protection Potions are for Onyxia.
- **`?`**: the item ID isn't known yet, so there's no tooltip and it's counted by name. Drag the
  item onto the edit dialog to fix it.

### Footer

- **Edit** turns on **edit mode**. Only then do you see the add / rename / move / delete buttons on
  category headers and the edit / remove buttons on items, and only then does clicking an item open
  its editor. *Add item* and *New category* are greyed out outside edit mode. Click **Done** to lock
  the list again. Edit mode is off every time you log in, so the list can't be changed by accident.
- **Add item**: opens the editor for a new item. You can also drag an item from your bags onto the
  list.
- **New category**
- **Hide unchecked buffs**: shows only what you'll actually use.
- The **summary** counts your ticked items and shows warnings (items that don't stack, too many
  potions for the cooldown).
- **Send to Auctionator**: for the raid you're viewing, or in General for the raid picked on the
  Readiness tab.

---

## Leveling

ConsumePrep follows your **character level**:

- Items you can't use yet are **hidden** (e.g. Flask of the Titans below level 50).
- **Leveling rows** always show the best version for your level and move up as you level:
  healing potion, mana potion, Strength / Agility / armor / Intellect elixirs, sharpening stones
  and weightstones. For example, *Healing Potion (for your level)* is Greater Healing Potion at
  21 and Superior Healing Potion at 35. Each role starts with the rows it uses ticked. At level 60
  the leveling rows hide and the raid items take over.
- After a **level up** that unlocks something, a note above the window lists what's new (and what
  it replaces), and the minimap tooltip mentions it. Click **Got it** to dismiss it.
- Both can be switched off in Settings: *Hide items above my level* and *Tell me when I level into
  new consumables*.

---

## Class reagents

Spell components for your class are in their own **Class Reagents** category, ticked on a new
list (existing lists get them too). Each shows up from the level you learn its spell, and other
classes' reagents don't appear in *All consumables*.

| Class | Reagents |
|---|---|
| Shaman | Ankh (Reincarnation), Earth / Fire / Water / Air Totem (kept in your bags, not used up), Fish Oil and Shiny Fish Scales (off) |
| Priest | Prayer candle: Holy Candle, then Sacred Candle at 56; Light Feather for Levitate (off) |
| Mage | Arcane Powder (Arcane Brilliance), Light Feather (Slow Fall); Runes of Teleportation and Portals (off) |
| Druid | Gift of the Wild reagent (Wild Berries, then Wild Thornroot) and a Rebirth seed for your level (Maple Seed up to Ironwood Seed) |
| Paladin | Symbol of Kings (Greater Blessings); Symbol of Divinity (off) |
| Rogue | Flash Powder (Vanish), Blinding Powder (Blind) |
| Warlock | Infernal Stone and Demonic Figurine (off) |

Rows marked *for your level* switch to the next rank's reagent as you level, and stay at 60.
Amounts: buffs that last an hour count per raid hour (e.g. 4 candles an hour), the rest are a
fixed number per raid. Change them like any item. If you have Forever's *Reagent Economy*
legacy perk you may need fewer.

## Camp

WoW Forever's camping is supported without any other addon. The **Camp** category lists:

- **Campfire kits** (Basic, Journeyman, Expert; need Cooking). Resting at a campfire gives
  **Camp Benefits** for 1 hour, which holds the buffs of the camp objects around it. Kits are
  planned like a buff (one per hour), and Camp Benefits is tracked on the Check tab, in the quick
  check and as a **Camp** icon on the buff tracker.
- **Camp objects** for each profession, e.g. Sharpening Wheel (Strength), Mana Well (mana
  regeneration), Fish Bowl (all stats), Camp Chair (+2% crit), Camp Tent (rested XP). Planned as
  1 to carry. Higher tiers include the tier 1 buff, so ticking two of the same profession shows
  a stacking warning.

Everything in Camp starts **unticked**, and items for professions you don't have are hidden. Tick
what you carry, usually in the **Open world** list. Camp Benefits is never mistaken for an
elixir's buff, even if you drink one at the campfire.

---

## How amounts are calculated

Each item uses one of four methods. Buffs that last a while are planned by **raid time**; things
you use up in a fight are planned **per boss attempt**. Raid time and deaths are set per raid on
the Readiness tab.

**1. Keep the buff up (flasks, elixirs, food, weapon buffs, juju)**

```
applications = ceil(raid minutes / buff duration)
             + deaths                                     (unless the buff survives death)
items        = ceil(applications x applied-at-once / charges)
```

- *Survives death*: flasks and temporary weapon enchants do; elixirs, food and juju don't.
- *Applied at once*: 2 for both hands. Left alone, stones and poisons count both hands when the
  spec dual wields (Fury, rogues, or your own character holding two weapons).
- *Charges*: Brilliant Wizard Oil has 5 uses per bottle.

Example: Hyjal Summit for 3 hours with 3 deaths. Elixir of the Mongoose (60 min) needs
3 + 3 = **6**. Flask of the Titans (120 min, survives death) needs **2**.

**2. Per attempt (combat potions, mana and healing potions, runes, explosives)**

```
items = ceil(per attempt x (bosses + deaths) + trash per hour x raid hours)
```

- **Bosses**: **Barrow Deeps 8**, **Hyjal Summit 13**, **Onyxia's Lair 1**, Dungeons 5, PvP 10
  fights, open world 0. Each **death** you expect is one more pull (a wipe), so it adds an attempt.
- *Trash per hour* is optional, for things you also use between bosses (e.g. mana potions).
- 0.5 per attempt means every other attempt.

Examples: Mighty Rage Potion at 1 per attempt = **13** for Hyjal (no wipes), **1** for Onyxia.
Major Mana Potion at 2 per attempt + 1 per hour of trash, in a 3-hour Hyjal = 26 + 3 = **29**.

**3. Uses per raid hour (ammo)**

`items = ceil(raid hours x uses per hour)`. For example 600 arrows per hour for 3 hours = **1800**.

**4. Fixed amount per raid (protection potions, utility)**

The same number every raid, whatever the length. For example 5 Greater Fire Protection Potions
for Onyxia.

The **safety buffer** setting adds a percentage on top of every amount.

**Buff durations come from the game.** The first time you use an item, ConsumePrep measures how
long its buff really lasts and uses that from then on (the editor shows *measured from your
buff*). Until then it reads the duration and charges from the item's tooltip ("...for 1 hour",
"5 Charges"). Your own value in the editor always wins.

---

## Editing and adding items

In edit mode, click an item (or its pencil icon) to open the editor.

<p align="center"><img src="docs/screenshots/editor.png" alt="Edit mode and the item editor" width="760"></p>

| Field | Notes |
|---|---|
| Item slot | Drag an item from your bags here to fill in its name and ID |
| Name / Item ID | The name is what Auctionator searches for. The ID gives tooltips and exact counts. |
| Database | (new items only) pick from the built-in item list |
| Category | Any category, or create a new one from the menu |
| How to compute | Keep buff up / Uses per attempt (+ trash per hour) / Uses per raid hour / Fixed amount per raid |
| Duration, charges, applied at once, survives death | For "keep buff up" items |
| Per attempt, trash per hour, uses per hour, amount per raid | For the other methods |
| Only needed in | Tick raids to limit the item to them; none ticked = everywhere; an item limited to raids doesn't count for open world, dungeons or PvP (General list only) |
| Note | Shown in the tooltip |
| Use it | Same as the row's checkbox |

**What's shared and what's per spec:** name, ID, category and note are shared by all specs.
Amounts, raids and on/off are separate for each spec. In a raid view, the editor changes that
raid only.

**Remove** takes the item off this spec's list. **Defaults** (built-in items only) undoes your edits.

**Ways to add an item**

- **Add item** (or **+** on a category header in edit mode) opens the **item browser**: search every
  consumable ConsumePrep knows by name, filter by type, *usable at my level* and *buyable only*,
  and click **Add**. It picks a sensible way to count it (flasks and elixirs by duration, potions
  per attempt). **Add manually...** opens the editor for anything that isn't there.
- Drag an item from your bags onto the list or onto *Add item*.
- Paste a list in **Import / Export** (cogwheel, top right).

**Weaker versions (alternatives).** Items with cheaper versions, like Mighty Rage Potion → Great
Rage Potion → Rage Potion, have a small **+** to the left. Expand it and pick the version you
want; the list, counts and Auctionator use that one. In a raid view the pick is for that raid only.

**Soulbound items** have a small lock on their icon: you can't buy them on the Auction House.

### The item database

ConsumePrep has its own item database: its built-in items, a list built from the game with
`/cprep builddb` (`ItemDB.lua`, filled in by the author after a scan), and items it learns by itself: anything that passes through your bags or bank,
and everything listed on the Auction House when you press **Scan consumables** on the ConsumePrep
tab at the Auction House (or *Settings → Item database → Scan the Auction House*, with the Auction
House open). The
Forever item catalog from SharedForeverUI2 is used too if you have it, but it isn't needed.

---

## Categories

In edit mode, category headers have small buttons on the right:

| Button | Action |
|---|---|
| + | Add an item to this category |
| Pencil | Rename |
| Arrows | Move up / down |
| X | Delete. Its items move to **Other**, nothing is lost. |

Categories are shared by all specs. *Other* can't be deleted. **Settings → Reset… → Categories**
restores the defaults.

---

## Sending to Auctionator

**Send to Auctionator** (in a raid's header on Readiness, or at the bottom of Prepare) opens a
small window listing every ticked item for that raid, with what you have, what you need, and an
editable **Send** amount.

<p align="center"><img src="docs/screenshots/send.png" alt="Send to Auctionator window next to Auctionator's shopping list" width="860"></p>

After sending, Auctionator's *Shopping* tab has the list ready to search, with the amounts:

<p align="center"><img src="docs/screenshots/auctionator-list.png" alt="The ConsumePrep list in Auctionator's Shopping tab" width="700"></p>

- Items you're short on start **ticked** with the missing amount. Items you already have enough of
  start unticked, so you can tick them and type an amount to **buy extra**.
- Untick anything you don't want on the list. Typing an amount ticks the item for you.
- **All**, **None** and **Only missing** change the ticks quickly. Your ticks are remembered per spec.
- **Send** creates the Auctionator list with an exact-name search and quantity for each ticked item,
  replacing any earlier list with the same name.

**As materials.** Tick **As mats** to shop for what an item is made from instead of the item
itself. For example, 2 Flasks of the Titans become 60 Gromsblood, 20 Stonescale Oil and 2 Black
Lotus. Hover the box to see the materials. Materials used by several items are added up, and what
you already own is subtracted. Recipes are built in for the common raid consumables. When you open
your own profession window, ConsumePrep reads its recipes too, so items you craft get the exact
materials.

**Soulbound items** (Bind on Pickup, such as Juju or the Blasted Lands buffs) can't be bought, so
they're never sent; they show *(soulbound)* and can't be ticked. They still count everywhere else:
plans, Readiness, Check and the tracker. For quest rewards, **As mats** is ticked by default and
sends the quest's hand-in items instead (e.g. R.O.I.D.S. → Snickerfang Jowl, Blasted Boar Lung,
Scorpok Pincer).

The list is named after the raid, e.g. *ConsumePrep - Onyxia's Lair*. Change the base name in
Settings; put `%s` in it (e.g. `Prep %s`) to get one list per spec, such as *Prep Warrior - Fury*.
In Auctionator, open the **Shopping** tab and select the list. Quantities appear next to each
search.

Turn off *Subtract what I already own* in Settings if you want full amounts instead of what's
missing.

---

## The Readiness tab

Shows **how much you need** for what you're about to do, and whether you have it.

<p align="center"><img src="docs/screenshots/raid-ready.png" alt="Readiness tab" width="760"></p>

- Tabs at the top: **World** (open world), **Dungeons**, **Raid** and **PvP**. Each tab's name is
  coloured by how ready you are (green, yellow, red). On **Raid**, pick the raid from the dropdown
  next to the tabs; its menu shows how ready you are for each raid (e.g. *Hyjal Summit 62%*).
- Your pick is remembered; until you choose one, it shows where you are (the raid, Dungeons in a
  dungeon, PvP in a battleground or arena) or the choice on the Check tab.
- World, Dungeons and PvP work like a raid: they have their **own list changes** (Prepare tab →
  list menu → *Open world*, *Dungeons* or *PvP*), their own time and deaths.
  Raid-only items (Natural flasks, Onyxia's fire potions) don't count for them. Default times: Open
  world 2 h, Dungeons 1 h, PvP 1 h; deaths start at 0 everywhere.
- The raid's header shows a status icon, a progress bar and a percentage:
  - Green tick, full bar: **RAID READY**, you have everything.
  - Yellow clock: **partly ready**, e.g. *62% ready, 3 of 8 items short*. The percentage is how
    much of everything you need you already own; each item counts only up to its need.
  - Red cross: **nothing yet**, none of the planned items are in your bags or bank.
- On the right of the header:
  - **Raid length** − / + (e.g. *3.0 h*) and **deaths** − / + (e.g. *2 deaths*).
  - A **reset arrow** appears when you've changed either; click it to go back to the defaults
    (Barrow Deeps 2 h, Hyjal Summit 3 h, Onyxia's Lair 1 h, and 0 deaths).
  - **Send to Auctionator** for this raid. It's greyed out only when Auctionator isn't loaded or
    nothing is planned.
- The **ⓘ** next to the raid's name opens the **raid guide**: what the raid throws at you, what to
  bring for your role (switch roles from the menu), raid-specific items like protection potions,
  and the Forever guides it's based on. **Add** puts an item on your list. Forever's raids are new,
  so these are early recommendations; the sources are listed so you can check them.
- Below the header, every planned item shows `have / need` (green = enough, yellow = some,
  red = none) and how many more you need.

When you enter one of these raids, ConsumePrep prints a one-line readiness check in chat (you can
turn this off in Settings).

---


### Gold cost (with Auctionator)

With Auctionator installed, ConsumePrep reads the **prices from Auctionator's scans** (nothing
extra is scanned):

- Each Readiness header adds *~120g to use, ~35g to buy*: what the whole batch you'll consume is
  worth, and what the items you're short of cost.
- Each row shows the cost of what you still need (e.g. *need 3 more 45s*) or what the planned
  amount is worth.
- The Send to Auctionator window shows the total for what you're sending.

Prices are only as fresh as your last Auctionator scan; items Auctionator has never seen are left
out of the total (the Send window says how many).

---

## At the Auction House

The Auction House gets a **ConsumePrep** tab next to Buy and Sell (turn it off in *Settings → Item
database*).

<p align="center"><img src="docs/screenshots/auction-house-tab.png" alt="ConsumePrep tab at the Auction House" width="760"></p>

- **For:** pick the raid, activity or General list. It starts on what Readiness shows.
- **Length** and **Expected deaths** − / + (with a reset arrow) for that raid or activity, the same
  values as on the Readiness tab. The General list uses *Settings → Planning*.
- Every item shows `have / need`, the price (with Auctionator) and a **Buy N** button. Buy opens
  the game's own buy page for that item with the amount filled in; you confirm the price there.
  **− / +** next to Buy changes the amount (shift-click: 5 at a time), so you can buy extra.
- **Only what I'm missing** (on) hides what you already have enough of. Soulbound items can't be
  bought; *Send to Auctionator* can shop for their materials.
- **Scan consumables** teaches ConsumePrep every consumable listed right now.
- **Send to Auctionator** and the missing items' total cost are at the bottom.

---

## The Check tab

Checks the buffs that are **on you right now**. Two views, switched with the buttons at the top.

<p align="center"><img src="docs/screenshots/check.png" alt="Check tab, Me view" width="760"></p>

**Me**: one line per buff you plan to use (flask, each elixir, food, weapon oil or stone, other
buffs).

- Green tick: **Active**, with time left.
- Yellow clock: **expires** in under 5 minutes.
- Red cross: **Missing**, with how many you have in your bags. Only ticked items are tracked or
  suggested. If an unticked alternative is active anyway (you drank Mongoose instead of Grizzly),
  the buff still counts as covered.
- A **Use** (or **Refresh**) button uses the item straight from your bags. Weapon oils and stones
  go on the hand that needs them. With a weapon in your off hand both hands are checked, the bare
  one first, then whichever runs out first.
- Pick the raid at the top right (**BD**, **Hyjal**, **Ony**). Inside one of the raids it's picked
  for you. Potions aren't buffs, so they stay on the Readiness tab.

**Raid**: everyone in your group or raid: whether they have a **flask**, how many **elixirs**,
whether they're **Well Fed**, and other buffs. Hover a player for each buff and its time left.
**Report to group** posts a short report to raid or party chat: one line per missing buff type,
e.g. *No flask (4): Ann, Bob, …*, plus *No elixir* and *No food buff*. Long name lists continue on
another line, so nothing is cut off by chat's 255-character limit. Nobody is whispered. Inside instances the game may not let addons post to chat; then the report is put in
your chat box and you just press **Enter**. Players who are offline or too far away can't be checked.

The game hides buffs during combat, so the Check tab and the tracker only update out of combat,
and Use buttons only work out of combat.

---

## Buff tracker and quick check

A small bar you can drag anywhere on screen, with the raid on the left and one icon per buff type:

```
Hyjal | [flask] 1/1   [elixir] 2/3   [food] 0/1   [oil] 1/1
```

<p align="center">
  <img src="docs/screenshots/tracker-tooltip.png" alt="Hovering a tracker icon" width="420">
  <img src="docs/screenshots/quick-check.png" alt="Quick check for one buff type" width="420">
</p>

<p align="center"><img src="docs/screenshots/tracker-menu.png" alt="Tracker right-click menu" width="300"></p>

- **Colours:** green = all up, yellow = some missing, red = none up, orange = up but expiring soon.
- **Hover** an icon to see what's active, what's missing and what's in your bags.
- **Click an icon** to open the **quick check** for that buff type, e.g. just your elixirs.
- **Click the raid name** to open the quick check with every buff, like the Check tab.
- Clicking another icon switches the quick check; clicking the same one again closes it.
- **Shift-click** goes straight to the Check tab. **Right-click** opens the options menu.

**Quick check** is a compact panel next to the tracker:

- One line per buff with its time left or how many you have in your bags, and a **Use** button
  (**Refresh** when it's about to run out).
- It opens **below** the tracker, or **above** when the tracker is near the bottom of the screen,
  and lines up with the tracker's right edge near the right side of the screen.
- It updates as your buffs change. **Re-check** refreshes it by hand, **Full check** opens the
  Check tab.
- The tracker's tooltip never covers it.

**Right-click menu:** choose the raid to track for (inside one of the raids, that raid is used
automatically), which buff types to show (Flask, Elixirs, Food, Weapon, Buffs, Other), open the
Prepare tab, lock the position, or hide the tracker.

**What it tracks:** your ticked buff items on the Prepare tab for your current spec and the raid.
Tick or untick items there to change it. Potions aren't buffs, so they aren't tracked.

Turn the tracker on or off, lock it, or reset its position in **Settings** (or `/cprep tracker`).

---

## Minimap button

The ConsumePrep logo on your minimap. **Left-click** opens the window, **right-click** opens the
Check tab, and you can drag it around the minimap edge. Hovering shows how ready you are for each
raid. Turn it off in Settings or with `/cprep minimap`.

---

## Import / Export

Open it with the **cogwheel** at the top right, then **Import / Export** in the sidebar.

Paste one item per line and click **Import into spec**.

```
[Raid Flasks]
2x Flask of the Titans
Flask of Natural Aggression, 2

# Elixirs
Elixir of the Mongoose x6
item:13457 5
|cff1eff00|Hitem:13444::::::::60:::::|h[Major Mana Potion]|h|r x10
Gift of Arthas
```

- **Quantities:** `12x Name`, `12 x Name`, `Name x12`, `Name, 12`, `Name: 12`, `Name - 12`, `Name (12)`.
  An item with a quantity is set to a fixed amount per raid. Without one, the built-in planning is used.
- **Items:** a name, an item link (shift-click items into the box), `item:12345`, or a bare ID.
- **Categories:** a line in `[brackets]`, starting with `#`, or `Category: Name`. New categories are created.
- Names are matched against the built-in list, items you've carried, and the Forever item catalog
  (if the SharedForeverUI2 addon is installed). Anything still unknown is added with a `?` marker.
- **Replace current list** clears the spec's list first; otherwise imported items are merged in.

**Export plan** writes your ticked items with their amounts. **Export shopping list** writes only
what you'd send to Auctionator (no soulbound items; materials where you ticked *As mats*). Both use
the same format, so you can paste them back in.

### Sharing a setup (CSV)

**Export setup (CSV)** writes the spec's **whole setup**: categories, order, ticks, amounts and the
changes for each raid or activity. Send it to a guildmate; they paste it into the same box and
click **Import into spec**. The format is detected automatically. Tick *Replace current list* to
get an exact copy, or leave it unticked to merge.

```
ConsumePrep setup,Warrior - Fury
list,category,item_id,item,use,mode,dur,fixed,perBoss,trash,rate,mult,charges,persist
General,Flasks,13510,Flask of the Titans,1,,,,,,,,,
General,Elixirs,9206,Elixir of Giants,0,,,,,,,,,
General,My stuff,12451,Juju Power,1,fixed,,5,,,,,,
Onyxia's Lair,Flasks,13510,Flask of the Titans,0,,,,,,,,,
```

- One row per item. `General` rows are your main list, in order. Rows named after a raid or activity
  only hold what's different there; empty cells mean "same as General".
- `use` is 1 (ticked) or 0. Empty cells elsewhere use the item's default.
- It opens in any spreadsheet app, so you can edit a setup there and paste it back.

---

## Settings

Click the **cogwheel** at the top right. Settings has a sidebar with seven sections; it opens on
the one you used last.

<p align="center"><img src="docs/screenshots/settings.png" alt="Settings" width="760"></p>

| Section | What's in it |
|---|---|
| **General** | **What I play** presets (Leveling, PvP, Raiding, Custom; same as the first-time setup). **I prepare for** Open world / Dungeons / Raids / PvP: untick what you never do and it disappears from the list menu, Readiness, Check and the tracker (your lists are kept; at least one stays on). **Profile** and **Reset...** |
| **Planning** | **Safety buffer** (extra % on every amount, default 0 %). **Subtract what I already own** (on), **Count my bank** (on, uses your last bank visit), **Count items on my alts** (off, needs Syndicator / Baganator). **Hide items that need a profession I don't have** (on) and **Hide items above my level** (on). **Read buff duration and charges from tooltips** (on) with **Re-read tooltips**. **Auctionator list name** (`%s` = class and spec). |
| **Look & feel** | **Size** of the windows, 70 % to 200 %, text and layout together. **Font** and **Style** (plain, outline, thick outline), with a live **preview**. **Show buff tracker**, **Lock** it, **Reset position**, and **Show minimap button**. |
| **Notifications** | Readiness in chat when you enter a raid; a note when you level into new consumables; *What's new* after an update; the tutorial on next open. |
| **Item database** | How many consumables ConsumePrep knows (shipped and learned), **Open the item browser**, **Show the ConsumePrep tab at the Auction House**, and **Scan the Auction House** (warns you if the Auction House isn't open). |
| **Import / Export** | See [Import / Export](#import--export). |
| **Help & feedback** | **Start tutorial**, **Setup...**, **What's new**, **Report a bug**, **Suggest a feature**, a link to this guide, and every chat command. |
| **About** | Version, GitHub and CurseForge links, and which helper addons (Auctionator, Syndicator, the Forever item catalog) were found, plus your professions. |

### Profiles

A **profile** is a complete setup: your lists for every spec, raid changes, categories, custom
items and planning settings (raid times, deaths, buffer, list name...). Use them for
e.g. *Progression* and *Farm*, or to try a setup without losing yours. Each character remembers
its own profile. Bag, bank and alt counts are shared by all profiles, and so is whether the
tracker and minimap button are shown.

The **Profile** button lets you switch profile, make a **New profile** with the default lists,
**Copy** the current one, or **Rename** / **Delete** profiles. *Default* can't be renamed or
deleted, and you can't delete the profile you're using.

### Reset

**Reset…** opens a menu. Every choice asks for confirmation first, and all of them except the last
only affect the current profile.

| Choice | What it resets |
|---|---|
| Raid changes, then a raid | That raid follows the General list again, for your current spec or for all specs |
| Category, then a category | That category on your current spec's list goes back to the defaults: items, ticks, amounts and raid changes |
| *Spec* list | The whole list for your current spec, including its raid changes |
| Categories | Category names and order; custom categories are removed and their items move to Other |
| Profile | The whole current profile back to defaults |
| Everything (all profiles) | The whole addon: every profile is deleted. Bag, bank and alt counts are kept |

**Re-read tooltips** re-reads buff durations and charges from item tooltips (reloads the UI).

The bottom of the page shows which optional addons were found and your professions.

---

## Slash commands

| Command | Action |
|---|---|
| `/cprep` | Open / close the window (`/consumeprep` also works) |
| `/cprep send` | Open the Send to Auctionator window |
| `/cprep ready` | Print raid readiness in chat |
| `/cprep check` | Open the Check tab |
| `/cprep tracker` | Show / hide the buff tracker |
| `/cprep setup` | Reopen the "what do you play?" setup |
| `/cprep tutorial` | Start the guided tutorial |
| `/cprep news` | Show what's new: what you haven't seen yet, or the whole history (*Versions* menu) |
| `/cprep bug` | Report a bug (link to a GitHub form) |
| `/cprep idea` | Suggest a feature |
| `/cprep minimap` | Show / hide the minimap button |
| `/cprep reset` | Reset the current spec's list to defaults |
| `/cprep debug` | Print what the buff check sees (for bug reports) |
| `/cprep tooltip <item>` | Print an item's tooltip and the durations ConsumePrep reads from it (ID or shift-click link) |
| `/cprep builddb` | Rebuild the item database from the game (for the addon author; `status`, `stop`, `fresh`) |
| `/cprep help` | List the commands |

---

## Bugs and ideas

Found a problem or have an idea? In game, click the **bug icon** next to the cogwheel (top right),
use **Settings → Help & feedback**, or type `/cprep bug` or `/cprep idea`. ConsumePrep shows a link to copy (WoW can't open a browser);
it opens a short GitHub form with your version, spec and related addons already filled in. No
character or realm names are included.

Or go straight to [GitHub issues](https://github.com/ragewowforever-glitch/ConsumePrep/issues/new/choose).
A free GitHub account is needed.

---

## FAQ and troubleshooting

**My bank items aren't counted.** Open your bank once on that character. ConsumePrep remembers
what's there, and the Readiness tab shows when it last saw your bank.

**I can't edit or remove items.** Click **Edit** at the bottom of the Prepare tab first.

**Send to Auctionator is greyed out.** Auctionator isn't loaded, or nothing is planned for that
raid. Without Auctionator you can still use *Export shopping list* and paste the text anywhere.

**An item has a `?` and no tooltip.** Its item ID isn't known. Open the editor and drag the item
onto the slot, or just carry one in your bags; ConsumePrep learns IDs from your bags.

**The duration is wrong.** Use the item once: ConsumePrep measures the buff and corrects the
duration by itself. Or edit the item and type the right duration. `/cprep tooltip <item>` shows
what the tooltip says, which helps with a bug report.

**The tracker says a buff is missing but it's on me.** Type `/cprep debug` and include the output
in a bug report. Drinking the flask once out of combat also teaches ConsumePrep its buff.

**Use buttons don't appear.** They're hidden in combat; they come back when combat ends.

**The wrong spec is detected.** Pick yours manually from the spec menu. Choosing *Auto-detect*
turns detection back on.

**The window doesn't open after installing.** Restart the game client fully, then check that the
addon is enabled in the AddOns list on the character screen.

**Resistance potions for Hyjal and Barrow Deeps.** The default lists include Greater Nature
Protection Potions as a provisional pick, since the boss damage types are still being worked out.
Adjust them as your guild learns the fights.

**Where is my data saved?** `WTF/Account/<account>/SavedVariables/ConsumePrep.lua` (profiles,
lists and settings) and the character's `ConsumePrep.lua` (selected spec and profile).

---

## Development

The repository root is the addon folder, so you can clone it straight into `Interface/AddOns`:

```
cd "World of Warcraft/_forever_/Interface/AddOns"
git clone https://github.com/<you>/ConsumePrep.git
```

| File | Contents |
|---|---|
| `Data.lua` | Classes/specs, raids, categories, built-in items (Forever item IDs), default lists per role and spec |
| `Guides.lua` | Raid guides: per-raid notes, per-role picks and their sources |
| `ItemDB.lua` | The shipped item database (generated, don't edit by hand) |
| `Database.lua` | Item search, learning from bags and the Auction House, alternatives |
| `DBBuilder.lua` | `/cprep builddb`: scans the game's items into saved variables |
| `Core.lua` | Saved data and profiles, spec detection, bag/bank/alt counts, amount calculation, buff check, Auctionator, import/export, events, slash commands |
| `UI.lua` | Main window, tabs, item editor, send window, dialogs |
| `Widgets.lua` | Buff tracker, quick check panel, minimap button |
| `tests/run.lua` | Offline test harness with WoW API stubs |

**Run the tests** (needs [LuaJIT](https://luajit.org/), e.g. `brew install luajit`):

```
luajit tests/run.lua .
```

The tests also run on GitHub for every push.

**Release to CurseForge:** releases are built by the
[BigWigs packager](https://github.com/BigWigsMods/packager) when you push a version tag:

```
git tag -a v0.3.0 -m "v0.3.0"
git push origin v0.3.0
```

The *Release* workflow runs the tests, builds `ConsumePrep-v0.3.0-forever.zip` (without tests and
dev files), uploads it to CurseForge for WoW Forever, and creates a GitHub release. A tag with
`-beta` or `-alpha` in it becomes a beta / alpha file on CurseForge. Add an entry to
`CHANGELOG.md` before tagging; it becomes the CurseForge changelog.

One-time setup:

1. Create the CurseForge project and copy its **Project ID**.
2. Add `## X-Curse-Project-ID: <id>` to `ConsumePrep.toc`.
3. Create a CurseForge API token and add it as the repository secret **`CF_API_KEY`**
   (*Settings → Secrets and variables → Actions*).

**Update the item database** after a Forever patch: log in, type `/cprep builddb` and wait for
*done* (a few minutes), then log out so the game saves it, and run

```
luajit tools/build_itemdb.lua "World of Warcraft/_forever_/WTF/Account/<ACCOUNT>/SavedVariables/ConsumePrep.lua" ItemDB.lua
```

Notes for contributors: Forever runs the retail engine. Use namespaced APIs (`C_Item`,
`C_Container`, `C_Traits`...); classic globals like `GetItemInfo` don't exist there.

## License

[MIT](LICENSE)
