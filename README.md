<img src="docs/logo.png" alt="ConsumePrep logo" width="128" align="right">

# ConsumePrep

**Consumable planner for World of Warcraft: Forever**: raids first, plus dungeons, PvP, the
open world and leveling.
Pick your spec and what you're doing, and ConsumePrep works out how many flasks, elixirs, potions
and food you need. It counts what you already own, sends the rest to Auctionator as a shopping list, and checks
your buffs before the pull.

- Ready-made lists for every class and spec, detected from your talents, following what WoWSims
  (the WoW Forever simulator) uses for each spec
- A General list plus changes per raid: **Barrow Deeps**, **Hyjal Summit**, **Onyxia's Lair**
- Lists for dungeons, open world and PvP too, and leveling rows with the best item for your level
- Amounts from raid length and expected deaths, using the game's real buff durations
- Bag, bank, mailbox and alt counts (no bag addon needed)
- One-click Auctionator shopping list, and a ConsumePrep tab at the Auction House
- Buff check for you and your raid, with **Use** buttons, and a small on-screen tracker
- **Coverage**: your buffs on the pull, what stacks with your group's buffs, and your stats
  without buffs and with your plan (also next to the character sheet). Pick a slot to see every
  consumable for it and how many you have
- Class buffs your group can give you, and sharing your setup as a chat link
- Warnings for elixirs that don't stack and potions that share a cooldown
- Works in any client language

Game version: WoW Forever 1.60.x (Interface 16001).

<p align="center"><img src="docs/screenshots/prepare.png" alt="The Prepare tab" width="760"></p>

## Installation

**CurseForge app:** search for *ConsumePrep* under WoW Forever.
**Manual:** extract the zip from [Releases](../../releases) into
`World of Warcraft/_forever_/Interface/AddOns/` and restart the game.

