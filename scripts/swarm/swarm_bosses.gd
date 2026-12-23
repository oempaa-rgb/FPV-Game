class_name SwarmBosses
## De 50 eindbazen van de zwerm-survival. Elke golf eindigt met de volgende baas uit deze lijst
## (na 50 begint hij opnieuw, maar dan taaier). Een baas is een bestaand beest (koningin, moederwesp,
## titaan, of een gewoon insect dat flink is opgeblazen) met een eigen kleur, grootte en een of
## meer trucs ("traits"):
##
##   pulse     ontploft om de zoveel tijd: eerst een rode cirkel die volloopt, dan de knal
##   acid      spuugt zuur: een groene cirkel waar het neerkomt, daarna een zuurplas (schade per seconde)
##   dash      trilt even, een streep laat zijn baan zien, en dan stormt hij erdoorheen
##   brood     legt jongen (minion = welk beest)
##   nova      gloeit op en schiet een ring kogels in alle richtingen
##   mines     legt bommen rond je neer die na een paar tellen afgaan
##   teleport  een paarse cirkel bij jou, en dan staat hij daar
##   shield    af en toe een schild: even onkwetsbaar
##   regen     herstelt als je hem even niet raakt
##   frenzy    onder 40% leven wordt hij rood en veel sneller
##   split     valt bij zijn dood uiteen in drie kleintjes
##   meteor    laat stenen uit de lucht vallen (oranje cirkels laten zien waar)
##   orbit     drie gloeiende bollen draaien om hem heen
##   web       schiet webben
##   lightning een blauwe streep naar je toe, en dan een bliksemstraal
##   acorns    (eekhoorn) gooit eikels uit de lucht, net als meteor
##   stink     (bromvlieg) groene stankwolk om hem heen: schade zolang je erin vliegt
##
## Elke 10e baas (golf 10, 20, 30 ...) is een reusachtig knaagdier uit RODENTS: rat, muis of
## eekhoorn. Die heeft een gloeiende zwakke plek op zijn neus: daar doe je dubbele schade.
## Hij gaat af en toe op zijn achterpoten staan (neus hoog) en stampt dan neer.

