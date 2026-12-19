# Fishing Reminder

Shows a reminder when you have a fishing pole equipped and haven't fished for a while, for World of Warcraft Forever.

## Features

- **Reminder:** appears after a set time without fishing (default 60 seconds), and goes away when you cast or unequip the pole. Hidden in combat and while dead.
- **Cast button:** a large button that casts Fishing while a pole is equipped. Hidden in combat, and can be turned off.
- **Custom text and sound:** change the message (up to 40 characters) and the warning sound.
- **Edit Mode:** drag the reminder and cast button where you want them, and open its settings from there.
- **Test mode:** keeps the reminder on screen so you can place it without a pole (`/fishingreminder test`).

Settings: Game Menu > Options > AddOns > Fishing Reminder, or `/fishingreminder`. Nothing runs while no pole is equipped.

## Installation

### WoWUp
1. Open WoWUp and select the World of Warcraft Forever client.
2. Go to **Get Addons** and click **Install from URL**.
3. Paste `https://github.com/MechanicalFerret/wowf-fishing-reminder` and click **Install**.

WoWUp will then update the addon for you when a new release is published.

### Manual
1. Download the latest zip from the [Releases](https://github.com/MechanicalFerret/wowf-fishing-reminder/releases) page.
2. Extract it so the folder is named `FishingReminder` and sits inside `World of Warcraft/_forever_/Interface/AddOns`.
3. Restart the game, or run `/reload` if it is already open.