Optional: [Auctionator](https://www.curseforge.com/wow/addons/auctionator) (shopping lists, prices)
and [Syndicator](https://www.curseforge.com/wow/addons/syndicator) (its alt data is used when it's installed).
Without them ConsumePrep counts your bags, bank, mailbox and other characters itself, and you can
copy the shopping list as text.

## Quick start

1. Type **`/cprep`** or click the minimap button. Pick what you play (**Raiding**, Leveling, PvP or
   Custom); a short tutorial follows.
2. Check the spec at the top left.
3. **Prepare**: untick what you don't want, tick the alternatives you prefer.
4. Open your **bank** once so it's counted.
5. **Readiness**: pick the raid, set its length and expected deaths with − / +.
6. At the Auction House: **Send to Auctionator**, or buy from the **ConsumePrep tab**.
7. Before the pull: click the **tracker** (or the **Check** tab) and use what's missing.

## One raid for everything

The raid you pick (on any tab, or on the tracker) is the raid everywhere: Prepare's raid view,
Readiness, Check, the tracker and Send. Inside a raid, dungeon or battleground it's picked for you;
choose another while inside and that wins until you leave. **Send to Auctionator** names the raid
it sends for.

## Prepare

- **General** is your default list. Pick a raid or activity in the list menu to change items or
  amounts for it only (a blue `*` marks changes; the reset icon next to "N changes from General"
  undoes them).
- **All consumables I can use** shows every built-in item for your level and class.
- The **pencil** turns on edit mode (click the tick to finish): **+ Item** opens the item browser
  (search, filters, soulbound marks), **+ Category** makes your own, and you can rename / move /
  delete, drag items between categories, and open the editor (click an item). Dropping an item
  from your bags on the list adds it any time.
- **Hide unticked items** shows only what you'll use. Search and the category filter sit on top.
- Items with weaker versions (Mighty → Great Rage Potion) fold them underneath; pick one instead
  when it's cheaper or what you have.
- **Leveling rows** show the right rank for your level (Healing Potion → Greater at 21), and you're
  told when you level into something new.
- **Class reagents** (Ankh, Arcane Powder, Symbol of Kings, candles...) are on each class's list.
- **Camp** (campfires and camp objects) is on; switch it off in Settings > General if you don't camp.
- **Coverage** (its own tab) shows the end result for the raid you picked:
  - *Your buffs on the pull*: one icon per buff slot (green your consumable, blue your group, red
    two that don't stack, grey empty), a progress bar and a verdict (*Fully covered*, *2 empty*).
    Click a slot to toggle it, right-click to choose its items.
  - *Your stats*: a panel next to the window, like the character sheet: Strength, Agility, attack
    power, health, mana, crit, spell damage... without buffs and with your plan (an estimate from
    your character's current numbers). Untick *Show stats* to hide it. The same panel opens next
    to the game's character sheet (C); the ConsumePrep tab below the sheet's bottom-right corner
    shows or hides it.
  - Group buffs: tick the ones you'll have, or *Follow my group* to read the classes in your group
    (one blessing per paladin, so three paladins give Kings, Might and Wisdom). Consumables a group
    buff replaces (Intellect, Spirit, Stamina scrolls and elixirs) are marked not needed and aren't
    bought.

<p align="center"><img src="docs/screenshots/coverage.png" alt="The Coverage tab with the stats panel" width="760"></p>
<p align="center"><img src="docs/screenshots/character-stats.png" alt="ConsumePrep stats next to the character sheet" width="520"></p>

- **WoWSims picks** (list menu): defaults follow the WoW Forever simulator; some specs have more
  than one build (Survival melee, pre-BiS tank). Paste a WoWSims export into Import to use yours.

## How amounts are calculated

| Method | Used for | Amount |
|---|---|---|
| Keep the buff up | flasks, elixirs, food, weapon buffs | `ceil(raid minutes / duration)` + 1 per death (unless it survives death), × hands, ÷ charges |
| Per attempt | combat, mana and healing potions | `per attempt × (bosses + deaths) + trash per hour × hours` |
| Per hour | ammo, some reagents | `hours × per hour` |
| Fixed | protection potions, utility | the same every raid |

- Bosses: Barrow Deeps 8, Hyjal Summit 13, Onyxia 1 (Dungeons 5, PvP 10 fights).
- Flasks and weapon enchants survive death. When the spec dual wields (Fury, rogues, or your own
  character holding two weapons), stones and oils share the two hands and poisons share them
  separately (they stack with a stone). One ticked item counts x2, two count x1 each; oils only go
  on the main hand. A multiplier you set wins.
- Stacking warnings follow Wowhead's WoW Forever guide (one crit elixir, one per stat, one
  Blasted Lands buff, shared potion and rune cooldowns).
- Durations come from the game: measured from your buff the first time you use an item, else
  read from its tooltip, else the built-in value. Your own value always wins.

Example: Hyjal for 3 hours with 3 deaths. Elixir of the Mongoose (1 h) = 3 + 3 = **6**;
Flask of the Titans (2 h, survives death) = **2**.

## Readiness

One row per item for the picked raid: what you need, have (bags, bank, alts) and must buy, with
a ready / partly ready / not ready header and the gold cost when Auctionator has prices. Raid
length and deaths are set here (the small arrow resets them). The **ⓘ** button opens the raid
guide: what to bring by role, with sources.

## Sending and buying

**Send to Auctionator** opens a window with every item ticked or not, amounts you can change
(buy extra), the bag slots it needs, and **As materials** for items with a known recipe (soulbound quest rewards are
sent as their hand-in items). **Buy the cheapest version** sends whichever version of an item is
cheapest right now (Great instead of Mighty Rage Potion). It creates the Auctionator shopping list
*ConsumePrep* (name in Settings).

**At the Auction House**, the **ConsumePrep** tab lists what you're short of with prices, raid
length and deaths, and − / + per item. **Buy** opens the game's buy page with the amount filled
in. **Scan** asks the Auction House for every listed consumable to grow the item database.

<p align="center"><img src="docs/screenshots/auction-house-tab.png" alt="The ConsumePrep tab at the Auction House" width="760"></p>

## Check and the tracker

**Check → Me**: each buff you planned, active / expiring / missing, with a **Use** or **Refresh**
button that uses the item from your bags (out of combat). Weapon buffs go on the hand that needs
them; with two weapons each hand has its own row. If you're out of the ticked item, a weaker
version you carry is offered. **Check → Raid**: everyone's flask, elixirs and food, and a report
you can post in group chat (`/cprep report`). In a group, **Check → Me** also lists the class
buffs your group can give you (Fortitude, Arcane Intellect, blessings, a warlock's healthstone)
and who to ask.

## Raid night

- **Ready check**: a chat line tells you what you're missing (click the tracker for Use buttons).
  Start one from **Check → Raid → Ready check** (leader or assist, or `/cprep readycheck`) and a
  second later who has no flask, elixir or food is posted to the group. Untick *Post the buff
  report after my ready check* to see it just yourself (or switch it off in Settings →
  Notifications).
- **Expiry warnings**: a message and sound 3 minutes before a buff runs out (in instances and
  groups, out of combat).
- **Usage log**: what left your bags inside a raid or dungeon, per night (not while trading or at
  a vendor). Settings → Usage log or `/cprep usage`; item tooltips show your average.

The **tracker** is a small bar (Flask 1/1, Elixirs 2/3, Food...). Hover for what's missing, click
for a quick check with Use buttons, right-click for options, drag to move. Settings → Look & feel:
show it always, in instances and groups, or only when something is missing; hide it in combat;
lock it.

<p align="center"><img src="docs/screenshots/check.png" alt="The Check tab" width="760"></p>

## Import / Export

Settings → Import / Export. **Export setup** writes your whole list for the spec (categories,
ticks, amounts, raid changes, your own items) as text others can paste. **Import** takes a shared
setup or a plain list, one item per line (`12x Major Mana Potion`, `Flask of the Titans, 2`,
`item:13457 5`, shift-clicked links, `[Category]`), or a WoWSims export (JSON or .siml).
**Copy shopping list** gives plain text for anything else. **Share in chat** (or `/cprep share`)
posts a link that other ConsumePrep users click to import your setup.

## Settings

General (what you prepare for, Camp, profile and resets), Planning (buffer, subtract owned, bank,
mail and other characters, level and profession filters), Look & feel (window size 70–200 %, tracker, minimap
button), Notifications (ready check, expiry warnings, update notice), Usage log, Item database, Import / Export, Help & feedback, About. **Profiles** hold your lists and planning settings; each character
starts with its own profile, named after it and copied from Default, and remembers the one you pick. **Reset** can reset one raid, one category, one spec or everything.

## Slash commands

| Command | Action |
|---|---|
| `/cprep` | Open / close the window |
| `/cprep send` · `ready` · `check` | Send window · readiness in chat · Check tab |
| `/cprep tracker` · `minimap` | Show / hide the tracker · minimap button |
| `/cprep setup` · `tutorial` · `news` | What you play · tutorial · what's new |
| `/cprep where` | The raid instance you're in and its ID |
| `/cprep report` · `usage` | Post who's missing buffs · what you used on your last nights |
| `/cprep bug` · `idea` | Report a bug · suggest a feature |
| `/cprep reset` | Reset the current spec's list |
| `/cprep debug` · `tooltip <item>` | What the buff check sees · an item's tooltip as read |
| `/cprep help` | All commands |

## Bugs and ideas

Click the **bug icon** next to the cogwheel, or type `/cprep bug` / `/cprep idea`. You get a link
to a short GitHub form with your version and spec filled in (no character or realm names).
Or open [GitHub issues](https://github.com/ragewowforever-glitch/ConsumePrep/issues/new/choose).

## FAQ

- **Bank items aren't counted**: open your bank once on that character.
- **A buff shows as missing while it's up**: use the item once; ConsumePrep learns its buff. If it
  persists, `/cprep debug` and report it.
- **Wrong raid picked inside an instance** (non-English clients): pick the raid once while inside;
  it's remembered. `/cprep where` shows the instance ID.
- **Nothing to buy for soulbound items**: they're planned and checked but never sent; send their
  materials instead.

## Development

The repository root is the addon folder. Run `luacheck .` and `luajit tests/run.lua .` (both run on
GitHub for every push; settings in `.luacheckrc`). The test fake of the game only accepts real WoW
widget methods.

| File | Contents |
|---|---|
| `Data.lua`, `Guides.lua`, `Recipes.lua` | Specs, raids, categories, items and defaults · raid guides · recipes |
| `ItemDB.lua`, `Junk.lua` | Shipped item database (generated) · what isn't a consumable |
| `Core.lua` | Saved data, profiles, amounts, bag/bank/alt counts, buff check, Auctionator, import/export, events |
| `Database.lua`, `DBBuilder.lua` | Item search and learning, AH scan · `/cprep builddb` |
| `UI.lua` | Shared widgets, main window, setup, What's new, tutorial |
| `UIPrepare.lua`, `UIReadiness.lua`, `UICheck.lua` | The three tabs |
| `UISettings.lua`, `UIDialogs.lua`, `UIGuide.lua`, `UIAuctionHouse.lua` | Settings and Import/Export · send, editor, browser · raid guide · AH tab |
| `Widgets.lua`, `Raid.lua`, `Update.lua` | Tracker, quick check, minimap button · ready check, expiry warnings, usage log · update notice |

**Release:** add a `CHANGELOG.md` entry (and a `WhatsNew.lua` entry for features), then push a tag
`vX.Y.Z`. The BigWigs packager uploads to CurseForge and creates a GitHub release.

**Item database:** WoW Forever items only (no later-expansion items, nothing above level 60), and
only real consumables. `ns.NotAConsumable` in `Junk.lua` leaves out items without a use effect,
plain food and drink with no buff, permanent upgrades (enchants, armor kits, scopes), and the
quest items, containers, keys, fishing gear, pets, toys and placeholders listed there. The same
filter runs in the scan, on items learned in game, and in the build tool. Items on a built-in
list are never dropped.
Sources, merged: `/cprep builddb` (scans the client's items; `status`, `stop`, `clear`) and every
consumable learned in game from bags, bank and Auction House scans. After either, log out and run

```
luajit tools/build_itemdb.lua ".../WTF/Account/<ACCOUNT>/SavedVariables/ConsumePrep.lua" ItemDB.lua
```

Existing entries are kept, so each run only adds. Then `/cprep builddb clear` drops the scan from
the saved file.

## License

[MIT](LICENSE)