## naam, basisbeest, kleur (of null), grootte ×, leven ×, snelheid ×, trucs, jongen
const LIST := [
	["QUEEN ANT", "queen", null, 1.0, 0.85, 1.0, [], ""],
	["MOTHER WASP", "mother", null, 1.0, 1.0, 1.0, [], ""],
	["HIVE TITAN", "titan", null, 1.0, 1.3, 1.0, [], ""],
	["EMBER QUEEN", "queen", Color(1.0, 0.55, 0.25), 1.0, 0.9, 1.0, ["pulse"], ""],
	["PAINTED LADY", "butterfly", null, 3.6, 0.9, 1.0, ["dust"], ""],
	["BLOATED SPITTER", "spitter", Color(0.85, 1.0, 0.3), 4.0, 0.9, 1.1, ["acid", "brood"], "spitter"],
	["GIANT DRAGONFLY", "dragonfly", Color(0.4, 0.9, 1.0), 3.2, 0.8, 0.8, ["dash"], ""],
	["WIDOW WEAVER", "weaver", Color(0.6, 0.2, 0.2), 3.6, 1.0, 1.0, ["web", "brood"], "jumper"],
	["STALKER", "jumper", Color(0.8, 0.75, 0.6), 4.5, 0.9, 1.0, ["dash", "teleport"], ""],
	["STORM TITAN", "titan", Color(0.45, 0.6, 1.0), 1.0, 1.2, 1.0, ["lightning"], ""],
	["SWARM QUEEN", "queen", Color(0.9, 0.85, 0.4), 1.05, 1.0, 1.0, ["brood"], "fly"],
	["HORNET LORD", "wasp", Color(1.0, 0.85, 0.2), 4.3, 0.9, 0.7, ["nova", "dash"], ""],
	["MINEFIELD BEETLE", "spitter", Color(0.6, 0.62, 0.65), 4.2, 1.1, 1.0, ["mines"], ""],
	["MONARCH OF ASH", "butterfly", Color(1.0, 0.45, 0.2), 4.0, 1.1, 1.0, ["dust", "nova"], ""],
	["TOXIC TITAN", "titan", Color(0.5, 1.0, 0.35), 1.0, 1.2, 1.0, ["acid", "regen"], ""],
	["GLASS QUEEN", "queen", Color(0.7, 0.95, 1.0), 1.0, 1.0, 1.0, ["shield", "teleport"], ""],
	["STINK FLY", "fly", Color(0.45, 0.55, 0.3), 7.0, 1.1, 0.6, ["brood", "stink", "orbit"], "fly"],
	["RAGE ANT", "ant", Color(1.0, 0.3, 0.25), 5.5, 1.0, 0.9, ["frenzy", "dash"], ""],
	["METEOR TITAN", "titan", Color(1.0, 0.6, 0.3), 1.05, 1.3, 1.0, ["meteor"], ""],
	["SPLITTER QUEEN", "queen", Color(0.75, 0.45, 1.0), 1.0, 1.0, 1.0, ["split"], ""],
	["VOLT WASP", "wasp", Color(0.4, 1.0, 1.0), 4.3, 1.0, 0.75, ["lightning", "dash"], ""],
	["BROOD WEAVER", "weaver", Color(0.95, 0.9, 0.8), 3.8, 1.1, 1.0, ["web", "brood", "acid"], "ant"],
	["MOTH OF EYES", "butterfly", Color(0.75, 0.7, 0.9), 4.2, 1.2, 1.0, ["dust", "teleport", "orbit"], ""],
	["IRON TITAN", "titan", Color(0.6, 0.65, 0.7), 1.1, 1.5, 0.9, ["shield", "mines"], ""],
	["PLAGUE MOTHER", "mother", Color(0.6, 0.85, 0.3), 1.05, 1.2, 1.0, ["acid", "brood"], "fly"],
	["SOLAR DRAGONFLY", "dragonfly", Color(1.0, 0.85, 0.3), 3.4, 1.0, 0.85, ["orbit", "dash"], ""],
	["CRYSTAL QUEEN", "queen", Color(0.5, 0.9, 1.0), 1.05, 1.2, 1.0, ["orbit", "shield"], ""],
	["INFERNO BEETLE", "spitter", Color(1.0, 0.35, 0.15), 4.3, 1.2, 1.0, ["pulse", "meteor"], ""],
	["NIGHT WIDOW", "weaver", Color(0.25, 0.2, 0.35), 3.8, 1.2, 1.1, ["web", "teleport", "frenzy"], ""],
	["THUNDER MOTHER", "mother", Color(0.4, 0.55, 1.0), 1.1, 1.3, 1.0, ["lightning", "nova"], ""],
	["VOID TITAN", "titan", Color(0.5, 0.3, 0.8), 1.1, 1.4, 1.0, ["teleport", "pulse"], ""],
	["HYDRA QUEEN", "queen", Color(0.35, 0.8, 0.5), 1.05, 1.1, 1.0, ["split", "regen"], ""],
	["GLASSWING", "butterfly", Color(0.5, 0.95, 1.0), 4.2, 1.3, 1.1, ["dust", "lightning", "frenzy"], ""],
	["BOMBARDIER", "spitter", Color(1.0, 0.6, 0.2), 4.4, 1.3, 1.0, ["mines", "meteor"], ""],
	["SHADOW STALKER", "jumper", Color(0.15, 0.15, 0.2), 4.6, 1.3, 1.1, ["teleport", "dash", "frenzy"], ""],
	["NOVA WASP", "wasp", Color(1.0, 1.0, 0.85), 4.4, 1.3, 0.8, ["nova", "pulse"], ""],
	["ACID TITAN", "titan", Color(0.75, 1.0, 0.2), 1.1, 1.6, 1.0, ["acid", "meteor"], ""],
	["ETERNAL QUEEN", "queen", Color(1.0, 0.85, 0.4), 1.1, 1.4, 1.0, ["regen", "shield", "brood"], "ant"],
	["SPLIT HORNET", "wasp", Color(1.0, 0.5, 0.2), 4.4, 1.3, 0.8, ["split", "dash"], ""],
	["STORM WEAVER", "weaver", Color(0.4, 0.6, 1.0), 4.0, 1.4, 1.0, ["web", "lightning"], ""],
	["MAGMA TITAN", "titan", Color(1.0, 0.4, 0.15), 1.15, 1.7, 1.0, ["pulse", "frenzy", "mines"], ""],
	["PHANTOM MOTHER", "mother", Color(0.85, 0.85, 1.0), 1.1, 1.5, 1.0, ["teleport", "shield", "nova"], ""],
	["EMPEROR MOTH", "butterfly", Color(0.95, 0.3, 0.8), 4.6, 1.5, 1.0, ["dust", "split", "meteor"], ""],
	["CORROSIVE QUEEN", "queen", Color(0.6, 1.0, 0.3), 1.1, 1.5, 1.0, ["acid", "pulse", "brood"], "ant"],
	["WAR BEETLE", "spitter", Color(0.7, 0.72, 0.8), 4.6, 1.7, 1.0, ["shield", "nova", "frenzy"], ""],
	["TEMPEST WASP", "wasp", Color(0.5, 0.7, 1.0), 4.5, 1.6, 0.85, ["lightning", "meteor", "dash"], ""],
	["OMEGA WEAVER", "weaver", Color(0.5, 1.0, 0.6), 4.2, 1.7, 1.0, ["web", "acid", "split"], ""],
	["CATACLYSM TITAN", "titan", Color(1.0, 0.25, 0.2), 1.2, 1.9, 1.0, ["meteor", "pulse", "lightning"], ""],
	["EMPRESS QUEEN", "queen", Color(1.0, 0.75, 1.0), 1.2, 1.9, 1.0, ["brood", "orbit", "shield", "regen"], "wasp"],
	["HIVE GOD", "titan", Color(1.0, 0.9, 0.35), 1.3, 2.4, 1.0, ["pulse", "acid", "nova", "frenzy", "dash"], ""],
]

