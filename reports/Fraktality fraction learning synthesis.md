@@ label FRAKTALITY RESEARCH AND DESIGN
# Fraction Learning in Fraktality
@@ subtitle Research and design for the fractions workshop
@@ lead Make the next fractions lesson a live repair. A player fills one charging bay with four equal pieces, adds a fifth piece to a second bay, and sees the telescope respond to five quarters of one bay. This research synthesis proposes how to teach the concept, build the mission, and check whether children can apply the idea away from the screen.
{{COVER}}
@@ small 13 December 2026  /  Research synthesis

<!-- page -->
## Executive summary and decision

Build **Oživ vyhliadku** (*Restore the Observatory*) as the first playable for Slovak learners aged 10–12. Fraktality already has a five-episode fractions workshop and a panoramic home base. The proposed repair links the workshop’s physical parts and number line to a meaningful effect in that room. One full bay establishes the whole. The fifth quarter crosses 1, and its precise value aligns a telescope. The player can see, undo and correct a shortfall or overshoot before activating the telescope.

Teach the first quarter from scratch on both entry paths, then extend the same controls to addition and subtraction across one. Sequence reversible exchanges before general denominator procedures. Fractions of supplies and fair sharing can move forward if teachers or pupil responses show greater need. Keep the existing campaign gates independent of the optional repair.

