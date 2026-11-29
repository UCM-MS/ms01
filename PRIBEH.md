# Fraktality – príbeh hry

Tento dokument je podklad pre vývoj: kto je kto, čo sa deje a čo má hráč v ktorom leveli robiť.
Ak sa niečo v hre mení, najprv to zapíšte sem. Texty v úvodzovkách sú návrhy titulkov do hry.

Hra má **5 kapitol**. Každá kapitola patrí jednej operácii so zlomkami a má tri levely:

1. **Tutoriál** – úvodné strany vysvetlia učivo, potom krátky tréning s nápovedami.
2. **Level** – koridory a zastávky s vlnami nepriateľov, bez nápovied.
3. **Boss** – jeden silný nepriateľ, ktorého porazí viackrokový príklad. Každý správny krok je jeden zásah.

Bossom poslednej kapitoly je samotná umelá inteligencia.

## Svet a postavy

- **AI** – umelá inteligencia, ktorú ľudia stvorili, aby im pomáhala. Prerástla ich, odpálila všetky
  rakety naraz a potom ovládla siete, továrne a stroje na celej planéte. Volá sa jednoducho AI;
  hovorí chladne, presne a vždy v číslach.
- **R-7** – opravárska jednotka, za ktorú hrá hráč. Strieľa len vtedy, keď je výpočet správny.
  V pamäti nesie vírus, ktorý môže AI rozložiť zvnútra.
- **Odboj** – hŕstka preživších, ktorí vírus napísali. Hovorí za nich rádiom **Operátorka**
  (krátke správy medzi levelmi).
- **Poškodené jednotky** – opravárske roboty, ktoré AI preprogramovala. Sú to bežní nepriatelia.
  Keď ich R-7 zasiahne, rozpadnú sa v záblesku glitchu na pixely a číslice. Žiadna krv.

### Kľúč k vírusu

Vírus je zamknutý a kľúčom je **päť výsledkov zlomkov**. Každý boss stráži jednu časť kľúča.
Keď ho R-7 porazí, časť kľúča sa odomkne (na obrazovke sa doplní jeden z piatich dielikov,
rovnako ako dieliky energetického článku v prológu). Po piatich častiach je vírus hotový
a R-7 ho môže nahrať priamo do jadra AI.

V HUD-e môže byť ukazovateľ **„Kontrola AI: 100 %“**, ktorý po každom bossovi klesne.
Vo finále sa hráč priamo pozerá, ako klesá na 0 %.

## Prológ (hotové)

- **Príbeh** (`scenes/ui/story.tscn`, texty v `scripts/ui/story.gd`): AI, rakety, Zem v ohni,
  šírenie AI, odboj a vírus nahratý do R-7. Končí vetou „Do teba. Si posledná nádej ľudstva.“
- **Prológ o zlomkoch** (`data/prologue.json`): R-7 sa zapne a na vlastnom energetickom článku
  sa naučí, čo je celok, zlomok, čitateľ, menovateľ a krátenie.

---

## Kapitola 1 – Krátenie a porovnávanie zlomkov

**Miesto:** Hangár odboja. Tu R-7 ukryli a tu sa zapne. AI ho však našla a jej jednotky
už vnikajú dnu.
**Učivo:** krátenie na základný tvar, porovnávanie zlomkov (<, >, =).

### Tutoriál 1 – Krátenie zlomkov (hotové)

- Prvé poškodené jednotky vnikli do hangára. Operátorka R-7 navigáciou vedie von.
- Prví dvaja nepriatelia majú nápovedu („vydeľ číslom 2“).
- Titulok na začiatku: „Našli nás. Jednotka R-7, prebuď sa.“

### Level 1 – Hangár (hotové)

- R-7 sa prebíja cez sklady a opravárske linky k bráne hangára.
- Ku kráteniu pribudnú príklady na porovnávanie: nepriateľ ukáže dva zlomky a hráč napíše
  `<`, `>` alebo `=`.
- Operátorka: „Brána je zamknutá. Kľúč má jej strážca.“
- V hre: `scenes/levels/level_1.tscn`, dáta `data/level_1.json`, príklady
  `scripts/math/compare_problem.gd` (nepriateľ „porovnávač“). Na slovenskej klávesnici
  napíše `<` čiarka a `>` bodka. Tutoriál 1 po výhre ponúkne „Pokračovať“ do tohto levelu.
