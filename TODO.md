# Te doen (volgende sessies)

Wensenlijst voor als we verder bouwen. Bovenaan staat wat het eerst moet.

## Campaign 2 (Ground War)

### Missie 4: grot-ontsnapping als race
- Maak het vluchtpad uit de grot een **min of meer rechte race track** (zie de fase met `exit`/`cave_mouth` en "GET OUT OF THE CAVE" in `scripts/starbreaker/sb_ground.gd`).
- Zet er **kleine gaten / openingen** in om doorheen te duiken.
- Hou de lijn rustig: **niet te veel horizontaal of verticaal sturen** voor de dives. De gaten liggen dicht bij de ideale lijn.
- Zodra de grot gaat **ontploffen**, valt er **rubble (puin) naar beneden**.
- **Geraakt door puin = dood** (missie mislukt, opnieuw proberen).
- **Niet meteen te moeilijk:** eerst weinig en langzaam vallend puin met een duidelijke schaduw of waarschuwing op de grond. Richting de uitgang komt er meer.

### Overige campaign-punten
- Missie 3:
  - flak met explosie-schade in een gebied;
  - vijanden die over de heuvels spawnen bij het plaatsen van bommen;
  - meer vijanden;
  - een baas per missie.
- Missie g5 (Canyon Run) is speelbaar en getest. **Missies g6 t/m g9** (Blackout, Air Superiority, Lifeline, Iron Root) zijn geschreven in `MISSIONS2_LATER` in `scripts/starbreaker/sb_story.gd`, maar staan nog als "coming soon". Ze moeten getest worden met `--sbmission=<map> --sbid=g6 --sbkill`. g6 bleef in de test hangen in de `recon`-fase (APPROACH bij `halo_w`): eerst uitzoeken of dat de testpiloot is of de missie zelf. Zet een missie pas over naar `MISSIONS2` en haal hem uit `SOON2` als hij helemaal doorloopt.
- Thomas-finale op de Star Fortress.

## Survival (insect Swarm)

### Wapens en talenten
- **Rotor Blades flink buffen:** meer range en meer schade.
  - Nieuw gedrag: ze werken als een **speer** die mobs aan zich **rijgt**.
  - Zitten er 3 mobs aan, dan **ontploft** de speer met schade in een gebied.
- **Shield-gen-explosie als talent**, net als de frontflip-explosie.
- **Backflip wordt een zuig-effect:** mobs worden naar je toe getrokken. Dat moet goed samenwerken met de Rotor Blades/speren en Prop Wash.

### Vijanden
- **Groen bloed** als insecten doodgaan: kleine spatten en een vlekje op de grond.
- **Wormen ontploffen** als je in de buurt komt.
- **Vijanden als leger:** soms (niet altijd) komen ze in **formaties en clusters** op je af, zodat je veel tegelijk kunt neerhalen.
- **Bosses klimmen** op spinnenwebben en gras.

### Bug-check
- **Zuurbellen** (`_update_bubbles` / `_pop_bubble` in `scripts/swarm/swarm_game.gd`) doen alleen schade als ze helemaal opgezwollen zijn (`grow >= 1`, na ±1,2 s). Doorvliegen tijdens het groeien doet niets.
  - Oplossing: ook tijdens het groeien laten knappen.
  - Schade duidelijker maken: rood flitsje, geluid en de feed-tekst.

### Nieuwe survival-mode: Defend the Town
- Verdedig een stadje tegen een invasie, in golven (waves).

## Multiplayer (roadmap 1-2 weken)
- Build van de tegenstander live in de lobby laten zien.
- Rematch-knop.
- Meer arena's voor dogfight en race.
- Lijst met open rooms (zonder code).
- **Grotere racemaps** in een sfeer van een snelweg 's nachts.
- **Trail achter elke drone** in multiplayer, zodat je tegenstander ziet waar je vliegt.

## Overig
- Eventueel de projectnaam en de venstertitel hernoemen naar "Final Frequency", zonder dat de save verloren gaat.