Judge the prototype in three ways. Confirm it runs, resumes and remains usable with keyboard or pointer. Observe whether children choose another repair when offered an equally clear exit. Ask each child to locate one whole on an unfamiliar axis and justify a new fraction in a separate task, then check again after a delay. Published studies provide design directions. Learning and enjoyment in Fraktality await its pupil pilot. ([Fraction-game transfer trial](https://pubmed.ncbi.nlm.nih.gov/35078086/))

### Contents

{{CONTENTS}}

<!-- page -->
## The current workshop and Slovak curriculum

### What the branch already teaches

The five foundation episodes contain **40 authored tasks** covering equal partitions, building a fraction, placing it on a 0–1 line, comparing quantities, and finding equivalent representations. The equivalence episode already splits halves into quarters and puts equal amounts at the same endpoint. Regular lessons cover same- and different-denominator addition and subtraction. The base has a multiplication terminal. Division appears in authored lesson data and lacks a dedicated base terminal or foundation episode. The general practice screen raises difficulty after correct responses. The observation deck and workshop are present. The observatory station, panel and telescope behavior described here are proposals. ([Foundations](https://github.com/UCM-MS/ms01/blob/9a06ab2cefd285169ac4650aed8ed1db49c6f161/data/lessons/foundations.json) · [Home-base stations](https://github.com/UCM-MS/ms01/blob/9a06ab2cefd285169ac4650aed8ed1db49c6f161/data/homebase.json) · [Division lesson](https://github.com/UCM-MS/ms01/blob/9a06ab2cefd285169ac4650aed8ed1db49c6f161/data/lessons/delenie.json))

The current workbench limits a constructed fraction to one whole and prints 0 and 1 on its rail. A wrong independent response shows an authored hint and advances to another variant. The new repair needs a wider rail, a retained construction for same-item correction, and tasks that require a learner to choose a model, make a quantity, and explain what the action preserves. ([Workshop logic](https://github.com/UCM-MS/ms01/blob/9a06ab2cefd285169ac4650aed8ed1db49c6f161/scripts/ui/fractions_workshop.gd#L279) · [Rail renderer](https://github.com/UCM-MS/ms01/blob/9a06ab2cefd285169ac4650aed8ed1db49c6f161/scripts/ui/fraction_workbench.gd#L144))

### What Slovak pupils may have studied

The revised Slovak framework’s **Cycle 2** covers grades 4–5 and includes visual models, equivalence, number lines, fractions of quantities and simple operations using common units or equivalent fractions. **Cycle 3** covers grades 6–9 and extends to rational operations, mixed numbers, decimals, percentages, ratios and scale. The revised curriculum became mandatory for incoming first graders in **2026/27** after earlier pilot and optional entry cohorts. Pupils already in grades 5–7 that school year entered before those cohorts. Legacy expectations place formal fractions, percentages and ratio in grade 7, with preparation in grade 6. Treat the revised standards as forward alignment and ask teachers what the pilot class has covered. Start with a brief, untimed invitation to show one whole or a quarter, and check classroom Slovak terms such as *jedna štvrtina*. ([Ministry rollout](https://www.minedu.sk/statny-vzdelavaci-program-pre-zakladne-vzdelavanie-2023/) · [Cycle 2](https://www.minedu.sk/data/att/224/36905.753fec.pdf#page=24) · [Cycle 3](https://www.minedu.sk/data/att/224/36905.753fec.pdf#page=36) · [Legacy standards](https://www.statpedu.sk/files/articles/dokumenty/inovovany-statny-vzdelavaci-program/matematika_nsv_2014.pdf#page=17))

<!-- page -->
## Curriculum roadmap from quantities to operations

### First release

Use one bay as the whole, mark 0–2 on a rail, and build four, five and then six quarter-lengths. Bundle four quarters into a whole and unbundle them at the same endpoint. Show **6/4 = 1 + 2/4** on a fresh variation. One optional sight starts at **3/4** and needs **5/4**, so the player adds **2/4**. A second starts at **6/4** and needs **3/4**, so the player removes **3/4**. Reuse the rail to ask for the gap between 3/4 and 5/4. An optional mixed review links a new placement to familiar equivalence. ([WWC fractions instruction guide](https://ies.ed.gov/ncee/wwc/PracticeGuide/15) · [Measurement progression](https://pmc.ncbi.nlm.nih.gov/articles/PMC6310418/))

### Next releases

Teach benchmarks at 0, 1/2 and 1. A radiator that opens at half charge lets players predict whether 4/9 or 5/8 will work. For a harder comparison, both 2/3 and 3/4 exceed half and leave gaps of 1/3 and 1/4 to one. For arithmetic, exchange **1/2 for 2/4** before adding 1/4, or exchange **1/3 for 2/6** before subtracting it from 5/6. Let the player reverse each exchange. The connector eventually needs **1/2 + 1/3 = 3/6 + 2/6 = 5/6**. Compare the tempting 2/5 with the original half. The proposed answer is smaller even though adding a positive third must increase the amount. Delay general denominator rules and mixed-number procedures until pupils can explain the unit and endpoint. ([WWC elementary mathematics guide](https://ies.ed.gov/ncee/wwc/Docs/PracticeGuide/WWC2021006-Math-PG.pdf#page=42) · [Strip-based estimation](https://doi.org/10.1037/edu0000477))

For supplies, divide 12 cells into four equal trays and send three, or nine cells. Share three identical strips among four receivers. Each takes **3/4 of one strip** and **1/4 of the total**. Align their totals so an unequal distribution can be repaired. This strand can precede exchanges when classrooms prioritize application. ([Cycle 2 curriculum](https://www.minedu.sk/data/att/224/36905.753fec.pdf#page=24) · [Fuchs et al. on applications](https://doi.org/10.1086/686303))

### Later applications

Halve 3/4 against the original bay to see 3/8, or count six 1/8 pulses in 3/4. Label one gauge level **3/4 = 75/100 = 0,75 = 75 %**. Double a coolant-to-water recipe from 2:3 to 4:6. Draw a 30 m service route as 3 cm at 1 cm to 10 m. Optional fractal enrichment can show how two successive halvings yield one quarter of the original length. Evidence for the fractal motif is descriptive. ([Linked representations](https://www.jstor.org/stable/749607) · [Division diagrams](https://doi.org/10.1016/j.cedpsych.2019.03.011) · [Fractal activities](https://turcomat.org/index.php/turkbilmat/article/view/56))

<!-- page -->
## How representations support transfer

### Teach the unit in every representation

A learner needs to coordinate the given whole, one unit fraction, and how many copies of it make the target. Align one strip with one interval on the rail, connect one snap to one step from zero, and keep the endpoints visible when changing notation or bundling pieces. Explicitly find the 0–1 unit on a second illustrated scale. Later ask the learner to recover that unit independently on an unfamiliar scale. Count intervals from zero. When the task eventually changes the reference from one bay to the full rack, show what the new whole includes. ([Wilkins and Norton](https://pmc.ncbi.nlm.nih.gov/articles/PMC6310418/) · [WWC fractions instruction guide](https://ies.ed.gov/ncee/wwc/PracticeGuide/15))

### What the studies actually improved

| Study | Finding | Implication for Fraktality |
|---|---|---|
| [Tian et al.](https://doi.org/10.1080/15248372.2021.1890603) | Among 119 fourth- and fifth-graders analyzed, brief area-model training improved immediate estimation in its own format. Number-line training did not reliably improve estimation. Neither lesson reliably improved comparison. | Teach the transition between representations and assess each one independently. |
| [Nuraydin et al.](https://pubmed.ncbi.nlm.nih.gov/35078086/) | In a randomized trial with 188 pupils, fifth- and sixth-graders improved practiced 0–1 estimation. No corresponding gains appeared on 0–5, comparison or arithmetic. | Teach the wider rail and retain unpracticed items on paper. |
| [Fuchs et al.](https://siegler.tc.columbia.edu/wp-content/uploads/2019/12/4027Reading-Fuchs-etal-2013.pdf) and [Braithwaite and Siegler](https://doi.org/10.1037/edu0000477) | A multiweek intervention sequenced common-unit arithmetic first. Short strip experiments improved immediate estimation, particularly for unlike-denominator sums, with mixed comparison results. | Reuse familiar equivalences before general exchange. Measure exact calculation, subtraction and delayed learning separately. |

Teach a worked move and give a partly completed case before asking for another explanation independently. Faded examples improved performance on comparable paper items in one game study. The study found no reliable transfer interaction. Optional mixed review in a later session and about a week later is a prototype schedule. A mathematics meta-analysis estimated a modest spacing benefit over massed practice across 27 studies. The estimated testing-over-restudy effect was smaller and its interval included zero. ([Faded examples](https://ris.utwente.nl/ws/portalfiles/portal/30080359/Vrugte2017computer.pdf) · [Spacing synthesis](https://doi.org/10.1007/s10648-025-10035-1))

<!-- page -->
## Game design research and precedents

### Give the mathematics a visible consequence

The player changes the charge and the charge changes the telescope’s movement. This preserves a clear link between the arithmetic and the result. In a study of divisibility play for primary pupils, an integrated design improved learning within fixed exposure, and a separate free-play group of 16 spent about seven times longer on the integrated version. An adult study found a recognition advantage without a measured motivation advantage. Controlled studies with older learners favored separate practice for complex numbers or proportional reasoning. Use one purposeful action at a time and observe how much attention children give the representation. ([Habgood and Ainsworth](https://doi.org/10.1080/10508406.2010.508029) · [Cutting and Iacovides](https://doi.org/10.1145/3549503) · [Nidd and Muldner](https://escholarship.org/uc/item/8453p0gf) · [Vandercruysse et al.](https://doi.org/10.1007/s11423-017-9530-5))

### Treat game performance and understanding as distinct outcomes

Regular classroom instruction led on overall fractions knowledge in a preregistered class-assigned trial with 188 fifth-graders. Game performance correlated with test scores, while maximum level and attempts showed no clear correlation. A separate 51-pupil study combined unit-fraction instruction with a feedback-rich estimation game and found strong immediate estimation gains plus weaker evidence for comparison. Other rational-number games combined estimation, ordering and multiple notations. A physical *Fraction Ball* trial found overall and near-transfer gains without a reliable far-transfer gain. These differences support narrow learning claims tied to what was taught and measured. ([Bhatia et al.](https://bbl-lab.fr/uploads/MMF_PDF.pdf) · [Fazio et al.](https://journals.plos.org/plosone/article?id=10.1371/journal.pone.0165243) · [Kiili et al.](https://www.sciencedirect.com/science/article/pii/S0360131518300125) · [Begolli et al.](https://www.sciencedirect.com/science/article/pii/S0361476X24000419))

### Learn from existing mechanics

*Refraction 2* used beam quantities that affected the world. The developers documented puzzles that could be won while bypassing the intended mathematics. *Slice Fractions* illustrates physical obstacles, *Diffission* repartitions shapes, and PhET’s *Build a Fraction* connects symbols and physical models in both directions. Fraktality can use its own equipment, world and characters, accept mathematically valid equivalent builds, and watch for cycling, matching lit sockets or changing labels while leaving the construction fixed. ([Refraction 2 technical paper](https://www.ericbutler.net/assets/papers/fdg2013_shortcuts.pdf) · [Slice Fractions study account](https://salledepresse.uqam.ca/communiques-de-presse/uqam-researchers-demonstrate-effectiveness-of-educational-video-game-slice-fractions-2/) · [Diffission](https://www.filamentgames.com/project/diffission) · [PhET](https://phet.colorado.edu/en/simulations/build-a-fraction))

<!-- page -->
## The first five minutes in the observatory

{{RACK}}

### Minute zero to one

The telescope attempts a weak turn near the panoramic window. The robot says *Skús doplniť energiu. Jedna plná priehradka je jeden celok.* Outline one bay above a rail labelled 0, 1 and 2. Split the whole into four equal spaces, demonstrate one quarter step from zero, and invite the first move. *Pridaj dielik* places a piece and advances the same marker with a small snap. Introduce **1/4** alongside *jedna štvrtina* once four equal parts are visible. At four clicks, show **4/4 = 1**.

### Minutes one to three

The telescope needs *päť štvrtín*. A fifth piece crosses 1 and fills the first slot in the second bay. *Otestovať* runs a reversible preview at the quantity the player built. Four quarters stop short. Six overshoot. Both leave the rack intact. At five, show **5/4 = 1 + 1/4** and *Jedna plná priehradka a jedna štvrtina ďalšej.* *Spustiť ďalekohľad* then turns the telescope, lights an observation marker and reveals a new view. ([Measurement progression](https://pmc.ncbi.nlm.nih.gov/articles/PMC6310418/) · [Feedback tied to action](https://people.csail.mit.edu/dkao/pdf/3613904.3642656.pdf))

### Minutes three to five

Use a fresh rail to ask the learner to show where one whole ends and place **7/6**. This quick check helps tune the tutorial. The classroom transfer items use different quantities and representations. Offer a neutral exit or a second sight once additional sights are built. A strategy challenge can replace four quarters with one full block, or two halves, and still reach the same endpoint with one extra quarter. Only later, deliberately reframe both bays and ask what share of the entire rack is filled. That share is **5/8**, while the charge is **5/4 of one bay**. The five-minute target is a playtest hypothesis.

<!-- page -->
## Feedback choices and accessible play

| What happened | What to show or do |
|---|---|
| The player stops at one while targeting 5/4. | Trace the first full bay and the missing interval into the second. Show *Chýba jedna štvrtina.* Keep the first four pieces in place. |
| The player loads six quarters. | Outline the overshoot, say *Jedna štvrtina je navyše*, and offer *Odober dielik* or undo. |
| The marker suggests counting marks or treating the midpoint of a longer rail as one. | Highlight intervals from zero. Ask the learner to point to one whole and allow another attempt on the same item. |
| The player calls the same five pieces 5/8 when asked about one bay. | Ask which whole the prompt names. Outline one bay, then outline both bays together to show how the same charge can represent two different fractions. |
| The learner is still stuck or requests help. | *Ukáž jeden krok* traces an interval, then can overlay a quarter. A worked fallback shows one move. Follow with a partly completed case and a fresh unaided question. |

Record the first independent response before help, then let *Oprava hotová* recognize supported completion. Diagnose recurring patterns across tasks. An incorrect placement can result from reading, input or reasoning. In a randomized study of 288 pupils aged 10–11, both game groups gained on near-transfer tasks. Explanatory feedback added no knowledge benefit over corrective feedback. It did reduce anxiety and avoid the decline in math motivation seen in the corrective and control groups. Math self-concept was lower in both game groups than in control. Measure the different outcomes locally. ([Demedts et al.](https://doi.org/10.1016/j.learninstruc.2024.101976))

Keep the starter task untimed. Make a short visual change and an optional quiet click on each manipulation. Provide visible focus, buttons as an alternative to dragging, markings and text alongside color, reduced motion with the same final telescope state, and an equivalent announced diagram state. Test with sound off and on school hardware. Use the existing repair context for interest and offer different views, an alternate solution and a repair log for replay. Studies suggest that meaningful choice and new challenges can encourage play. Rewards linked to strategies encouraged persistence in some games, while random rewards showed no benefit in the same experiments. Mandatory motivational sequences sometimes prompted exits. Competition and collaboration increased reported interest in one arithmetic study, with similar gains in independent fluency. A classroom pair can swap operator and navigator roles, then answer individually. A later free-build bench can reuse the same parts. ([WCAG2ICT](https://www.w3.org/TR/wcag2ict/) · [Godot accessibility](https://docs.godotengine.org/en/stable/tutorials/ui/creating_applications.html) · [Lomas et al.](https://doi.org/10.1145/3025453.3025638) · [O’Rourke et al.](https://doi.org/10.1145/2876034.2876040) · [Andersen et al.](https://doi.org/10.1145/2159365.2159370) · [Plass et al.](https://doi.org/10.1037/a0032688))

<!-- page -->
## Godot integration and saved progress

### Attach the repair to the live home base

The current base supports nearby stations through **E** or Enter within **2.4 m**, an in-world modal panel, focus, paused movement, and mouse release and recapture. A candidate approach beside the window was identified about 2 m away. Verify clearance from the terminal collider, the view and focus in-engine. Add one station in *data/homebase.json*. A small *ObservatoryRepair* control owns pieces, hints, buttons and preview signals. *Homebase* owns the telescope pivot, animation and marker. Closing the panel after a failed preview restores the saved appearance. ([Station routing](https://github.com/UCM-MS/ms01/blob/9a06ab2cefd285169ac4650aed8ed1db49c6f161/scripts/level/homebase.gd#L100) · [Modal support](https://github.com/UCM-MS/ms01/blob/9a06ab2cefd285169ac4650aed8ed1db49c6f161/scripts/level/homebase.gd#L436))

Let players discover the station on deck or choose **Oživ vyhliadku** on the overview after **Uč sa zlomky**. The workshop currently returns either to the main menu or to the base, depending on the entrance. Make the invitation a one-shot route that explicitly opens the live station and clears the pending request. Preserve ordinary Back and the existing base pose behavior. ([Main-menu entry](https://github.com/UCM-MS/ms01/blob/9a06ab2cefd285169ac4650aed8ed1db49c6f161/scripts/ui/main_menu.gd#L71) · [Overview](https://github.com/UCM-MS/ms01/blob/9a06ab2cefd285169ac4650aed8ed1db49c6f161/scripts/ui/fractions_workshop.gd#L118))

### Keep one exact quantity

Store a quarter count **q from 0 to 8**. Quantity is **q/4 of a bay**, screen position is **q/8 of rack width**, and signed error is **(q − 5)/4 of a bay**. Slots 0, 4 and 8 label 0, 1 and 2. Drive the preview and labels from the same amount, reuse stacked fraction notation, and preserve the existing one-whole view for callers. Each edit invalidates preview success. Activate only after a current successful preview and a fresh exact check. In later mixed kits, accept exact equivalent totals. ([Rail renderer](https://github.com/UCM-MS/ms01/blob/9a06ab2cefd285169ac4650aed8ed1db49c6f161/scripts/ui/fraction_workbench.gd#L144) · [Exact equality](https://github.com/UCM-MS/ms01/blob/9a06ab2cefd285169ac4650aed8ed1db49c6f161/scripts/math/fraction.gd#L58))

### Persist confirmed milestones

Store **first bay unfinished**, **one whole built**, and **telescope online** in an optional observatory save section. Default and validate missing or invalid values, resume at the confirmed step, and reconstruct the finished view on reload. Persist the first completed whole when the player confirms it. Write telescope completion once, after a fresh check and before showing the success reveal. Preserve completion on replay. The campaign checks every foundation episode ID, so keep its existing five prerequisites independent of this repair. ([Campaign checks and save](https://github.com/UCM-MS/ms01/blob/9a06ab2cefd285169ac4650aed8ed1db49c6f161/scripts/core/campaign.gd#L76))

<!-- page -->
## Classroom pilot and independent assessment

### Stage one observes use and enjoyment

Observe **6–10 pupils** with differing prior knowledge and consult **2–3 teachers**. Note the first meaningful move, misunderstandings, behavior after mismatch, use of help and checkpoints, and whether retries show a changed strategy. Ask *Ako veľmi ťa bavilo oživovať vyhliadku?* with anchored response choices. Record whether the child voluntarily starts another repair and what they liked or found puzzling. Long play can reflect curiosity or difficulty. Provide an equally clear exit and track local accessibility accommodations as support for participation. The repository’s proposed pupil pilot has yet to report outcomes. ([Fraktality README](https://github.com/UCM-MS/ms01/blob/9a06ab2cefd285169ac4650aed8ed1db49c6f161/README.md#L151) · [Child play evaluation](https://doi.org/10.1145/1139073.1139096))

### Stage two measures performance on fresh tasks

| Held-out item | Expected quantity and reasoning |
|---|---|
| A new picture shows one whole strip and two of three equal parts of another. Write a single fraction and explain. | **5/3**. The whole contains three thirds and the partial strip contributes two more. |
| An axis shows only 0 and 3. Mark 1, place 8/5 and explain the placement. | Mark 1 one third along the full axis. Place **8/5** at 1 + 3/5 between 1 and 2. |
| Later operation probe. The system starts at 3/5 and needs 7/5 of the same unit. How much more is needed? | **4/5**. Explain that four fifth-length intervals separate the points. |

Give parallel forms before play, immediately afterward, and **7–14 days** later. Rotate form order where practical. Specify placement tolerances before testing. Score correct quantity and independent justification separately, then record supported responses separately. Allow equivalent written, spoken or manipulative solutions. Report form, attendance, adult help, actual delay and uncertainty. Use an optional *Ďalší krok* to suggest a targeted review, such as *Nájdi najprv jeden celok*, after recording independent responses. ([Fraction-game transfer measures](https://pubmed.ncbi.nlm.nih.gov/35078086/) · [IES research standards](https://nces.ed.gov/use-work/standards-excellence-education-research-seer))

### A later comparison tests impact

For a gameplay comparison, assign the live telescope or a static outcome panel while keeping mathematics, guidance, story and time equivalent. Assign form order separately. A study of optional spaced review needs its own matched comparison against equal-time blocked practice. The first classroom trial can establish feasibility and patterns of use. A learning advantage needs a credible comparison.

<!-- page -->
## Release checks and decisions after the pilot

### Build order

Prove the two-bay bench and exact preview first, then connect it to the live station, persist progress, and add the workshop invitation. Reuse the same setup for a fresh checkpoint problem. Prioritize a dependable reveal and readable feedback for the first pupil session. Keep the optional sights and alternate piece kit behind the first playable milestone.

### First playable acceptance checks

| Area | Verify before the classroom pilot |
|---|---|
| Entrances and focus | Open through the station and through the workshop invitation. Preserve ordinary Back. Test keyboard and pointer for every repair action, visible focus, and paused avatar movement while modal. |
| Quantity and preview | Check 0 and 8 bounds and labels, 4 short, 5 aligned, and 6 long. Confirm undo, edits after success, repeated activation, and close/reopen after a failed preview. Switch scenes and confirm activation cannot bypass the current preview or total. |
| Persistence | Open saves from before the optional section exists, including all-five-foundation and legacy access paths. Resume each milestone, retain completion on replay, and check intentional new-game reset. |
| Readability and access | Test **960×540**, long Slovak text and stacked fractions. Confirm muted audio, reduced motion, noncolor cues, announced state and usable focus on school hardware. |
| Mathematical shortcuts | Try cycling every value, matching visual cues, changing labels without moving pieces, and reopening an old state. Confirm only a valid total activates. Capture a fresh explanation even when cycling eventually finds five. |

The branch already has workshop and home-base smoke tests. Extend those checks around the new route and state, using a temporary test save. Verify the pan and marker in the live room before adding a second scene. ([Godot smoke tests](https://github.com/UCM-MS/ms01/blob/9a06ab2cefd285169ac4650aed8ed1db49c6f161/tests/smoke_test.gd#L121) · [Campaign and legacy saves](https://github.com/UCM-MS/ms01/blob/9a06ab2cefd285169ac4650aed8ed1db49c6f161/scripts/core/campaign.gd#L175))

### Let pupil responses set the next build

If pupils enjoy the repair and miss unit placement on a new axis, revise the link between the bay, rail and notation before expanding the room. If the unit transfers and unlike pieces are the barrier, prototype the exchange tool. If quantities make sense on the rail and fail in collection problems, move the supply puzzle forward. If explanations are sound and some children voluntarily continue, add the two optional sights and an equivalent kit. When children request more time or support, look at the specific points of friction alongside their test responses. Decide on broader classroom deployment once a second group can run the activity with the same instructions and support.
