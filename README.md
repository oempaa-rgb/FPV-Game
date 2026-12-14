# FPV Trick Run

Een arcade FPV-dronegame in **Godot 4.6**. Je vliegt door lineaire levels vol obstakels, doet tricks voor combo's (zoals in Tony Hawk), verdient credits en bouwt je drone steeds verder uit: van een 65mm-tinywhoop tot een 5" freestyle quad.

## Starten
1. Open Godot 4.6 of nieuwer, klik **Import** en kies `project.godot` in deze map.
2. Druk op **F5** (Play).

## Besturing
| | Zender (aanbevolen) | Gamepad (Mode 2) | Toetsenbord |
|---|---|---|---|
| Throttle | linker stick op/neer | linker stick op/neer | W / S (blijft staan), Shift = vol, X = dicht |
| Yaw | linker stick links/rechts | linker stick links/rechts | A / D |
| Pitch | rechter stick op/neer | rechter stick op/neer | ↑ / ↓ |
| Roll | rechter stick links/rechts | rechter stick links/rechts | ← / → |
| Reset naar checkpoint | – | Y | R |
| Level herstarten | | | Backspace |
| Pixelgrootte wisselen | | | F2 |
| Camerahoek ±5° | | | [ / ] (of Page Up / Page Down) |
| Menu | | | Esc |

**Armen:** zet de throttle helemaal omlaag. Dat moet ook na een reset naar een checkpoint.

**Crash recovery staat aan:** na een harde klap zet de drone zichzelf kort recht en vlieg je door (je combo ben je wel kwijt). Lig je op je kop op de grond, geef dan gas: turtle mode draait je om.

De drone vliegt in **acro (rate) mode** zonder auto-level, net als een echte FPV-quad.

**Instellingen** (knop in het hoofdmenu): camerahoek (uptilt, -10° t/m 60°, of automatisch volgens het camera-onderdeel) met een tekening van wat de hoek doet, volumes (totaal, muziek, effecten, motoren), rates (Betaflight "Actual": center, max, expo) en pixelgrootte.

## Zender kalibreren
1. Sluit je zender (EdgeTX/OpenTX) via USB aan en kies **USB Joystick (HID)**.
2. Ga naar **Zender kalibreren** in het menu en volg de stappen:
   - sticks loslaten, throttle omlaag
   - beide sticks rondjes draaien (min/max)
   - per kanaal één stick naar één kant houden; de as en de richting worden automatisch herkend
3. Controleer de kanaalbalken en klik **Opslaan**.

## Gameplay
- **Tricks:** Front Flip, Back Flip, Power Loop (langzame back flip met gas), Roll, Barrel Roll (roll met snelheid), 360 Yaw, Corkscrew (flip + roll tegelijk), Juicy Flick (halve roll heen en terug), Split-S (halve roll + halve backflip, andere kant op), Matty Flip (halve backflip, stoppen op je kop, gasstoot omlaag), Trippy Spin (yaw spin ondersteboven), Dive (recht naar beneden en optrekken), Rubik's Cube (drie kwartslagen op drie assen).
- **Doorlopende tricks:** Ground Skim, Wall Ride, Ceiling Rub (rakelings langs vloer, muur of plafond met snelheid), Inverted (ondersteboven vliegen).
- **Gates & gaps:** losse neon race-gates, Slalom (3 gates zigzag), Split-S (hoog en dan duiken), High/Low Road, Window Shopping, Thread the Needle, Limbo, Under the Table, Tunnel Vision, Blender.
- **Combo:** elke trick verhoogt de multiplier. Binnen 2,5 s een nieuwe trick doen houdt de combo levend. Dezelfde trick herhalen levert steeds minder op. Een crash kost je de hele combo.
- **Finish:** je krijgt een tijdbonus (onder de par-tijd) en een bonus als je zonder crash vliegt.

