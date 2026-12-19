# Choosing what each spec wears

[Back to Twids Gear](../README.md) · [Slot settings](#which-slots-should-a-set-control) · [Ignored items](#temporary-gear-and-ignored-items) · [Recovery](#saving-and-recovery)

These examples use **Fury** and **Tank**. The buttons in game use your own set names. The illustrations are simulated previews with sample item names, IDs and icons.

## Save a shield for Tank while playing Fury

You equip a shield while your Fury spec is active. The item you just took off may differ from the one already saved in Tank. Hover over the two items at the top to compare what you wore. Hover over a set's saved item to compare it with the proposed replacement for that set.

1. Leave Fury on **Keep saved**.
2. Select **New item** under Tank.
3. Check that Fury says **Unchanged** and that Tank shows your shield.
4. Choose **Save Tank only**.

![Fury keeps Mirah’s Song. Tank replaces Draconian Deflector with Skullflame Shield.](../.previews/01-tank-shield.png)

You continue wearing the shield. The next time you equip Fury, you get its original off-hand weapon back.

## Choose a different ring slot in each set

Suppose you wear a new ring in the upper slot. Fury should replace its upper ring, but Tank should keep its upper ring and replace the lower one.

1. Choose **Ring 1** for Fury and **Ring 2** for Tank. The selected slot has a check mark.
2. Select **New for both**. Read the result below the two saved rings in each set.
3. Select **Save both sets**. The ring in the other slot of each set stays put.

![Quick Strike Ring replaces Blackstone Ring in Fury's upper slot and Painweaver Band in Tank's lower slot.](../.previews/03-ring-slots.png)

**Trinket 1** and **Trinket 2** follow the same upper and lower order. A set cannot use the same physical item in both slots. If a button is unavailable, hover over it to see why.

## Give the old weapon to Fury and the new one to Tank

Both sets currently ignore the ranged slot. You equip a new throwing weapon. The review starts with **Keep ignored** on both sides, so **Skip** keeps that slot unmanaged.

Choose **Previous item** under Fury. If you have not already made a choice for Tank, Twids Gear suggests **New item** there. Both **Include** boxes turn on. Check each weapon before selecting **Save both sets**.

![Fury will save Heavy Throwing Dagger and Tank will save Balanced Throwing Dagger. Both ranged slots become included.](../.previews/04-split-weapons.png)

Keep the old item unlocked in your bags until the change finishes. Twids Gear looks for the exact copy you took off, even if another item has the same name.

## Which slots should a set control?

Open **Include slots** in `/tg` or type `/tg include`. Each column controls one Equipment Manager set. Each slot has three possible outcomes.

| Saved state | What happens when you equip that set |
| --- | --- |
| Checked with an item | Equip the saved item. |
| Checked with **Empty slot** | Take off anything worn there. |
| Unchecked with **Ignored slot** | Leave whatever you are wearing in place. |

![The slot editor shows all 19 slots. Fury will ignore Ring 1 and include the tabard. Tank will include Ring 2.](../.previews/05-include-slots.png)

Checking a previously ignored slot proposes the item you are wearing there now. If the slot is empty, the set will save an empty slot. Hover to compare, then click **Save changes**. **Cancel** or **Esc** discards your edits.

## Temporary gear and ignored items

**For one swap**, choose **Skip**, close the review or press **Esc**. You keep wearing the item, and both saved sets stay as they were.

**For every copy of an item**, check **Never ask about** next to its name and click **Skip & remember**. The set controls dim while the exception is selected. Pressing **Esc** at this point still skips just this once.

![The selected Quick Strike Ring exception dims both sets and changes Skip to Skip & remember.](../.previews/06-skip-and-remember.png)

Open `/tg ignored` to remove individual items or turn **Skip all fishing poles** on or off. **Clear all** followed by **Confirm clear** removes all exceptions, including the fishing pole preference. These settings apply immediately to this character.

![The Ignored items window has a fishing pole checkbox, individual Remove buttons and a Clear all button.](../.previews/07-ignored-items.png)

An item exception controls when Twids Gear asks a question. **Include** controls what Equipment Manager equips. You can ignore an item's prompts and still equip it automatically with a set.

### Why didn't I get a prompt?

- The exact item already belongs in that slot of your active spec's set. A different copy or a different ring slot can still prompt.
- You equipped a fishing pole or an item on your ignored list, or put the displaced gear straight back.
- You switched a whole set in Equipment Manager or changed specs.
- Manual reviews are disabled, or you have no linked set. Check `/tg`. If you renamed a set, link it again.

WoW can report a change from a macro or another addon just like a manual change. **Skip** is safe if you only wanted to wear the item temporarily.

## Saving and recovery

Equipment Manager saves what you are wearing. If the rest of the set differs from your current gear, Twids Gear may need one or two spare set slots. **TG Return** stores what you were wearing and **TG Edit** holds changes when needed. The addon briefly switches gear, verifies the items, saves your choices and restores your gear. Normal equipment cooldowns can apply.

Wait for the swap to finish before moving gear. When you save to both sets, each set is verified separately. Check chat if an update stops partway through.

If a swap is interrupted, open `/tg` and choose **Restore gear**, or run `/tg restore` to retry directly. **Keep current gear** leaves you in your current equipment and keeps the backup in Equipment Manager.
