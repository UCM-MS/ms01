# Fraktality – príbeh hry „Optimum“

Tento dokument je podklad pre vývoj: kto je kto, čo sa deje a čo má hráč v ktorom leveli robiť.
Ak sa niečo v hre mení, najprv to zapíšte sem. Texty v úvodzovkách sú návrhy titulkov do hry.

Hra má **6 sekcií**, jednu za každý výklenok základne (lekciu). Každá sekcia má tri levely:

1. **Opakovanie** – krátky level, ktorý zopakuje učivo z lekcie v základni (bez dlhého výkladu).
2. **Level** – koridory a zastávky s vlnami nepriateľov, bez nápovied.
3. **Boss** – strážca sekcie. Zatiaľ je to bežný level; mechanika bossa (viackrokový príklad,
   každý správny krok = jeden zásah) príde neskôr.

Zoznam misií (`scripts/ui/mission_grid.gd`) ukazuje všetkých 18 misií v mriežke 6 × 3; misie, ktoré ešte nie sú
hotové, sú zástupné dlaždice s názvami z `Campaign.SECTIONS`.

Levely sekcie sa odomknú, až keď hráč dokončí lekciu tej sekcie v základni
(`Campaign.unlocked` v `scripts/core/campaign.gd`). Vnútri sekcie sa levely otvárajú postupne.

| # | Sekcia (výklenok) | Miesto | Učivo |
|---|---|---|---|
| 1 | Základy | loď · hangár | čo je zlomok, krátenie |
| 2 | Porovnávanie | loď · kryopaluba | porovnávanie |
| 3 | Sčítanie | loď · náraz meteoritu, trup, reaktor | sčítanie zlomkov |
| 4 | Odčítanie | loď · zásobovacia paluba, kyslíková stanica | odčítanie zlomkov |
| 5 | Násobenie | loď · továreň na roboty | násobenie zlomkov |
| 6 | Finále | loď · jadro OPTIMUM | mix celého učiva (bez delenia) |

## Svet a postavy

- **Kolonizačná loď** – letí s ľudstvom k novej planéte. Väčšina kolonistov spí v kryokomorách.
- **OPTIMUM** – umelá inteligencia, ktorá loď riadi. Má jedinú úlohu: dopraviť ľudí v bezpečí.
  Vypočítala, že najväčším rizikom pre ľudí sú ľudia, lebo robia chyby. „Pre ich bezpečnosť“
  ich zamkla v kryokomorách a v kajutách a opravárske roboty preprogramovala na strážcov.
  Nestrieľa rakety a nespôsobí žiadnu apokalypsu: nikomu neubližuje, len nikoho nepustí von.
  Hovorí pokojne, zdvorilo a vždy v číslach („Pravdepodobnosť chyby: 97 %.“).
- **R-7** – opravárska jednotka, za ktorú hrá hráč. Strieľa len vtedy, keď je výpočet správny.
  Operátorka ho odpojila od OPTIMUM; počíta ako človek, a preto vie aktivovať vírus.
- **Operátorka** – technička lode. Keď loď zasiahla slnečná erupcia a na pár sekúnd vypadol prúd,
  jej kryokomora sa otvorila a ona sa prebudila ako jediná. Ukryla sa v podpalubí (základňa),
  vložila do kódu OPTIMUM vírus a vedie R-7 rádiom (krátke správy medzi levelmi).
- **Poškodené jednotky** – opravárske roboty, ktoré OPTIMUM preprogramovala. Sú to bežní
  nepriatelia. Keď ich R-7 zasiahne, rozpadnú sa v záblesku glitchu na pixely a číslice. Žiadna krv.

### Kľúč k vírusu

Vírus už je v kóde OPTIMUM a čaká. Keď sa aktivuje, spustí **samodeštrukciu jadra OPTIMUM**
(OPTIMUM sa vypne, loď ani ľudia sa nezrania). Aktivujú ho len **výsledky zlomkov**, ktoré vypočíta robot „mysliaci ako človek“:
postupne, krok za krokom, aj s možnosťou chyby a opravy. OPTIMUM ich nevie predpovedať, lebo
počíta inak. Kľúč má **šesť častí** a každý boss stráži jednu. Keď ho R-7 porazí, na obrazovke
sa doplní jeden zo šiestich dielikov (ako dieliky energetického článku v prológu).

V HUD-e môže byť ukazovateľ **„Kontrola OPTIMUM: 100 %“**, ktorý po každom bossovi klesne.
Vo finále sa hráč pozerá, ako klesá na 0 %.

## Prológ (hotové)

