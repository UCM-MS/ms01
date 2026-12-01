# Boss Strážca hangára Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Real boss fight in the arena of `level_1_boss`: a LIFTLINE heavy mech with two arms and a torso to destroy by simplifying fractions, plus parries that cost a battery cell when missed.

**Architecture:** `Boss` (Node3D) owns the mech model, a `BossHealth` counter and `BossPart` nodes. `BossPart extends Enemy`, so the level's existing answer/tag/target/UCM code treats parts as enemies. `tutorial_level.gd` gains a boss stop (`"boss"` key), part keys and parry handling.

**Tech Stack:** Godot 4.5.1, GDScript, `gl_compatibility` renderer.

**Spec:** `docs/superpowers/specs/2026-11-30-boss-strazca-design.md`

## Global Constraints

- N hits per part: Easy 2, Normal 2, Hard 3. Arms N HP each, torso 3N. A destroyed arm takes N off the torso.
- Missed or wrong parry = lose 1 battery cell (existing `_lose_cell()`), once per parry.
- No time limit on the fight; the mech attacks only while at least one arm is alive.
- **Part keys: A = ľavá ruka, W = trup, D = pravá ruka (physical keycodes).** Change from the spec: arrows drive the assist answer wheel (`smoke_test.gd:246-248`), so they can't pick parts. Letters are ignored by `AnswerField._typed_char`.
- In-game text in Slovak. Code comments in Slovak like the rest of the code.
- Model: `frame_heavy.glb` from `LIFTLINE-Mech-Squad-Vol01.zip` (`godot/models/`), license 🔴 game use only; `CREDITS.txt` entry required. Never touch `BTRIM.zip`.
- Commits split per member (table in the `fractality-assets` skill), Slovak messages, no Claude co-author, commit only when the user asks.

## Review Focus

- Parry ending while the player is mid-typing: the answer must go to the parry target that is current at Enter, and the old target is reselected after (Task 4 smoke check `target is right arm after parry`).
- Wrong answer on a parry: exactly one cell lost, not two (wrong + timeout). Task 4 handles via `Boss.fail_parry(silent)`.
- Arm destroyed while its parry is running: parry ends as success, no cell lost (Task 3 `_on_arm_destroyed` cancels parry).
- UCM Blaster on the torso when torso has 1 HP left: boss dies once, `_finish(true)` called once (`_finished` guard already exists).
- Pressing A/D for an arm that is gone: ignored, target stays (Task 4).

---

### Task 1: BossHealth counter

**Files:**
- Create: `scripts/enemy/boss_health.gd`
- Test: `tests/test_math.gd` (add `_test_boss_health()` and call it from `_init`)

**Interfaces:**
- Produces: `class_name BossHealth extends RefCounted`
  - `const PER_PART := {Settings.Difficulty.EASY: 2, Settings.Difficulty.NORMAL: 2, Settings.Difficulty.HARD: 3}`
  - `var per_part: int`, `var left: int`, `var right: int`, `var torso: int`
  - `func _init(n: int)` → left = n, right = n, torso = 3 * n
  - `func hit(part: StringName) -> void` (`&"left"`, `&"right"`, `&"torso"`); hitting a part at 0 does nothing; an arm reaching 0 takes `per_part` off torso (clamped at 0)
  - `func alive(part: StringName) -> bool`, `func dead() -> bool` (torso <= 0)

- [ ] **Step 1: Write the failing test** `_test_boss_health()`:
  - `BossHealth.PER_PART` values 2, 2, 3.
  - n = 2: hit left ×2 → `not alive(&"left")`, torso == 4; hit right ×2 → torso == 2; hit torso ×1 → not dead; ×1 more → dead.
  - n = 3: hit torso ×8 → not dead, ×1 → dead.
  - n = 2: hit left ×5 → torso == 4 (extra hits ignored).
  - n = 2: torso ×5 then left ×2 → dead (torso clamped to 0, not negative).
- [ ] **Step 2:** Run `C:/Users/tobil/Desktop/Godot_v4.5.1-stable_win64.exe --headless --path . --script res://tests/test_math.gd` → fails (BossHealth missing).
- [ ] **Step 3:** Implement `BossHealth` as above.
- [ ] **Step 4:** Same command → `chyby: 0`.

### Task 2: Mech asset import

