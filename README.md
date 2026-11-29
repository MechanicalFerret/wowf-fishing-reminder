# Fishing Reminder

Shows a "Time to fish!" reminder when you have a fishing pole equipped and haven't fished for a while.

- The timer starts when you equip a pole and restarts every time you cast or finish fishing.
- The reminder disappears when you cast again or unequip the pole, and it stays hidden in combat and while dead.
- Nothing runs while no fishing pole is equipped.
- Open the game's Edit Mode to drag the reminder where you want it. Clicking it there opens its settings, as with Consumable Bar.
- **Test reminder** keeps the reminder on screen until you stop the test, so you can see and place it without a pole (`/fishingreminder test` toggles it too).

## Options

`/fishingreminder` opens the options (also under Game Menu > Options > AddOns):

- **Remind after**: seconds without fishing before the reminder appears (default 60).
- **Message**: the reminder text (up to 40 characters, default "Time to fish!").
- **Play a sound**: warning sound when the reminder appears.
- **Scale**, **Message**, **Test reminder** and **Reset position**: also in the Edit Mode dialog.

## Installation

Install with WoWUp from the GitHub releases of `wowf-fishing-reminder`, or copy the `FishingReminder` folder into `Interface/AddOns`.
