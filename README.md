# FPV Trick Run

Een arcade FPV-dronegame in **Godot 4.6**. Je vliegt door lineaire levels vol obstakels, doet tricks voor combo's (zoals in Tony Hawk), verdient credits en bouwt je drone steeds verder uit: van een 65mm-tinywhoop tot een 5" freestyle quad.

## Starten
1. Open Godot 4.6 of nieuwer, klik **Import** en kies `project.godot` in deze map.
2. Druk op **F5** (Play).

## Survival — huidige wapenbalans
- **Grondbotsingen (insecten):** hou de FPV-camera boven het vlak en veer licht omhoog bij grondcontact, met behoud van het grootste deel van je horizontale snelheid. Harde crashes doen nog steeds schade.
- **Sweep Laser:** 2,5× schade op bazen en boss-prioriteit uitsluitend binnen de centrale rode lockcirkel. Na een kill sleept de actieve straal naar het dichtstbijzijnde doel binnen 10–16 m van de oorspronkelijke lock-positie én binnen de lockcirkel. Verlaat een levend doel de cirkel, dan stopt de straal. Lv 3 vervangt de directe +50% schade door +50% daadwerkelijke laserschade als burn over 3 seconden. Scorched Earth stapelt daar nog 50% bovenop (+100% totaal).
- **Heat-seeking missiles:** alle raketten prioriteren bazen; verhitting door vliegtijd en geraakte doelen geeft tot +60% schade (+100% met Heat Seekers). Raketten hebben een spitse neus, romp, staartvinnen en gloeiende uitlaat. Basisschade per raket 6 (9 vanaf lv 3), 1,65× boss-schade en hoogstens 40% van de maximale HP van een baas per salvo. Elke raket heeft onafhankelijk 20% kans om af te buigen en onschadelijk te missen. Als een compleet salvo dezelfde baas direct raakt, stun 2,2 s (minimaal 5 s tussen dergelijke stuns).
- **Overcharge:** vervangt Rotor Blades en het periodieke Overload-wapen; kills tonen paarse souls die naar de drone vliegen en vullen een balk links bij het vizier. Het schild houdt maximaal 5 actieve seconden stand (vanaf halverwege knippert de timer wit); bij breuk of timeout ontlaadt het in paarse ringen en chain lightning. De aparte Roll Shield XP-ontlading blijft bestaan en staat in de statistieken als Roll Shield Burst.
- **Boomerangs:** permanent 2–6 snel draaiende, dodelijke boemerangs rond de drone (één extra per upgrade), in een ellips van 4,3 m zijwaarts en 8,6 m voor/achter; Harvester verzamelt XP onderweg.
- **Lure Mines:** 50% minder aantrekbereik; het explosiebereik blijft gelijk. **Static** op een strakke backflip geeft uitsluitend een krachtige, vertakkende stroomstoot aan de sterkste nabije vijand (geen schild). **Shockwave** heeft zes laadblokjes rechts naast het richtvierkant; zonder zwarte achtergrond; ze knipperen snel wit vlak voor de paarse explosiering rond de drone-as. Bij afvuren hoor je een korte energiepuls en zie je een roze horizontale lijn uit het vizier.
- HP-percentage staat in de levensbalk, hitte onder de boss-balk.

## Intro
Bij het opstarten speelt eerst de **intro-film** (± 45 s, in de pixel-stijl van de game): een mier die ontploft, de drone die de zwerm en de koning met raketten bestookt, één race-take door de hoepels in Living Room Run, een front flip midden door een formatie jagers in de ruimte, een barrel roll met XP en schild, het logo (*Produced by Locust FPV*) en dan het startscherm. **Overslaan:** elke toets, muisklik of knop, of de roll-stick van je zender ver naar links/rechts. Uitzetten: *Instellingen → Intro at startup*. Code: `scripts/ui/intro_reel.gd`.

## Startscherm
**Menu's met de sticks:** rechter stick (of yaw) verplaatst een gele selectierand naar de knop in die richting, **LB** klikt, **RB** is terug (een ◀/BACK-knop, anders Esc). Op een zender zonder bumpers: ga naar **OPTIONS → RADIO / CALIBRATE** en klik **Learn MENU CLICK** (en eventueel **Learn MENU BACK**), en zet dan de knop of schakelaar om. Een drukknop of veerschakelaar (bijv. SH op een RadioMaster, in de mixer op een eigen kanaal zoals CH7) werkt het fijnst. Zonder ingeleerde BACK werkt de RESET-schakelaar als terug. Het startscherm, het eindscherm en de upgrade-keuze houden hun eigen stick-besturing (op het startscherm start LB het gekozen vak). Rechtsboven in elk menu staan **♪ MUSIC** en daaronder **⚙ OPTIONS** (dag/nacht, RADIO / CALIBRATE en SETTINGS); terug brengt je naar het menu waar je was. Bij het opstarten kies je je spel in **vier vakken naast elkaar**: **Starbreaker** (de campagne; sterrenhemel met het Sterrenfort), **Survival** (eindeloos: de insectenzwerm of de Star Fortress-operaties; een zwerm pixel-insecten rond een drone met schild en een kever-baas aan de horizon) **Dojo** (eigen spelmodus: 100 bewegingslevels en de oefenmodi Laser Survival, Endless Gates en Parkour Run; de echte dojo-zaal in 3D (hoge bruine houten muren met rode wapens, gouden ruiten en latwerk, en een poort in het noorden met de torii erachter), met een camera die langzaam rondgaat; ook op het Dojo-scherm zelf) en **Races** (races, tricks, vrij vliegen, Trick School en de garage; een neon racebaan bij nacht). Bovenin staat het tabblad **MULTIPLAYER 1v1**. Kiezen met de muis, ← → (↑ = multiplayer) + Enter, de toetsen 1/2/3/4, of met je sticks: roll links/rechts om te kiezen, pitch naar achteren voor multiplayer, gas- of pitch-stick naar voren houden om te starten. Terug uit Survival of Multiplayer brengt je weer naar het startscherm. Bovenin het Races-menu, het Dojo-scherm, het Survival-scherm, het Multiplayer-scherm en het Starbreaker-titelscherm staan **tabbladen** (STARBREAKER | SURVIVAL | DOJO | RACES | MULTIPLAYER) om meteen te wisselen.

**Freestyle-menu.** Opgeschoond: Survival en Multiplayer staan niet meer als knop in het menu (dat zijn nu tabbladen). **▶ JUST FLY** kiest een willekeurige map uit de tiers die je hebt vrijgespeeld en bouwt uit je eigen onderdelen een drone die bij die tier past (past je huidige drone al, dan vlieg je met die; *Retry* gebruikt dezelfde drone). Ernaast staat **⏭ NEXT RACE**: de eerstvolgende race waarvan je het doel nog niet hebt gehaald. Je opgeslagen build in de garage verandert niet. Verder: Trick School, Free Flight, Garage, Radio, Settings, Scoreboard, dag/nacht en Quit; rechts de levels per tier.

**Crasht het spel zonder melding?** Het spel houdt bij wat het als laatste deed (`crumbs.txt` in de gebruikersmap van het spel; in Godot: *Project → Open User Data Folder*). Werd het spel de vorige keer niet netjes afgesloten, dan staat bovenaan het startscherm in rood wat het op dat moment deed (*Last session ended unexpectedly during: …*). Let op: stoppen met de stop-knop in Godot telt ook als niet netjes afgesloten. De Windows-voorleesstem wordt extra voorzichtig gebruikt (Godot 4.5+ heeft daar bekende crashes); gaat het mis zodra iemand begint te praten, zet dan *Narration voice* uit in Instellingen. De volledige foutmeldingen van de laatste sessies staan in de map `logs` in diezelfde gebruikersmap (`godot.log` is de nieuwste).

**Kills en schade per wapen (survival).** Het eindscherm van een survival-run toont onder *KILLS / DAMAGE PER WEAPON* hoeveel vijanden elk wapen en elke trick-ability heeft gedood, en welk deel van alle schade het deed (in %). In `last_survival.txt` staan beide lijsten (schade ook als getal). Tijdens de run wordt dit elke 10 seconden ook in `last_survival.txt` in de gebruikersmap gezet. Crasht het spel midden in een run, dan staat die telling bij de volgende start in oranje bovenaan het startscherm.

## Besturing
De drone armt vanzelf als je gas dicht is; er is geen arm-knop.

**Zender (bijv. RadioMaster Pocket):** een zender heeft geen bumpers; de schakelaars komen via USB binnen als extra kanalen. Zet in EdgeTX in je model bij **MIXES** een schakelaar op **CH6** (reset: in één keer terug naar het begin, bijv. de drukknop SE of een veerschakelaar). Ga in het spel naar **Calibrate radio**, klik **Learn RESET switch** en zet de schakelaar om.

| | Zender (aanbevolen) | Gamepad (Mode 2) | Toetsenbord |
|---|---|---|---|
| Throttle | linker stick op/neer | linker stick op/neer | W / S (blijft staan), Shift = vol, X = dicht |
| Yaw | linker stick links/rechts | linker stick links/rechts | A / D |
| Pitch | rechter stick op/neer | rechter stick op/neer | ↑ / ↓ |
| Roll | rechter stick links/rechts | rechter stick links/rechts | ← / → |
| Rechtzetten (turtle) | – | Y | R (1×) |
| Reset (terug naar het begin) | RESET-schakelaar of RB/R1 | RB of Y Y (2× snel) | R R (2× snel) of Backspace |
| Pixelgrootte wisselen | | | F2 |
| Camerahoek ±5° | | | [ / ] (of Page Up / Page Down) |
| Pauze | | | Esc |

**Armen:** zet de throttle helemaal omlaag. Dat moet ook na een reset naar een checkpoint.

**Races:** gates zijn niet fysiek (je vliegt er gewoon doorheen, geen crash), en tegen een muur **stuiter** je terug in plaats van stil te vallen.

**Crash recovery staat aan:** na een harde klap zet de drone zichzelf kort recht en vlieg je door (je combo ben je wel kwijt). Lig je op je kop op de grond, geef dan gas: turtle mode draait je om.

De drone vliegt in **acro (rate) mode** zonder auto-level, net als een echte FPV-quad.

**Pauze (Esc):** het spel staat stil en je krijgt even een "rust je duimen"-moment. Kies **hervatten**, **level herstarten**, **drone aanpassen**, **instellingen** of **terug naar het menu** (bij Starbreaker: missie afbreken). Het pauzemenu past bij waar je bent: een geblokte racevlag in de kleur van het level, een honingraat bij de survival, vallende pixelblaadjes op het eiland en de sterrenhemel bij Starbreaker. Wat je in de instellingen of de drone-editor verandert (camerahoek, FOV, pixelgrootte, OSD) zie je meteen als je hervat.

**Batterij in races.** Je hebt per race een beperkte accu (ongeveer 2,5× de par-tijd; vol gas en hard vliegen trekt hem sneller leeg). Onder de 25% zie je **LOW BATTERY**, daarna knippert **LAND NOW!** met 10 seconden aftellen. Haal je de finish niet op tijd, dan valt de drone stil: **BATTERY DEAD** en je krijgt **geen punten**.

**Rates per as** staan in het hoofdmenu onder de sticks, net als de rates-tabel in Betaflight: per as (roll, pitch, yaw) de center-gevoeligheid, max rate en expo. Met **RESET RATES** ga je terug naar de standaard.

**Past je drone bij het level?** Kies je een level met een drone die te snel (te groot) of te traag (te klein) is voor die tier, dan krijg je een waarschuwing met advies welke drone je beter kan bouwen. Je kan alsnog vliegen of meteen naar de garage.

**Garage tijdens het vliegen.** Open je in het pauzemenu de garage en kies je een andere drone, dan sta je na *Back* meteen weer in dezelfde map met je nieuwe drone.

**Op je kop geland?** Houd de roll-stick opzij (of geef gas): je drone draait zich om zoals turtle mode op een echte drone.

**Pixel-OSD.** Ook de tekst in de lucht (OSD, meldingen) gebruikt het pixel-lettertype.

**Survival** is een eigen spelmodus in het hoofdmenu (*SURVIVAL · swarm, star fortress*), los van vrij vliegen: kies de map en de moeilijkheid. Na een run of als je stopt kom je terug in het Survival-scherm.

**Perks (survival).** Door survival te spelen speel je **perks** vrij: kills per wapen (en speeltijd) tellen op over al je runs. In het Survival-scherm staan ze onder *PERKS*; zet er **maximaal 3** aan, dan gelden ze bij je volgende run (Zwerm en Sterrenfort).

| Perk | Wat het doet | Vrijspelen |
|---|---|---|
| Web Cutter | Boemerangs en Overcharge snijden/zappen je los uit webben | 300 kills met boemerangs + Overcharge (oude rotormes-kills blijven meetellen) |
| Harvester | Energiebolletjes rijden mee met de boemerang naar jou | 400 kills met de boemerang |
| Heat Seekers | Raketten sturen scherper, vliegen sneller en krijgen tot +100% hitteschade; bazen worden altijd automatisch gekozen | 300 kills met raketten |
| Cluster Mines | Een ontploffende Lure Mine gooit 3 kleine mijnen uit die de zwerm opnieuw lokken (kettingreactie) | 300 kills met mijnen |
| Nanoshield | Bij vol pantser bouwen nanobots een extra schild op | 20 minuten survival spelen |
| Blast Shield | Front flip geeft ontploffing én 3 s schild | 100 kills met de Flip Blast |
| Iron Bubble | Flip-schild blijft staan tot zijn 25 punten op zijn | golf 10 halen |
| Scorched Earth | De Sweep Laser laat geraakte vijanden 50% van de toegebrachte schade extra verbranden gedurende 3 s (stapelt met lv 3) | 300 kills met de laser |
| Monster Hunter | Wingman-drone jaagt op spinnen, enge vijanden en bazen, verder weg | 300 kills met de wingman |
| Hurricane | Elke 3e windstoot is een enorme schokgolf (10× bereik) | 300 kills met de windstoot |
| Mega Magnet | Magneet 2× zo groot en trekt harder | 200 kills met de magneet |
| Medic Wing | Bij weinig pantser haalt een wingman een larve op en brengt hem naar je (+20) | 150 kills met de wingman |

**Instellingen** (knop in het hoofdmenu): camerahoek (uptilt, -10° t/m 60°, of automatisch volgens het camera-onderdeel) met een tekening van wat de hoek doet, volumes (totaal, muziek, effecten, motoren), rates (Betaflight "Actual": center, max, expo) en pixelgrootte.

## Fisheye-lens
Echte FPV-camera's hebben een fisheye-lens. In **Instellingen → Fisheye-lens** kies je *Licht* (standaard), *Sterk* of *Uit*. Met fisheye kijkt de camera breder en wordt het beeld bol vervormd: het midden blijft even groot, aan de randen zie je meer.

## Zender kalibreren
1. Sluit je zender (EdgeTX/OpenTX) via USB aan en kies **USB Joystick (HID)**.
2. Ga naar **Zender kalibreren** in het menu en volg de stappen:
   - sticks loslaten, throttle omlaag
   - beide sticks rondjes draaien (min/max)
   - per kanaal één stick naar één kant houden; de as en de richting worden automatisch herkend
3. Controleer de kanaalbalken en klik **Opslaan**.
4. **Geen wegdrijvende drone:** rond het midden van yaw, pitch en roll zit een dode zone van 5%. Elke keer dat je armt (gas dicht, sticks los) meet het spel bovendien waar je sticks in rust staan. Wijkt dat een klein beetje (minder dan 12%) af van het opgeslagen midden, dan wordt dat het nieuwe midden. Zo rolt je drone niet langzaam weg als een gimbal net naast het midden terugveert.
5. **F3 tijdens het vliegen** toont een meetvenster: wat het spel van je sticks binnenkrijgt (T/Y/P/R), hoe snel de drone draait en je FPS. Handig als de drone toch vanzelf draait.