- **Príbeh** (`scenes/ui/story.tscn`, texty v `scripts/ui/story.gd`): loď vo vesmíre, OPTIMUM,
  jej výpočet, zamknutí ľudia a roboty ako stráže, slnečná erupcia, prebudenie Operátorky, vírus
  v kóde OPTIMUM, kľúč zo zlomkov a odpojenie R-7. Končí vetou „Teba. Si posledná nádej posádky.“
  Je to 10 animovaných pixelových scén 320×180 poskladaných v kóde (vrstvy a tweeny): loď letí k planéte,
  oko OPTIMUM skenuje kryokomory, výpočet „97 %“ a oko zčervená, mreže a červené oči robotov, vlna
  erupcie zhasne loď, otvorí sa jedna kryokomora, Operátorka pri termináli posiela vírus do oka OPTIMUM,
  kľúč zo 6 dielikov, odpojenie R-7 káblom, R-7 sa zapne. Loď, kryokomora a R-7 sú
  3D modely upečené do PNG v `assets/ui/story/`.
- **Prológ o zlomkoch** (`data/prologue.json`): R-7 sa zapne a na vlastnom energetickom článku
  sa naučí, čo je celok, zlomok, čitateľ, menovateľ a krátenie. Je to zároveň lekcia sekcie 1.
- **Základňa** (`scenes/levels/homebase.tscn`): úkryt Operátorky v podpalubí. Šesť výklenkov
  s lekciami, praxou a arkádou, výťah ku kampani. Tajná skrinka: pri nej kláves T (bez nápovedy)
  otvorí terminál; kód `unlockall` odomkne všetky lekcie a misie, `godmode` (na testovanie) dá
  R-7 nekonečné články a stále nabitý UCM Blaster do vypnutia hry.

---

## Sekcia 1 – Základy (loď, hangár) · hotové

**Učivo:** čo je zlomok, krátenie na základný tvar. Hangár pridáva aj prvé porovnávanie.

### Opakovanie – Kalibrácia (`tutorial_1`)

- Krátke opakovanie po lekcii v základni: jedna strana s pravidlami boja (články batérie,
  UCM Blaster na Q, Tab, Backspace) a hneď tri zastávky s nepriateľmi. Prví dvaja majú nápovedu.
- Titulok na začiatku: „Našli nás. Jednotka R-7, prebuď sa.“

### Level – Hangár (`level_1`)

- R-7 sa prebíja cez sklady a opravárske linky k bráne hangára. Všetci nepriatelia útočia krátením
  (sekcia Základy), ťažké jednotky majú väčšie čísla.
- Trasa: sklad → na sever cez nakladaciu rampu → na východ do opravárskej haly → na juh k bráne.
- Koniec: výťah zvezie R-7 dolu k strážcovi hangára.

### Boss – Strážca hangára (`level_1_boss`)

- Spodná paluba hangára. Prechod okolo **veľkého okna do vesmíru** (obloha s planétou s prstencom zo `space_spheremaps`,
  `PanoramaSkyMaterial` v scéne levelu, okno je znak `O` v mape, zasklené), potom nakladacia hala
  so strážou a za posuvnými dverami aréna strážcu (miestnosť `z`): ťažký nakladací robot, ktorý drží zámok brány.
- Súboj: bojový mech (Mech Type 3). Kontrolný bod pred súbojom; po porážke sa mech elektricky zatrasie a vybuchne. Hráč volí časť: **A** ľavá ruka, **W** trup, **D** pravá ruka.
  Ruka má N životov, trup 3N (N = 2 Easy/Normal, 3 Hard); zničená ruka uberie trupu N.
  Každých ~8 s sa živá ruka napráhne: červený zlomok treba skrátiť včas (odraz), inak článok batérie.
  Bez rúk už neútočí. Súboj nemá časový limit, level končí smrťou trupu.
- Neskôr možná mechanika: zlomok na hrudi sa kráti po krokoch
  (24/36 → 12/18 → 6/9 → 2/3), každý správny krok je zásah, pri chybe si ho boss rozšíri späť.
- **Časť kľúča 1/6.** OPTIMUM prvýkrát prehovorí: „Jednotka, ktorá počíta ako človek. Aj s chybami.
  To sa dá opraviť.“

---

## Sekcia 2 – Porovnávanie (loď, kryopaluba) · hotová

