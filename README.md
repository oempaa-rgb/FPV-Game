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
| Menu | | | Esc |

**Armen:** zet de throttle helemaal omlaag. Dat moet ook na een reset naar een checkpoint.

**Crash recovery staat aan:** na een harde klap zet de drone zichzelf kort recht en vlieg je door (je combo ben je wel kwijt). Lig je op je kop op de grond, geef dan gas: turtle mode draait je om.

De drone vliegt in **acro (rate) mode** zonder auto-level, net als een echte FPV-quad. Rates (Betaflight "Actual") stel je in op het calibratiescherm.

## Zender kalibreren
1. Sluit je zender (EdgeTX/OpenTX) via USB aan en kies **USB Joystick (HID)**.
2. Ga naar **Zender kalibreren** in het menu en volg de stappen:
   - sticks loslaten, throttle omlaag
   - beide sticks rondjes draaien (min/max)
   - per kanaal één stick naar één kant houden; de as en de richting worden automatisch herkend
3. Controleer de kanaalbalken en klik **Opslaan**.

## Gameplay
- **Tricks:** Front Flip, Back Flip, Power Loop (langzame back flip met gas), Roll, Barrel Roll (roll met snelheid), 360 Yaw, Corkscrew (flip + roll tegelijk).
- **Doorlopende tricks:** Ground Skim, Wall Ride, Ceiling Rub (rakelings langs vloer, muur of plafond met snelheid), Inverted (ondersteboven vliegen).
- **Gates & gaps:** losse neon race-gates, Slalom (3 gates zigzag), Split-S (hoog en dan duiken), High/Low Road, Window Shopping, Thread the Needle, Limbo, Under the Table, Tunnel Vision, Blender.
- **Combo:** elke trick verhoogt de multiplier. Binnen 2,5 s een nieuwe trick doen houdt de combo levend. Dezelfde trick herhalen levert steeds minder op. Een crash kost je de hele combo.
- **Finish:** je krijgt een tijdbonus (onder de par-tijd) en een bonus als je zonder crash vliegt.

## Gekke obstakels (60 stuks)
Ongeveer 60% van de segmenten krijgt een obstakel uit `scripts/level/sick_obstacles.gd`. In het bonuslevel **Koortsdroom** zie je ze alle 60 achter elkaar:

autowrak met vuur · kettingbotsing · brandende auto · file (lane split) · bus op z'n zij · reuzen-etalagebenen op hakken · kikkerbek met klappende kaak · glitterwaterval · psychedelische paddenstoelen · ring van ogen die je volgen · discobal · lava lamps · regenboogtunnel · tandenpoort · donut · badeend · wasmachine · pinball-bumpers (stuiteren!) · crushers · slingerbijlen · laser limbo · UFO met trekstraal · schedel (oogkassen) · slang · kwallen · tv-muur · fruitautomaat · bandenbrand · winkelwagentjes · neon palmbomen · draaiende lp · peace-hand · cactussen · pizza · reuzenrad · hamsterwiel · smiley · caleidoscoop · bubbels · zandworm · sleutelgat · zandloper · piñata · boombox · schaakstukken · dominostenen · guillotine · tollen · bowling · tandwielen · pionnen · graffitibogen · monstertruckbanden · wormgat · zwart gat · reuzenkat · rave-bos · stalactieten · kraken · liftdeuren

**Trip:** door een paddenstoel, kikkerbek, lava lamp, regenboogtunnel, caleidoscoop, UFO-straal, wormgat of zwart gat vliegen geeft 6 seconden een psychedelisch beeld én 2× punten.

## Progressie
- Score → credits → nieuwe onderdelen kopen in de **Garage**.
- Haal het **scoredoel** van alle levels in een tier om de volgende tier te ontgrendelen:
  1. Tinywhoop 65mm (1S) → 2. Whoop 75mm (2S) → 3. Toothpick 3" (4S) → 4. Freestyle 5" (6S)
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

## Look
- De 3D-wereld wordt op lage resolutie gerenderd en scherp uitvergroot (pixel-look), met kleurstappen en dither (`shaders/pixel_post.gdshader`). F2 wisselt de pixelgrootte (1 = scherp).
- Late-night sfeer: donkere ruimtes, neon in blauw/oranje/geel, nachtmist en gloeiend stof/vuurvliegjes (60% blauw, 30% oranje, 10% geel).
- Elk segment van een level heeft een eigen formaat: smalle gangen en brede, hoge hallen wisselen elkaar af.

## Volgende stappen (ideeën)
- Fisheye-shader voor een echte FPV-cameralook
- Handgebouwde levels en eigen 3D-modellen
- Geluid: motorgeluid op basis van throttle/rpm, combo-geluiden
- Ghost-replay en leaderboards
- Meer tricks: Matty Flip, Juicy Flick, Rubik's Cube