## BANDO: Verlaten Fabriek
Een open map om vrij rond te vliegen. Het is een **eigen vliegmodus**: knop **BANDO · vrij vliegen** in het hoofdmenu (net als de Trick School). Hij telt niet mee voor het ontgrendelen. Je hebt **3 minuten** om zoveel mogelijk punten te scoren. De map schaalt mee met je drone.
- **Fabriekshal** met kapotte ramen, gaten in het dak, een slingerende kraanhaak, loopbrug, oven, lasvonken en een half dichte roldeur.
- **Schoorstenen** met rook en knipperlichten. De grote is **hol**: vlieg onderin naar binnen en boven eruit voor *Chimney Sweep* (1500 + trip!). De omgevallen schoorsteen ligt als buis op de grond (*Pipe Dream*).
- **Koeltoren**: hol, onderin open, boven eruit.
- **Ingestorte snelweg**: één stuk ligt als helling op de grond, één stuk ontbreekt (*Mind The Gap*), auto's balanceren op de rand en er hangt er één bevroren in de lucht.
- **Winkelcentrum "MEGA MALL"** met gaten in het dak, een kapot glazen koepeldak (*Skylight Dive*), atrium met roltrappen, winkels met neon en een fontein met reuze neon-flamingo.
- **Neergestort vliegtuig**: vlieg door de romp (*Fuselage Run*) en de staart.
- **Autokerkhof** met stapels platte auto's en een kraan met magneet, **containers** om doorheen te vliegen, **watertoren**, **hoogspanningsmast** met vonkende kabel, **brandende olietank**, een **zeppelin** en **zoeklichten**.
- **Vogels**: kraaien rond de schoorstenen, meeuwen boven de mall, een zwerm spreeuwen die een groot rondje over het terrein vliegt, en duiven op de brug en het fabrieksdak die opvliegen als je langskomt. Vlieg vlak naast een vogel in dezelfde richting voor de doorlopende trick **Bird Buddy**. Vogels kijken vooruit en buigen af voor muren, daken en schoorstenen: ze vliegen nergens meer doorheen.
- **Murmuration**: hoog boven alles (boven de zeppelin) golft een wolk van ruim 300 spreeuwen die samen uitrekt, draait en ademt. Vlieg erin mee voor de doorlopende trick **Murmuration** (meer punten dan Bird Buddy). Kom je te dichtbij, dan wijkt de zwerm voor je uit.
- **Gouden ringen** wijzen een vloeiende lijn door de hele map.

## JUNGLE (tier 5)
Een nieuw thema dat opengaat zodra je alle levels van de **5"-tier** hebt gehaald. Een tunnel dwars door de jungle: muren van bladeren en boomstammen, een bladerdak, hangende lianen en lichtgevende paddenstoelen. De jungle schaalt mee met je drone. Levels: **Jungle Tunnel**, **Slangenkuil** (veel slangen) en **Apentempel** (veel apen).
- **Insecten**: de hele tijd vliegen er duizenden lichtgevende insecten en libellen met je mee, allemaal dezelfde kant op: richting de uitgang.
- **Slangen**: een slangenkop met open bek steekt uit een mosrots. De enige weg is erdoorheen: vlieg de bek in (*Snake Mouth*), door het holle S-vormige lijf en kom bij de staart weer uit (*Out The Tail*, 900 + trip).
- **Apen** zitten op takken, rotsen en tempelrichels en **gooien stenen** naar je. Ze mikken op waar je straks bent, dus blijf bewegen. Geraakt = crash. Rakelings ontwijken = **Stone Dodge**.
- **Takken** kris-kras door de tunnel, **lianengordijnen** die heen en weer zwaaien, een **tempelpoort** met slingerend blad en geheime zijdeurtjes, een **holle boomstam**, **vleesetende planten** die dichtklappen, een **waterval** om doorheen te vliegen, een **reuzenspinnenweb** met de spin ernaast, en **wortelbogen**.