## Knaagdier-bazen (elke 10e golf), zelfde opbouw als LIST.
const RODENTS := [
	# Geen ratten meer: een zware kever met ogen die je aankijken vlak voor hij schiet
	["DREAD BEETLE", "titan", Color(0.35, 0.12, 0.08), 1.7, 3.0, 1.1, ["pulse", "meteor", "brood"], "spitter"],
	["GIANT MOUSE", "mouse", null, 8.0, 2.6, 1.0, ["dash", "frenzy"], ""],
	["GIANT SQUIRREL", "squirrel", null, 9.0, 3.0, 1.0, ["acorns", "dash"], ""],
	["PLAGUE BEETLE", "titan", Color(0.3, 0.45, 0.12), 1.8, 3.4, 1.1, ["acid", "meteor", "shield", "brood"], "acidspitter"],
	["SQUIRREL KING", "squirrel", Color(0.25, 0.22, 0.24), 10.5, 3.8, 1.05, ["acorns", "dash", "frenzy", "shield"], ""],
]


## Fase-bazen (golf 20, 30, 40, ...): een echt baasgevecht zoals de Queen Larva op golf 10.
## Elke fase begint bij een deel van zijn leven ("at"). Een fase met "obj" zet een schild op de
## baas dat pas zakt als je alle objectives kapotmaakt (pylons = schietende torentjes,
## generators = schildgeneratoren met elite-wespen als bewakers); daarna krijgt de baas de
## trucs uit "add". "rage" = woedefase (sneller, kortere cooldowns, rood). "minions" komen
## bij het begin van de fase. Na de lijst begint de reeks opnieuw, maar taaier.
const STAGED := [
	{name = "IRON COLOSSUS", base = "titan", tint = Color(0.32, 0.34, 0.4), size = 1.9, hp = 3.4, spd = 1.0,
		traits = ["pulse", "claw"], minion = "spitter", phases = [
		{at = 0.7, obj = "pylons", n = 3, add = ["meteor", "nova"], minions = ["spitter", 4],
			msg = "The colossus raises an iron shield!\nDestroy the 3 ARTILLERY PYLONS."},
		{at = 0.35, rage = true, add = ["dash", "lightning"], minions = ["rocket_beetle", 2],
			msg = "MELTDOWN! The colossus overheats."}]},
	{name = "SHADOW MOUSE QUEEN", base = "mouse", tint = Color(0.22, 0.18, 0.28), size = 8.5, hp = 3.0, spd = 1.05,
		traits = ["dash", "claw"], minion = "", phases = [
		{at = 0.7, obj = "generators", n = 3, add = ["burrow", "scream"], minions = ["mite", 8],
			msg = "She hides behind a shadow shield!\nDestroy the 3 SHIELD GENERATORS."},
		{at = 0.4, add = ["mines", "teleport"], minions = ["jumper", 5],
			msg = "She splits the shadows: mines and teleports!"},
		{at = 0.15, rage = true, add = ["pulse"], minions = [],
			msg = "LAST STAND! She goes berserk."}]},
	{name = "SQUIRREL WARLORD", base = "squirrel", tint = Color(0.55, 0.2, 0.12), size = 10.0, hp = 3.6, spd = 1.05,
		traits = ["acorns", "dash"], minion = "", phases = [
		{at = 0.75, obj = "pylons", n = 3, add = ["meteor"], minions = ["wasp", 6],
			msg = "The warlord builds a fortress!\nDestroy the 3 ARTILLERY PYLONS."},
		{at = 0.45, obj = "generators", n = 4, add = ["lightning", "web"], minions = ["elite_wasp", 2],
			msg = "His royal guard powers a new shield!\nDestroy the 4 SHIELD GENERATORS."},
		{at = 0.2, rage = true, add = ["nova", "pulse"], minions = [],
			msg = "THE WARLORD IS FURIOUS!"}]},
	{name = "PLAGUE COLOSSUS", base = "titan", tint = Color(0.28, 0.5, 0.14), size = 2.0, hp = 3.8, spd = 1.0,
		traits = ["acid", "brood"], minion = "acidspitter", phases = [
		{at = 0.75, add = ["web", "dust"], minions = ["acidspitter", 5],
			msg = "Toxic spores fill the air!"},
		{at = 0.55, obj = "generators", n = 3, add = ["meteor", "mines"], minions = ["brood_carrier", 2],
			msg = "A plague cocoon surrounds it!\nDestroy the 3 SHIELD GENERATORS."},
		{at = 0.3, obj = "pylons", n = 4, add = ["lightning"], minions = ["spitter", 4],
			msg = "Infected artillery protects the colossus!\nDestroy the 4 ARTILLERY PYLONS."},
		{at = 0.12, rage = true, add = ["nova", "dash"], minions = [],
			msg = "FINAL MUTATION!"}]},
	{name = "STORM EMPEROR", base = "titan", tint = Color(0.75, 0.62, 0.18), size = 2.1, hp = 4.0, spd = 1.05,
		traits = ["lightning", "claw"], minion = "elite_wasp", phases = [
		{at = 0.8, obj = "pylons", n = 3, add = ["nova"], minions = ["firefly", 10],
			msg = "Storm pylons charge his shield!\nDestroy the 3 ARTILLERY PYLONS."},
		{at = 0.55, add = ["teleport", "meteor"], minions = ["dragonfly", 4],
			msg = "The storm breaks: he blinks through the sky!"},
		{at = 0.35, obj = "generators", n = 4, add = ["mines", "scream"], minions = ["elite_wasp", 3],
			msg = "The emperor's guard raises the last shield!\nDestroy the 4 SHIELD GENERATORS."},
		{at = 0.15, rage = true, add = ["pulse", "dash"], minions = [],
			msg = "THE EYE OF THE STORM!"}]},
]


