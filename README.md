# Fraktality

Hra učí základy zlomkov pri opravách systémov kolonizačnej lode. Hráč v úlohe jednotky R-7
rozdeľuje články, skladá nabitie a nastavuje meradlá. V kampani môže zlomky precvičovať
v súbojoch s robotmi, ktorých preprogramovala umelá inteligencia OPTIMUM.
Príbeh je v [PRIBEH.md](PRIBEH.md).

Tím MS01: Martin Záhorák (Scrum Master, herný dizajn), Tobias Lehen (programovanie),
Simona Hamárová (grafika), Jakub Kerúľ (herný dizajn, hudba).

## Spustenie

1. Godot 4.5 alebo novší, štandardná verzia (nie .NET). Overené v Godot 4.7.2.
2. V Project Manageri zvoľ **Import** a vyber `project.godot`.
3. Stlač **F5**. Pri prvom otvorení Godot chvíľu importuje modely a textúry.

## Ako hra učí

**Uč sa zlomky** v hlavnom menu otvorí dielňu. Päť tém vedie od rovnakých dielikov cez
skladanie zlomkov a číselnú os po porovnávanie a rovnakú hodnotu. Každá téma má ukážku,
spoločný tréning a dve samostatné úlohy. Pri chybe dielňa poradí a v samostatnej úlohe ponúkne
nový príklad. Dielňa nemá časový limit a pri návrate pokračuje od poslednej úlohy.

V základni má každá téma jeden terminál s **lekciou**, **praxou** a **arkádou**.
Prax a arkáda sa odomknú po lekcii. Kampaň sa začína po dielni a lekcii o krátení.
Misie sa ďalej otvárajú podľa výhier a lekcií príslušnej sekcie.

Pri zlej odpovedi hra ukáže zadanie aj celý postup (napríklad „3 a 15 sa dajú obe vydeliť
číslom 3 …“) a nepriateľ dostane nový príklad, aby sa výsledok nedal len opísať. Neskrátený
tvar (2/4 namiesto 1/2) sa neráta ako chyba, hra len napíše „SKORO“. Výsledková obrazovka
ukáže riadok **Zopakuj si** s poslednými chybami a správnym výsledkom.

## Čo je v hre

- **Hlavné menu** s priamym vstupom do dielne, základne a kampane. Animovaný príbeh sa otvára
  z ponuky kampane.
- **Základňa R-7** s vyhliadkovou stenou na planétu a hmlovinu, dielňou napravo, tréningovými
  terminálmi naľavo a výťahom ku kampani pri vstupe. Návod je v ponuke počas pauzy.
- **Kampaň**: 4 sekcie po 3 misiách.

| Sekcia | Opakovanie | Level | Boss |
| --- | --- | --- | --- |
| 1 Základy (krátenie) | Kalibrácia | Hangár | Strážca hangára |
| 2 Porovnávanie | Kryosklad | Kryopaluba | Strážca kryokomôr |
| 3 Sčítanie | Náraz | Trup lode | Centrálny reaktor |
| 4 Odčítanie | Zásoby | Kyslíková stanica | Strážca zásob |

- **Batéria s 3 článkami** namiesto životov. Zlá odpoveď alebo dotyk robota ubere článok
  (ERROR, glitch obrazu, iskra, zvuk). Robot, ktorý je o chvíľu pri R-7, bliká načerveno.
- **UCM Blaster 9000**: 3 správne odpovede za sebou ho nabijú, klávesom Q zničí cieľ.
- **Bossovia** sa porážajú po častiach a ich útoky treba odraziť príkladom. Majú kontrolné
  body, boss 3 aj časový limit MELTDOWN.
- **Hodnotenie** S až D za presnosť, čas a články batérie; P, keď sú všetky známky S
  (na rozcestí len po najťažšej ceste a nie v študentskom režime).
- **Fraktálové laboratórium**: ako rastú fraktály (trojuholník, vločka, strom) a súvis
  s krátením zlomkov.

## Ovládanie

**V misii**

| Kláves | Akcia |
| --- | --- |
| číslice a `/` | odpoveď, napríklad `3/4` (funguje aj slovenská klávesnica) |
| `,` a `.` | znaky `<` a `>` pri porovnávaní (`=` sa píše priamo) |
| Enter | výstrel |
| Backspace | oprava |
| Tab | ďalší cieľ |
| Q | UCM Blaster (keď je nabitý) |
| Esc | pauza (pokračovať alebo späť do menu) |

S **asistenciou** sa nepíše: odpoveď sa vyberá na kolese šípkami a Enterom alebo číslom.

**Inde**

| Kde | Ovládanie |
| --- | --- |
| Základňa | WASD alebo šípky = chôdza, myš = rozhliadanie, E = terminál, Esc = menu |
| Dielňa | klik alebo Tab / šípky a Enter = výber a potvrdenie, Esc = späť |
| Lekcia | 1–4 alebo šípky a Enter = voľba, Enter = ďalej, Esc = preskočiť |
| Prax | Enter = potvrdiť, Esc = späť do základne |
| Arkáda | medzerník, šípka hore alebo klik = vzlet, Esc = späť |
| Príbeh | Enter alebo klik = ďalej, Esc = preskočiť |

## Nastavenia

- **Easy / Normal / Hard**: čas, za ktorý robot dôjde k R-7 (dá sa doladiť posuvníkom
  10–90 s), náročnosť príkladov a počet možností na kolese.