## Trick School
Nieuwe spelmodus (knop in het hoofdmenu). 13 lessen van Beginner tot Pro: Roll, Front/Back Flip, Yaw Spin, Juicy Flick, Barrel Roll, Power Loop, Split-S, Matty Flip, Dive, Trippy Spin, Corkscrew en Rubik's Cube.
- Elke les heeft uitleg, stap-voor-stap stickbewegingen (Mode 2), een tip en een **animatie** met twee bewegende sticks en een drone die precies laat zien wat er gebeurt.
- **Oefenen** gebeurt in de Trick Arena: een open plein met een loop-poort, een duiktoren, een hoge stang en gates. Het lespaneel rechtsboven telt hoe vaak je de trick goed doet; haal je het doel, dan krijg je credits.
- **Vrij vliegen** = de arena in zonder les.
- De arena schaalt mee met je drone (whoop t/m 5").

## Geluid
Alles wordt in code gemaakt, er zijn geen audiobestanden:
- **Motorgeluid** live uit de motoren: kleine whoop-motoren janken hoog, 5"-motoren brommen lager; plus propwash en wind bij snelheid.
- **Effecten** voor tricks (toonhoogte stijgt met je combo), combo geland, combo kwijt, crash, gap, checkpoint, armen, trip en finish.
- **Muziek:** een synthwave-loop (Am–F–C–G, 100 BPM) die bij het opstarten wordt gegenereerd.

## Gekke obstakels (60 stuks)
Ongeveer 60% van de segmenten krijgt een obstakel uit `scripts/level/sick_obstacles.gd`. In het bonuslevel **Koortsdroom** zie je ze alle 60 achter elkaar:

autowrak met vuur · kettingbotsing · brandende auto · file (lane split) · bus op z'n zij · reuzen-etalagebenen op hakken · kikkerbek met klappende kaak · glitterwaterval · psychedelische paddenstoelen · ring van ogen die je volgen · discobal · lava lamps · regenboogtunnel · tandenpoort · donut · badeend · wasmachine · pinball-bumpers (stuiteren!) · crushers · slingerbijlen · laser limbo · UFO met trekstraal · schedel (oogkassen) · slang · kwallen · tv-muur · fruitautomaat · bandenbrand · winkelwagentjes · neon palmbomen · draaiende lp · peace-hand · cactussen · pizza · reuzenrad · hamsterwiel · smiley · caleidoscoop · bubbels · zandworm · sleutelgat · zandloper · piñata · boombox · schaakstukken · dominostenen · guillotine · tollen · bowling · tandwielen · pionnen · graffitibogen · monstertruckbanden · wormgat · zwart gat · reuzenkat · rave-bos · stalactieten · kraken · liftdeuren

**Trip:** door een paddenstoel, kikkerbek, lava lamp, regenboogtunnel, caleidoscoop, UFO-straal, wormgat of zwart gat vliegen geeft 6 seconden een psychedelisch beeld én 2× punten.

## Progressie
- Score → credits → nieuwe onderdelen kopen in de **Garage**.
- Haal het **scoredoel** van alle levels in een tier om de volgende tier te ontgrendelen:
  1. Tinywhoop 65mm (1S) → 2. Whoop 75mm (2S) → 3. Toothpick 3" (4S) → 4. Freestyle 5" (6S) → 5. **Jungle** (nieuw thema)
- In de **Garage** zie je je drone groot in 3D op een neon-platform. Rechts staan al je onderdelen als plaatjes (klik = monteren) en de shop per tier; links de stats als balkjes.
- Elk frame heeft een eigen 3D-model naar echte drones: **whoop** (ducts + canopy), **toothpick** (dunne armen), **freestyle 5"** (true-X, TPU-antennes, LED-strips) en **race 5"** (stretched-X). Motoren, props (2/3/4-blade), batterij (grootte volgt uit mAh/cellen) en camera (nano of HD-actioncam) zie je terug op de drone.
- Onderdelen beïnvloeden het vliegen: gewicht, thrust/gewicht, motor-respons, grip, batterijcapaciteit en spanningsval, camerahoek en FOV.

## Projectstructuur
```
scripts/
  autoload/calibration.gd   input: zender/gamepad/toetsenbord + calibratie
  autoload/game_state.gd    credits, onderdelen, build, scores, rates (opslaan)
  parts/                    DronePart, PartsCatalog (alle onderdelen), DroneBuild (stats)
  drone/drone.gd            acro flight model, motoren, batterij, crashdetectie
  drone/drone_model.gd      3D-model van de drone, opgebouwd uit de onderdelen
  autoload/sound.gd         alle geluidseffecten + muziek (procedureel)
  audio/motor_sound.gd      live motorgeluid
  gameplay/trick_lessons.gd lessen van de Trick School
  level/bando_map.gd        de open bando-map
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

## Look
- De 3D-wereld wordt op lage resolutie gerenderd en scherp uitvergroot (pixel-look), met kleurstappen en dither (`shaders/pixel_post.gdshader`). F2 wisselt de pixelgrootte (1 = scherp).
- Late-night sfeer: donkere ruimtes, neon in blauw/oranje/geel, nachtmist en gloeiend stof/vuurvliegjes (60% blauw, 30% oranje, 10% geel).
- Elk segment van een level heeft een eigen formaat: smalle gangen en brede, hoge hallen wisselen elkaar af.

## Volgende stappen (ideeën)
- Fisheye-shader voor een echte FPV-cameralook
- Handgebouwde levels en eigen 3D-modellen
- Ghost-replay en leaderboards
- Meer tricks: Matty Flip, Juicy Flick, Rubik's Cube