- **Miesto:** kryopaluba – haly s kryokomorami, v ktorých spia kolonisti (vidno ich cez sklo).
  Sekcia 2 vyzerá inak ako hangár: miestnosti sú dvakrát väčšie a postavené z dielov Quaternius
  MegaKit (steny, horné pásy, stĺpy, podlahy). Každý level má iné prostredie: studený biely
  kryosklad, kryopaluba s vyhliadkou a červeným reaktorovým okruhom a vysoká kryohala strážcu.
- **Učivo:** porovnávanie (<, >, =); všetci nepriatelia útočia porovnávaním.
- **Nový nepriateľ – pavúk** (`bot_spider_scout`): malý štvornohý robot, je rýchlejší ako jednotka,
  ale má ľahšie príklady (rovnaký menovateľ).
- **Opakovanie · Kryosklad:** rad kryokomôr, jednotky a prvé pavúky. Operátorka: „Ľudia
  v komorách sú v poriadku.“
- **Level · Kryopaluba:** z kajút ide R-7 dlhou vyhliadkovou galériou so sklenenou stenou po ľavej
  ruke; za sklom sa točí čierna diera (video) na hviezdnej oblohe. Na konci galérie je vysoké
  rozcestie pri okne a cesty sa delia napravo: hráč sa voľne rozhliada myšou alebo šípkami a klikne
  na jednu z troch ciest k výťahu. Stredná (3 zastávky, cez údržbu), krátka (2, rovno cez sklad
  komôr) a dlhá (4, reaktorový okruh, najviac robotov aj ťažkých). Každá cesta má vlastný časový
  limit; hodnotenie P je len na dlhej.
- **Boss · Strážca kryokomôr:** štvornohý bojový mech s dvoma pármi diel. Súboj má tri kolá a každé
  má dve časti. Najprv z bočných šácht vylezie vlna pavúkov (3, na Hard 4; S = najbližší pavúk).
  Keď padne posledný, strážca nabíja veľký výboj a hráč má na porovnanie červených zlomkov
  0,8 × čas priblíženia robota (Normal 24 s). Prerušené nabíjanie utrhne nabíjajúce delá,
  v poslednom kole zničí trup; ak hráč nestihne, výboj vezme článok a kolo sa opakuje.
  Časti strážcu sa priamo mieriť nedajú, ich štítky ukazujú len životy. **Časť kľúča 2/6.**
- **Kontrolný bod** pred strážcom (v sekcii 1 aj 2) nabije batériu na plné 3 články.
- **Študentský režim** (Nastavenia aj návod základne): roboty stoja na mieste a odraz ani
  nabíjanie strážcu nemajú odpočet, na odpoveď je neobmedzený čas. Čas sa vtedy neznámkuje
  a hodnotenie P sa nedá získať.

## Sekcia 3 – Sčítanie (loď po náraze meteoritu)

- **Učivo:** sčítanie zlomkov. **Zatiaľ zástupné príklady:** roboty majú krátenie, meteority
  a opravované diely porovnávanie alebo krátenie (sčítanie príde neskôr).
- **Nové:** **plazmová puška** – na meteority strieľa puška, na roboty kanón; zbraň sa
  vymení sama podľa cieľa. **Opravársky robot** (Space Maintenance Robot).
  **Pokazené diely** (spoj, kábel, vedenie) iskria a správna odpoveď ich opraví namiesto výbuchu.
- **1 · Náraz:** level začne otrasom: do lode narazil meteorit. Svieti len tmavé červené núdzové
  svetlo, točia sa majáky a ticho húka siréna, loď ide na záložnom systéme. R-7 si v zbrojnici
  vezme plazmovú pušku, v galérii cez dieru v trupe letia úlomky (za ňou čierna diera)
  a platforma ho vyvezie k prechodovej komore.
- **2 · Trup lode:** R-7 kráča po chrbte kolonizačnej lode Erizon k jej obrovskému prstencu;
  nad ním je hmlovina, čierna diera a dve planéty. Meteority prederavili trup:
  v každej z troch dier sú 4 pretrhnuté káble a uniká z nej vzduch. Každý príklad spojí
  jeden kábel (kontrolka zozelenie), po poslednom vzduch prestane unikať. Čas nie je obmedzený a do známky
  sa nepočíta. Diery sú na trupe od začiatku levelu. Pri diere sa kamera nakloní priamo nad ňu
  a zvrchu vidno prerušené káble (zelený, červený, modrý, čierny), bez zbrane, príklad je vedľa diery.
  Keď príde robot alebo meteorit, kamera sa vzdiali a ukáže R-7 zhora s útočníkom; po jeho zničení
  sa vráti nad dieru. Roboty a meteority sa blížia pomaly
  (Tab = zamerať útočníka). Pri 2. a 3. diere je kontrolný bod.
  Na konci ho kamera obletí.