## Gameplay
- **Tricks:** Front Flip, Back Flip, Power Loop (langzame back flip met gas), Roll, Barrel Roll (roll met snelheid), 360 Yaw, Corkscrew (flip + roll tegelijk), Juicy Flick (halve roll heen en terug), Split-S (halve roll + halve backflip, andere kant op), Matty Flip (halve backflip, stoppen op je kop, gasstoot omlaag), Trippy Spin (yaw spin ondersteboven; ongeveer driekwart slag op je kop is genoeg, en even half omrollen breekt hem niet af), Dive (recht naar beneden en optrekken), Rubik's Cube (drie kwartslagen op drie assen).
- **Doorlopende tricks:** Ground Skim, Wall Ride, Ceiling Rub (rakelings langs vloer, muur of plafond met snelheid), Inverted (ondersteboven vliegen).
- **Gates & gaps:** losse neon race-gates, Slalom (3 gates zigzag), Split-S (hoog en dan duiken), High/Low Road, Window Shopping, Thread the Needle, Limbo, Under the Table, Tunnel Vision, Blender.
- **Zwevende gates:** gates staan niet meer op palen; het zijn zwevende neon-ringen (Ring, 320 punten) en ramen. Open deuren, gaten en ramen krijgen een dun geel-oranje randje, zodat je ziet waar punten te halen zijn.
- **Gate-bonussen:** een trick vlak voor of tijdens een gate geeft *<Trick> Through the Gate* (+250). Twee gates binnen 2 s achter elkaar geven *Gate Link ×N*; doe je er een trick tussen, dan krijg je een *<Trick> Transfer* (+400 plus de trickpunten).
- **Combo:** elke trick verhoogt de multiplier. Binnen 2,5 s een nieuwe trick doen houdt de combo levend. Dezelfde trick herhalen levert steeds minder op. Een crash kost je de hele combo.
- **Bochten:** de levels zijn niet meer recht. Tussen de segmenten zitten bochten naar links en rechts (30°, 45°, 60° of een haakse bocht van 90°), krap of ruim. Op de buitenmuur wijzen neon-pijlen de bocht in, en in de helft van de bochten hangt een race-gate. Elk level heeft zijn eigen vaste route (4 tot 11 bochten; de Koortsdroom 34). Je oude ghost-runs van de levels tellen daardoor niet meer mee.
- **Finish:** je krijgt een tijdbonus (onder de par-tijd) en een bonus als je zonder crash vliegt.
- **Eindscherm:** in dezelfde stijl als het hoofdmenu: je drone draait op de achtergrond, links je score die optelt, sterren (doel / onder par / zonder crash), credits en RETRY / GARAGE / MENU, en bij races een knop **NEXT ▶** naar het volgende level (of **NEXT TIER ▶** naar de eerste race van de volgende tier, als die open is; er wordt meteen een drone uit je eigen onderdelen gekozen die bij die race past) en **🎲 RANDOM RACE** (een willekeurige vrijgespeelde race, ook met een passende drone); rechts een BREAKDOWN met balken. Met de controller: **RB** (of de RESET-schakelaar op je zender) = NEXT, **LB** = RANDOM RACE.

## VRIJ VLIEGEN (bando, school, huiskamer, eiland)
Knop **🌍 VRIJ VLIEGEN** in het hoofdmenu. Geen timer, de accu raakt niet leeg, en niets telt mee voor het ontgrendelen. Per map kies je:
- **▶ VRIJ VLIEGEN**: rondvliegen, tricks en gaps scoren, *spots* halen. **Esc** sluit de sessie af en bewaart je score op het scorebord.
- **🏁 START RACE**: genummerde race-gates in volgorde (de volgende gate licht op, de daarna knippert zachtjes). De klok start bij gate 1. Je beste tijd wordt bewaard en je beste race vliegt de volgende keer als **ghost** mee.

**Spots** zijn vaste uitdagingen per map, zoals bekende spots die freestylers proberen te halen. Elke spot geeft één keer credits.
| Map | Spots |
|---|---|
| Bando | Chimney Sweep · Power Loop boven de brug · Mind The Gap · Skylight Dive · Matty bij de grote schoorsteen · Kantoortoren Ladder Master · Eén met de zwerm · Elevator Dive |
| School | Gangrace (*Hallway Rush*) · Driepunter (*Nothing But Net*) · Trappenhuis (*Stairwell Drop*) · Ramen-ladder · Barber Pole/Orbit om de vlaggenmast |
| Huiskamer | Onder de bank (*Couch Dive*) · Open bar (*Bar Hatch*) · Orbit om de plafondventilator · Rondje booglamp · Oranje hoepel · Lamphoepel · Blauwe hoepel · Schuifdeur |
| Eiland | Scheepsromp (*Hull Breach*) · Door het vliegtuig (*Fuselage Run*) · *Bungalow Run* · De schoorsteen (*Verdant Stack*) · Ziekenhuisgang · Achter de waterval (*Secret Cave*) · Het luik (*Hatch Climb*) · Orbit om de radiomast · Kraterduik |

### School
Schoolgebouw van drie verdiepingen met kapotte ramen, klaslokalen met bankjes en schoolborden, een lange **gang** met kluisjes en tl-licht (vlieg hem helemaal door), een **trappenhuis** om in te duiken, een **gymzaal** met basketbalringen, klimtouwen, wandrekken en een dakraam, een **klokkentoren** met een raam-ladder, en een **schoolplein** met vlaggenmast (paal-tricks), fietsenstalling, klimrek, schommels en voetbaldoeltjes.

**Winter-update:** het schoolplein ligt onder de **sneeuw** en het sneeuwt de hele tijd. Er staat een gele **schoolbus** waar je achterin naar binnen en voorin door de voorruit weer naar buiten vliegt (*School Bus Run*). Verder: een **kerstboom** met lichtjes (paal-tricks), een **sneeuwpop**, lichtslingers tussen de palen, een parkeerplaats, 30 besneeuwde dennen, en sommige lokalen zijn nu een **scheikundelokaal** met gloeiende flesjes en een skelet. Op het **dak** staan airco's met draaiende fans, zonnepanelen, een antenne met knipperlicht en een watertoren (*Under The Tank*).

### Huiskamer
Nagebouwd van foto's van een echt huis, 1,4× zo groot zodat je er met een tinywhoop goed kunt vliegen. Rommel is weggelaten: alleen muren, meubels, keuken en lampen. **Grote kamer** met groene muur, grijze hoekbank (onderdoor = *Couch Dive*), boomstam-salontafel, houten wandmeubel met lambrisering, lattenplafond en visgraatparket. De **booglamp** met twee oranje **hoepels** (*Orange Hoop*, *Lamp Hoop*) en de plafondlamp met de **blauwe hoepel** (*Blue Hoop*) zijn de gates. **Bureau** met beeldscherm (*Desk Dive*), raam met bordeaux gordijn, grote **ficus** en **monstera** om tussen de takken door te vliegen. Achter rechts de **open bar** (*Bar Hatch*) en de deuropening naar de **keuken**: aanrecht met gootsteen, kookplaat en oven langs de rechtermuur, links een **raam** met het **koffiezetapparaat** op de vensterbank en achterin de koelkast en de buitendeur. Via de **gang** (*Hallway Door*) naar de **slaapkamer** (*Bedroom Door*) met plafondventilator, en via de **schuifdeur** (*Sliding Door*) weer terug. De kat zit als een broodje óp de robotstofzuiger en rijdt mee. Het is in de huiskamer **altijd avond**: donkere schemerlucht buiten en overal warme lampen. De hoepels aan de booglamp zijn groter en hangen allebei met dezelfde kant naar de kamer. De gangdeur heeft een echte doorgang.
**Kerst-update:** een grote **kerstboom** met lichtjes, ballen en cadeaus (Orbit eromheen), een **open haard** met flakkerend vuur, vonken en sokken, een **speelgoedtrein** die rondjes rijdt met een tunnel (*Choo Choo Tunnel*), een **aquarium** met visjes, een **robotstofzuiger** met een kat erop, een **Lego-boog** (*Lego Arch*) en sneeuw buiten het raam.

### Het Verloren Eiland 🏝
Een enorm tropisch eiland (ongeveer 650 × 700 meter op whoop-schaal) waar tien jaar geleden iets misging. Alles is overwoekerd. De bomen in het **reuzenwoud** zijn zo groot dat je tussen de takken door vliegt.
**Het verhaal:** zodra je start meldt **Dr. Mara Vos** zich via de radio vanaf het onderzoeksschip *Kestrel*. Kom je bij een locatie, dan vertelt ze wat ze ziet. Overal liggen **12 bandrecorders** met een gele lichtzuil. Die moet je **scannen**: kom binnen zo'n 10 meter en houd de recorder een tijdje **midden in je camerabeeld**. De camera stelt dan scherp op het voorwerp (de rest vervaagt) en onder je vizier loopt een pixel-balk vol. Daarna hoor je het logboek van iemand die er toen was (de kapitein, de ingenieur, de dokter, de directeur, de piloot en de 11-jarige Lotte).

**Skeletten verzamelen.** Over het eiland liggen **10 skeletten** van oude bewoners, elk op een plek die bij ze past: de visser op het eind van de steiger (hengel nog in het water), een verbrand skelet op de rand van de vulkaankrater, de wetenschapper bij het lab, de piloot bij het vliegtuigwrak, de verpleegster bij het ziekenhuis, de voorman bij de fabriek, de radioman bij de mast, de ontdekkingsreiziger in het reuzenwoud, de tuinman bij het kamp en de duiker bij de poel onder de waterval. Scan ze op dezelfde manier; Dr. Vos vertelt wie het was. *Collect them all!*

Rechtsboven zie je met **pixel-icoontjes** hoeveel **locaties** (15), **logboeken** (12) en **skeletten** (10) je gevonden hebt; dat wordt bewaard en geeft credits. Daaronder staat een **warm/koud-signaal**: tien blokjes van blauw naar rood geven aan hoe dicht je bij het dichtstbijzijnde nog niet gevonden logboek of skelet bent, met WARMER / COLDER / RIGHT HERE!

**Gevaren.** Raak je **water** (zee, rivier of de poel), dan is je drone kapot (door het gordijn van de waterval vliegen mag wel). Te lang laag boven de **lava** in de vulkaan: je drone wordt heet (TOO HOT!) en verbrandt. Na een paar seconden sta je weer bij het laatste checkpoint.

**Natuur.** Vlieg je door een boomkruin, dan dwarrelen er blaadjes om je drone en hoor je ze ritselen. De bomen hebben vollere kruinen, stammen en planten staan op hellingen niet meer los van de grond, bungalowdeuren zijn nu massief en je start op de steiger zonder in de planken te zakken. Je ziet je eigen prop guards niet meer in beeld. Heeft Windows een Engelse stem, dan wordt alles ook **voorgelezen** (uit te zetten in Instellingen: *Narration voice*; die knop geldt ook voor de radio in Starbreaker).
**Locaties:** het strand met de steiger en ons kamp · het **vrachtschip** *Meridian Star* op de rotsen (door het gat in de romp, de laadruimte in) · het **vliegtuigwrak** in het oerwoud · het **woonkamp** met 9 bungalows, graffiti, reuzentomaten, schommel en watertoren · de **fabriek** van VERDANT-7 met lopende banden, mengketels, een tankpark, pijpbrug en een holle schoorsteen · het **ziekenhuis** met lange gang, quarantainetenten en een neergestorte helikopter op het dak · het **lab** met kweektanks en kapotte kassen met reuzenbloemen · het **reuzenwoud** met een boomhut en touwbruggen hoog in de takken · de **radiomast** op de heuvel · de **vulkaan** met een rokende krater · de **waterval**: vlieg er dwars doorheen en je komt in een **geheime grot** met gloeiende kristallen. Die loopt via een explosiedeur naar **Station 6**, een bunker diep in de berg: controlekamer, slaapzaal, generatorhal en helemaal onderin **de kern**. Via een schacht vlieg je door een **luik** weer naar boven.
Het eiland heeft een eigen tropische lucht overdag, en de videolink reikt er veel verder (je vliegt kilometers).

