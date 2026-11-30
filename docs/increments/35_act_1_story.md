# Increment 35: Act 1's story along the way

**Status:** done, 30 Nov 2026. 620 tests: 616 passed in the full run, and the other four pass alone. Two needed fixes: Vance's pages are now laid beside the places rather than inside them (a test counts what's in each place), and older tests let the survivors tell their piece first. The other two were a tower-guards timing test and a story test that the run had loaded half-updated. Built from the approved proofs for Increment 35 (notes and the Journal, the script, survivors, chapter cards, the radio, games already under way).

Increment 34 gave The Last Order its orders. This adds the story that goes with them: thirteen pieces across Act 1, kept in a new **Journal** in the Field Manual. Sgt. Vance's trail runs from Outpost 17 north to Northwatch, then east to Scorch.

## Reading the story

| | |
|---|---|
| ![Vance's desk](../screenshots/35_vances_desk.jpg) | ![Day 1](../screenshots/35_reading_day_1.jpg) |

- **Vance's log pages** lie where she left them. Look at one and press **E**: *"Read Vance's log: Day 1"*. It opens as a page over the game, which carries on underneath. **E** or **Esc** puts it down, and so does walking away. A page on a desk stays there to read again.
- **Things raiders carry** fall where the raider did: *"Pick up Okafor's dog tag"*.
- **Survivors who knew her** say what they know the first time you talk to them, in a card at the bottom of the screen. Talk again and they're as before, ready to come to a place of yours.
- **Everything goes into the Journal** as you find it, with a red **Journal** toast top right (*"2 of 13 found · N to read it again"*).

## The script

| # | Piece | Where | When |
|---|---|---|---|
| 1 | Vance's log: Day 1 | Her desk, Outpost 17's command post | Always there |
| 2 | Vance's log: Day 40 | The radio room's table | Always there |
| 3 | Vance's log: Day 212 | Her footlocker, with the Field Manual | Opening the footlocker |
| 4 | Okafor's dog tag | The first raider you kill | Your first kill |
| 5 | From the water tower | Halden's water tower | Reaching the deck |
| 6 | Tomas | Halden's diner | The first time you talk to him |
| 7 | Vance's log: Day 215 | Tomas hands it to you | Straight after his line |
| 8 | Maya | Saint Mercy, the south ward | Talking to her once the story's past Halden's (optional) |
| 9 | Written orders | The leader of Ash Creek's raid (white armband) | The raid; if it's settled while you're away, or the leader gets away, your guards bring them in |
| 10 | Old Jeb | Black Ridge's bunkhouse | The first time you talk to him |
| 11 | The mine's shipping ledger | The mine office's safe | Opening the safe |
| 12 | Vance's log: Day 230 | The map table in Northwatch's command post | Always there |
| 13 | Command answers | Northwatch's radio | The last order of Act 1 |

| | |
|---|---|
| ![Day 212 in the footlocker](../screenshots/35_footlocker_day_212.jpg) | ![The dog tag where the raider fell](../screenshots/35_dog_tag_on_the_ground.jpg) |
| ![Okafor's dog tag](../screenshots/35_okafors_dog_tag.jpg) | ![Tomas](../screenshots/35_tomas.jpg) |
| ![From the water tower](../screenshots/35_from_the_water_tower.jpg) | ![Day 230 at Northwatch](../screenshots/35_day_230.jpg) |

## The Journal

| | |
|---|---|
| ![The Journal](../screenshots/35_journal.jpg) | ![Day 215 in the Journal](../screenshots/35_journal_day_215.jpg) |

A third page below Orders and Achievements in the Field Manual (**N**).
- **The list:** every piece by chapter, in the order you found it, with *"? ? ?"* for the ones still to find.
- **Reading again:** click one to open it, then *"‹ All entries"* goes back.
- **In the contents:** a count, for example *"6 / 13"*.

## Chapter cards

![Chapter card](../screenshots/35_chapter_card.jpg)

**When a chapter ends**, a title card shows in the middle of the screen for about five seconds, with a low brass sting:
- *"Prologue · Hold and wait · Done"*;
- Vance's note for the next chapter in red pen;
- *"Next · Chapter 1 · First Light"*.

**Around it:**
- It replaces the old one-line notice, and you can keep playing under it.
- The order tracker steps aside while it shows.
- It waits while the radio is talking.
- The last chapter's card is the act's.

The sound is made by `tools/make_chapter_sting.py` (no outside sound to license).

## Command answers

| | |
|---|---|
| ![The radio](../screenshots/35_command_answers.jpg) | ![Act 1 done](../screenshots/35_act_1_done.jpg) |

Northwatch's radio now has its own screen. Command's message comes through line by line, with static between:

> Unit 17, this is Command. Gabe, is that you?
> Sergeant Vance reported on this channel. She is at Scorch.
> You are cleared to proceed east. Report to Scorch.

The name is the one on your Field Manual's cover. **E** steps back, and then the **Act 1 card**: *"Act 1 · The Last Order · Done"*, *"If Unit 17 is still a unit, follow. — A.V."*, *"Act 2 · Report to Scorch · comes with a later update"*.

## Free Play, and games already under way

**Free Play:** the pages and lines are there to find, with no orders. There are no chapter cards, and the radio stays static.

**A game from before this update** gets the pieces from chapters it has already passed:
- **What goes in:** they go straight into the Journal with one notice, for example *"Your Journal: 7 entries from what you've already done (N)"*. Lines from people you've already brought home, the dog tag (if you've killed a raider) and the tower (if you've climbed it) go in too.
- **What waits:** pieces still ahead stay where they are.
- **No cards:** there are no chapter cards for chapters already passed.

Every older save, the fixtures included, keeps loading.

**The story's people look like who they are:** Tomas and Old Jeb are men, and Maya a woman. Tomas had been drawn as a woman. If he's living at one of your places, he looks different now.

## The playtest

In a real window, a new Story game:
- **Outpost 17:** read Day 1 on Vance's desk and found Day 212 in her footlocker. The Prologue ended with its card.
- **Chapter 1:** picked up Okafor's dog tag where a raider fell.
- **Halden's:** Tomas told his piece and handed over Day 215. From the water tower: smoke over Ash Creek, Northwatch's mast blinking.
- **The Journal:** six pieces, and Day 215 opened from the list.
- **Northwatch:** read Day 230 on the map table, then answered the radio. Command said "Gabe, is that you?", then the Act 1 card.

## How it's built

- **The pieces:** `scripts/story/story_beats.gd` (`StoryBeats`) holds the thirteen pieces as data:
  - their text;
  - who says them (`LINES`);
  - the pages on desks (`ON_DESKS`, laid beside each place when the zone loads; no scene changed);
  - the containers that hold one (`IN_CONTAINERS`).
- **Pages and pickups:** `scripts/story/story_note.gd` (`StoryNote`) is an `Interactable` page, or a pickup a raider dropped.
- **`StoryProgress`:**
  - **The Journal:** `journal` (saved, in order found), `find(id, show)`, `has_entry()`.
  - **What raiders dropped:** `dropped` (saved, and laid back on loading), `drop()`, `picked_up()`.
  - **Talking:** `speak_to(settler)`.
  - **Raids:** `on_raid_started()` (the leader's orders and armband).
  - **Catching up:** `_catch_up_journal()`.
  - **Signals:** `journal_added`, `show_entry`, `radio_answered`.
- **On screen:**
  - `scripts/ui/story_reader.gd` (`StoryReader`: pages and the bottom card);
  - `scripts/ui/radio_screen.gd` (`RadioScreen`);
  - `scripts/ui/chapter_card.gd` (`ChapterCard`);
  - `AchievementToast.show_journal()`;
  - the manual's `FieldManualScreen.journal_text()`.
- **Elsewhere:**
  - `PlayerController.talk_to()` asks the story first.
  - `PauseMenu` lets **Esc** put a page down first.
  - Raids call `StoryProgress.on_raid_started()`.
  - `SettlerNames.STORY_PEOPLE`.

## Tests

- **New:** `tests/test_story_beats.gd` (10):
  - the thirteen;
  - a page opens and goes in the Journal;
  - raiders carry pieces;
  - raids carry the orders;
  - in the zone (desks, the footlocker, Tomas, Maya, the safe, the tower);
  - the radio screen;
  - chapter cards;
  - the Journal page;
  - saving and loading;
  - games from before catching up.
- **Changed:**
  - `test_orders.gd`'s radio test listens to the radio's new screen.
  - `test_settlement.gd`, `test_repairs_and_water.gd` and `test_black_ridge.gd` let Tomas, Maya and Old Jeb tell their piece before they're asked to come.

## Next

The bigger map and the graphics revamp, from your notes after these proofs: an early zone about twice the size with places farther apart, and nature taking back the land. Proofs first.