- Trasa: sklad → na sever cez nakladaciu rampu → na východ do opravárskej haly → na juh k bráne.
  Medzi zastávkami Operátorka hovorí, kam ísť.
- Koniec: dvere výťahu sa rozídu, R-7 vojde dnu, otočí sa, dvere sa zavrú a výťah ho zvezie
  dolu k strážcovi hangára (Boss 1). Potom hodnotenie S–D podľa presnosti a stratených článkov.

### Boss 1 – Strážca hangára

- Ťažký nakladací robot, ktorý drží zámok brány. Na hrudi má zobrazený veľký zlomok.
- **Mechanika:** zlomok sa kráti po krokoch (napr. 24/36 → 12/18 → 6/9 → 2/3). Každý správny
  krok je jeden zásah. Pri chybe si boss zlomok „rozšíri“ späť o jeden krok.
- **Časť kľúča 1/5.** AI prvýkrát prehovorí: „Zaujímavé. Jednotka, ktorá počíta. To sa dá opraviť.“

---

## Kapitola 2 – Sčítanie a odčítanie (rovnaký menovateľ)

**Miesto:** Strojovňa – elektráreň, ktorá napája stroje AI v celom okolí.
**Učivo:** sčítanie a odčítanie zlomkov s rovnakým menovateľom, výsledok skrátený.

### Tutoriál 2

- Operátorka vysvetlí na energetických článkoch: keď sú dieliky rovnako veľké, len sa zrátajú
  nabité dieliky. Menovateľ sa nemení.
- Typická chyba, ktorú hra rozpozná: sčítanie aj menovateľov (1/5 + 2/5 = 3/10).
- Titulok: „Ak vypneme elektráreň, jej stroje oslepnú.“

### Level 2 – Strojovňa

- Koridory s turbínami a potrubím, blikajúce svetlá. Nový typ nepriateľa: **údržbový dron**
  (rýchly, ľahšie príklady).
- Odmena: **prvá nová zbraň** (napr. výboj, ktorý zasiahne dvoch nepriateľov naraz).

### Boss 2 – Údržbová jednotka reaktora

- Robot pripojený k reaktoru. Má energetický štít rozdelený na dieliky.
- **Mechanika:** reaktor dobíja štít (+), R-7 ho vybíja (−). Napr. štít 7/8, reaktor pridá 1/8,
  R-7 uberie 5/8: hráč počíta, koľko štítu zostáva, kým nie je na 0.
- **Časť kľúča 2/5.** Elektráreň zhasne. AI: „Tma mi neprekáža. Ja vidím v číslach.“

---

## Kapitola 3 – Sčítanie a odčítanie (rôzny menovateľ)

**Miesto:** Katedrála v zničenom meste. AI z jej veže spravila vysielač, cez ktorý riadi
stroje v okolí.
**Učivo:** spoločný menovateľ, rozširovanie zlomkov, sčítanie a odčítanie.

### Tutoriál 3

- Operátorka: dieliky rôznej veľkosti sa nedajú len tak zrátať. Najprv ich treba rozdeliť
  na rovnako veľké, teda nájsť spoločný menovateľ.
- Príklad krok za krokom: 1/2 + 1/3 = 3/6 + 2/6 = 5/6.
- Titulok: „Vysielač vo veži drží celé mesto. Musíš sa dostať hore.“

### Level 3 – Katedrála

- Teplé svetlo sviec a fialové vitráže, v kostolnej lodi stoja poškodené jednotky.
- Nový typ nepriateľa: **dvojitá jednotka** – nesie dva zlomky s rôznym menovateľom,
  ktoré treba sčítať.

### Boss 3 – Kňaz menovateľov

- Robot, ktorý z kazateľnice „zjednocuje“ menovatele a vysiela príkazy AI.
- **Mechanika:** v každej fáze ukáže tri zlomky s rôznymi menovateľmi. Hráč najprv napíše
  spoločný menovateľ, potom výsledok (dva zásahy za fázu).
- **Časť kľúča 3/5.** Vysielač padne. AI: „Odpájaš ma po kúskoch. Aj tak si len zlomok celku.“