## ZWERM: survival 🪲
Een survival-modus zoals de "vampire survivor"-games, maar dan in 3D met je FPV-drone. Je bent **piepklein** in een micro-wereld: grassprieten als bomen, kiezels als rotsen, paardenbloemen, klavers en gloeiende alien-kristallen. De wereld heeft **geen randen**: hij wordt om je heen opgebouwd terwijl je vliegt, en de insect-aliens komen van alle kanten op je af.
- **Wapens vuren vanzelf.** Jij vliegt en mikt: de **Pulslaser** schiet op alles wat binnen het **richtvierkant** in het midden van je beeld valt (auto-aim). Staat er een vijand in het vierkant, dan kleuren de hoeken op en verschijnt er een ruitje met de afstand op je doelwit. Het vierkant wordt groter met de upgrade *optiek* en op Makkelijk.
- **Vijanden over de grond:** mieren (springen op je af als je laag vliegt) en spuiters (blijven op afstand en spugen zuur in een boog). **Vanuit de lucht:** vliegen, wespen (hangen even stil en duiken dan op je af) en libellen (cirkelen en duiken).
- **Spinnen:** de **springspin** sluipt in schokjes dichterbij, zakt even in elkaar (dat is je waarschuwing!) en springt je dan uit de lucht. De **webspin** (nu minder vaak en met een langere pauze tussen schoten) blijft op afstand en schiet **webben** dwars door je vliegroute. Vlieg je erin, dan zit je even vast en kost het pantser. Webben kan je kapotschieten, opblazen of doorsnijden met Boemerangs of Overcharge (Web Cutter).
- **Nieuwe varianten:** de **ijsmijt** is klein, snel en blauw; raakt hij je, dan word je even trager. De **zuurspuiter** (geelgroen) lobt zuur met een groene waarschuwingscirkel en laat een **zuurplas** achter die schade blijft doen als je er laag overheen vliegt.
- De survival is wat **makkelijker** gemaakt: op Makkelijk en Normaal minder vijanden, minder schade en tragere schoten.
- Alle vijanden hebben **rode lichtjes** (ogen, strepen, gloeiende achterlijven), zodat je ze meteen herkent.
- **Badges op het eindscherm:** 12 medailles in brons, zilver of goud: Exterminator (kills), Survivor (tijd), Wave Rider, Giant Slayer (bazen), Sharpshooter (kritieke treffers), Treasure Hunter (kisten), Gold Digger (munten), Showboat (tricks), Trick Magic (abilities), Evolved (level), Combo King en Tank (weinig schade per minuut). Ga er met de muis overheen of gebruik roll/pitch: onderaan staat wat je nog nodig hebt voor de volgende rang.
- Alle beestjes lopen met een echte **looppas**: insecten met de driepootgang (drie poten tegelijk), spinnen met vier tegelijk. Het lijf deint mee en het achterlijf zwiept.
- **Schatkisten** vallen af en toe met een vuurstaart uit de lucht en landen met een klap in de buurt (in de ruimte zijn het **bevoorradingscapsules** van het moederschip, met landingspoten en een luik), met een lichtzuil en een pijltje met afstand op je scherm. Vlieg ertegenaan of schiet erop: er komen **munten** (elk 5 credits voor de garage), energie en soms **larven** uit: dikke groene larven die op hun rug liggen met een rood kruis op hun buik. Ze blijven liggen en wiebelen; vlieg ertegenaan om ze op te eten voor +20 pantser. Elke verslagen baas laat een **gouden kist** achter met een gratis upgrade.
- **Schadegetallen en kritieke treffers:** elke treffer laat een getal opspringen. Een **kritieke treffer** (standaard 8% kans, 2× schade) geeft een groot goud/oranje getal met een "!", een ster en vonken. Tijdens een trick boost is de kans 15% hoger. De upgrade **Kritiek** (tot lv 5) geeft per level +7% kans en +35% kritieke schade.
- **Energie** (de gloeiende bolletjes) valt naar de grond en blijft daar liggen; je zuigt ze op door er dichtbij te vliegen (in Starbreaker-missies zweven ze in de ruimte). Vol balkje = **LEVEL UP**: het spel pauzeert en je kiest 1 van 3 upgrades (toets 1/2/3, klikken, of met je sticks: yaw of roll links/rechts om te kiezen, en **alleen met je linker stick** bevestigen: gas omhoog houden). Niks goeds erbij? Je hebt per run **2 rerolls** (knoppen onder de kaarten, toets R, of pitch even vasthouden) voor drie nieuwe kaarten.
- Elke upgrade heeft een eigen **pictogram** (op de keuzekaarten en in de lijst linksonder).
- **Wapens (max 5, elk tot lv 5):** Pulslaser · **Richtkop** (auto-aim: een tweede, wijdere cirkel die zelf richt) · **Magneetklem** (alleen in de ruimte: pakt om de paar seconden vanzelf 2 vijanden, liefst die je in beeld hebt, en knalt ze tegen elkaar, met een blauwe magneetstraal) · **Raketten** (zoeken zelf hun doel) · **Overcharge** (kill-schild met bliksemontlading) · **Bliksemspoel** (springt van insect naar insect, met dikke gloeiende bliksemstralen, zijtakjes en vonken) · **Schokgolf** · **Prop Wash** (windstoot uit je propellers: schade en alles vóór je wordt weggeblazen) · **Sweep Laser** (een doorzichtige rode laserstraal die van onder je beeld komt, even blijft branden en door alles snijdt waar je camera heen kijkt; op lv 5 twee stralen in een V) · **Lure Mines** (één mijn die in een boog naar voren vliegt, links onder je vizier; hij zoekt zelf niets op. Na **3 seconden** zuigt hij alle beestjes in de buurt (ook vliegers) naar zich toe en ontploft hij, op de grond of nog in de lucht; de beestjes worden bevroren en traag) · **Boomerang Disc** (echte oranje zaagschijven met tanden die je wegslingert, door alles heen snijden en terugkomen; hun zuigkracht trekt kleine beestjes mee, zo je richtcirkel in) · **Wingman Drone** (een tot drie kleine hulpdrones die schuin voor je meevliegen en zelf schieten). **Extra's (max 4):** vermogen, koeling, magneet, pantser, nanobots, optiek.
- **Elke golf duurt 60 seconden en eindigt met een baas.** Er zijn **50 eindbazen** (`scripts/swarm/swarm_bosses.gd`), na elkaar; na de 50e begint het rijtje opnieuw, maar taaier. Het zijn de Koningin-mier, Moederwesp en Hive Titan, maar ook flink opgeblazen libellen, wespen, spinnen, kevers, mieren en vliegen, elk met een eigen naam, kleur en een of meer **trucs**: ontploffen (*pulse*), zuur spugen (laat een **zuurplas** achter: vlieg je er laag overheen, dan krijg je een paar seconden schade. De plas blaast langzaam **groene zuurbellen** op die omhoog drijven en op 4–12 m hoogte ploffen; raak je een bel, ook tijdens een snelle passage tussen frames, dan ontploft die meteen met 8 impactschade plus 2,5 s zuurschade. Een natuurlijke plof dichtbij doet 4 impactschade plus zuur), dashen, jongen leggen, een kogelring (*nova*), mijnen, teleporteren, een schild, herstellen, woedend worden onder 40% leven (*frenzy*), uiteenvallen in drie kleintjes (*split*), meteoren, draaiende bollen (*orbit*), webben en bliksem. Bij de aankondiging zie je de naam en de trucs.
- **Waarschuwingen:** elke gevaarlijke aanval wordt aangekondigd. Een gekleurde **cirkel op de grond loopt vol** tot het moment van de klap (rood = ontploffing of landing van de koningin, groen = zuur, oranje = mijn of meteoor, paars = teleport), en een **streep** laat de baan zien van een dash of bliksemstraal (de baas trilt dan even stil). De Moederwesp laat zo ook zien waar ze heen duikt, en de Titan licht op vlak voordat hij spuugt.
- **Tricks lonen:** elke trick geeft 2,5 s sneller vuren en wat extra energie.
- **Trick-abilities (max 2, elk tot lv 3)** kies je bij een level-up. Ze gaan af als je een bepaalde trick vliegt. Bij de flips moet het **strak**: precies één trick en dan recht doorvliegen (even niet draaien); een tweede flip of roll erachteraan telt niet. Er komt geen tekst in beeld: rechts in het midden staan ronde **cooldown-timers** (taartpunt + seconden, READY als hij klaar is, STRAIGHT! als je moet doorvliegen), en met een actief schild zie je een blauwe **schildbalk** boven je HP-balk. De **Flip Blast** knalt met een flits, schudt het beeld, schiet vurige stralen naar elke geraakte vijand en heeft twee nagolven. Elk level van een ability verkort ook de **cooldown** (op de kaart zie je bijvoorbeeld *Cooldown 7s → 5.5s*).
- **Vast in een web:** over je beeld komt een **pixel-art spinnenweb** (blokpixels met schaduw en dauwdruppels) dat in stukjes uiteenvalt als je loskomt.
  - **Flip Blast** (frontflip): een grote explosie om je heen.
  - **Spin Storm** (trippy spin, alleen andere spelmodi): 3 tot 5 seconden kettingbliksem alle kanten op. In insecten-Survival worden zowel de trick als het talent niet toegekend.
  - **Throttle punch** (geen upgrade, altijd beschikbaar): hard gas (>80%), gas los (<25%) en meteen weer hard gas, elke stap binnen 0,6 s, geeft een korte speed boost waarmee je door vijanden ramt (cooldown 2,5 s).
  - **Vacuum** (geen upgrade, altijd beschikbaar): een **Barrel Roll** (of gewone Roll) zuigt 2 seconden lang álle energie op de map naar je toe.
  - **Roll Shield** (barrel roll of roll, alleen insecten-Survival): kies dit talent om 12 / 18 / 25 schild voor 4 / 6 / 8 s te krijgen (cooldown 12 / 10 / 8 s). Zonder dit talent trekt een roll nog wel XP aan, maar geeft geen schild.
  - **Static** (strakke backflip, alleen insecten-Survival): statische elektriciteit ontlaadt op de sterkste vijand in de buurt (baas eerst, anders meeste maximale HP). 35 / 65 / 105 schade, bereik 10 / 13 / 16 m en korte verdoving. Als niemand dichtbij is, blijft de lading 1,5 s klaar. Geen schild.
  - **Flip Shield** (backflip, andere spelmodi): een schild dat 4 tot 8 seconden maximaal **25 schade** opvangt. Je ziet het aan blauwe haken in de hoeken van het beeld en een balk boven je HP (het beeld kleurt niet meer blauw).
  - **Insectenleger:** tussen de baasgolven komen om de circa 10–13 s nieuwe pelotons in linies, vliegende V-formaties en marscolonnes. Een zwaardere raketkever verschijnt vanaf later in de eerste golf of vanaf golf 2 als achterhoede van de grondformatie: twee rugwerpers, meer HP dan gewone insecten, aangekondigd raketsalvo, geen baas.
  - **Vijandelijke bouwploegen:** vanaf ongeveer een minuut of golf 2 komen drie werkmieren met takjes en bladeren naar een bouwplaats. Het luchtafweerkanon wordt zichtbaar opgebouwd naarmate meer mieren aankomen. Schakel de mieren of bouwplaats uit om de bouw te staken; eenmaal klaar schiet het kanon aangekondigde salvo's omhoog.
  - **Groen insectenbloed:** kleine groene spetters op treffers, een grotere explosie bij een kill en tijdelijke groene vlekken op de grond. De partikel- en vlekkenbudgetten zijn begrensd.
  - **Alien-korven** (gloeiende kristalheuvels) zijn spawners: kom je binnen 45 m, dan worden ze wakker en spugen ze steeds nieuwe vijanden uit tot je ze kapotschiet. Kapotte korven blijven kapot.
  - **Bazen** hebben 3× zoveel HP als eerst (behalve de eerste baas van een run, die heeft 3× minder, en de tweede 2× minder), en elke baas heeft een schild of regenereert. Vanaf golf 4 komen er **2 mini-bazen** (GUARD) mee met één truc van de baas. Wespbazen schieten de stekels op hun rug af als **zoekende raketten** en chargen met hun angel.
  - **Knaagdier-bazen** (golf 10, 20, ...): de reuzenrat is een vieze zwart/grijsbruine rioolrat met een bult, benige rugstekels, schurftige plukken, open ribben en een gehecht litteken, uitpuilende bloeddoorlopen ogen, gescheurde oren en een open bek met knaagtanden. Zijn zwarte haakklauwen zitten aan de poten en bewegen mee; bij de klauwslag heft hij zichtbaar zijn voorpoot op en mept omlaag; muis en eekhoorn hebben botstekels, pantserplaten en gloeiende aderen. Nieuwe aanvallen: **klauwslag** (rode flits, dan mept hij je omlaag en weg), **schreeuw** (binnen 45 m vallen je wapens 3 seconden stil) en **ingraven** (stofspoor onder de grond, waarschuwingscirkel, dan springt hij onder je omhoog).
  - **Vlinderbazen** (Painted Lady, Monarch of Ash, Moth of Eyes, Glasswing, Emperor Moth): fladderen om je heen en strooien **gifstof** van hun vleugels.
  - **Ant Towers** (tuin, vanaf golf 4): levende torens van twaalf mieren die zich één voor één opstapelen, achterover buigen en gezamenlijk als een **zweep** toeslaan. De schade, timing en neerwaartse knockback van de vroegere worm blijven gelijk. Na één zweepslag valt de toren uit elkaar: alle twaalf lagen worden afzonderlijke, vallende mieren die na de landing hun normale AI hervatten.
  - **Speed boost** (throttle punch): larven waar je vlak langs of overheen vliegt worden opgezogen.
  - Perk **Web Breaker** (60 kills met de throttle punch): met de dash scheur je door webben en breek je los als je vastzit.
  - **Sweep Laser lock-on** (2× zoveel schade als eerst: 32/s, vanaf lv 3 +50% schade als burn over 3 s; binnen de cirkel krijgt het insect met de **meeste HP** voorrang) (zonder tekst, alleen vormen): is de laser klaar, dan draait er een rode stippelring met drie pijltjes rond je vizier: dat is het auto-aim-gebied (10° op lv 1, +1,5° per upgrade, tot 16°; ook meer bereik). Komt er een insect in die ring, dan verschijnen er om het doelwit na elkaar **3 buitenaardse vormen**, elk met een witte flits en een piepje: 1) een ring met runen-tandjes, 2) hoekige [ ]-klauwen met inkepingen, 3) een driehoek van haakpunten die dichtknijpt. Staan ze alle drie, dan vuurt hij: de vormen pulseren, de driehoek tolt en de **straal volgt het doelwit alleen binnen de centrale cirkel**. Glipt het doelwit tijdens het locken uit de ring, dan zoekt de laser opnieuw; tijdens het vuren stopt de straal.
  - **Dag en nacht in survival (Swarm)**: je begint bij zonsopgang (zoals altijd), daarna wordt het warmer: een gouden middag, een gouden namiddag, een rode zonsondergang en schemer. Rond **baas 10** is het nacht: donkerblauwe lucht met twinkelende **sterren** en een **volle maan**, en blauw maanlicht dat sterk genoeg is om alles goed te zien. Het verloop gaat geleidelijk mee met de golven (eigen lucht-shader `shaders/survival_sky.gdshader`). Test: `--swarmday=0.8` zet het dagdeel vast (0 = ochtend, 1 = nacht).
  - **Tesla Coil (kettingbliksem) met lock-on**: lockt alleen insecten **buiten de middelste cirkel** (de gele Richtkop-cirkel, of een dunne paarse cirkel als je geen Richtkop hebt), in beeld en binnen 45 m. Hij kiest 2 / 3 / 3 / 4 / 5 doelwitten (lv 1–5), steeds de plek met de meeste insecten bij elkaar. Lock-animatie: per doelwit een draaiende zeshoekige bliksemrune met drie tanden die dichtklapt met een witte flits en een tikje, en een flakkerende zigzaglijn die het pad van de bliksem voorspelt. Daarna springt de bliksem door alle doelwitten en slaat van elk doelwit over op alle insecten in de buurt (2 stappen diep), tot **maximaal 60 treffers**. Om de 4 s (lv 4+: 3 s); hij wacht tot 1,5 s op genoeg doelwitten. **Balans:** 7 schade per treffer (lv 3+: 10,5), genoeg voor meer dan de helft van het leven van een gewoon insect in het begin; elk geraakt insect wordt **verdoofd** (1,2 s, +0,2 s per level; bazen een kwart daarvan) en staat dan stil met paarse vonkjes; maximaal **40 treffers**; vuurt om de 2,6 s (lv 4+: ~2 s).
  - **Kettingbliksem afvuren**: de bliksem springt nu zichtbaar hop voor hop naar elk gelockt doelwit (dikke paarse straal met witte kern, zijtakjes, flits en een schokje per hop, met zaps die steeds hoger klinken) en vertakt een fractie later in de insecten eromheen (tikjes, vonken). Raakt hij er veel, dan volgt aan het eind een dreun.
  - Het **vizier** in het midden is nu **rood** (was blauw).
  - **Lure Mines met doelcirkel**: links-onder van je vizier ligt altijd een dunne lichtblauwe cirkel op de grond (50% doorzichtig, volgt de grond en je camera). Is de cooldown klaar, dan **knippert** hij 0,8 s en schuiven drie kleine klauwtekens naar binnen. Daarna worden alle mijnen (4 / 6 / 6 / 6 / 8) in een boog in de cirkel geschoten. Loopt er een insect in de cirkel, dan ontploffen ze meteen bij de landing; anders blijven ze liggen als lokmijnenveld (max 18 tegelijk). De lokpuls van liggende mijnen is nu een zwakke rode gloed in plaats van grote witte koepels.
  - **Barrel Roll-stofzuiger** heeft een cooldown van 20 s, met een eigen icoontje (draaikolk) onder de Throttle Punch rechts in beeld.
  - **Schild uit XP (barrel roll)**: in insecten-Survival alleen met Roll Shield; andere spelmodi behouden het bestaande gedrag. XP die je oppakt tijdens en vlak na een barrel roll-stofzuiger geeft **0,5 schild per XP-punt**, zonder maximum. Het schildbalkje loopt dan verder door (zelfde schaal als je HP-balk); een knipperend streepje markeert 100. Staat je schild aan het eind van het opzuigen **boven de 100**, dan volgt een **SHIELD OVERLOAD**: een blauwe explosie rondom met kracht (schild − 25) / 100. Dus 125 schild = 100% (160 schade), 225 schild = 200% (320 schade, grotere straal). Daarna houd je altijd 25 schild over. Andere schildbronnen (Prop Wash, Flip Shield) verlagen een hoog XP-schild nooit.
  - **Lure Mines richten zelf**: de cirkel zoekt in het linker-onderdeel van je beeld de plek met de meeste vijand-HP (een grote groep of één dikke vijand) en glijdt daarheen; is daar niets, dan ligt hij op de vaste plek links onder het vizier. De mijnen zelf zijn nu blokkige pixel-mijnen (donkere zeshoek, lichtblauwe band, vier stekels en een rood knipperlampje) in plaats van gloeiballen.
  - **Groter Pulse Laser-lockgebied**: het richtvierkant is 20% kleiner in breedte en hoogte dan de vorige versie (halve hoek circa 12,8° op Normal). Alleen doelcentra binnen het zichtbare vierkant locken. De Seeker-kegel blijft onafhankelijk en ongewijzigd.
  - **Eindbazen komen binnen**: grondbazen klimmen uit de grond (rode cirkel, rommelende aarde, kaken open), vliegende bazen duiken uit de lucht; tijdens die 2,4 s zijn ze onkwetsbaar en daarna brullen ze. Om de 9-14 s brult een baas opnieuw (schokgolf-ringen en gegil) en roept hij 3-6 jongen op die uit de grond of de lucht komen.
  - **Kaken**: mieren en spinnen hebben losse kaken die rustig knabbelen en bij een sprong (of aanloop) wijd open klappen, alsof ze je willen vangen.
  - **Vuurvliegjes**: wordt een mierentoren opgebouwd, dan zwermen er 3 vuurvliegjes uit het gat (klein, snel, gloeiend geel achterlijf).
  - **Lure Mines opnieuw**: nu één mijn per keer, zonder doelcirkel en zonder zelf te richten. Lont van 3 s; de laatste 0,8 s een implosie die alles in de buurt naar de mijn trekt, dan de knal (ook in de lucht). Cluster Mines (perk) gooit er 3 kleine mijnen uit die hetzelfde doen.
  - **Armor in procenten**: de ARMOR-balk toont nu bv. *ARMOR 66%* in plaats van *66 / 100*.
  - **Balans**: Lure Mines doen de helft minder schade, de barrel roll-stofzuiger kan nog maar 1× per 20 s, Nanobots healen 0,3 HP/s per rank (was 0,5).
  - **Speciale perks** (keuze bij een level-up zodra 3 wapens op max staan, met een gouden SPECIAL-kaart): **Double Dash** (je spaart een tweede Throttle Punch op; de cooldown loopt door terwijl je er één klaar hebt, HUD toont READY ×2) en **Quick Roll** (barrel roll-cooldown 20 → 10 s).
  - **Flip Blast** ziet er heftiger uit: een strakke ring scherven die over de grond uitwaaiert, zes vuurzuilen rondom en een draaiende spiraal vonken.
  - **Schild-HUD** in de hoekige alien-stijl van de lock-animaties: een smalle, zachte rand, dunne zeshoekjes, en in de hoeken een beugel, een draaiende driehoek en geknikte klauwstrepen (geen cirkels of grote gloed meer).
  - **Geen ratten meer**: de rat-eindbazen zijn vervangen door **DREAD BEETLE** en **PLAGUE BEETLE**, zware kevers die salvo's van 9 bollen schieten. Alle kever-titanen hebben grote ogen met pupillen: rustig rondkijkend, maar vlak voor een salvo kijken ze je recht aan, worden de pupillen groot en kleurt het oogwit rood. Dat is je waarschuwing.
  - **Dash = i-frames**: met de Throttle Punch ben je 0,35 s onkwetsbaar.
  - **Raketten** gaan eerst op een **baas** af als die binnen 60 m is, en doen **2× schade op bazen** (en hun zwakke plek).
  - **Overcharge** vervangt Rotor Blades én Overload: 16 / 14 / 12 / 10 / 8 kills met andere wapens laden 10 / 12 / 15 / 17 / 20 schild. Bij schildbreuk of na maximaal 5 seconden springt een grote vertakkende bliksem door 12–32 nabijgelegen vijanden. Kills uit die bliksem laden het schild niet opnieuw.
  - **Prop Wash** is nu een **vleugelklap rondom**: twee grote doorschijnende vleugels meppen links en rechts van je drone van boven naar beneden, met een dubbele "fwump" (eigen geluid). Schade en terugduw gaan nu alle kanten op (niet alleen vooruit), met een drukgolf en stof rondom. Elke klap geeft je **schild** (5, +1 per level), nooit meer dan 25.
  - **Schild in een buitenaards jasje**: een energieveld van zeshoekige cellen langs de rand van je beeld die in golven oplichten en flakkeren, en in elke hoek een draaiende rune van drie klauwen.
  - Brokstukken vlak voor je camera worden kleiner getekend (geen grote blokken meer in beeld).
  - **Survival-bazen** hebben 20% minder leven (bovenop de korting voor baas 1 en 2); daarbovenop nog eens **50% minder** (insecten- en knaagdierbazen).
