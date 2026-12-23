# XIVParty

## 0.2.6

- **Buffs shown first, buffs never shown**: two lists on the Status effects page. Buffs in "Buffs shown first" go before everything else on each member, so your heals over time aren't pushed off the end when there's a lot going on. Buffs in "Buffs never shown" are left out on everyone. Add one by picking it from the buffs on you now, or type its Spell ID ("Show Spell IDs on buff and spell tooltips" puts the ID on its tooltip). Every rank counts, whoever cast it: picking your Rejuvenation covers another druid's too. Picked buffs show even with "Debuffs only". The game doesn't let addons pick out debuffs on your group, so the lists are for buffs. Asked for on CurseForge.

## 0.2.5

- **Type where things go**: the Layout page has a Position row for the party list (the middle of its top row) and the Alliance lists page one for the boxes, x and y from the middle of the screen (right and up are +). Type a number and press Enter, or use - and + (shift-click for 10); the numbers follow along while you drag. A change made in a fight moves the list once it ends. Every number in the settings can be typed now as well as stepped with - and +: click it, type, press Enter (Escape puts it back).

- **Fixed**: status effects froze on members out of range, in another phase or zone; they're read again as they come back. A newcomer's job icon shows as soon as their name does. Assist and main tank marks follow roster changes. The enmity "A" shows where the game hides the threat numbers.
- **Lighter**: a status effects setting changes each row's icons in place, where each change used to build a new set and leave the old one in memory. MP is updated as Blizzard's raid frames update it, not on every tick of everyone's regen. Health changes don't re-read heals and shields. The raid's full party listens only in a raid, a raid fight no longer ends with everything laid out again, and the alliance boxes show and hide reliably when a raid forms in a fight.

- **What's new box**: the first login after an update shows what changed since the version you last played, in a box you close with Escape (one box for every Frog Wizard addon that updated); with the gamepad interface on, one line in chat instead ("XIVParty updated to 0.2.5 - what's new: /xivparty"). The settings have a new What's new page with this version's notes and the two before, and XIVParty's page in Options > AddOns shows this version's. Nothing on a new install, and in a fight it waits until it's over. Asked for on CurseForge.

## 0.2.4

- **Show me in the list**: a new setting on the Layout page, under Unlock. Turn it off to see only the other members, for when you have a player frame of your own (XIV Player, say). The enmity numbers still count you. It covers a raid's party list too, where someone joining or moving into your groups mid-fight shows up once the fight ends. On to start with, as FFXIV always shows you.
- "Show me on my own too" is now "Even when I'm not in a group", under it, since it only ever covered being on your own.

## 0.2.3

- **Tidier code**: the summon and resurrect icons, the role sort and the raid preview read more plainly inside. Nothing changes in game.

## 0.2.2

- **Light party in a raid**: "Party list in a raid" on the Alliance lists page. "Light party" shows only your own group of five in the party list, and every raid group with someone in it, Group 1 to Group 8 and yours too, in its numbered box. Battlegrounds keep the full party and the boxes as before, and a five-player party is unchanged. "Full party" (your group and the next, up to ten) stays the default.

## 0.2.1

- **Sort me by my role too**: under "Sort by role", puts you in your role's place rather than always first (off to start with, as FFXIV keeps you first). While unlocked the list shows you first, so your row stays the one you drag.
- **Status effect text**: the time left and stack counts under the icons have a font of their own, the narrow Source Sans 3 to start with, so "15m" fits under its icon even with the names in a wide font like Michroma. Their size follows the icon's. "Timer and stack text size" and "Timer and stack font" on the Status effects page set them by hand (size 0 fits it to the icon).
- **Raid preview**: while unlocked, the alliance boxes fill with sample members, a name over an HP gauge each, so you can see how big a raid's boxes get as you place and size them.

## 0.2.0

- **Role badges**: a small tank, healer or damage badge on each member's job icon, from the role the group finder or the leader gave them. In a raid, someone marked Main Tank counts as a tank when no role was given. Turn it off with "Role badges" on the Layout page.
- **Sort by role**: the party list goes in FFXIV's order, you first, then tanks, healers and damage. In a raid the full party is sorted by role across both of its groups. Anyone without a role comes after them. On to start with; turn off "Sort by role" for the game's own party order. Someone joining or changing role mid-fight takes their place once the fight ends (the raid's full party re-sorts at once).
- **Summons and resurrections**: Blizzard's summon icon (waiting, accepted or declined) or resurrection icon shows over a member's job icon while a warlock's summon or a res is coming to them.
- In a raid, FFXIV's alliance lists show the groups beyond your full party's two in small boxes (top right to start with). Unlock in `/xivparty` to move them, or turn them off on the Alliance lists page.

## 0.1.0

First release: FFXIV's party list.

- **Light party**: you first, then your party, a row each as FFXIV draws them: the job (class) icon on the left, then their place in a small box and "Lv60 Name", the HP and MP gauges under it with each number under its gauge's end, and status effects to the right. Pale gauges in thin pale rims like the party list's (or framed in gold, or a thin glowing line), and a hit's loss drains away in red past the HP fill.
- **Full party** in a raid: one list of up to ten, your raid group then the next one, so a 10-player raid fits whole. In bigger raids the other groups show as **alliance lists**: a small box per group, each member a name over a thin HP gauge. The title over the list says "LIGHT PARTY" or "FULL PARTY".
- **Enmity order** by each icon: who your target hates most, "A" for the one it's attacking, then 1, 2, 3. Where the game hides the threat numbers only the "A" can show.
- **Casts** on the name line: the spell's icon, its name on the right and a thin line filling under it; red when interrupted.
- **Status effects**: debuffs first (in their dispel type's colour), then buffs (all of them, only yours, or none), with the time left under each. The game picks and draws them, so they keep working in combat and dungeons where addons can't read auras.
- On each row: incoming heals and shields on HP; "Dead", "Ghost" or "Offline" in place of the HP number, the gauge greyed; out of range faded; your target in a blue band; a red glow on the icon of anyone something is attacking; the leader's crown and raid marks by the name.
- **Clicks**: left-click targets (with shift, ctrl or alt too), right-click opens the member's menu; click-casting addons such as Clique pick the rows up, and pings land on the member.
- Shows you on your own too (FFXIV always shows you), or only in a group.
- Hides Blizzard's party frames (an option); Blizzard's raid frames can be hidden too (off to start with).
- `/xivparty` (or `/xivpt`) opens the settings: layout, text templates (name, HP and MP numbers), status effects, alliance lists. Unlock to drag the list and the alliance boxes, with a preview party to place it by.