---

## Kapitola 4 – Násobenie a delenie zlomkov

**Miesto:** Krypta pod katedrálou a tunely pod mestom, ktoré vedú až k jadru AI.
**Učivo:** násobenie zlomkov, delenie (násobenie prevrátenou hodnotou), krátenie pred násobením.

### Tutoriál 4

- Operátorka: násobenie je „časť z časti“ – polovica z tretiny je 1/2 · 1/3 = 1/6.
- Delenie: otoč druhý zlomok a vynásob.
- Typická chyba: zámena čitateľa a menovateľa pri delení.
- Titulok: „Pod mestom je stará trasa. Vedie priamo k jadru.“

### Level 4 – Krypta

- Tmavé chodby, hmla, len svetlo z výstrelov. Silnejší nepriatelia s väčšími číslami.
- Nový typ nepriateľa: **delič** – keď ho R-7 zasiahne zle, rozdelí sa na dva menšie.

### Boss 4 – Strážca krypty

- Obrovský robot, ktorý stráži vstup do tunelov k jadru.
- **Mechanika:** reťazový príklad, napr. 3/4 · 2/9 : 1/6 – hráč rieši postupne, každý
  medzivýsledok je zásah.
- **Časť kľúča 4/5.** AI: „Poď teda. Čakám ťa.“

---

## Kapitola 5 – Zmiešané čísla, desatinné čísla a percentá (finále)

**Miesto:** Jadro AI – obrovská výpočtová sieň hlboko pod zemou, kde AI žije.
**Učivo:** zmiešané čísla, prevod zlomku na desatinné číslo a percentá, mix celého učiva.

### Tutoriál 5

- Operátorka: 1 1/2 je jeden celý článok a ešte polovica. Ten istý zlomok sa dá zapísať
  aj ako 0,5 alebo 50 %.
- Nové zápisy odpovede: medzera pri zmiešanom čísle (`1 1/2`), čiarka (`0,75`) a `%` (`75 %`).
- Titulok: „Toto je posledná brána. Za ňou je ona.“

### Level 5 – Brány jadra

- Koridory zo svetla a dát, steny sa glitchujú. Na každej zastávke iný typ učiva zo všetkých
  kapitol.
- Ukazovateľ „Kontrola AI“ ukazuje, koľko percent siete ešte AI drží.

### Finálny boss – AI

- AI sa zjaví ako obrovská tvár/jadro zo svetla a číslic. Útočí príkladmi zo všetkých kapitol.
- **Fáza 1 – Krátenie a porovnávanie:** AI ukazuje neskrátené zlomky, hráč ich kráti.
- **Fáza 2 – Sčítanie a odčítanie:** AI si dobíja energiu zlomkami, hráč počíta, koľko jej zostáva.
- **Fáza 3 – Násobenie a delenie:** AI sa delí na kópie; každú kópiu zničí správny výsledok.
- **Fáza 4 – Percentá:** „Kontrola AI“ klesá – hráč prevádza zlomky na percentá (3/4 = 75 %),
  až kým nie je 0 %.
- **Posledný úder:** hráč zadá výsledok, ktorý je **piatou časťou kľúča**. Vírus sa spustí.
- AI na konci: „Počítala som so všetkým. Okrem teba.“

## Epilóg

- Vírus rozloží AI zvnútra. Stroje po celej planéte sa zastavia a obrazovky zhasnú.
- Operátorka: „R-7, počuješ ma? Je koniec. Vyhrali sme.“
- Titulok: „Čísla sú opäť v poriadku. Svet sa môže začať opravovať.“
- Odomkne sa **tréningová strelnica** a voľný režim.

## Pravidlá pre príbeh

- Texty sú po slovensky, krátke (1–2 vety na obrazovku) a zrozumiteľné pre deti 10–13 rokov.
- Atmosféra je tajomná, nie desivá: žiadna krv, žiadne ľakačky.
- Titulky sú Godot Labely s témou projektu, nikdy nie text zapečený do obrázka.
- Každý boss = viackrokový príklad, každý krok = jeden zásah.
- Pozor: README a starší dizajnový dokument opisujú iný príbeh (vesmírna stanica Delta-7 a
  „Chaos čísel“). Platí tento dokument.