- **Uitrusting-vakjes:** bij een level-up zie je bovenaan je vakjes: 5 voor wapens, 4 voor onderdelen en 2 voor tricks. Onder elk vakje hangen flapjes, één per level. De kaart die je kiest laat knipperend zien in welk vakje hij komt en welk flapje erbij komt.
- **Raketkrekels** (vanaf golf 2) hangen verticaal tegen een grasspriet en vuren raketten af. Die ontploffen in de lucht als ze dichtbij komen: de klap duwt je weg en doet schade. Ontwijk ze of schiet de krekel van zijn spriet.
- **Elke 10e baas is een reuzenknaagdier** (rat, muis, eekhoorn, pestrat, eekhoornkoning). Zijn neus gloeit roze: dat is de **zwakke plek** (*WEAK SPOT ×2*), daar doe je dubbele schade. Af en toe gaat hij op zijn achterpoten staan om te snuffelen (neus hoog, goed te raken) en stampt dan neer met een schokgolf. Er wordt geen insect-baas overgeslagen: die schuiven gewoon een golf op.
- Je **pantser** staat onderaan; botsen kost ook pantser. Rode pijltjes aan de rand laten zien waar insecten vlakbij zijn. Kies de moeilijkheid (Makkelijk / Normaal / Zwaar) op de kaart in het Survival-scherm. Je record wordt bewaard.
- **Test zonder te vliegen:** `godot --path . -- --swarmtest=<map>` (opties `--swarmtime=60`, `--swarmdiff=0..2`, `--swarmboss`, `--swarmweap=smart,cryo`, `--swarmpick` voor screenshots van het upgrade-scherm, `--swarmkinds=jumper,weaver` voor alleen die beestjes, `--swarmchest` voor meteen een kist, `--swarmabil` om alle trick-abilities te testen, `--swarmbossid=1..50` voor meteen die eindbaas, `--swarmweb` voor het pixel-web). Close-ups van de beestjes, webben, kisten en larven: `godot --path . -- --swarmzoo=<map>`.

## Survival-menu
Thematisch: de **Swarm**-kaart heeft een geanimeerde pixel-illustratie van de insectenwereld (zwerm rond een drone met schild, een kever-baas aan de horizon), de **Star Fortress**-kaart het Sterrenfort met jagers (eigen ontwerp: ronde cockpit, vleermuisvleugels) die in formatie langs vliegen en lasers schieten. Op de achtergrond lopen mierenstoeten langs de randen, gloeien vuurvliegjes en schiet af en toe een jager over het scherm.

## STERRENFORT: survival in de ruimte 🛰
Dezelfde survival als de Zwerm (wapens, upgrades, energie, kisten, munten), maar dan rond een **gigantisch, bolvormig ruimtestation**. Eigen ontwerp, geïnspireerd op de grote ruimte-sagafilms.
- **De map is een bol.** De zwaartekracht trekt naar het midden, dus "omlaag" is overal de romp: je kan er helemaal omheen vliegen. Op de romp: panelen, groeven met lichtjes, torens met knipperlichten, een **geul** (trench) die helemaal rond loopt en een grote **lenskrater** met een rood gloeiende kern. Boven je: sterren, een nevel en een planeet.
- **Geschutskoepels** duiken op uit de romp in de buurt en vuren dubbele groene lasers zodra je boven hun horizon komt. **Jagers** (met vleermuisvleugels) vliegen aanvalsrondes en komen ook in **eskaders** in formatie. **Bommenwerpers** cirkelen om je heen en schieten langzame plasmabollen.
- **Bazen** (om en om, steeds sterker): de **Schaduw-ace** in een zwarte jager met rode lasers (ontwijkt als je hem raakt en roept escortes op) en de **Kruiser**, een groot schip met geschutstorens dat zelf jagers lanceert.
- **Veel details op en rond het station** (28 soorten): satellieten in een baan, **liften** met glazen schachten en cabines die op en neer gaan, honderden lampjes die branden en knipperen, draaiende schotelantennes en radars, looplichten over de romp, brandende stuwmotoren, fakkels met flikkerend licht, zwaaiende zoeklichten, **hangars met een krachtveld waar je in kan vliegen**, tractorstralen met opstijgende ringen, energiepulsen in de krater, zonnepanelen, stoomventielen, pijpleidingen, vrachtshuttles die rondvliegen, hijskranen, **bruggen over de geul** (vlieg eronderdoor!), hologram-globes, een asteroïdengordel, reparatiedroids, lichtsnoeren, een landingsbaan met lichtpijlen bij de start, flitsende energiespoelen, glazen observatiekoepels, een half gebouwde ring in de verte, geschutbatterijen die salvo's de ruimte in schieten, navigatieboeien die een vliegroute markeren en schildgenerators met een glinsterend hex-schild (je kan erdoorheen).
- **Doelcomputer-OSD:** amber hoekframes, een horizon ten opzichte van de romp onder je, snelheid- en hoogteladders, je schild en energie. Het richtvierkant van de Pulslaser werkt hier net zo (rode hoeken bij een slot).
- Vlieg je te ver weg of onder de romp, dan word je teruggezet. Let op: tricks worden herkend t.o.v. de wereld-as, dus aan de zijkant van de bol kunnen ze anders tellen.
- **Operaties (geregisseerd, eindeloos).** Het Sterrenfort is geen invasie zoals de zwerm, maar een reeks **operaties** met Reyes en Kit aan de radio. Elke operatie begint met **navigeren**: een blauwe *OP ZONE*-markering ergens op de romp (110–170 m verderop) waar je heen moet vliegen. Daar wacht de opdracht:
  - **SABOTAGE**: sensor-relais slopen.
  - **BREACH**: schildgeneratoren uitschakelen; vlieg **binnen hun schildbel** om ze te raken.
  - **GUNLINE**: zware geschutsbatterijen (sterkere turrets) en vanaf level 3 ook vriesturrets.
  - **CONVOY**: vrachtschepen onderscheppen voor ze wegspringen.
  - Elke 3e operatie een **baas** (Schaduw-ace, Kruiser of Carrier, steeds sterker); elke 8e een **dreadnought**.
  - Na elke opdracht een **gevechtsgolf**: jagers en bommenwerpers, vanaf operatie 4 een eskader **interceptors** (met een Talon als leider) en vanaf operatie 5 **gunships** (zware rode bommenwerpers die een waaier van 3 plasmabollen schieten). Na een baas een level-up.
  - Bovenin staat *OPERATION n*; je record telt het aantal operaties.
- **Test zonder te vliegen:** `godot --path . -- --swarmtest=<map> --swarmmap=station` Met `--opsfly --opskill` vliegt de testpiloot zelf naar de OP-zone en sloopt hij de doelen. (zelfde opties als de Zwerm; `--gravtest` controleert de zwaartekracht). Close-ups van de schepen: `godot --path . -- --spacezoo=<map>`; langs alle details: `--spacetour=<map>`.

## STARBREAKER: Thomas' missies 🚀
Een **losse game** in hetzelfde project, met een eigen titelscherm en eigen scène (`scenes/starbreaker.tscn`). Start hem via de knop **STARBREAKER** in het hoofdmenu; met **◀ FPV TRICK RUN** ga je terug. Je kalibratie (zender/gamepad) wordt gedeeld, de voortgang staat apart (`user://starbreaker.cfg`).

**Het verhaal.** Het Dominion heeft het Sterrenfort boven Calder's World geparkeerd. Geen oorlogsschip komt dichtbij, maar een drone zo groot als je hand wel. Piloot: **Thomas** (roepnaam Ember Six). Met hem praten **Cmdr. Reyes**, **Sgt. Brannock** (de instructeur), **KIT** (de boordcomputer) en de vijand, **Admiraal Vorn**. Alle dialogen worden uitgesproken (tekst-naar-spraak van je computer, elk personage een eigen stemhoogte) met ondertitels en een **pixel-art portret**: een halve figuur in low-poly 3D (platte vlakjes en een inktrand) die op ongeveer 72 pixels breed wordt getekend en scherp vergroot, met helderheid in stappen en een donkere pixelrand, gebaseerd op schetsen uit een schetsboek: blokhoofden, twee tot vier ronde ogen, lange driehoeksneuzen, elfenoren en ringoorbellen (Thomas met blond krulhaar en een blonde snor, Reyes met groen haar, een rode huid en groene lippenstift, Vorn met scherpe tanden). Ze hebben geen mond: het hoofd bestaat uit twee delen en tijdens het praten klapt de bovenkant op en neer; de snor, de lippen en de tanden laten zien waar het hoofd opensplijt. Ze gebaren ook met een arm, knipperen ze en hoor je **8-bit praatgeluidjes** (elk personage een eigen toonhoogte), ook tijdens het vliegen.

**Simulator-training (throttle training).** Vier eindeloze parcoursen in een neon-simulator: obstakels komen op je af, je vliegt tot je crasht en krijgt een **topscore** (afstand + bonus voor gepasseerde rijen en *close calls*, met een multiplier voor reeksen). Haal **250 m** om het volgende parcours te openen:
1. **Throttle control:** de simulator vliegt je vooruit; je kan alleen stijgen en dalen met de throttle (zweven ≈ 40%). Gaten in muren, trappen, lage en hoge balken.
2. **Yaw & roll:** hoogte staat vast. Yaw draait je neus; roll is **acro**: de drone blijft gekanteld staan (en schuift opzij) tot je hem zelf terugrolt. Zo slalom je langs pilaren en door verticale gaten.
3. **Full acro:** alles samen, echte acro zonder zelfnivellering: pitch naar voren om te vliegen, gas om je hoogte te houden, roll en yaw om te ontwijken. Een langzame **purge wall** jaagt je op.
4. **Ace exam:** hetzelfde in acro, maar met bewegende obstakels en een snellere muur.

**Missies.** Na de eerste drie parcoursen gaan de missies open. Elke missie start vanaf het dek van het moederschip **Resolute**, net buiten het Sterrenfort, en begint met een **briefing** (gesproken, met een tactisch hologram) en speelt op het Sterrenfort, met alles uit de ruimte-survival (geschutskoepels, jagers, bommenwerpers, upgrades). De bazen zijn **stilstaande doelen op de romp** en **grote schepen in een baan rond het station**:
1. **First Strike** (voor nieuwe piloten): een verrassingsaanval op de eerste van 3 **sensorsatellieten**. Daarna ga je meteen een level omhoog en kies je een upgrade; dan komen 2 golven jagers en een baas (gunship). Daarna heb je tijd voor de tweede satelliet, weer een upgrade, 2 zwaardere golven en de zwarte jager, en dan de derde satelliet. Tot slot verschijnt de **stargate** (een gepantserde ring met een draaiende binnenring, steunarmen met knipperlichten en een draaikolk vol lichtstrepen). Tot je erdoorheen vliegt blijven er golven jagers komen; zodra je erdoor gaat spring je in **hyperspace** en is de missie meteen klaar. Satellieten hebben een schild tot ze aan de beurt zijn.
2. **Shield Breakers:** 4 schildgeneratoren; hun schild valt pas weg als je er heel dichtbij vliegt. Daarna komt de Schaduw-ace.
3. **Supply Line:** 3 vrachtschepen in een baan; schiet hun motoren kapot voordat ze aanmeren. Daarna eerst een upgrade en drie golven jagers en bommenwerpers (met nog een upgrade ertussen), zodat je sterker wordt. Pas dan komt de **Escort Carrier** (eindbaas) van ver aanvliegen: een plat vliegdekschip met amber landingslichten en een hangarmond waar steeds jagers uit komen. De dock-timer staat stil zolang er vijanden om je heen vechten (*HELD: DOGFIGHT*), dus je hebt geen haast zolang het gevecht loopt.
4. **The Big Gun:** de krater is een superlaser. Eerst 4 condensatorpilaren op de rand (elke pilaar geeft je 20 s extra), dan de kern. Te laat? Dan vuurt het kanon. Is de kern kapot, dan komt de **Crater Warden** (eindbaas) uit de krater.
5. **Iron Admiral:** het vlaggenschip *Iron Verdict*: eerst de 4 geschutsbatterijen en 2 motoren, dan ligt de brug open. Het schip lanceert zelf jagers.
6. **Starbreaker:** 3 koelventielen in de geul, dan **Vorn's Last Ace** (eindbaas), dan de reactor in de krater, en dan **klimmen naar 70 m** voordat het station ontploft.

**Badges.** Na een missie krijg je naast de uitslag 8 medailles in brons, zilver of goud, elk met een tekeningetje: Ace Pilot (kills), Treasure Hunter (kisten), Scavenger (munten), Showboat (tricks), Iron Hull (weinig schade), Sharpshooter (critical hits), Giant Slayer (bazen) en Overclocked (drone-level). Ga met je muis op een badge staan, of blader er met je sticks doorheen (roll = links/rechts, pitch = rij omhoog/omlaag), en je ziet wat hij betekent, je stand en hoeveel je nog nodig hebt voor de volgende rang.

**Pixel-art.** Het startscherm (racebaan en Sterrenfort) en de achtergrond van de Starbreaker-menu's worden op een klein doek getekend en zonder vervaging opgeschaald: grove, scherpe pixels. Alle menu's gebruiken het pixel-lettertype *Pixelify Sans* (open OFL-licentie, `assets/fonts/`) en hebben vierkante hoeken.

**Vries-turrets.** Elk vrachtschip in missie 3 heeft een vries-turret tussen de containers. Die laadt zichtbaar op (het ijskristal gloeit blauw) en schiet dan een trage ijsbol die je een beetje volgt. Raakt hij je, dan ben je ruim 2 seconden **bevroren**: je drone wordt flink afgeremd en er groeit pixel-ijs over de randen van je beeld. De turret telt niet als missiedoel; je mag hem kapotschieten, en hij gaat mee als het vrachtschip ontploft.

