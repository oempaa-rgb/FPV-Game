class_name TrickLessons
extends RefCounted
## Alle lessen van de Trick School.
##
## Per les:
##   tricks: namen uit TrickDetector die tellen
##   reps:   hoe vaak je hem moet landen
##   demo:   stick-animatie voor de uitleg: [duur_s, gas, yaw, pitch, roll] (Mode 2).
##           pitch + = rechterstick naar voren (neus omlaag), roll + = naar rechts, yaw + = naar rechts.

const LEVELS := ["Beginner", "Gevorderd", "Pro"]

const LESSONS: Array[Dictionary] = [
	{
		id = "roll", title = "Roll", level = 0, tricks = ["Roll", "Barrel Roll"], reps = 3, reward = 150,
		what = "De drone draait één keer helemaal om zijn lengteas, als een kurkentrekker op zijn plek. De makkelijkste trick en de basis voor bijna alles.",
		steps = [
			"Geef wat gas en klim een stukje: je hebt hoogte nodig.",
			"Duw de RECHTERSTICK vol naar links of rechts.",
			"Laat los zodra je weer recht hangt (na 360°).",
			"Geef meteen weer gas om het hoogteverlies op te vangen.",
		],
		tip = "Gas even laag tijdens het draaien, anders schiet je opzij weg. Kijk naar de horizon: die draait één keer rond.",
		demo = [[0.6, 0.65, 0, 0, 0], [0.9, 0.2, 0, 0, 1.0], [0.8, 0.6, 0, 0, 0]],
	},
	{
		id = "front_flip", title = "Front Flip", level = 0, tricks = ["Front Flip"], reps = 3, reward = 150,
		what = "Een salto voorover: de neus gaat naar beneden en de drone maakt één hele draai om zijn dwarsas.",
		steps = [
			"Klim eerst een stukje met gas.",
			"Gas bijna dicht en duw de RECHTERSTICK vol naar VOREN.",
			"Je ziet de grond, dan de lucht, dan weer de horizon: laat los.",
			"Gas erop om te stoppen met vallen.",
		],
		tip = "Gas dicht tijdens de flip voorkomt dat je naar beneden 'wegduwt' als je ondersteboven hangt.",
		demo = [[0.6, 0.7, 0, 0, 0], [0.9, 0.1, 0, 1.0, 0], [0.8, 0.6, 0, 0, 0]],
	},
	{
		id = "back_flip", title = "Back Flip", level = 0, tricks = ["Back Flip"], reps = 3, reward = 150,
		what = "Een salto achterover: de neus gaat omhoog, over de kop, en weer terug naar voren.",
		steps = [
			"Klim eerst een stukje met gas.",
			"Gas dicht en trek de RECHTERSTICK vol naar ACHTEREN.",
			"Lucht → op je kop → grond → horizon: laat los.",
			"Vang op met gas.",
		],
		tip = "Een back flip voelt vaak natuurlijker dan een front flip, omdat je de lucht eerst ziet.",
		demo = [[0.6, 0.7, 0, 0, 0], [0.9, 0.1, 0, -1.0, 0], [0.8, 0.6, 0, 0, 0]],
	},
	{
		id = "yaw_spin", title = "Yaw Spin", level = 0, tricks = ["360 Yaw"], reps = 3, reward = 150,
		what = "De drone draait plat rond, als een tol, terwijl hij blijft zweven of vliegen. Het beeld zwaait één keer helemaal rond.",
		steps = [
			"Zweef rustig met genoeg gas.",
			"Duw de LINKERSTICK opzij (links of rechts), gas niet loslaten!",
			"Na één rondje laat je de yaw los.",
		],
		tip = "Houd het gas op dezelfde hoogte tijdens de spin; alleen de linkerstick gaat opzij.",
		demo = [[0.5, 0.5, 0, 0, 0], [1.1, 0.5, 1.0, 0, 0], [0.7, 0.5, 0, 0, 0]],
	},
	{
		id = "juicy_flick", title = "Juicy Flick", level = 1, tricks = ["Juicy Flick"], reps = 3, reward = 300,
		what = "Een snelle 'flick': je rolt een halve slag op je kop en meteen dezelfde weg terug. Het beeld klapt even om en weer terug. Stijlvol tussen twee obstakels.",
		steps = [
			"Vlieg rustig vooruit.",
			"RECHTERSTICK kort en vol opzij: halve roll, op je kop.",
			"Meteen vol de ANDERE kant op: terug rechtop.",
			"Alles binnen een seconde; gas laag tijdens de flick.",
		],
		tip = "Denk 'tik-tak': links-rechts, kort en hard.",
		demo = [[0.5, 0.55, 0, 0.2, 0], [0.45, 0.25, 0, 0, 1.0], [0.45, 0.25, 0, 0, -1.0], [0.8, 0.55, 0, 0.2, 0]],
	},
	{
		id = "barrel_roll", title = "Barrel Roll", level = 1, tricks = ["Barrel Roll"], reps = 3, reward = 300,
		what = "Een roll terwijl je hard vooruit vliegt. Door je snelheid draai je om de vlieglijn heen, als een vliegtuig in een film.",
		steps = [
			"Kantel de neus naar voren en geef gas: maak echt snelheid.",
			"Duw de RECHTERSTICK vol opzij.",
			"Na 360° loslaten en direct weer gas geven.",
		],
		tip = "Hoe sneller je vliegt, hoe mooier en hoe beter hij telt.",
		demo = [[0.4, 0.6, 0, 0.5, 0], [0.5, 0.8, 0, 0, 0], [0.9, 0.35, 0, 0, 1.0], [0.6, 0.7, 0, 0, 0]],
	},
	{
		id = "power_loop", title = "Power Loop", level = 1, tricks = ["Power Loop"], reps = 2, reward = 400,
		what = "Een grote verticale cirkel over een obstakel heen: je vliegt eronder door, trekt omhoog, gaat over de kop en komt weer in dezelfde richting uit. Gebruik de grote loop-poort in de arena.",
		steps = [
			"Vlieg met snelheid op de loop-poort af.",
			"Trek de RECHTERSTICK rustig (half) naar ACHTEREN en houd het gas op 60-70%.",
			"Blijf trekken: omhoog, over de kop, aan de andere kant naar beneden.",
			"Op de bodem van de cirkel pitch loslaten en uitvliegen.",
		],
		tip = "Verschil met een back flip: een power loop is groter en langzamer en je houdt gas. Te weinig gas = je valt uit de loop.",
		demo = [[0.6, 0.65, 0, 0.4, 0], [1.8, 0.7, 0, -0.55, 0], [0.8, 0.6, 0, 0.2, 0]],
	},
	{
		id = "split_s", title = "Split-S", level = 1, tricks = ["Split-S"], reps = 2, reward = 400,
		what = "Keren in één vloeiende beweging: halve roll op je kop en dan een halve flip naar achteren naar beneden. Je komt lager uit en vliegt de andere kant op. Perfect om vanaf de toren naar beneden te gaan.",
		steps = [
			"Vlieg vooruit met wat hoogte.",
			"RECHTERSTICK opzij: halve roll tot je op je kop hangt.",
			"Trek de RECHTERSTICK naar ACHTEREN: de neus duikt naar beneden en onder je door.",
			"Als je rechtop de andere kant op kijkt: loslaten en gas erop.",
		],
		tip = "Gas laag tijdens de halve flip, anders duw je jezelf de grond in.",
		demo = [[0.6, 0.6, 0, 0.3, 0], [0.45, 0.3, 0, 0, 1.0], [0.25, 0.2, 0, 0, 0], [0.45, 0.2, 0, -1.0, 0], [0.8, 0.7, 0, 0, 0]],
	},
	{
		id = "matty_flip", title = "Matty Flip", level = 2, tricks = ["Matty Flip"], reps = 2, reward = 550,
		what = "Over een obstakel heen een halve backflip, de flip stoppen terwijl je op je kop hangt en dan een gasstoot: je schiet ondersteboven langs de achterkant van het obstakel naar beneden. Daarna rol je rechtop. Probeer hem over de loop-poort of de hoge stang.",
		steps = [
			"Vlieg met wat snelheid op het obstakel af en ga er net overheen.",
			"Boven het obstakel: gas dicht, RECHTERSTICK vol naar ACHTEREN: halve flip (180°).",
			"Laat de pitch los zodra je op je kop hangt (je kijkt terug).",
			"Direct een flinke GASSTOOT: je schiet ondersteboven naar beneden.",
			"Rol met de RECHTERSTICK opzij weer rechtop en vang op met gas.",
		],
		tip = "Het draait om de timing: de flip precies op 180° stoppen en meteen gas. Doorflippen = gewoon een back flip.",
		demo = [[0.6, 0.7, 0, 0.5, 0], [0.45, 0.1, 0, -1.0, 0], [0.5, 1.0, 0, 0, 0], [0.45, 0.4, 0, 0, 1.0], [0.6, 0.6, 0, 0, 0]],
	},
	{
		id = "dive", title = "Dive", level = 1, tricks = ["Dive"], reps = 2, reward = 350,
		what = "Recht naar beneden duiken langs een gebouw of de toren, en vlak boven de grond weer optrekken. Het meest filmische moment van freestyle.",
		steps = [
			"Klim tot boven de toren.",
			"Vlieg over de rand, gas dicht en duw de RECHTERSTICK naar VOREN tot je recht naar beneden kijkt.",
			"Laat de drone vallen langs de muur.",
			"Onderaan pitch naar ACHTEREN en vol gas: optrekken!",
		],
		tip = "Begin met optrekken ruim voor de grond; je drone heeft tijd nodig om af te remmen.",
		demo = [[0.6, 0.6, 0, 0.3, 0], [0.35, 0.1, 0, 1.0, 0], [1.0, 0.1, 0, 0, 0], [0.4, 1.0, 0, -1.0, 0], [0.6, 0.6, 0, 0, 0]],
	},
	{
		id = "trippy_spin", title = "Trippy Spin", level = 2, tricks = ["Trippy Spin"], reps = 2, reward = 550,
		what = "Een yaw spin terwijl je op je kop hangt en valt: het beeld draait rond terwijl de wereld boven je hangt. Ziet er heel 'trippy' uit; ook wel inverted yaw spin genoemd.",
		steps = [
			"Klim flink en rol of flip een halve slag: op je kop.",
			"Gas dicht, LINKERSTICK opzij: draai één rondje (yaw).",
			"Rol of flip weer rechtop.",
			"Vol gas om de val op te vangen.",
		],
		tip = "Op je kop is gas geven = naar beneden duwen. Houd het gas dus laag tijdens de spin.",
		demo = [[0.6, 0.7, 0, 0, 0], [0.45, 0.2, 0, 0, 1.0], [1.1, 0.05, 1.0, 0, 0], [0.45, 0.2, 0, 0, 1.0], [0.7, 0.8, 0, 0, 0]],
	},
	{
		id = "corkscrew", title = "Corkscrew", level = 2, tricks = ["Corkscrew"], reps = 2, reward = 500,
		what = "Flip en roll tegelijk: de drone draait schuin over de kop, als een kurkentrekker door de lucht.",
		steps = [
			"Klim eerst een stukje.",
			"Gas laag en duw de RECHTERSTICK SCHUIN (bijv. naar voren én rechts).",
			"Laat los als je weer rechtop hangt en vang op met gas.",
		],
		tip = "Een flip en een roll vlak na elkaar telt ook.",
		demo = [[0.6, 0.7, 0, 0, 0], [1.1, 0.15, 0, 0.75, 0.75], [0.8, 0.6, 0, 0, 0]],
	},
	{
		id = "rubiks_cube", title = "Rubik's Cube", level = 2, tricks = ["Rubik's Cube"], reps = 2, reward = 650,
		what = "Drie snelle kwartslagen achter elkaar op drie verschillende assen (roll, pitch, yaw), met mini-stopjes ertussen. Het beeld klikt rond als een Rubik's kubus.",
		steps = [
			"Zweef op hoogte.",
			"RECHTERSTICK kort opzij: kwartslag roll. Stop.",
			"RECHTERSTICK kort naar voren of achteren: kwartslag pitch. Stop.",
			"LINKERSTICK kort opzij: kwartslag yaw. Stop.",
			"Alles binnen anderhalve seconde, daarna rechtop en gas.",
		],
		tip = "Korte, harde tikjes. Het gaat om de stopjes tussen de bewegingen.",
		demo = [[0.5, 0.6, 0, 0, 0], [0.23, 0.35, 0, 0, 1.0], [0.15, 0.35, 0, 0, 0], [0.23, 0.35, 0, 1.0, 0], [0.15, 0.35, 0, 0, 0], [0.23, 0.35, 1.0, 0, 0], [0.8, 0.6, 0, 0, 0]],
	},
]


static func get_lesson(id: String) -> Dictionary:
	for l in LESSONS:
		if l.id == id:
			return l
	return {}


## Schaal van de oefenarena per tier (zelfde als de levels van die tier).
const TIER_SCALE := {1: 1.0, 2: 1.6, 3: 3.0, 4: 6.0}


static func arena_def(b: DroneBuild) -> Dictionary:
	return {
		id = "arena", name = "Trick Arena", tier = b.tier(), seed = 5, segments = 0,
		scale = TIER_SCALE.get(b.tier(), 1.0), indoor = false, theme = "concrete",
		goal = 0, par = 0.0, arena = true,
	}
