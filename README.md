# Twids Gear

Link an Equipment Manager set to each talent spec in **World of Warcraft Forever**. Switch specs and your gear follows. Equip an upgrade by hand and you can decide which set gets it, down to the exact ring or trinket slot.

[Download the latest release](https://github.com/twids/TwidsGear/releases/latest) · [Install with WowUp](#install) · [Illustrated guide](docs/guide.md) · [Report a problem](https://github.com/twids/TwidsGear/issues)

![Twids Gear compares an off-hand sword with a shield. Fury keeps the sword and only Tank saves the new shield.](.previews/01-tank-shield.png)

*Trying a shield while playing Fury? Leave Fury on **Keep saved**, select **New item** for Tank, then click **Save Tank only**. You keep wearing the shield. Fury keeps its sword.*

The images in this project are simulated UI previews with sample gear and icons. In game, hover over the items to compare their full WoW tooltips.

## Install

**Game version** — WoW Forever 1.60.1, interface `16001`. Twids Gear uses the game's built-in Equipment Manager.

**WowUp** — Select **World of Warcraft: Forever**, open **Get Addons → Install from URL** and paste the repository URL below. [WowUp's installation guide](https://wowup.io/guide/get-addons/overview) explains how GitHub releases work.

```text
https://github.com/twids/TwidsGear
```

**Manual install** — Download the file ending in `-forever.zip` from the [latest release](https://github.com/twids/TwidsGear/releases/latest). Extract it into `_forever_/Interface/AddOns/`. Check that the file is at `AddOns/TwidsGear/TwidsGear.toc`, then launch WoW.

## Link your sets

1. Save your two sets in Equipment Manager. Give them names you'll recognize.
2. Type `/tg` and pick a set for **Primary** and **Secondary**. **ACTIVE** shows the spec you are using.
3. Choose whether to equip gear automatically and whether to review manual changes. Click **Save links**.

![Primary is linked to Fury and Secondary to Tank. Automatic spec swaps and manual gear reviews are both enabled.](.previews/02-spec-links.png)

**Save links** records your choices for this character. **Equip** puts on a set immediately without switching talents. Spec changes made in combat wait until combat ends.

## When you equip an item

| What you want | What to select |
| --- | --- |
| Wear it temporarily | **Skip** or **Esc** leaves both sets untouched. |
| Save it to one set | Select **New item** for that set and confirm the named save button. |
| Share one upgrade | Select **New for both**, check the slot in each set, then save. |
| Keep the old item for the other spec | Choose **Previous item** for that spec. The other set gets the new item as a suggestion. |
| Leave a slot alone when swapping specs | Uncheck **Include** for that set. |
| Stop seeing prompts for this item | Check **Never ask about** and choose **Skip & remember**. |

For a single upgrade, both sets start with their current choices. Compare **Saved now** with **After saving** before you confirm. Fishing poles and the exact item already saved in your active spec's slot skip the prompt by default.

## Commands

| Command | Use it to |
| --- | --- |
| `/tg` | Link sets, equip one or change your preferences. |
| `/tg include` | Choose which of the 19 slots each set controls. |
| `/tg ignored` | Manage item exceptions and the fishing pole setting. |
| `/tg restore` | Retry an interrupted gear restoration. |

Some saves use one or two spare Equipment Manager set slots for a brief gear swap. Wait for it to finish before moving items. [See how saving and recovery work](docs/guide.md#saving-and-recovery).

[See ring, trinket and weapon examples](docs/guide.md) · [Run the tests and build a ZIP](docs/development.md)