**Eindbazen en koepels.** Elke missie heeft een eigen eindbaas (Gunship en Black Fighter, Shadow Ace, Escort Carrier, Crater Warden, de Iron Verdict, Vorn's Last Ace). Tijdens een eindbaas loopt er geen tijdsdruk. In elke missie duiken er ook **geschutskoepels** op uit de romp (meer in latere missies).

**Startplatform.** Je begint 60 m boven de romp op het dek van de Resolute. Tot je opstijgt kijk je vanaf het platform uit over het Sterrenfort; zodra je gas geeft schakelt het beeld naar je FPV-camera.

**Weg via de stargate.** Elke missie eindigt bij de **stargate**: als het doel gehaald is gaat de ring open en vlieg je erdoorheen om naar huis te springen. In missie 6 klim je eerst weg van de ontploffende reactor en vlieg je daarna door de gate.

**Moeilijkheid.** Rechtsonder op het Starbreaker-titelscherm kies je **Easy, Medium, Hard of Insanity**. Dat geldt voor de missies (vijanden sneller, taaier, harder schieten) en voor de simulator (Easy loopt trager op, Hard en Insanity beginnen sneller en worden sneller zwaarder). De keuze wordt bewaard.

**Golven.** In de missies komen de vijanden in golven: eerst ±12 s rust, dan een eskader dat langzaam groter wordt (sneller als je alles opgeruimd hebt). Vijanden schieten minder snel dan in de survival en worden per missie minder snel taai.

Doelen hebben markeringen met hun afstand en levensbalk, en pijlen aan de rand als ze buiten beeld zijn. Vijanden krijgen **rode hoekjes** als je ze ziet (met de afstand als ze dichtbij zijn) en een **rode pijl** aan de rand van je beeld als ze buiten beeld in de buurt zijn; eindbazen zijn roze.

**Rustiger station.** Het Sterrenfort heeft de helft minder losse 3D-objecten op de romp; in plaats daarvan staan er meer platte details op de romp zelf: waarschuwingsstrepen, ventilatieroosters, pijlen, lichtpuntjes en knipperende looplichten.

**Vijanden vliegen niet door objecten.** Jagers en bommenwerpers kijken met een straal vooruit en buigen om torens, bruggen en schepen heen; als ze toch iets raken, worden ze teruggezet en kaatsen ze af. Hun lasers (en die van jou) stoppen ook bij muren. Koepels verschijnen alleen op een vrije plek.

### Campagne 2: GROUND WAR 🌲 (Calder's World)
Het Sterrenfort is weg, maar een deel van de Dominion-bemanning is op tijd ontsnapt naar de planeet **Calder's World** en heeft daar in het geheim basissen gebouwd. In het missiescherm staan nu twee **tabbladen**: **CAMPAIGN 1** (de zes Sterrenfort-missies) en **CAMPAIGN 2**. Campagne 2 gaat open zodra alle missies van campagne 1 gehaald zijn.

**De kaart.** Een stuk planeet van ongeveer 900 × 900 m: heuvels, een diepe **kloof** met een weg op de bodem, bossen (dennen en loofbomen, je kunt er niet doorheen), rotsblokken en bergen langs de rand. Overal liggen Dominion-basissen: de **afluisterpost** in het noordwestelijke bos (antenne, bunker, zoeklichten), **radarstation Halo** (draaiende schotels), **brandstofdepot Kessel** (grote tanks), een **kolonistenkamp** met wachttorens en de hoofdbasis **Iron Root** met een hangar in de berg. Je start op onze eigen landingsplaats (LZ) in het zuiden en eindigt elke missie daar ook weer: vlieg terug naar de LZ en zak onder de 6 m. Overdag is het een warme schemering, 's nachts schijnt er een blauwe maan. In de briefing zie je een tactische kaart met de basissen, de kloof en je route.

**De Night Owls (je squad).** In squad-missies vliegen drie AI-drones met je mee, elk met een eigen kleur, portret, stem en naamlabel boven hun drone:
- **Sgt. Brannock** (groen): zwaar en voorzichtig, veel pantser, harde maar trage schoten, blijft dicht bij je.
- **Spark** (oranje): jong en snel, draait scherp en vuurt snel.
- **Bolt** (teal): sluipschutter, blijft achter en schiet van ver met een lange straal.

Ze vliegen formatie, zoeken zelf doelen en roepen over de radio (*"Bandit on your six!"*, *"Splash one!"*, *"Missile! Break!"*). Met de **bevelknop** wissel je van bevel: **Q** of **Tab** (of **1/2/3**), of een vrije knop/schakelaar op je zender (niet je reset-knop): **ATTACK** (vrij jagen), **COVER ME** (dicht bij jou, eerst wie op jou jaagt) en **REGROUP** (terug in formatie). Links in beeld zie je het squadpaneel met hun pantser. Krijgt een squadlid te veel schade, dan valt hij rokend uit en is hij de rest van de missie weg.

**Dogfights.** Dominion-**interceptors** zijn sneller en slimmer dan de jagers in de ruimte. Ze komen in **elementen van 2 tot 4** in formatie aanvliegen, proberen achter je te komen en breken hard weg als jij op hun staart zit. Komt er een achter je met zijn neus op jou, dan zie je **LOCK WARNING** met een pijl en piept het steeds sneller; is de lock rond, dan vuurt hij een **raket**: *MISSILE · BREAK!* met een pijl en de afstand. Raketten kunnen minder scherp draaien dan jij: maak op het laatste moment een harde bocht en hij schiet voorbij (*MISSILE EVADED*). Interceptors jagen ook op je squad. Het element van **Talon Lead** (rode staart) heeft een taaiere leider.

**Zoeklichten en alarm.** Bij geheime basissen zwaaien zoeklichten heen en weer. Pakt een bundel je, dan kleurt hij rood, gaat hij je volgen en loopt de **ALARM**-meter bovenin vol (*SPOTTED! BREAK THE BEAM*). Bomen, heuvels en gebouwen houden de bundel tegen; uit het licht zakt het alarm langzaam weer. Op Easy loopt het alarm trager op, op Insanity veel sneller.

**Missies (deel 1):**
1. **Whisper** (nacht, solo): je vliegt een **ongewapende spionagedrone** naar de bosrand, dan naar de afluisterpost. Blijf binnen 24 m van de antenne tot de **download** op 100% staat (alleen binnen bereik loopt hij op); ondertussen hoor je onderschepte Dominion-radio die de volgende missies verraadt. Vol alarm = missie mislukt. Daarna terug naar de LZ zonder gezien te worden. Het is een **silent drone**: max **10 m** boven de grond (onder de lampen van de wachttorens; wie in de buurt boven een lamp hangt, wordt toch gezien), en hard vliegen maakt **lawaai** (geluidsmeter) waardoor het alarm oploopt. Geen upgrade-kisten in deze missie. Alle missiepunten liggen op de grondhoogte van de map en gaan af zodra je erboven vliegt. De drone is **fragiel**: een botsing kost 14–40 HP en de grond raken (landen) breekt de propellers (7 HP per halve seconde); alleen op de LZ mag je neerzetten. Op de terugvlucht, zodra je 80 m van alle zoeklichten weg bent, krijg je over de radio het verhaal van de Dominion (de Kessel Combine, Marshal Kade, "black milk").
2. **First Contact** (met de Night Owls): sabotage rond radarstation Halo. Eerst naar de bergkam, dan **2 radar relays** opblazen (gevolgd door een dogfight tegen 2×2 interceptors), upgrade, **3 power pylons** opblazen (gevolgd door twee elementen van 3), upgrade. Dan zie je **pijpleidingen een grot in lopen**: je vliegt alleen de tunnel in en blaast de **pomp** in de kamer op. Zodra je de grot uit bent wachten **drie Dominion-azen** met veel meer HP en eigen namen: **Major Hask**, **Capt. Vey** en **Lt. Krull** (plus escorte). Ze schelden je uit over de intercom, ook als ze half kapot zijn en als ze neergaan. Daarna upgrade en terug naar de LZ.
3. **Demolition** (squad): eerst de **3 flakgeschutten** rond Depot Kessel, dan boven elke **brandstoftank** 3 seconden zweven om een lading te plaatsen. Daarna heb je **12 seconden** om minstens 60 m weg te komen voor de tanks ontploffen (te dichtbij = flinke schade). Dogfight en terug naar de LZ.
4. **Deep Seam** (alleen, nacht, **eigen map: de mijn onder Kessel**): je begint onderin de liftschacht. Kronkelende tunnels met houten stutten, rails, mijnkarren en **balken dwars door de tunnel** (eronder of erover), schachten omlaag en **geschutstorentjes**. Een pijl *THIS WAY* wijst de weg. In de grote kamer blaas je de **Deep Drill** op, en dan ontploft de hele mijn: een **vuurmuur raast door de tunnels achter je aan** en je moet terugracen naar de lift. Haalt het vuur je in, dan verbrand je. Het HUD toont hoe ver de explosie achter je zit.
5. **Canyon Run** (squad): een konvooi van **6 tankwagens** rijdt (langzaam) door de kloof naar het westen, met 2 elementen escorte. **Twee trucks hebben een geschutskoepel** op het dak (gaat mee kapot met de truck). De trucks hebben botsing (je vliegt er niet doorheen) en elke ~22 s duikt er een element interceptors op je neer zolang er trucks rijden. Op de randen van de kloof staan **4 sluipschutters**: zien ze je, dan bouwen ze een **lock** op (LOCK WARNING + een rode richtstraal die steeds feller wordt) en vuren één snelle, harde kogel. Breek de lock door achter de rotswand te duiken of uit bereik (±95 m) te vliegen. Blaas alle trucks op voor ze de kloof uit zijn, anders mislukt de missie. Daarna komt de Talon wing op je af.
6. **Blackout** (squad, nacht): radarstation Halo heeft nu **zoeklichten**. Houden ze je te lang vast, dan gaat het alarm en komen er **interceptors bij** (de missie mislukt niet). Vernietig de **3 radarschotels** op de torens en de **power core**, dan nachtjagers.
7. **Air Superiority** (squad): twee grote golven interceptors (de tweede met een Talon-leider), upgrade, en dan **Col. Draven** met zijn wingmen **Lt. Ash** en **Lt. Rook** (azen met eigen teksten).
8. **Lifeline** (squad): schiet de geschutsnesten op de **4 wachttorens** van het kolonistenkamp kapot (niet de koepels raken), zweef bij **3 koepeldeuren** om ze te openen, en **verdedig het kamp 50 seconden** tegen aanvallen terwijl de shuttles de kolonisten ophalen.
9. **Iron Root** (finale, squad): flak op de hoofdbasis, negen verdedigers, en dan **Marshal Kade** zelf. Daarna vlieg je de hangar in en kom je in **de diepte onder Iron Root** (tweede eigen map: stalen gangen met rode lampen en geschut). Blaas de **reactor** op en race de explosie (nog sneller) naar buiten.

**Testen zonder te vliegen:** `godot --path . -- --sbtrain=<map> --sbcourse=throttle|yaw|combined|ace` (een testpiloot vliegt het parcours), `--sbmission=<map> --sbid=m1..m6|g1..g5 --sbkill [--sbuipick] [--sbweapons]` (loopt alle fasen van een missie door en telt of vijanden in muren komen; `--sbuipick` kiest upgrades via het echte keuzemenu, `--sbweapons` geeft alle wapens op het hoogste niveau) en `--sbmenu=<map>` (screenshots van alle schermen).

## BANDO: Verlaten Fabriek
Open map, onderdeel van **VRIJ VLIEGEN** (zie hieronder). Geen timer, de accu raakt niet leeg. De map schaalt mee met je drone.
- **Fabriekshal** met kapotte ramen, gaten in het dak, een slingerende kraanhaak, loopbrug, oven, lasvonken en een half dichte roldeur.
- **Schoorstenen** met rook en knipperlichten. Alle drie zijn **hol** met uitgebroken gaten: vlieg onderin naar binnen, halverwege door een gat weer naar buiten (*Chimney Window*, *Chimney Hole*) of helemaal boven eruit voor *Chimney Sweep* (1500 + trip!). De omgevallen schoorsteen ligt als buis op de grond (*Pipe Dream*).
- **Koeltoren**: hol, onderin open, boven eruit, en de wand zit vol **kapotte stukken**: gaten waar je in en uit kan (*Tower Breach*), met brokstukken op de grond.
- **Ingestorte snelweg**: één stuk ligt als helling op de grond, één stuk ontbreekt (*Mind The Gap*), auto's balanceren op de rand en er hangt er één bevroren in de lucht.
- **Winkelcentrum "MEGA MALL"** met gaten in het dak, een kapot glazen koepeldak (*Skylight Dive*), atrium met roltrappen, winkels met neon en een fontein met reuze neon-flamingo.
- **Neergestort vliegtuig**: elk stuk is hol. Vlieg door de romp (*Fuselage Run*), door de staart en de open staartkegel (*Tail Section*, *Tail Cone*), door de losse cockpit (*Cockpit*) en door de lege motormantels (*Engine Thread*).
- **Autokerkhof** met stapels platte auto's en een kraan met magneet, **containers** om doorheen te vliegen, **watertoren**, **hoogspanningsmast** met vonkende kabel, **brandende olietank**, een **zeppelin** en **zoeklichten**.
- **Vogels**: kraaien rond de schoorstenen, meeuwen boven de mall, een zwerm spreeuwen die een groot rondje over het terrein vliegt, en duiven op de brug en het fabrieksdak die opvliegen als je langskomt. Vlieg vlak naast een vogel in dezelfde richting voor de doorlopende trick **Bird Buddy**. Vogels kijken vooruit en buigen af voor muren, daken en schoorstenen: ze vliegen nergens meer doorheen.
- **Murmuration**: hoog boven alles (boven de zeppelin) golft een wolk van ruim 300 spreeuwen die samen uitrekt, draait en ademt. Vlieg erin mee voor de doorlopende trick **Murmuration** (meer punten dan Bird Buddy). Kom je te dichtbij, dan wijkt de zwerm voor je uit.
- **Gouden ringen** wijzen een vloeiende lijn door de hele map.
- **Nieuw, achterin (de map is ruim twee keer zo lang):** een **kantoortoren** met 10 ramen boven elkaar (*Split-S Ladder*, zie Object-tricks) en een gat in het dak (*Tower Top Drop*), een **rangeerterrein** met open goederenwagons (*Boxcar Run*), locomotief, seinbrug (*Signal Bridge*) en een spoortunnel (*Train Tunnel*), en een **parkeergarage van 4 lagen** met gaten in de vloeren (*Level Scrape*, *Parking Drop*) en een paal op het dak.

- **Nog verder achterin:** een **bouwkraan** met een holle vakwerkmast (*Crane Mast Dive*: duik er bovenin in en vlieg onderin weer uit), een draaiende giek en een slingerende container, een **graffitipark** met muren vol neon-gaten (*Graffiti Hole*), een groot **reclamebord** "SEND IT" (*Under The Billboard*, *Billboard Slot*) en brandende tonnen.

## JUNGLE (tier 5)
Een nieuw thema dat opengaat zodra je alle levels van de **5"-tier** hebt gehaald. Een tunnel dwars door de jungle: muren van bladeren en boomstammen, een bladerdak, hangende lianen en lichtgevende paddenstoelen. De jungle schaalt mee met je drone. Levels: **Jungle Tunnel**, **Slangenkuil** (veel slangen) en **Apentempel** (veel apen).
- **Insecten**: de hele tijd vliegen er duizenden lichtgevende insecten en libellen met je mee, allemaal dezelfde kant op: richting de uitgang.
- **Slangen**: een slangenkop met open bek steekt uit een mosrots. De enige weg is erdoorheen: vlieg de bek in (*Snake Mouth*), door het holle S-vormige lijf en kom bij de staart weer uit (*Out The Tail*, 900 + trip).
- **Apen** zitten op takken, rotsen en tempelrichels en **gooien stenen** naar je. Ze mikken op waar je straks bent, dus blijf bewegen. Geraakt = crash. Rakelings ontwijken = **Stone Dodge**.
- **Takken** kris-kras door de tunnel, **lianengordijnen** die heen en weer zwaaien, een **tempelpoort** met slingerend blad en geheime zijdeurtjes, een **holle boomstam**, **vleesetende planten** die dichtklappen, een **waterval** om doorheen te vliegen, een **reuzenspinnenweb** met de spin ernaast, en **wortelbogen**.

## Object-tricks: tricks die bij een object horen
- **Trick-borden** 🛑: langs de weg staan blauwe borden met een trick erop ("SPLIT-S ×2 BONUS"). Doe die trick bij het object waar het bord bij hoort en je krijgt een **extra multiplier** (*BORD-BONUS*).
- **Split-S Ladder**: soms staan er **ramen boven elkaar** (in levels 2 tot 10 hoog; de bando-kantoortoren heeft er 10). Split-S van raam naar raam naar beneden: elke stap telt (*Split-S Ladder ×n*). Andersom, met een **Reverse Split-S** of Power Loop omhoog = *Reverse Ladder*. Haal je alle ramen in één keer: **LADDER MASTER** (3000).
- **Palen** (lantaarnpalen, vlaggenmast, ventilator): een **Trippy Spin** langs de paal omhoog of omlaag = *Barber Pole ↑/↓*, een 360 yaw = *Pole Spin*, en er een heel rondje omheen vliegen = **Orbit**.
- **Reverse Split-S** is nieuw: halve backflip omhoog + halve roll, en je vliegt de andere kant op weg.

## Thema's met een eigen sfeer
Elk level-thema heeft nu een eigen inrichting in plaats van alleen tunnelwanden:
- **Huis**: houten vloer, tapijt, behang, bank, boekenkast, schilderijen en kerstlampjes.
- **Garage**: olievlekken, gereedschapswand, werkbank, banden, een fiets en tl-buizen.
- **Magazijn**: stellingen met pallets en dozen, hallampen, ZONE-borden en een heftruck.
- **Gymzaal**: veldlijnen, matten, wandrekken, basketbalring, klimtouwen en een scorebord.
- **Skatepark** (open lucht, bij zonsopgang): een echt park met richels met coping, een gaashek met bomen erachter, graffiti, bankjes, boards tegen het hek en lantaarns. De obstakels zijn echte skatepark-elementen: quarterpipes, een halfpipe, een stair set met handrail, een full pipe, een funbox, een bowl, een rail garden, een kicker-gap en een manual pad. Overal rijden **skaters** die tricks doen: kickflips, boardslides, carven in de bowl en rondjes in de full pipe. Raak ze niet! Daarnaast staan er echte **drone-obstakels**: een lichttruss met schijnwerpers (onder of over de balk), een sponsorbanner met uitgesneden gaten, gestapelde zeecontainers (erdoor of door de kier ertussen) en een slalom langs reclameborden met een gat in het laatste bord. Bankjes staan er nog maar af en toe.
- **Groeve**: rotsblokken, gesteentelagen, bandensporen, lichtmasten en een dumptruck.
- **Parkeergarage** en **bando** zijn de night drive-thema's (zie hieronder).

**Thema-obstakels.** Elke race krijgt naast de vaste bibliotheek eigen obstakels die bij het thema passen, en ook de bibliotheek krijgt een thema-skin (de bewegende bollen worden voetballen in huis, dozen in het magazijn, olievaten op de scrapyard, rotsblokken in de groeve). Voorbeelden: een voetbalwedstrijd en een kussenfort (huis), gereedschapswand en hangende fietsen (garage), basketbalringen en klimtouwen (gym), palletstellingen, een heftruck en een lopende band (magazijn), slagbomen (parkeergarage), geplette autowrakken, een kraan met magneet en rollende vaten (scrapyard), rollende rotsblokken, een graafmachine en een dumptruck (groeve).

**Dichte tunnels.** Waar de tunnel breder of hoger wordt zit nu altijd een overgangsstuk, en buiten-levels hebben onzichtbare muren tot ver boven de wanden en aan begin en eind: je kan niet meer uit de baan vliegen.

## Night drive (tunnel-levels)
De parkeergarage- en bando-levels voelen als een nachtrit: **lantaarnpalen aan het dak** (natrium-oranje, LED-blauw of geel, met lichtkegel naar beneden), **vangrails** met reflectoren en **struiken** langs de kant. Buiten staan de lantaarnpalen op een paal met arm.

## Dag/nacht, licht en glas
- In het hoofdmenu kies je **☀ DAG** of **☾ NACHT** (wordt bewaard). Overdag: blauwe lucht, zon met schaduwen, minder vuurvliegjes.
- Dynamische **Global illumination (SDFGI)**, SSIL en de gekoppelde ambient-occlusionpass zijn verwijderd vanwege GPU/drivercrashes. De verlichting, schaduwen en glow blijven behouden; oude GI-instellingen worden genegeerd.
- **Glas**: ruiten in de ramen (soms gebroken, met scherven), een glazen doolhof als obstakel en glazen tafels.

## Beginscherm: je drone reageert op je sticks
In het hoofdmenu zie je je drone van achteren. Beweeg je sticks en de drone draait echt mee, met je eigen rates: zo zie je hoe een roll, flip of yaw eruitziet van buitenaf. Onderin staan je twee sticks (gimbals) en wat de drone doet ("ROLL rechts", "PITCH voorover (front flip)"…). Laat je los, dan komt hij weer rustig recht te hangen.

## Scorebord 🏆
Per level en per vrije map je **top 5** (score, datum, tijd, crashes, drone), met medailles, plus je racerecords.

## FPV-extra's (gebaseerd op de echte FPV-wereld)
1. **OSD-stijlen** (Instellingen): *Betaflight* (crosshair, kunstmatige horizon, zijbalken, spanning met sag, stroom in A, mAh, LQ/RSSI, vliegtijd, knipperende waarschuwingen LOW BATTERY / LINK LOW), *DJI/digitaal* (signaalbalkjes, bitrate in Mbps, latency in ms), *Race* (timer + spanning) en *Minimaal*.
2. **Videoverbinding** (Instellingen): *Analoog* = het beeld wordt geleidelijk ruizig (sneeuw, verspringende lijnen, kleur valt weg) als je ver weg vliegt of achter een muur zit, en bij een crash. *Digitaal HD* = het beeld blijft strak tot het signaal echt slecht wordt, en breekt dan op in blokjes en hapert (zo werkt DJI/Walksnail ook). *Schoon* = geen storing.
3. **Ghost**: je beste run (hoogste score, of snelste race) wordt opgenomen en vliegt de volgende keer als doorzichtige drone met je mee, zoals een DVR-ghost in racegames.
4. **Proximity**: snel en rakelings langs muren, vloer of plafond scheren geeft doorlopend punten (*Proximity*), en rond een paal vliegen geeft *Orbit*.
5. **Krappe gaps**: hoe kleiner de opening ten opzichte van je drone, hoe meer punten: *Tight Gap* (+50%), *Needle Threader* (×2), en vlak langs de rand van een grote gap: *Close Shave*.
6. **Spots**: vaste uitdagingen per vrije map (zie tabel hierboven), met credits als beloning.

**Bronnen** voor deze extra's:
- [Betaflight OSD-tab (documentatie)](https://betaflight.com/docs/wiki/configurator/osd-tab)
- [Oscar Liang: Betaflight OSD uitgelegd](https://oscarliang.com/betaflight-osd/)
- [Rotor Riot: FPV Freestyle Tricktionary](https://rotorriot.com/blogs/tutorials-guides/fpv-freestyle-tricktionary)
- [Analoog vs digitaal FPV (uavmodel)](https://blog.uavmodel.com/digital-vs-analog-fpv/)

## DOJO: bewegingstraining 🥋
In het hoofdmenu (Freestyle) staat **DOJO**: een groot vierkant trainingsveld, zoals een voetbalveld, met tatami-vloer, lijnen, rode palen, lantaarns, een torii-poort en hoge hoektorens met vlaggen. Je kunt tot **24 m hoog**. Geen wapens en geen upgrades: alleen vliegen.

- **100 levels**, van makkelijk tot heel moeilijk. Elke 20 levels krijg je een nieuwe band: wit, geel, groen, bruin en zwart.
- **Geen resets:** de levels lopen in elkaar over. Na elk level (gehaald of niet) bouwt de dojo het volgende op. Vlieg dan naar de **rode markering** (een rode ring met een lichtzuil, en een pijl op je scherm) om het te starten.
- De soorten wisselen elkaar af:
  - **Dodge:** overleef een aantal seconden. Lasers vuren dwars door het veld, vlak bij waar je bent: eerst knippert een gele waarschuwingslijn, dan gaat de laser aan en **blijft hij aan tot het level klaar is**. Later komen er ook balken (eroverheen of eronderdoor) en muren met een gat.
  - **Gates:** vlieg in volgorde door de gates. **Raak je een gate, dan telt die doorgang niet** (de gate wordt even rood), maar je bent niet dood. Er zijn **geen verplichte tricks** meer: puur vliegen, met lange parcoursen (8 gates in het begin tot 19 in de laatste levels). De gates staan in **bouwstenen**: losse gates, slaloms en **aan elkaar geplakte gates** (zoals LED-gates die een balk delen): een **90°-hoek**, een **dive** (hoog erdoor en meteen omlaag door een liggende gate), een **haarspeld** (twee naast elkaar: erdoor, omdraaien en terug) en later een **stapel** (onderdoor en in een loop terug door de bovenste). Tussen de bouwstenen zitten flinke bochten, dus geen lange rechte stroom meer.
  - **Laser Parkour:** een baan vol lasers (onder/over, slalom, een net met één gat, draaiende en bewegende lasers) naar de groene ring. **Elke baan ligt ergens anders** (andere richting en plek in de dojo, ook bij een nieuwe poging), veel lasers schuiven langzaam heen en weer, en er staan **gates in de baan** die je eerst moet halen.
  - **Examen** (elk 10e level): gates en lasers tegelijk. Level 100 is het Black Belt-examen.
- Een laser raken, te hoog of de dojo uit, of de tijd op: dan moet je het level opnieuw doen. Je vliegt gewoon terug naar de rode markering.
- **Sensei Kaito** (linksonder) geeft tips: bij elke nieuwe soort level, bij elke nieuwe trick (hoe je hem vliegt) en als het misgaat. Staat spraak aan in de instellingen, dan praat hij ook.
- Gates tellen pas als het level gestart is (dus nadat je in de rode markering bent geweest).
- **Dojo-oefenmodus** (de drie knoppen onder DOJO in het hoofdmenu), elk onderdeel los en eindeloos, met je beste score:
  - **Laser Survival:** de lasers blijven komen en gaan nooit meer uit. Je ruimte wordt kleiner en kleiner. Hoe lang hou je het vol?
  - **Endless Gates:** een racecircuit met vaste start/finish. De eerste ronde is elke run hetzelfde (lijn leren), daarna wordt **elke ronde een compleet nieuw circuit** uit dezelfde bouwstenen (hoeken, dives, haarspelden, stapels), steeds moeilijker en sneller. Het nieuwe circuit verschijnt in zijn geheel zodra je door de finish gaat, met de eerste gate recht voor je. Kleurtaal: **groen** = de gate waar je nu doorheen moet, **geel** = de volgende, **oranje** = de derde, daarna vaag. Na gate 12 zie je de volgende ronde al als zachte **ghost-gates**. Nieuwe gekoppelde vormen: een **trap** van 3 (opzij en weer vooruit), een **dive van 3** (hoog erdoor, omlaag door de liggende gate, onderlangs door de hangende gate) en een **ruit** van 4 gates rond een vierkant (achter erin, rechts eruit, om de hoek, voor erin, links eruit).
  - **Sensei-intercom:** Sensei Kaito praat linksonder in een intercom met zijn eigen 3D-pixelkop (Starbreaker-stijl, hoofd in twee delen), met stemmingen: **praten** bij tips, **duim omhoog** bij een gehaald level of ronde, **lachen** bij een nieuwe gordel of de laatste les, **boos** als je landt, te hoog vliegt of een gate raakt, en **huilen** (snikken, tranen) als je geraakt wordt. Als je af bent staat er geen TRY AGAIN-tekst meer: alleen de sensei in zijn intercom.
  - **Parkour Run:** laserbaan na laserbaan, steeds moeilijker en steeds ergens anders.
  - Mis je, dan begin je weer bij ronde 1 (en bij Laser Survival met een lege dojo).
- Kies een level met **◀ ▶** (of met de roll-stick als je niet gearmd bent). Je kunt alle levels kiezen die je al vrijgespeeld hebt.
- Code: `scripts/level/dojo_map.gd` (het veld) en `scripts/gameplay/dojo_training.gd` (de levels en de sensei).
- Test: `-- --dojotest=<map>` maakt screenshots van een paar levels.

## Trick School
Nieuwe spelmodus (knop in het hoofdmenu). 13 lessen van Beginner tot Pro: Roll, Front/Back Flip, Yaw Spin, Juicy Flick, Barrel Roll, Power Loop, Split-S, Matty Flip, Dive, Trippy Spin, Corkscrew en Rubik's Cube.
- Elke les heeft uitleg, stap-voor-stap stickbewegingen (Mode 2), een tip en een **animatie** met twee bewegende sticks en een drone die precies laat zien wat er gebeurt.
- **Oefenen** gebeurt in de Trick Arena: een open plein met een loop-poort, een duiktoren, een hoge stang en gates. Het lespaneel rechtsboven telt hoe vaak je de trick goed doet; haal je het doel, dan krijg je credits.
- **Gate-pad per trick:** in elke les hangt in de arena een rij zwevende gates die de trick stap voor stap voordoet. Bij een roll draait elk volgend vierkant een stukje verder om; bij de Split-S draaien de gates eerst een halve slag (je hangt op je kop) en buigen ze dan in een boog omlaag en terug. In elke gate hangt een kleine doorzichtige **spookdrone** die laat zien hoe jouw drone daar moet hangen (oranje neus = voorkant, geel vinnetje = bovenkant), zodat je ook flips en yaw-spins kunt volgen. De volgende gate is geel, de gates daarna blauw; na het passeren kleurt een gate groen (goede hoek), oranje (erdoor, maar verkeerde hoek) of rood (gemist). De startgate herken je aan de lichtzuil eronder. Haak je af, crash je of duurt het te lang, dan begint het pad weer bij de startgate.
- **Coach Mika** (linksonder) kijkt mee: uitleg aan het begin, tips als je gas geeft terwijl je op je kop hangt, als je crasht, een gate mist of de spookdrone niet volgt, en een geheugensteuntje als je even niets laat zien. Ze geeft complimenten bij gelukte tricks en een mooie lijn, en geeft je na je eerste gelukte trick **uitdagingen**: het hele gate-pad vliegen met 70% goede hoeken (+100), de trick twee keer binnen 5 s (+100), drie keer in één combo (+150) en drie keer binnen 30 s (+150). De credits krijg je één keer per les per uitdaging. In Vrij vliegen moedigt ze je alleen aan.
- **Vrij vliegen** = de arena in zonder les.
- De arena schaalt mee met je drone (whoop t/m 5"). Meeschalende maps (arena, Dojo, vrij vliegen, multiplayer) worden voor een 75mm 1,15×, een 3" 1,6× en een 5" 2× zo groot als voor een whoop. Dat is kleiner dan het verschil in topsnelheid, dus een 5" voelt echt sneller dan een whoop.

## Geluid
Alles wordt in code gemaakt, er zijn geen audiobestanden:
- **Motorgeluid** live uit de motoren: kleine whoop-motoren janken hoog, 5"-motoren brommen lager; plus propwash en wind bij snelheid.
- **Effecten** voor tricks (toonhoogte stijgt met je combo), combo geland, combo kwijt, crash, gap, checkpoint, armen, trip en finish.
- **Muziek:** 18 eigen 8-bit nummers in `assets/music` (ogg), rustig en ambient in een 'Floyd'-stijl: lange zingende gitaarnoten met bends, orgelpads, een hartslag-kick en een stemmingsboog (stil begin, opbouw, kleine epische piek, weer dalen). Ze herhalen naadloos en wisselen met een zachte overgang. Startscherm, hoofdmenu en garage: *Horizon*. De **Dojo** (scherm en levels) speelt **Clair de Lune** van Debussy (publiek domein) als 8/16-bit chiptune: pulse-melodie, zachte pulse-akkoorden, een 4-bit driehoeksbas en wat galm. Gemaakt met `tools/clair_de_lune_chiptune.py` uit de CC0-bladmuziek van het Mutopia Project. Elk race-level, Swarm, Star Fortress/Starbreaker, de simulator-training, het eiland en de bando hebben hun eigen nummer (de koppeling staat in `MUSIC` in `sound.gd`). Plekken zonder eigen nummer (Trick School, vrije maps) krijgen de synthwave-loop (Am–F–C–G, 100 BPM) die bij het opstarten wordt gegenereerd.
- **Startscherm-muziek:** Gymnopédie No. 1 van Erik Satie (1888, publiek domein; Mutopia CC0) als 16-bit chiptune: bel-melodie, pad-akkoorden, driehoeksbas, ping-pong-echo. Gemaakt met `tools/gymnopedie_chiptune.py`.
- **Dojo laser-dodge:** de muren met ramen zijn nu bamboemuren (stengels met knopen en touwbanden), met rood gloeiende kozijnen rond de ramen. Over een muur heen vliegen is af (OVER THE WALL), en in de laser-dodge ook buiten de dojo komen (LEFT THE DOJO).
- **Menu tijdens het vliegen:** de linker bumper (of de ingeleerde MENU CLICK-knop) opent in elke flight-modus het pauzemenu, net als Esc.
- **FPV-camera clipt niet meer:** elke frame kijkt de drone of er tussen zijn midden en de lens (of vlak vóór de lens) een muur of de grond zit; zo ja, dan schuift de camera naar binnen, zodat je nooit door een muur of de grond kijkt.
- **Turtle mode met de rechter stick:** lig je op je kop of op je zij, dan draait een tik van de rechter stick (roll óf pitch, vanaf 40%) je weer om; gas is niet nodig.
- **Dojo-lasers raken nauwkeuriger:** naast het midden van de drone telt nu ook elke propeller (met zijn eigen straal, groeit mee met de dronemaat) en het punt halverwege de vorige physics-stap. De knipperende gele lijn is alleen een waarschuwing; pas de rode laser is gevaarlijk.
- **Menu's in gamestijl:** één gedeeld thema voor alle menu's: arcade-knoppen (paars met lichte bovenrand, gloed in de accentkleur bij hover, gele rand bij stick-focus), panelen met paarse rand en schaduw, gestileerde schuifregelaars, invoervelden en schuifbalken. Instellingen, kalibratie, scorebord, Free Flight, Trick School en multiplayer hebben een bewegende synthwave-pixelachtergrond (sterren, zon, neon-raster). Alle menutekst is minstens 15 px (het pixel-lettertype is kleiner niet leesbaar). Instellingen past nu op het scherm.
- **Survival – pauzescherm:** rechts naast het menu staat **YOUR BUILD**: al je gekozen wapens, trick-abilities, passives en perks met icoon en levelblokjes.
- **Survival – blaster:** schiet alleen als er iets in het auto-aim-vizier zit.
- **Survival – Magnet Clamp:** de Magnet Clamp uit Starbreaker (pakt twee vijanden en smijt ze tegen elkaar) zit nu ook in Survival, in plaats van de oude Magnet-passive (alleen grotere oppakafstand). De klem maakt nu een aanzwellend zuiggeluid. De twee beesten trillen eerst, tollen dan rond en schieten steeds sneller op elkaar af, met snelheidsstrepen erachter. Deeltjes en energieringen worden het midden in gezogen. Bij de botsing volgen een harde klap (krak, metalen klang en dreun), een witte flits, een dubbele schokgolf, een vonkenregen en een schermschok.
- **Startscherm – Survival-paneel:** een echte 3D-blik op de Survival-tuin in avondlicht: de camera draait langzaam om het mierenkasteel met de Queen Larva in haar nest.
- **Racemaps opgeruimd:** de time-trial-banen zijn weer weg en Copperworks Circuit staat niet meer in Free Flight of multiplayer. De code van Copperworks blijft bestaan, omdat de interne test van het rondes-systeem hem gebruikt.
- **Trick School:** coach Mika is nu een 3D-buste in dezelfde stijl als de Starbreaker-personages (turquoise pet met zonnebril, fluitje, praat met het opklappende hoofd). Je start recht voor de eerste (linker) gate van het trick-pad in plaats van voor de loop-poort. In het pauzemenu staat **NEXT TRICK: …** om meteen de volgende trick uit de lijst te proberen.
- **Trick School – ruimere paden:** de trick-gates zijn groter (3,4 in plaats van 2,3), staan 30% verder uit elkaar en hebben een lange aanloop van drie gates. Je start 7 eenheden voor de eerste gate. De arena is groter (56 in plaats van 40) zodat alle paden erin passen. **Barrel roll:** in het pauzemenu kies je de richting (BOTH wisselt na elke geslaagde run tussen rechts en links, of alleen RIGHT of LEFT) en de snelheid (CHILL, FAST of SEND IT: langere spiraal, verder uit elkaar). Rolls tellen in beide richtingen.
- **Trick School – voorbeeld in plaats van spookdrones:** de kleine spookdrones in de gates zijn weg en je houding telt niet meer mee: elke gate waar je doorheen vliegt telt. Bij de start van een les vliegt een demodrone de trick voor door de arena, met een camera schuin erachter (`scripts/gameplay/trick_preview.gd`). Opnieuw kijken kan via het pauzemenu: **WATCH TRICK** of **WATCH IN SLOW-MO** (ongeveer 35% snelheid). Overslaan met LB of Enter.
- **Trick School – reset:** R (1x of 2x), de RESET-schakelaar en Backspace zetten je terug bij de start van het gate-pad en zetten alle gates terug, ook die al groen of oranje waren.
- **Campagne 2, missie 6 (Blackout) – eerste opdracht:** het verkenningspunt heeft nu een verhaal en iets om te zien: het wrak van **Owl Four**, een verkenner van de Night Owls die vorige week bij Halo is neergeschoten. Je ziet een geknakte drone in een geul met afgebroken armen en propellers, een gescheurd camouflagenet en een zwarte doos met een knipperlicht, plus een blauwe bakenzuil die je van ver ziet. Kit en Brannock vertellen het verhaal. Als je bij de zwarte doos komt, downloadt Kit Owl Fours opnames van de zoeklichten. Daarna begint de aanval op Halo, en Reyes draagt de overwinning aan Owl Four op.
- **Campagne 2, missie 6 (Blackout) – de val:** de zoeklicht-alarmmeter en de drie radarschotels zijn weg. Na het wrak krijg je een upgrade, en daarna vernietig je de power core van Halo. Dat blijkt een val: een sirene gaat af, alle zoeklichten worden rood en volgen je, en er komen van alle kanten 21 interceptors aan. Daarna volgt een tweede golf van 16, en pas dan vlieg je terug naar de LZ. Owl Fours zwarte doos waarschuwde er al voor ("Halo is too quiet").
- **Sabotagedoelen op de planeet** hebben nu 40% van hun oude levens. De Pulse Laser schoot wel, maar met 2 schade per schot op 112 levens leek het of er niets gebeurde.
- **Campagne 2, missie 6 – eindbaas THE NIGHTJAR** (`scripts/starbreaker/sb_nightjar.gd`): na de val en een upgrade komt een groot nachtjager-moederschip in de vorm van een nachtzwaluw over de heuvels, met motvleugels en twee rode ogen (romp 1,6× vergroot). Het gevecht heeft drie fasen:
  - **Fase 1 – Lanterns:** het schip cirkelt boven Halo en is zelf onkwetsbaar. Vier lantaarns onder de vleugels zoeken je met rode zoeklichten. Houden ze je vast, dan vuren ze een salvo van drie lasers. Elke 18 s lanceert het schip twee interceptors.
  - **Fase 2 – Twin Blades:** het schip breekt open en de vleugels worden twee draaiende zeisbladen. Ze cirkelen om je heen en schieten ringen kogels. Om de beurt richten ze (rode lijn) en stormen ze langs die lijn op je af, dus opzij uitwijken. De romp schiet ondertussen plasmabollen.
  - **Fase 3 – The Heart:** de romp vouwt open tot een kroon van vier bloembladen. Open (6,5 s): het hart is kwetsbaar en drie draaiende laserstralen vegen rond, dus vlieg erover of eronder. Dicht (3,5 s): schild aan en een waaier plasmabollen.
  - Is het hart kapot, dan stort het schip brandend neer. Daarna vlieg je terug naar de LZ.
- **Campagne 2, missie 7 (Air Superiority) begint onder vuur:** de eerste 16 s slaan granaten en luchtafweer om je heen in. Je ziet vuurballen, opspattende aarde, rook, brandende gaten en zwarte flakwolken in de lucht, en inslagen dichtbij laten het beeld schudden. Ze doen geen schade. Kit en Brannock roepen dat je de lucht in moet.
- **Races – gates en snelste tijd:** in de race-levels telt het spel hoeveel gates je haalt. Elke plek langs de baan telt één keer, en gates naast of boven elkaar op dezelfde plek tellen samen als één. Als je de race uitvliegt, komt je beste resultaat onder de titel in de levellijst, bijvoorbeeld "🏁 12/22 gates · ⏱ 0:43.21". Wat beter is: eerst **meer gates**, en pas bij een gelijk aantal gates de **snelste tijd**. Een snellere run met minder gates verandert je record dus niet. Een lege accu telt niet. Op het eindscherm zie je "Gates x / y" en "NEW BEST" als je record verbetert. De "Low Road / High Road"-sectie heeft nu twee gates achter elkaar (eerst laag, dan 4 m verder hoog) in plaats van naast elkaar. Opgeslagen in `GameState.race_gates`.
- **Realistische vlucht – geen getol meer tegen een muur:** de regelaar ging uit zodra de drone iets raakte met het gas bijna dicht. Dat was bedoeld voor stilliggen op de grond, maar gebeurde ook tegen een muur, waardoor de drone daar los tolde. Nu gaat de regeling alleen uit als hij echt op de vloer ligt (contact van onderen) en bijna stilstaat. Tegen een muur met het gas dicht blijft hij, net als een echte quad in airmode, gewoon stabiliseren.
- **Starbreaker – richtvierkant zonder afstandsgrens:** de Pulse Laser en de Sweep Laser vuurden pas vanaf 70 m (Sweep Laser 32–44 m). In alle Starbreaker-missies (campagne 1 en 2) schieten ze nu op alles wat in je richtvierkant staat, tot 1 km ver. De Pulse Laser-schoten zijn daar 1,8× sneller, zodat ze ver weg ook raken. In Survival blijft het oude bereik. Zie `aim_reach()` in `SwarmGame` en `SBMission`.
- **Simulator: 6 modules, medailles en leaderboard.** De nieuwe volgorde is Throttle → **Tilt & Doors** → **Flight Exam** → Yaw & Roll → Full Acro → Ace Exam.
  - **Tilt & Doors:** je hebt alleen pitch, in acro. Hoogte en richting liggen vast. Kantel naar voren om te versnellen en naar achteren om te remmen. Deuren schuiven open en dicht op een timer, met een groen of rood lampje erboven. Er zijn ook liftdeuren en "airlocks" (twee deuren in tegenfase).
  - **Flight Exam:** gas en pitch samen, met echte stuwkracht langs de gekantelde drone: hoe schuiner je hangt, hoe meer gas je nodig hebt. Sleuven, lage en hoge balken en deuren op wisselende hoogte.
  - Missies gaan nu open na Full Acro. Oude saves houden hun geopende modules.
  - **Leaderboard** per module: negen rivalen (van Cadet Pip tot Sgt. Brannock) plus je eigen 5 beste runs. Je 10 beste runs worden bewaard met datum, en het aantal pogingen wordt geteld.
    - In de baan staan vlaggen op de afstand van elke rivaal. Haal je er één in, dan zie je "▲ PASSED OKAFOR · RANK #5" en krijg je bonuspunten.
    - Bovenin staat altijd wie de volgende is.
  - **Medailles** per module: brons (250 m, geslaagd), zilver (500 m) en goud (1000 m). De kaarten tonen je medailles, je rang, de volgende rivaal en het aantal runs. Het resultaatscherm toont het leaderboard rond jouw plek, met de run van nu uitgelicht.
- **Huiskamer, veel meer om doorheen te vliegen:** alle oude kamers en hoepels zijn gebleven. Nieuw zijn:
  - een eethoek met vier spijlenstoelen en barkrukken (*Dining Dash*, *Chair Dive*);
  - een open vakkenkast als roomdivider (*Book Nook*);
  - een tv met kabelzooi en een hangend verlengsnoer als mini-hoepel (*Cable Loop*);
  - een kabelbundel langs het plafond (*Over The Wire*);
  - lichtsnoeren;
  - radiatoren met koperen leidingen en een leidingbeugel in de gang (*Pipe Window*);
  - een washok met cv-ketel, wasmachine en droogrek, met een kattenluik naar binnen (*Cat Flap*) en een ventilatiegat naar buiten (*Boiler Vent*);
  - een open gootsteenkastje (*Sink Cupboard*);
  - een krabpaal met holletje (*Cat Condo*);
  - een muizengat (*Mouse Hole*) en een kapot gat in de muur (*Plaster Hole*).
  
  Losse, niet-botsende onderdelen worden per materiaal samengevoegd tot één mesh, zodat het aantal nodes laag blijft.
- **Bando is nu een echt verlaten fabrieksterrein** (`bando_map.gd`). Het oude winkelcentrum, het vliegtuigwrak en het autokerkhof zijn weg. Brug, schoorstenen, koeltoren, containers, kantoortoren, spoor, parkeergarage, torenkraan en graffitipark zijn gebleven.
  - **Machinehal:**
    - een glazen zadeldak met kapotte ruiten en sheddaken met gaten;
    - rijen stalen ramen: heel, half kapot (kleine gaatjes), helemaal weg of dichtgetimmerd;
    - opengeblazen muren en een halfdichte roldeur;
    - twee rolbrugkranen, waarvan één ontspoord onder een ingestorte daktravee;
    - een tussenvloer met gaten, een trappenhuis met open trapgat, een vliegwiel, een pers, ovens en kettingen.
  - **Zandfabriek:** vier lagen beton en baksteen met ramen en gaten in de vloeren, een ingestorte hoek waar je tussen de schuine vloeren door vliegt, een open liftschacht en zandbunkers op het dak.
  - **Zandsilo's:** drie silo's op poten, waarvan één opengescheurd.
  - **Liften en banden:** een kiepbaklift met een bewegende bak, een jakobsladder (emmerlift) van 46 m, lange bandbruggen, zandbergen met een stortband en een wiellader.
  - **Over het terrein:** een pijpenbrug en een portaalkraan met een slingerende container.
  - **Nieuwe gaps:**
    - *Machinehal:* Blown Wall, Clerestory, Shed Window, Collapsed Roof, Gable Gap, Flywheel, Press Gap, Stair Core Drop, Stair Door, Stair Breach.
    - *Bandbrug en zandfabriek:* Gallery Run, Trestle Thread, Pancake Gap, Lift Shaft, Hopper Legs, Loading Dock.
    - *Silo's en liften:* Silo Breach, Silo Top, Under The Silos, Elevator Drop, Conveyor Run.
    - *Pijpenbrug en portaalkraan:* Pipe Rack Slot, Under The Pipes, Gantry Gate, Girder Slot.
  - Statische botsvormen en decor worden samengevoegd, zodat het ondanks meer detail sneller draait.
- **Dojo – Endless Gates:** twee extra bouwstenen: twee parallelle gates onder 45° achter elkaar, en een lange U-bocht om een vlag. De bestaande bouwstenen zijn ongewijzigd.
- **Survival – fase-bazen (golf 20, 30, 40, 50, 60, daarna opnieuw en taaier):** echte baasgevechten zoals de Queen Larva op golf 10, met 3 tot 5 fases. Bij een levensgrens krijgt de baas een schild en moet je eerst objectives slopen: **Artillery Pylons** (schieten terug) of **Shield Generators** (bewaakt door elite-wespen); beide met een gloeiende lijn naar de baas. Daarna zakt het schild en krijgt de baas nieuwe trucs. Elke baas eindigt in een woedefase (sneller, rood, korte cooldowns). Bazen: Iron Colossus (20), Shadow Mouse Queen (30), Squirrel Warlord (40), Plague Colossus (50), Storm Emperor (60).
- **Survival – raketten:** elke raket kiest zijn eigen doel: 75% kans op de baas, anders een willekeurige vijand in de buurt. De FULL SALVO-stun telt alleen de raketten die op de baas afgingen.

## Races: duiken, dash en grotere eerste levels
- **Grotere eerste levels:** *Living Room Run* (tier 1) en *Gym* (tier 2) zijn 20% groter, zodat de 65mm-whoop er niet te snel doorheen schiet (par-tijd iets ruimer).
- **Dash:** niet in de races (ook niet in de gewone races), alleen in dogfight.
- **Duiken:** in sommige races een extra hoge kamer met een oranje gate vlak onder het plafond en een gele gate vlak boven de vloer, met neon pijlen ertussen. Haal je de lage gate binnen 3 s na de hoge, dan krijg je de **DIVE BOMB**-bonus (+1500).

## Survival: schild
- Het schild (Flip Shield / Blast Shield) vangt 25 schade op. Het blauwe balkje boven je HP is daarom maar een kwart zo lang als de HP-balk (25 t.o.v. 100).
- Zolang het schild aan staat, gloeit de hele rand van je beeld blauw (ver het beeld in), met dikke hoekhaken; hoe voller het schild, hoe sterker.

## Multiplayer (1v1)
Via het tabblad **MULTIPLAYER** bovenin het startscherm (of **⚔ MULTIPLAYER** in het Freestyle-menu). Kies **DOGFIGHT** of **RACE** en een map. De ene speler klikt **HOST** en krijgt een code van 4 letters; de ander typt die code bij **JOIN**. De host bepaalt mode, map en schaal (op basis van de drone-tier van de host).
- **Dogfight:** je schiet automatisch zodra de tegenstander (rode ring, *RIVAL*) recht voor je camera vliegt. 100 HP, respawn na 2,5 s. Wie het eerst **5 kills** heeft wint. **Dash** = gas vol in één ruk (0,5 s, cooldown 2,5 s); erin rammen doet 25 schade.
- **Race:** dezelfde baan, mét botsingen tussen de drones. De HUD toont P1/P2; wie eerst finisht wint.
- **Loadout in de lobby:** je ziet welke drone je vliegt, en met **🔧 GARAGE** open je de garage als laag over de lobby, ook terwijl je op je tegenstander wacht (de verbinding blijft staan). Met een naam + **💾 SAVE BUILD** bewaar je je huidige build; kies hem later in de lijst en klik **LOAD** (onderdelen die je niet meer hebt worden overgeslagen) of **DELETE**.
- Tijdens het wachten staat alleen *WAITING FOR YOUR RIVAL…* in beeld (de gewone *Throttle down to arm*-melding wijkt, zodat de teksten niet meer over elkaar staan).
- De server staat in `server/` en draait gratis op Render; zie `server/README.md` voor het online zetten. Het serveradres vul je in bij **SERVER** in het multiplayer-scherm.

## Muziek aan/uit
In elk menu en in het pauzemenu staat rechtsboven een knop **♪ MUSIC: ON/OFF**. De toets **M** werkt overal. De keuze wordt bewaard.

## Gekke obstakels (60 stuks)
Ongeveer 60% van de segmenten krijgt een obstakel uit `scripts/level/sick_obstacles.gd`. In het bonuslevel **Koortsdroom** (Fever Dream, helemaal onderaan als **tier 6**, opent na de jungle; 1,45× zo groot gebouwd zodat je er met een 65mm tinywhoop goed doorheen vliegt) zie je ze alle 60, en elke 7e poort zit er ook een **jungle-obstakel** tussen (10 stuks, 70 in totaal, 71 segmenten):

autowrak met vuur · kettingbotsing · brandende auto · file (lane split) · bus op z'n zij · reuzen-etalagebenen op hakken · kikkerbek met klappende kaak · glitterwaterval · psychedelische paddenstoelen · ring van ogen die je volgen · discobal · lava lamps · regenboogtunnel · tandenpoort · donut · badeend · wasmachine · pinball-bumpers (stuiteren!) · crushers · slingerbijlen · laser limbo · UFO met trekstraal · schedel (oogkassen) · slang · kwallen · tv-muur · fruitautomaat · bandenbrand · winkelwagentjes · neon palmbomen · draaiende lp · peace-hand · cactussen · pizza · reuzenrad · hamsterwiel · smiley · caleidoscoop · bubbels · zandworm · sleutelgat · zandloper · piñata · boombox · schaakstukken · dominostenen · guillotine · tollen · bowling · tandwielen · pionnen · graffitibogen · monstertruckbanden · wormgat · zwart gat · reuzenkat · rave-bos · stalactieten · kraken · liftdeuren

**Trip:** in de races word je alleen nog trippy als je door de **slang** vliegt: **SSSNAKE TRIP!** geeft 6 seconden een kronkelend, groengouden slangenhuid-beeld én 2× punten. (Op de vrije maps geven paddenstoelen en co. nog steeds de oude trip.)

## Progressie
- Score → credits → nieuwe onderdelen kopen in de **Garage**.
- Haal het **scoredoel** van alle levels in een tier om de volgende tier te ontgrendelen:
  1. Tinywhoop 65mm (1S) → 2. Whoop 75mm (2S) → 3. Toothpick 3" (4S) → 4. Freestyle 5" (6S) → 5. **Jungle** (nieuw thema)
- In de **Garage** staat je drone op een draaiplateau op een **werktafel**: houten blad met snijmat, gaatjesbord met gereedschap (inbussleutels, tang, tape, reserveprops), een bureaulamp, soldeerstation, tie-wraps en schroefjes. Losse onderdelen die je hebt (niet gemonteerd) liggen op tafel. Rechts staan **tabbladen** (ALL, FRAME, MOTORS, PROPS, BATTERY, CAMERA, STYLE): per categorie je onderdelen als plaatjes (klik = monteren) en de shop; de onderdelen van die categorie liggen dan vooraan met een gloeiende ring, en nieuwe uit de winkel (die je al kan kopen) staan ernaast in een kartonnen doosje. Onder **STYLE** kies je gratis **lak voor het frame/canopy, de props en de motorbellen** en een **LED-kleur** (11 kleuren of *Stock*; er staan spuitbussen op tafel), en de **camerahoek** (uptilt, ±5/10° of AUTO = volgens de camera; dezelfde instelling als in Settings en tijdens het vliegen). Lak, LEDs en de stand van de camera zie je in de garage, het menu en het eindscherm en op het drone-model in het spel (je tegenstander in multiplayer ziet nog de standaardkleuren); de camerahoek verandert ook je beeld tijdens het vliegen. Alles wordt bewaard in je save. Links de stats als balkjes.
- Elk frame heeft een eigen 3D-model naar echte drones: **whoop** (ducts + canopy), **toothpick** (dunne armen), **freestyle 5"** (true-X, TPU-antennes, LED-strips) en **race 5"** (stretched-X). Motoren, props (2/3/4-blade), batterij (grootte volgt uit mAh/cellen) en camera (nano of HD-actioncam) zie je terug op de drone.
- Onderdelen beïnvloeden het vliegen: gewicht, thrust/gewicht, motor-respons, grip, batterijcapaciteit en spanningsval, camerahoek en FOV.

## Exporteren (Windows en Mac)
1. **Export-templates** (eenmalig): *Editor → Manage Export Templates → Download and Install* (moeten bij jouw Godot-versie horen).
2. *Project → Export… → Add… → Windows Desktop*. Export Path bv. `build/windows/FinalFrequency.exe`, zet **Embed PCK** aan (dan is het één .exe). *Export Project…*, vink *Export With Debug* uit.
3. *Add… → macOS*. Vul bij **Bundle Identifier** iets in als `com.locustfpv.finalfrequency`, laat *Code Signing* op *Built-in (ad-hoc)* staan en exporteer naar `build/mac/FinalFrequency.zip` (daarin zit de .app; Mac exporteren kan gewoon vanaf Windows).
4. Op een Mac: zip uitpakken, de app eerst met **rechtsklik → Open** starten (hij is niet bij Apple geregistreerd). Lukt dat niet: *Systeeminstellingen → Privacy en beveiliging → Toch openen*.
5. Windows: SmartScreen kan waarschuwen ("onbekende uitgever") → *Meer info → Toch uitvoeren*.
- `project.godot` importeert textures ook als ETC2/ASTC (nodig voor Mac met Apple-chip). De map `build/` en `export_presets.cfg` staan in `.gitignore`.
- Saves staan per computer in de gebruikersmap van het spel (niet in de export), dus spelers beginnen met een lege save.

## Projectstructuur
```
scripts/
  autoload/calibration.gd   input: zender/gamepad/toetsenbord + calibratie
  autoload/game_state.gd    credits, onderdelen, build, scores, rates (opslaan)
  parts/                    DronePart, PartsCatalog (alle onderdelen), DroneBuild (stats)
  drone/drone.gd            acro flight model, motoren, batterij, crashdetectie
  drone/drone_model.gd      3D-model van de drone, opgebouwd uit de onderdelen
  autoload/sound.gd         alle geluidseffecten (procedureel) + muziekkeuze per plek
  assets/music/             de 8-bit muzieknummers (ogg)
  audio/motor_sound.gd      live motorgeluid
  gameplay/trick_lessons.gd lessen van de Trick School
  level/bando_map.gd        de open bando-map (basis voor alle vrije maps)
  starbreaker/              STARBREAKER: menu (sb_main), verhaal en dialogen (sb_story), stemmen (sb_voice),
                            simulator (sb_sim_map, sb_training), missies (sb_mission, sb_target, sb_ship), opslag (sb_save),
                            3D-portretten (sb_bust), moederschip en stargate (sb_props), campagne 2: planeetkaart
                            (sb_planet_map), grondmissies met squad en dogfights (sb_ground), squadleden (sb_wing), tunnels van mijn en basis (sb_tunnels)
  level/school_map.gd       vrije map School
  level/living_map.gd       vrije map Huiskamer
  level/island_kit.gd       eiland: batching, terrein, shaders, vegetatie-meshes
  level/island_props.gd     eiland: gedetailleerde props (bungalows, jeeps, reuzenbomen...)
  level/island_places.gd    eiland: alle locaties + bunker + verhaalpunten
  level/island_map.gd       eiland: hoogtekaart, rivier, wegen, begroeiing
  gameplay/island_lore.gd   radio-verhaal, logboeken, voorleesstem
  gameplay/trick_path.gd    Trick School: gate-pad dat een trick voordoet, met spookdrones
  gameplay/trick_coach.gd   Trick School: Coach Mika (tips, complimenten, uitdagingen)
  audio/speech.gd           voorzichtige laag rond de Windows-voorleesstem
  swarm/                    Zwerm-survival: SwarmGame (golven, wapens), SwarmEnemy (insect-AI + looppas),
                            SwarmUpgrades, SwarmHUD, SwarmIcons (pictogrammen), SwarmMeshes,
                            SwarmWebs (spinnenwebben), SwarmLoot (kisten, munten, larven), SwarmPerks (perks),
                            SwarmMap (eindeloze micro-wereld)
  space/                    Sterrenfort: SpaceGame (bol-survival, bouwt op SwarmGame), SpaceEnemy
                            (koepels, jagers, bommenwerpers, bazen), SpaceMeshes, SpaceMap (de bol),
                            SpaceDecor (satellieten, liften, lichtjes en andere details)
  gameplay/object_tricks.gd trick-borden, ladders, paal-tricks
  gameplay/trick_zone.gd    zones bij borden/palen/ramen
  gameplay/race_gate.gd     genummerde race-gates
  gameplay/spot_challenges.gd spots per vrije map
  gameplay/flight_extras.gd videoverbinding, proximity, krappe gaps, ghost
  level/bird_flock.gd       vogelzwermen (met muur-ontwijking)
  level/murmuration.gd      de grote spreeuwenwolk (MultiMesh)
  level/jungle_obstacles.gd jungle-obstakels (slang, takken, tempel…)
  level/monkey.gd           apen die stenen gooien
  gameplay/                 FlightSession, ComboSystem, TrickDetector, GapZone
  level/                    LevelDefs (alle levels), Level (procedurele opbouw), spinner
  ui/                       menu, garage, calibratie, HUD, resultaten,
                            drone_showroom (3D-achtergrond), part_thumbs (plaatjes)
```
- **Balans aanpassen:** waardes van onderdelen in `parts_catalog.gd`, levels in `level_defs.gd`, trickpunten in `trick_detector.gd`.
- **Testvlucht zonder scherm:**
  ```bash
  godot --headless --path . -- --smoke
  ```
- **Screenshots van menu en garage:** `godot --path . -- --shotui=<map>`
- **Test van de nieuwe tricks:** `godot --headless --path . -- --tricktest`
- **Screenshots van de bando-map:** `godot --path . -- --shotbando=<map>` (test ook of vogels door muren vliegen)
- **Jungle-test (slang + apen die gooien):** `godot --path . -- --jungletest=<map>`
- **Screenshots van een vrije map:** `godot --path . -- --shotmap=school:<map>` (of `living`, `utopia`, `island`; met `:race` erachter de race-gates). Met `--day` erbij overdag.
- **Screenshots van de OSD-stijlen en videoverbindingen:** `godot --path . -- --shotosd=<map>`

## Look
- De 3D-wereld wordt op lage resolutie gerenderd en scherp uitvergroot (pixel-look), met kleurstappen en dither (`shaders/pixel_post.gdshader`). F2 wisselt de pixelgrootte (1 = scherp).
- Late-night sfeer: donkere ruimtes, neon in blauw/oranje/geel, nachtmist en gloeiend stof/vuurvliegjes (60% blauw, 30% oranje, 10% geel).
- Elk segment van een level heeft een eigen formaat: smalle gangen en brede, hoge hallen wisselen elkaar af.

## Volgende stappen (ideeën)
- Fisheye-shader voor een echte FPV-cameralook
- Handgebouwde levels en eigen 3D-modellen
- Online leaderboards
- Volledige DVR-replay in derde persoon na een run
- Meer tricks: Matty Flip, Juicy Flick, Rubik's Cube

### Starbreaker: radar en tricks
- **Mini-radar** rechtsonder in alle Starbreaker-missies (koers-boven): vijanden rood, doelen geel, missiepunten blauw, squad groen, zoeklichten oranje. Wat buiten bereik is staat als streepje op de rand, zodat je ziet van welke kant ze komen.
- Missiepunten op de planeet hebben een **lichtzuil met ring** op de grond.
- In **Survival en Starbreaker** tellen trickpunten niet: geen XP, geen score, geen combo-tekst en geen credits uit tricks. Tricks laden daar alleen je trick-abilities.


### Insect Army — levende constructies, elites en evoluties
- **Shield Wall (Normaal wave 3+, Easy wave 4+)**: voorste mieren dragen bladeren; reguliere grondtroepen direct erachter krijgen 75% minder directe schade zolang de schildmier niet verdoofd is. Flankeer ze of vernietig de schildmier.
- **Ant Catapult (Normaal wave 5+, Easy wave 6+)**: werkmieren bouwen afwisselend een AA-kanon of takjeskatapult. De katapult werpt ballistische, explosieve zaden na een korte aankondiging.
- **Brood Carrier (Normaal wave 4+, Easy wave 5+)**: vliegende elitekever brengt vijf kleine duikkevers in V-formatie voort. **Sharpshooter Cocoon**: gesloten organische turret op een grasspriet met rode richtlijn en beweegbare naaldloop, verschijnt pas na vijf verslagen hoofdbazen.
- **Spider Traps (Normaal wave 5+, Easy wave 6+)**: twee spinnen op verschillende grassprieten bouwen een groot, versterkt en verankerd web. Boomerangs versnipperen elk web dat de drone vangt onmiddellijk in 100 stukjes, zonder vertraging of webschade.
- **Momentum** (3 ranks): na 10 seconden vliegen boven 5 whoop-eenheden/s tot +15% damage per rank; stopt het tempo dan neemt de bonus af, een crash reset de bonus. Een meter onder het vizier toont de bonus en pulseert bij activering en volle charge. **Dash Afterimage**: optionele Tricks-upgrade (gebruikt de normale dash-charges); Throttle Punch laat twee seconden een groen hologram naar links of rechts uitwijken, lokt gewone vijanden binnen 14 m en vuurt vier korte schoten.
- **Boss 10 – Ant Castle (tuin Survival):** een kasteel van takken en bladeren op afstand, met vier afzonderlijk vernietigbare geschutstorens (twee op Easy) en een enorme, stationaire Queen Larva op een nest. Binnen 18 m verandert zij gewone en schildmieren in echte vliegende mieren, met behoud van HP; ze krijgen zichtbare vleugels en vliegende AI. De koningin roept extra mieren op; haar dood schakelt de overgebleven kasteeltorens uit en opent wave 11.
- **Siege Laser (vanaf het verschijnen van boss 10):** zes mieren bouwen in de verte een zwaar, raakbaar laserkanon. Opbouw duurt minimaal 30 seconden nadat werkmieren op hun plek zijn; ontbrekende werkers vertragen het en zonder werkers stopt de bouw. Na 2,4 seconden aankondiging schiet het een brede, vastgerichte laserstraal langs een ontwijkbare baan. Maximaal één zware laser tegelijk; het kanon kan ook na boss 10 opnieuw gebouwd worden.
- **Seeker (auto-aim):** geeft inkomende vijandelijke projectielen binnen de gele richtcirkel voorrang en schiet ze met zichtbare kogels uit de lucht. **Shockwave:** de oorspronkelijke radiale paarse explosieringen rond de drone zijn hersteld, met het oorspronkelijke bereik. Implosion blijft een lokale radiale mijnexplosie.
- **Evoluties** verschijnen als extra level-upkeuze zodra de recepten klaar zijn, zonder extra wapenslot: Solar Flare (Seeker 5 + Sweep Laser 5: Pulse Laser/Seeker-schoten doen +50% burn in 3 s); EMP Salvo (Missiles 5 + Static 3: succesvolle explosies stunnen gewone insecten 1,5 s en laten vliegers vallen; misses en de speciale boss-salvostun blijven ongewijzigd); Implosion (Lure Mines 5 + Shockwave 5: na het aantrekken en ontploffen komt een plaatselijke Shockwave); Thunderstorm (Tesla Coil 5 + Overcharge 5: vijf seconden blijvende wolk met herhaalde blikseminslagen).

**Geleidelijke Survival-balans.** Early waves beginnen met mieren en vliegen; latere soorten/constructies komen stapsgewijs. Easy heeft 125 HP, minder vijanden, kleinere en minder frequente formaties, lagere gezondheid/snelheid/schade van vijanden, minder ontvangen schade bij botsingen, goedkopere upgrades en extra herstel na een baas. Sweep Laser sleept zijn straal vloeiend naar het dichtstbijzijnde volgende doel rond de oorspronkelijke lock; hij snijdt onderweg door vijanden, met dezelfde tickschade en boss-multiplier.
