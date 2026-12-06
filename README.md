# Alt Tracker: Aurelia

Gold, played time and every item on all your characters, in one small window, with item counts
in every tooltip. Part of the Aurelia addon family: plain, fast, no libraries.

## What it does

- **Characters**: gold (with the total), level, played time, last login, mail about to expire.
- **Items**: bags, bank, warband bank (Retail), mailbox and equipped items of every character.
- **Tooltips**: "Bags 3, Bank 40" for each character that has the item, plus the total.
- **Find items**: type a name or item ID and see who has it.

Log in once on each character, and open the bank and the mailbox once, so it can see them.

## Commands

- `/alts` open the window (also the minimap button and the Retail addon compartment)
- `/alts find <item>` search all characters
- `/alts tooltip` tooltip counts on/off
- `/alts minimap` minimap button on/off

## Notes

- Nothing is sent anywhere: all data stays in your SavedVariables.
- Played time is asked for at login without the two chat lines `/played` prints (can be turned off).
- Works on Retail, Classic Era, Classic progression servers and WoW Forever.

MIT licensed. Source: https://github.com/pvwvuow/aurelia-alts
