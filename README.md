# Fraktality

Hráč je opravárska jednotka R-7. Výpočtové jadro stanice sa rozpadlo a robot ho prepočítava späť
do poriadku. Hrá sa z pohľadu prvej osoby v štýle Doom 64, s pixelovým obrazom a neónovým svetlom.
Podklad je dokument *Fraktality – analýza hry* z 12. 11. 2026.

## Spustenie

1. Godot 4.7 (štandardná verzia, nie .NET).
2. V Project Manageri zvoľ **Import** a vyber `project.godot`.
3. Stlač **F5**.

## Čo je hotové: Tutoriál 1, Krátenie zlomkov

- Úvodná obrazovka so 4 stranami a príkladmi krátenia (analýza, kap. 3).
- Level so 3 zastávkami a 8 nepriateľmi. Hráč ide ďalej, až keď porazí všetkých na zastávke.
  Prví dvaja nepriatelia majú nápovedu („vydeľ číslom 2“).
- Batéria s 3 článkami. Zlá odpoveď ubere článok (ERROR, glitch obrazu, iskra, zvuk bzzt).
  Pri poslednom článku obraz nebliká.
- Keď sa robot dotkne hráča, ubere článok, zmizne a príde nový s iným príkladom.
- Neskrátená odpoveď (napr. 2/4 namiesto 1/2) a neplatný zápis článok neuberú, hra len poradí.
- **UCM Blaster 9000:** po 3 správnych odpovediach za sebou sa zdvihne v ľavej ruke.
  Stlač **Q** a aktuálny cieľ je zničený. Chyba alebo dotyk robota nabíjanie vynuluje.
- Nastavenia: Easy (45 s), Normal (30 s), Hard (20 s) a posuvník času, za ktorý k tebe robot
  dôjde (10–90 s). Ukladajú sa medzi spusteniami.
- Binárne hlášky robota v logu, občas aj easter egg 101 = 5.

## Ovládanie

| Kláves | Akcia |
| --- | --- |
| číslice a `/` | odpoveď (funguje aj slovenská klávesnica) |
| Enter | výstrel |
| Q | UCM Blaster (keď je nabitý) |
| Tab | ďalší cieľ |
| Backspace | oprava |
| Esc | pauza |

## Ako to vyzerá a prečo

- Celý 3D obraz sa kreslí v rozlíšení 426 × 240 a shader `assets/shaders/pixelate.gdshader`
  mu zníži počet farieb s ditheringom. Postava, zbrane aj svet sú preto pixelové rovnako.
- Paleta sveta je odvodená od hlavného robota: čierny kov, červené a azúrové svetlá.
- Nepriatelia sú ten istý model robota s prekryvom „korupcie“ (`assets/shaders/corruption.gdshader`).
  V príbehu sú to poškodené opravárske jednotky.
- Pravá ruka s kanónom je poskladaná z jednoduchých tvarov v `scripts/player/player_rig.gd`,
  lebo na ňu zatiaľ nie je model. Keď ho budete mať, stačí ho tam vymeniť.

## Štruktúra

| Priečinok | Obsah |
| --- | --- |
| `data/tutorial_1.json` | úvodné strany, mapa, zastávky, vlny, nepriatelia |
| `scripts/level` | stavba levelu z mapy, priebeh tutoriálu |
| `scripts/player` | hráč, ruky, streľba, UCM Blaster |
| `scripts/enemy` | nepriateľ |
| `scripts/math` | zlomky, príklady na krátenie, štatistiky |
| `scripts/ui` | HUD, batéria, pole na odpoveď, menu |
| `tools` | generovanie textúr a zvukov (Python) |
| `tests` | test matematiky a automatický prechod hrou |

## Testy

```bash
godot --headless --path . --script res://tests/test_math.gd
```

```bash
godot --path . res://tests/smoke_test.tscn
```

## Licencie

Model UCM Blastera má licenciu CC BY 4.0, autora treba uviesť v hre aj pri odovzdaní.
Všetky zdroje sú v [CREDITS.txt](CREDITS.txt). Model robota vygeneroval tím, pri ňom ešte treba
doplniť názov použitého generátora.