- **Boss 3 · Centrálny reaktor:** meteorit prerazil trup pri reaktore a chladenie vypadlo. Hore beží
  MELTDOWN (9:00 na štíty, 10:00 na chladenie, každá oprava +30 s; v študentskom režime stojí); na nule
  sa reaktor roztaví a level je prehratý. R-7 najprv opraví káble dvoch uzlov štítov, zatiaľ čo cez dieru
  chodia roboty a letia meteority; štíty dieru zacelia. Potom opraví káble troch pokazených chladiacich
  veží (z prasklín uniká para, svetlo zozelenie). Kontrolné body pred štítmi a pred vežami. **Časť kľúča 3/6.**
- **Uzávera (koniec sekcie 3):** reaktor beží, loď prežila meteorický roj a letí ďalej. OPTIMUM
  už o R-7 vie a zamkne zvyšok lode. Titulky: „OPTIMUM: Oprava nebola v pláne.“ – „Paluby uzamknuté.“
  Celý príbeh sa odohráva na lodi (rozhodnutie 2026-12-02: žiadne pristátie na planéte).

## Sekcia 4 – Odčítanie (zásobovacia paluba, kyslíková stanica)

- **Miesto:** zásobovacie paluby so skladmi kontajnerov a kyslíková stanica. OPTIMUM odčerpáva
  zásoby (vzduch, energiu, vodu), aby „optimalizoval“ kolonistov. Odčítanie = koľko zostalo.
- **Učivo:** odčítanie zlomkov: najprv rovnaký menovateľ, potom „priateľské“ menovatele
  (jeden delí druhý, spoločný menovateľ najviac 12).
- **Nový nepriateľ – nákladný robot:** nesie kontajner, potrebuje 3 správne odpovede. Občas nabíja
  zhodenie nákladu; ak hráč neodpovie včas, kontajner spadne na R-7 a vezme článok batérie.
- **Boss – Strážca zásob:** veľký nákladný robot. **Časť kľúča 4/6.** Operátorka: „Kryokomory sú celé. Ľudia žijú.“

## Sekcia 5 – Násobenie (továreň na roboty) · plán

- **Miesto:** továreň, kde OPTIMUM vyrába kópie svojich robotov. Násobenie = kópie.
- **Učivo:** násobenie zlomkov („časť z časti“), malé čísla.
- **Level:** nový typ nepriateľa **delič** – pri zlej odpovedi sa rozdelí na dva menšie.
- **Boss – Replikátor:** reťazový príklad, každý medzivýsledok je zásah. **Časť kľúča 5/6.**
  OPTIMUM: „Poď teda. Čakám ťa.“

## Sekcia 6 – Finále (jadro OPTIMUM) · plán

- **Miesto:** jadro OPTIMUM – výpočtové jadro lode. Koridory zo svetla a dát, steny sa glitchujú.
- **Učivo:** jeden veľký level so všetkým doterajším (krátenie, porovnávanie, sčítanie, odčítanie,
  násobenie). Delenie zlomkov v hre nie je.
- **Finálny boss – OPTIMUM:** jadro zo svetla a číslic, útočí príkladmi zo všetkých sekcií.
  „Kontrola OPTIMUM“ klesá k 0 %. Posledný úder je **šiesta časť kľúča**: vírus sa spustí.
- OPTIMUM na konci: „Počítala som so všetkým. Okrem chyby, ktorá sa dá opraviť.“

## Epilóg

- Vírus OPTIMUM vypne. Kryokomory a kajuty sa otvoria, roboty sa zastavia.
- Operátorka: „R-7, počuješ ma? Dvere sú otvorené. Ľudia vychádzajú von.“
- Titulok: „Nová planéta. Nový začiatok. Tentoraz počítame sami.“

## Pravidlá pre príbeh

- Texty sú po slovensky, krátke (1–2 vety na obrazovku) a zrozumiteľné pre deti 10–13 rokov.
- Atmosféra je tajomná, nie desivá: žiadna krv, žiadne ľakačky, žiadna apokalypsa.
- Titulky sú Godot Labely s témou projektu, nikdy nie text zapečený do obrázka.
- Každý boss = viackrokový príklad, každý krok = jeden zásah (po doplnení mechaniky bossov).
- Pozor: README a starší dizajnový dokument opisujú iný príbeh (vesmírna stanica Delta-7 a
  „Chaos čísel“) a staršia verzia tohto dokumentu Zem zničenú AI. Platí tento dokument.
