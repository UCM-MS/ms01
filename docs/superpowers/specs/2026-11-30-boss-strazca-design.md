# Boss Strážca hangára – návrh

Vetva `feature/boss-strazca` (skúšobná, ak sa súboj nebude páčiť, zahodí sa).

## Zámer
Koniec sekcie 1 (Základy, krátenie) má skutočný súboj s veľkým mechom v aréne `z` levelu
`level_1_boss`, nie len príchod do arény. Hráč si sám volí, čo útočí, a musí odrážať útoky.

## Pravidlá (od používateľa)
- N = počet zásahov na časť: Easy 2, Normal 2, Hard 3.
- Ľavá ruka N HP, pravá ruka N HP, trup 3N HP. Zničená ruka uberie trupu N.
  Poradie ruka → ruka → trup je teda vždy N + N + N zásahov.
- Zásah = správne skrátený zlomok na zvolenej časti.
- Parry: mech sa napráhne, objaví sa zlomok s odpočtom. Vyriešiš včas = útok odrazený.
  Nestihneš alebo zle = **stratíš článok batérie** (3 články, potom prehra).
- Súboj nemá časový limit: mech útočí stále dookola, kým hráč nezačne útočiť a nevyhrá.

## Prístup (zvolený: 1)
1. **Časti bossa sa správajú ako nepriatelia** (zvolené). Nový `boss.gd` postaví mech,
   ruky a trup sú `BossPart` (podtrieda `Enemy`): majú `problem`, štítok, HP. Písanie odpovedí,
   koleso, štítky, batéria, UCM Blaster a hodnotenie ostanú bez zmeny.
2. Samostatný skript boss levelu dedený z `tutorial_level.gd` – zamietnuté, kopíroval by vlny a koniec.
3. Samostatná scéna s vlastným HUD – zamietnuté, druhá kópia celej odpovednej logiky.

## Návrh
- **Model:** LIFTLINE Mech Squad `frame_heavy.glb` (🔴, len do hry; záznam v `CREDITS.txt`),
  do `assets/models/liftline/`. Klipy `idle_loop`, `ready_loop`, `aim`. Ruka „odpadne“ zmenšením
  kosti `LeftShoulder`/`RightShoulder` na nulu + glitch výbuch. Prekryv `corruption` ako nepriatelia.
- **Data:** v `level_1_boss.json` zastávka s kľúčom `"boss"` namiesto `"waves"` (pozícia, výška,
  úroveň príkladov, interval útoku). Dvere arény sa za hráčom zatvoria, súboj začne, po smrti trupu
  `_finish(true)` (výsledok „STRÁŽCA HANGÁRA PORAZENÝ“).
- **Voľba časti (moje rozhodnutie):** ← ľavá ruka, ↑ trup, → pravá ruka; Tab cyklí ako doteraz.
  Číselné klávesy nie, tie píšu odpoveď.
- **Parry (moje rozhodnutie):** každých ~8 s (Hard kratšie) sa živá ruka napráhne. Parry zlomok
  sa stane cieľom, odpočet je `Settings.approach_time` / 3. Po odraze sa cieľ vráti na zvolenú časť.
  Bez rúk už mech neútočí. Parry nedáva zásah, len chráni (a počíta sa do série pre UCM Blaster).
- **Zlá odpoveď** pri útoku: článok, ako doteraz. **UCM Blaster** = 1 zásah zvolenej časti.
- **HUD:** štítok nad každou časťou ukazuje zlomok a HP (napr. `●●○`), parry štítok červený s odpočtom.

## Mimo rozsahu
Kroková mechanika „zlomok na hrudi sa kráti po krokoch“ z `PRIBEH.md`, animácia útoku z balíka
(nemá ju, útok je procedurálny náklon), bossovia ďalších sekcií.

## Necháva sa na implementáciu
Presné časy, farby, svetlá, zvuky z existujúcich `Audio.sfx`, rozloženie štítkov.
