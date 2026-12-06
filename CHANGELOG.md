# Changelog

## 1.0.2

- The window updates as soon as the mailbox, /played or a level up arrives.
- Items whose name was not loaded yet get it a moment later, so the search finds them.
- A bank that is still loading is read again instead of keeping old numbers.
- The Aurelia minimap button has its own gold ring and no longer raises an error while you drag it.
- Tooltip counts keep working on clients that hide tooltip data from addons.

## 1.0.1

- One round Aurelia button on the minimap (the A with the sun) for all your Aurelia addons. Hover it to see
  every addon at a glance, click to open one, drag to move it. Showing, hiding and moving it is shared.
- `/aurelia test` checks every installed Aurelia addon in your own game and gives a report to copy.
- `/aurelia minimap` shows or hides the button. The addon list shows the Aurelia icon.

## 1.0.0

- First release: gold, played time, bags, bank, warband bank, mail and equipped items for every character.
- Item tooltips show how many each character has (bags, bank, mail, equipped) and the total.
- Search any item across all characters. Mail that is about to expire is flagged.
- Works on Retail, Classic (Era, Progression) and WoW Forever. No libraries.