- Hlasitosť hudby a efektov.
- **Asistencia**: výber odpovede z možností namiesto písania.
- **Študentský režim**: roboty stoja a čas nemá limit.
- Vymazanie postupu. Nastavenia aj postup sa ukladajú medzi spusteniami.

## Na testovanie a hodnotenie

V základni stoj pri kovovej skrinke a stlač **T** (v hre na to nie je nápoveda). Otvorí sa
terminál na kódy:

- `unlockall` označí všetky lekcie za hotové a otvorí všetky misie,
- `godmode` vypne strácanie článkov a blaster je stále nabitý (neukladá sa); potom kód
  `4477` v misii zničí aktuálny cieľ.

## Ako to vyzerá a prečo

- Celý 3D obraz sa kreslí v rozlíšení 426 × 240 a shader `assets/shaders/pixelate.gdshader`
  mu zníži počet farieb s ditheringom, takže postavy, zbrane aj svet sú pixelové rovnako.
  Vesmír za oknami presvitá v plnom rozlíšení.
- Paleta je odvodená od hlavného robota: čierny kov, červené a azúrové svetlá.
- Nepriatelia sekcie 1 sú ten istý model robota s prekryvom „korupcie“
  (`assets/shaders/corruption.gdshader`); ďalšie sekcie majú vlastné modely.

## Štruktúra

| Priečinok | Obsah |
| --- | --- |
| `data/` | levely, bossovia a opakovania (`level_*.json`), základňa, prológ, lekcie (`lessons/`) |
| `scripts/core` | kampaň a ukladanie postupu, nastavenia, zvuk |
| `scripts/level` | stavba levelu z mapy a dielov, priebeh misie, základňa, zábery (náraz, prielez) |
| `scripts/player` | R-7: pohyb, ruky, streľba, UCM Blaster |
| `scripts/enemy` | nepriatelia, bossovia a ich časti |
| `scripts/math` | zlomky a generátory príkladov (krátenie, porovnávanie, operácie) |
| `scripts/ui` | HUD, menu, koleso odpovedí, lekcie, prax, arkáda, príbeh, laboratórium |
| `assets/`, `audio/` | modely, textúry, shadery, efekty, zvuky |
| `tools/` | generovanie textúr a zvukov (Python) |
| `tests/` | automatické testy |
| `docs/` | review hry a návrh súboja so strážcom |

## Testy

Matematika (bez okna):

```bash
godot --headless --path . --script res://tests/test_math.gd
```

Prechod hrou ako hráč: menu, dielňa, príbeh, základňa, tréningové terminály a prvá misia až po výsledky.
Potrebuje okno; premenná `ZK_SHOT_DIR` uloží screenshoty, `ZK_LEVEL`, `ZK_LOSE`,
`ZK_ASSIST` a ďalšie sú opísané na začiatku `tests/smoke_test.gd`.

```bash
godot --path . res://tests/smoke_test.tscn
```

Interaktívne ukážky v lekciách (krátenie, rozširovanie, porovnávanie) so zlými aj správnymi
voľbami:

```bash
godot --path . res://tests/lesson_demo_test.tscn
```

### Pilot dielne s deťmi

Pri 6–8 začiatočníkoch vo veku 10–12 rokov sleduj, či nájdu dielňu a zvládnu prvú opravu
bez vysvetlenia ovládania. Pred hrou, hneď po hre a približne o týždeň daj každému jednu
z nasledujúcich sád. Priprav prázdne pásiky a osi s označenými koncami 0 a 1.
Nech dieťa pri posledných dvoch úlohách ukáže alebo vlastnými slovami vysvetlí postup.

| Úloha | Pred hrou | Po hre | O týždeň |
| --- | --- | --- | --- |
| Rozdeľ pásik spravodlivo | 3 diely | 4 diely | 2 diely |
| Postav zlomok z rovnakých dielov | 4/5 | 5/7 | 3/7 |
| Umiestni zlomok na os | 2/7 | 5/6 | 5/8 |
| Porovnaj rovnaké celky | 2/7 a 2/5 | 1/4 a 1/6 | 3/6 a 3/7 |
| Ukáž rovnakú hodnotu | 1/5 a 2/10 | 3/5 a 6/10 | 2/5 a 4/10 |

Pri každej úlohe zaznač správne samostatné riešenie, nesprávne riešenie alebo prázdnu odpoveď.
Chybu v ovládaní zaznač samostatne. Opakovaná ťažkosť je podnet na úpravu lekcie.

## Čo ešte nie je hotové

- Sekcie 5 Násobenie a 6 Finále sú v kampani zamknuté; v základni je zatiaľ len lekcia
  a prax násobenia.
- Soundtrack od Jakuba (Sh4D) je v `audio/music`. Menu, základňa a štyri sekcie kampane majú vlastné skladby. Súboje so strážcami a časovaný MELTDOWN používajú samostatné skladby. Výhra a prehra prehrajú krátku jednorazovú znelku.
- Pri niektorých assetoch v `CREDITS.txt` treba doplniť autora, zdroj alebo licenciu.

## Licencie

Všetky zdroje sú v [CREDITS.txt](CREDITS.txt). Viacero modelov má licenciu CC BY 4.0, takže
ich autorov treba uviesť v hre aj pri odovzdaní. Robota tím nakreslil v Pixel Studio a na
3D model ho previedol nástrojom TRELLIS.