**Files:**
- Create: `assets/models/liftline/frame_heavy.glb` (+ `.import` after Godot import)
- Modify: `CREDITS.txt` (new entry in the existing Slovak format: path, name, author Donovan, URL from the pack's README/LICENSE, license "game use only, bez redistribúcie surových súborov", changes "žiadne")

- [ ] **Step 1:** Extract with 7-Zip into scratchpad: `"$Z" e -y -o"$SCRATCH/liftline" "$A/LIFTLINE-Mech-Squad-Vol01.zip" "LIFTLINE-Mech-Squad-Vol01/godot/models/frame_heavy.glb" "LIFTLINE-Mech-Squad-Vol01/LICENSE.txt" "LIFTLINE-Mech-Squad-Vol01/README.txt"`, read LICENSE/README for author and URL, copy only the GLB into the repo.
- [ ] **Step 2:** `--headless --path . --import` → no errors for the GLB; confirm in a headless script or by instancing that it has `Skeleton3D` with bones `LeftShoulder`, `RightShoulder`, `LeftHand`, `RightHand`, `Chest` and an `AnimationPlayer` with `idle_loop`, `ready_loop`, `aim`.

### Task 3: Boss, BossPart, arm hiding

**Files:**
- Create: `scripts/enemy/boss.gd`, `scripts/enemy/boss_part.gd`, `scripts/enemy/arm_hider.gd`
- Modify: `scripts/ui/enemy_tag.gd`

**Interfaces:**
- Consumes: `BossHealth` (Task 1), `Enemy` API (`problem`, `show_hint`, `height`, `head_position()`, `body_position()`, `is_active()`, `destroy(big)`, signals `destroyed`, `touched`), `SimplifyProblem.generate(level, rng)`, `BURST` glitch burst, `corruption.gdshader`.
- Produces:
  - `class_name ArmHider extends SkeletonModifier3D` — `var hidden: PackedInt32Array`; `_process_modification()` sets `set_bone_pose_scale(bone, Vector3.ZERO)` for each (runs after the AnimationPlayer, so the arm stays gone).
  - `class_name BossPart extends Enemy` — `var part: StringName` (`&"left"`, `&"right"`, `&"torso"`, `&"parry"`), `var boss: Boss`, `var anchor: Node3D` (BoneAttachment3D). Overrides: `_ready()` (no robot model, no walking, state WALK-free; only marks active), `_process()` (nothing), `head_position()` / `body_position()` from `anchor.global_position`, `destroy(big)` → `boss.on_part_hit(self, big)` (does NOT emit `destroyed` unless the part is finished).
  - `class_name Boss extends Node3D`
    - `signal part_changed(part: BossPart)` — part got a new problem after a hit (level re-tags it)
    - `signal part_destroyed(part: BossPart)` — arm gone (level forgets it)
    - `signal parry_started(part: BossPart)`
    - `signal parry_ended(part: BossPart, success: bool)`
    - `signal defeated`
    - `func setup(config: Dictionary, player: Node3D, rng: RandomNumberGenerator) -> void` — config keys: `height` (3.6), `level` (problem level for parts, shifted by `Settings.MATH_SHIFT` and clamped like `_spawn`), `parry_level` (1), `attack_every` (8.0; ×0.75 on Hard)
    - `var health: BossHealth`, `var parts: Dictionary` (StringName → BossPart, keys left/right/torso), `var parry: BossPart` (null when none)
    - `func on_part_hit(part: BossPart, big: bool) -> void`
    - `func fail_parry() -> void` — ends running parry as failed (emits `parry_ended(part, false)`)
- Behavior:
  - Model: instance GLB, scale so its AABB height == `height`, face the player, play `idle_loop`; corruption overlay with tint `[1.0, 0.2, 0.1]` on all meshes; red OmniLight like `Enemy._ready`.
  - Anchors: BoneAttachment3D on `LeftHand`, `RightHand`, `Chest`.
  - Hit on arm/torso: `health.hit(part)`, glitch burst at part, flash; if part still alive → new problem, emit `part_changed`; if arm died → add shoulder bone to `ArmHider.hidden`, big burst, emit `part_destroyed`, emit `part_changed` for torso (its HP changed); if `health.dead()` → collapse tween (scale y → 0), emit `defeated`.
  - Attack: Timer `attack_every`; on timeout, if no parry running and an arm is alive: random alive arm, play `aim`, create parry BossPart on that arm's hand anchor with `SimplifyProblem.generate(parry_level)`, start deadline `Settings.approach_time / 3.0`, emit `parry_started`. Parry part `destroy()` → success: play `ready_loop`→`idle_loop`, emit `parry_ended(part, true)`. Deadline → lunge tween toward player (0.6 m, 0.25 s, back), emit `parry_ended(part, false)`. Arm destroyed during its parry → `parry_ended(part, true)`. No attacks once both arms are gone.

  - Tags: `BossPart.label() -> String` gives the tag title: `"ĽAVÁ RUKA ●●○"`, `"TRUP ●●●●○○"`, `"PRAVÁ RUKA ●○"` (● = HP left, ○ = lost) and `"ODRAZ · %d s"` with the seconds left for the parry. `EnemyTag` (`scripts/ui/enemy_tag.gd`): if `enemy is BossPart`, set `_title.text = enemy.label()` each `_process`, and use red `Color(1.0, 0.3, 0.25)` instead of `TARGET` for the parry.

- [ ] **Step 1:** Write `arm_hider.gd`, `boss_part.gd`, `boss.gd` per the interfaces and the `EnemyTag` change.
- [ ] **Step 2:** `--headless --path . --import` and `test_math` → no parse errors, `chyby: 0`.

### Task 4: Level integration, data, test

**Files:**
- Modify: `scripts/level/tutorial_level.gd` (`_on_arrived`, `_next_stop`, `_wrong`, `_update_objective`, new `_start_boss`, `_unhandled_input`; remove the `ride` branch from `_ride_elevator` added in commit `30f47f1`)
- Modify: `data/level_1_boss.json`, `PRIBEH.md`
- Modify: `tests/smoke_test.gd`

**Interfaces:**
- Consumes: `Boss` signals and API (Task 3).
- Data: final stop
  ```json
  {"go_say": "Operátorka: Dvere arény sa otvárajú. Toto je strážca hangára.",
   "open_door": true, "path": [[15, 14.5], [15, 19.5]], "look": [14, 23],
   "say": "STRÁŽCA HANGÁRA · A ľavá ruka · W trup · D pravá ruka", "waves": [],
   "boss": {"at": [14, 23], "height": 3.6, "level": 2, "parry_level": 1, "attack_every": 8.0,
            "win_say": "Operátorka: Strážca padol. Prvá časť kľúča je tvoja."}}
  ```
  Remove top-level `"exit"`, `"exit_say"` (no longer used), `"ride"` from `"elevator"` (kept only to build the door). `result_title` → `"STRÁŽCA HANGÁRA PORAZENÝ"`, `par_time` → 150. Intro text: mention A/W/D and parry.
- Level behavior:
  - `_next_stop`: if stop has `open_door` → `Audio.sfx("door")`, await `builder.set_door_open(true).finished` before walking. `_on_arrived`: if `open_door` → close door (not awaited); if stop has `boss` → `_start_boss(stop["boss"])` instead of `_next_wave()`. If stops run out and `_data` has no `"exit"` → `_finish(true)`.
  - `_start_boss`: instance Boss under `enemies_root` at `builder.to_world(at)`, add the three parts to `_alive` + `hud.add_tag`, select torso. `part_changed` → `hud.remove_tag` + `hud.add_tag` (+ `hud.set_target(target)`); `part_destroyed` → `_forget(part)`; `parry_started` → remember `_return_target = target`, add parry to `_alive`, tag, `_select(parry)`, log red line "útok! skráť zlomok a odraz ho"; `parry_ended` → `_forget(parry)`, on fail `_lose_cell()` + `_glitch_screen()` + log, then `_select(_return_target if still alive else torso)`; `defeated` → log `win_say`, `_finish(true)`.
  - `_wrong`: if target is the parry part → `boss.fail_parry()` and skip the separate `_lose_cell()` there (fail path already takes the cell) — exactly one cell per failed parry.
  - `_unhandled_input`: physical KEY_A / KEY_W / KEY_D → `_select(part)` when `_boss` exists and that part is alive; mark handled.
  - `_update_objective`: during the boss, `"%s · strážca: trup %d / %d"` from `health.torso` / `3 * per_part`.
- Smoke test additions (inside the main loop, when `level._boss != null`):
  - First time: wait for `level._boss.parry != null`, `_shot("11_parry")`, let it expire, `_check` cells dropped by exactly 1.
  - Press KEY_D → `_check(level.target == level._boss.parts[&"right"])`.
  - After a parry ends, `_check` that the target is back on the previously selected part.
  - `_shot("12_arm_lost")` after the first arm dies; at the end `_check(level._boss.health.dead())`.
  - In the existing loop skip the `05_enemy_close` / `09_heavy` distance waits for `BossPart` targets.

- [ ] **Step 1:** Add the smoke checks above.
- [ ] **Step 2:** Run smoke with `ZK_LEVEL=res://scenes/levels/level_1_boss.tscn` → fails (no boss).
- [ ] **Step 3:** Implement level changes and data.
- [ ] **Step 4:** Run `test_math` (0 failures) and smoke for `level_1_boss` normal, `ZK_ASSIST=1`, and Hard (set via Settings in the test env if supported, else Normal only and say so); look at `11_parry`, `12_arm_lost`, `10_result`. Also run smoke for `level_1` (door code path shared with the Hangár elevator).
- [ ] **Step 5:** Update `PRIBEH.md` boss section (súboj: ruky, trup, parry, klávesy A/W/D). Report; commit only when the user asks.
