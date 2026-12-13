## Build one live repair in the observatory

I’d make **Oživ vyhliadku** a station beside the existing panoramic window. Pressing **E** opens a repair panel while the home base stays visible. The player builds a charge, tests it, and starts the telescope. The workbench shows exactly why the telescope stops short or goes too far. Once the player aligns it, the telescope turns and an observation marker lights up beside the window.

Give it two entrances. Players can discover the station while exploring the base, and the end of **Uč sa zlomky** offers **Oživ vyhliadku** as the next activity. The station teaches the first quarter from scratch, so both entrances work for a beginner.

## What the player actually does

| Beat | What the player sees and does | What it teaches |
|---|---|---|
| **Fill one bay** | Two equal bays sit above a `0–2` rail. A bracket marks the first bay as **1 celý článok**. Each press of **Pridaj dielik** snaps in one quarter. At four pieces, show `4/4 = 1`. | The unit is one bay. Four quarters make that whole. |
| **Power the telescope** | Start with the first bay full. The telescope needs **päť štvrtín**. The fifth piece lights the first slot in the second bay, and the marker crosses `1`. | The same quarter measures amounts on either side of one whole. |
| **Try the repair** | **Otestovať** shows what the current charge does. At four pieces, the preview stops one interval short. At six, it overshoots by one interval. The pieces stay in place so the child can adjust them. | The gap is a quantity the player can fix. |
| **Start the telescope** | At exactly five quarters, **Spustiť ďalekohľad** becomes available. Show `5/4 = 1 + 1/4`, then turn the telescope and light up the observation marker. | The repair links the physical pieces, the point on the rail, and the written fraction. |

Small touches will do a lot here. Give each piece a soft snap. Draw the missing or excess interval with a dashed outline and say **Chýba jedna štvrtina** or **Jedna štvrtina je navyše**. Let **Ukáž jeden krok** highlight the next interval while leaving the move to the player. Keep **Pridaj dielik** and **Odober dielik** usable by keyboard and mouse. The first attempt stays untimed.

## How it fits the current Godot code

I found a usable spot on the deck about two metres from the proposed interaction point. I’d use the home base’s existing station and modal-panel code, with a small `ObservatoryRepair` control inside the panel. `Homebase` owns the telescope and its animation. The repair control owns the pieces, preview, and buttons. That keeps the reward in the live room and gives the puzzle a clear place to handle input. [Home-base stations](C:/Users/tobil/Documents/GitHub/ms01/scripts/level/homebase.gd:200) · [Current modal panel](C:/Users/tobil/Documents/GitHub/ms01/scripts/level/homebase.gd:436)

The crucial code detail is that **eight visible slots still mean four slots per whole**. The current workshop caps construction at one denominator’s worth of pieces, and its rail hardcodes `0` and `1`. For the repair, store an integer quarter count from `0` to `8`. Render `1` at slot four and `2` at slot eight. Five pieces sit five-eighths of the way across the *screen*, while the displayed charge is `5/4` of a *bay*. Use the existing stacked fraction renderer and add support for a two-whole rail. [Current construction limit](C:/Users/tobil/Documents/GitHub/ms01/scripts/ui/fractions_workshop.gd:279) · [Current rail renderer](C:/Users/tobil/Documents/GitHub/ms01/scripts/ui/fraction_workbench.gd:144)

Save three milestones: **first bay unfinished**, **one whole built**, and **telescope online**. Reopening an unfinished repair returns to the last confirmed milestone. Changing a piece invalidates the last successful preview, and **Spustiť ďalekohľad** checks the total again before saving. Keep the repair in its own save section. The current campaign gate checks every episode in the foundations list, so adding this repair to that list could relock missions for existing players. [Campaign prerequisites](C:/Users/tobil/Documents/GitHub/ms01/scripts/core/campaign.gd:76)

## What I’d build after the first working repair

1. **Two optional sights.** One starts at `3/4` and needs `5/4`. The other starts at `6/4` and needs `3/4`. The child chooses which view to unlock and practices adding or removing charge through the same controls.
2. **An alternate build.** Ask the player to reach `5/4` with one full block and one quarter, or with two halves and one quarter. The same telescope angle makes equivalence visible.
3. **A connector that needs a common unit.** Let players exchange a half and a third for sixths while keeping their lengths fixed. This is the first point where the game needs an exchange tool.
4. **A separate supply puzzle.** Give the player 12 physical cells, four trays, and a drone that needs `3/4` of the stock. This tests whether they can use the fraction idea with objects as well as a rail.

**The first playable is one station, one rack, and one telescope movement.** I’d verify that four pieces stop short, six overshoot, and five power the telescope. Then I’d check keyboard play, reopening the repair, older saves, and readability at `960×540`. The educational check is a fresh problem after the reveal, such as placing `7/6` on a different rail and pointing out where one whole ends. That shows whether the child understood the unit while the telescope gives them a reason to want another repair.