static func staged_for_wave(w: int) -> Dictionary:
	var i := w / 10 - 2
	var c: Dictionary = STAGED[i % STAGED.size()]
	var v := c.duplicate(true)
	v["num"] = w / 10
	v["rodent"] = String(c.base) in ["mouse", "squirrel"]
	v["cycle"] = i / STAGED.size()
	return v


## Welke baas er op golf w komt: elke 10e een knaagdier, anders de volgende uit LIST
## (zo wordt er geen insect-baas overgeslagen). Vanaf golf 20 is elke 10e een fase-baas.
static func for_wave(w: int) -> Dictionary:
	if w % 10 == 0 and w >= 20:
		return staged_for_wave(w)
	if w % 10 == 0:
		var r: Array = RODENTS[(w / 10 - 1) % RODENTS.size()]
		return {name = r[0], base = r[1], tint = r[2], size = r[3], hp = r[4], spd = r[5], traits = r[6], minion = r[7],
			num = w / 10, rodent = String(r[1]) in ["mouse", "squirrel"]}
	var i := w - 1 - w / 10
	var v := get_variant(i)
	v["num"] = i % LIST.size() + 1
	v["rodent"] = false
	return v


## Kleur van de waarschuwingscirkel/-streep per truc.
const TELL_COL := {
	"pulse": Color(1.0, 0.35, 0.1), "acid": Color(0.45, 1.0, 0.2), "dash": Color(1.0, 0.2, 0.2),
	"nova": Color(1.0, 0.85, 0.3), "mines": Color(1.0, 0.5, 0.1), "teleport": Color(0.75, 0.35, 1.0),
	"meteor": Color(1.0, 0.6, 0.2), "acorns": Color(1.0, 0.6, 0.2), "lightning": Color(0.4, 0.8, 1.0), "jump": Color(1.0, 0.3, 0.3),
}


static func get_variant(i: int) -> Dictionary:
	var v: Array = LIST[i % LIST.size()]
	return {name = v[0], base = v[1], tint = v[2], size = v[3], hp = v[4], spd = v[5], traits = v[6], minion = v[7]}


## Korte uitleg van de trucs voor de HUD ("explodes · acid").
static func describe(traits: Array) -> String:
	var words := {"pulse": "explodes", "acid": "acid", "dash": "dashes", "brood": "spawns young", "nova": "bullet ring",
		"mines": "mines", "teleport": "teleports", "shield": "shields", "regen": "regenerates", "frenzy": "enrages",
		"split": "splits", "meteor": "meteors", "acorns": "throws acorns", "orbit": "orbs", "web": "webs", "lightning": "lightning", "stink": "stink aura", "stingers": "stinger missiles", "dust": "poison wing dust", "claw": "claw swipes", "scream": "screech jams weapons", "burrow": "burrows and ambushes", "whip": "whips"}
	var out: Array = []
	for t: String in traits:
		out.append(words.get(t, t))
	return " · ".join(out)
