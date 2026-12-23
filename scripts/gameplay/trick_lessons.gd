class_name TrickLessons
extends RefCounted
## Alle lessen van de Trick School.
##
## Per les:
##   tricks: namen uit TrickDetector die tellen
##   reps:   hoe vaak je hem moet landen
##   demo:   stick-animatie voor de uitleg: [duur_s, gas, yaw, pitch, roll] (Mode 2).
##           pitch + = rechterstick naar voren (neus omlaag), roll + = naar rechts, yaw + = naar rechts.

const LEVELS := ["Beginner", "Advanced", "Pro"]

const LESSONS: Array[Dictionary] = [
	{
		id = "roll", title = "Roll", level = 0, tricks = ["Roll", "Barrel Roll"], reps = 3, reward = 150,
		what = "The drone spins once all the way around its long axis, like a corkscrew in place. The easiest trick and the basis for almost everything.",
		steps = [
			"Give some throttle and climb a bit: you need height.",
			"Push the RIGHT STICK fully left or right.",
			"Let go as soon as you're level again (after 360°).",
			"Give throttle right away to catch the height loss.",
		],
		tip = "Keep throttle low while rolling, or you'll shoot off sideways. Watch the horizon: it spins around once.",
		demo = [[0.6, 0.65, 0, 0, 0], [0.9, 0.2, 0, 0, 1.0], [0.8, 0.6, 0, 0, 0]],
	},
	{
		id = "front_flip", title = "Front Flip", level = 0, tricks = ["Front Flip"], reps = 3, reward = 150,
		what = "A forward somersault: the nose goes down and the drone makes one full turn around its pitch axis.",
		steps = [
			"Climb a bit with throttle first.",
			"Throttle almost off and push the RIGHT STICK fully FORWARD.",
			"You see the ground, then the sky, then the horizon again: let go.",
			"Throttle up to stop falling.",
		],
		tip = "Throttle off during the flip stops you 'pushing' yourself down while upside down.",
		demo = [[0.6, 0.7, 0, 0, 0], [0.9, 0.1, 0, 1.0, 0], [0.8, 0.6, 0, 0, 0]],
	},
	{
		id = "back_flip", title = "Back Flip", level = 0, tricks = ["Back Flip"], reps = 3, reward = 150,
		what = "A backward somersault: the nose goes up, over the top, and back to forward again.",
		steps = [
			"Climb a bit with throttle first.",
			"Throttle off and pull the RIGHT STICK fully BACK.",
			"Sky → upside down → ground → horizon: let go.",
			"Catch it with throttle.",
		],
		tip = "A back flip often feels more natural than a front flip, because you see the sky first.",
		demo = [[0.6, 0.7, 0, 0, 0], [0.9, 0.1, 0, -1.0, 0], [0.8, 0.6, 0, 0, 0]],
	},
	{
		id = "yaw_spin", title = "Yaw Spin", level = 0, tricks = ["360 Yaw"], reps = 3, reward = 150,
		what = "The drone spins flat, like a top, while it keeps hovering or flying. The view swings all the way around once.",
		steps = [
			"Hover calmly with enough throttle.",
			"Push the LEFT STICK sideways (left or right), don't drop the throttle!",
			"After one turn, release the yaw.",
		],
		tip = "Keep the throttle at the same height during the spin; only the left stick goes sideways.",
		demo = [[0.5, 0.5, 0, 0, 0], [1.1, 0.5, 1.0, 0, 0], [0.7, 0.5, 0, 0, 0]],
	},
	{
		id = "juicy_flick", title = "Juicy Flick", level = 1, tricks = ["Juicy Flick"], reps = 3, reward = 300,
		what = "A quick 'flick': you roll half a turn upside down and straight back the same way. The view flips over and back. Stylish between two obstacles.",
		steps = [
			"Fly forward calmly.",
			"RIGHT STICK short and full sideways: half roll, upside down.",
			"Immediately full the OTHER way: back upright.",
			"All within a second; throttle low during the flick.",
		],
		tip = "Think 'tick-tock': left-right, short and hard.",
		demo = [[0.5, 0.55, 0, 0.2, 0], [0.45, 0.25, 0, 0, 1.0], [0.45, 0.25, 0, 0, -1.0], [0.8, 0.55, 0, 0.2, 0]],
	},
	{
		id = "barrel_roll", title = "Barrel Roll", level = 1, tricks = ["Barrel Roll"], reps = 3, reward = 300,
		what = "A roll while flying fast forward. Thanks to your speed you spiral around your flight line, like a plane in a movie.",
		steps = [
			"Tilt the nose forward and give throttle: really build up speed.",
			"Push the RIGHT STICK fully sideways.",
			"After 360° let go and give throttle right away.",
		],
		tip = "The faster you fly, the nicer it looks and the better it counts.",
		demo = [[0.4, 0.6, 0, 0.5, 0], [0.5, 0.8, 0, 0, 0], [0.9, 0.35, 0, 0, 1.0], [0.6, 0.7, 0, 0, 0]],
	},
	{
		id = "power_loop", title = "Power Loop", level = 1, tricks = ["Power Loop"], reps = 2, reward = 400,
		what = "A big vertical circle over an obstacle: you fly under it, pull up, go over the top and come out in the same direction. Use the big loop gate in the arena.",
		steps = [
			"Fly at the loop gate with speed.",
			"Pull the RIGHT STICK smoothly (halfway) BACK and hold throttle at 60-70%.",
			"Keep pulling: up, over the top, down the other side.",
			"At the bottom of the circle release pitch and fly out.",
		],
		tip = "Difference from a back flip: a power loop is bigger and slower and you keep throttle. Too little throttle = you fall out of the loop.",
		demo = [[0.6, 0.65, 0, 0.4, 0], [1.8, 0.7, 0, -0.55, 0], [0.8, 0.6, 0, 0.2, 0]],
	},
	{
		id = "split_s", title = "Split-S", level = 1, tricks = ["Split-S"], reps = 2, reward = 400,
		what = "Turning around in one smooth move: half roll upside down, then a half flip backward and down. You come out lower, flying the other way. Perfect for going down from the tower.",
		steps = [
			"Fly forward with some height.",
			"RIGHT STICK sideways: half roll until you're upside down.",
			"Pull the RIGHT STICK BACK: the nose dives down and under you.",
			"When you're upright facing the other way: let go and throttle up.",
		],
		tip = "Throttle low during the half flip, or you'll push yourself into the ground.",
		demo = [[0.6, 0.6, 0, 0.3, 0], [0.45, 0.3, 0, 0, 1.0], [0.25, 0.2, 0, 0, 0], [0.45, 0.2, 0, -1.0, 0], [0.8, 0.7, 0, 0, 0]],
	},
	{
		id = "matty_flip", title = "Matty Flip", level = 2, tricks = ["Matty Flip"], reps = 2, reward = 550,
		what = "Over an obstacle, a half back flip, stop the flip while upside down and then punch the throttle: you shoot down the back of the obstacle upside down. Then roll upright. Try it over the loop gate or the high bar.",
		steps = [
			"Fly at the obstacle with some speed and just clear it.",
			"Above the obstacle: throttle off, RIGHT STICK fully BACK: half flip (180°).",
			"Release pitch as soon as you're upside down (you're looking back).",
			"Straight away a big THROTTLE PUNCH: you shoot down upside down.",
			"Roll back upright with the RIGHT STICK sideways and catch it with throttle.",
		],
		tip = "It's all about timing: stop the flip exactly at 180° and throttle right away. Flip all the way = just a back flip.",
		demo = [[0.6, 0.7, 0, 0.5, 0], [0.45, 0.1, 0, -1.0, 0], [0.5, 1.0, 0, 0, 0], [0.45, 0.4, 0, 0, 1.0], [0.6, 0.6, 0, 0, 0]],
	},
	{
		id = "dive", title = "Dive", level = 1, tricks = ["Dive"], reps = 2, reward = 350,
		what = "Dive straight down along a building or the tower, and pull up just above the ground. The most cinematic moment in freestyle.",
		steps = [
			"Climb above the tower.",
			"Fly over the edge, throttle off and push the RIGHT STICK FORWARD until you look straight down.",
			"Let the drone drop along the wall.",
			"At the bottom pitch BACK and full throttle: pull up!",
		],
		tip = "Start pulling up well before the ground; your drone needs time to slow down.",
		demo = [[0.6, 0.6, 0, 0.3, 0], [0.35, 0.1, 0, 1.0, 0], [1.0, 0.1, 0, 0, 0], [0.4, 1.0, 0, -1.0, 0], [0.6, 0.6, 0, 0, 0]],
	},
	{
		id = "trippy_spin", title = "Trippy Spin", level = 2, tricks = ["Trippy Spin"], reps = 2, reward = 550,
		what = "A yaw spin while upside down and falling: the view spins while the world hangs above you. Looks very 'trippy'; also called an inverted yaw spin.",
		steps = [
			"Climb well and roll or flip half a turn: upside down.",
			"Throttle off, LEFT STICK sideways: spin one turn (yaw).",
			"Roll or flip back upright.",
			"Full throttle to catch the fall.",
		],
		tip = "Upside down, throttle = pushing down. So keep the throttle low during the spin.",
		demo = [[0.6, 0.7, 0, 0, 0], [0.45, 0.2, 0, 0, 1.0], [1.1, 0.05, 1.0, 0, 0], [0.45, 0.2, 0, 0, 1.0], [0.7, 0.8, 0, 0, 0]],
	},
	{
		id = "corkscrew", title = "Corkscrew", level = 2, tricks = ["Corkscrew"], reps = 2, reward = 500,
		what = "Flip and roll at the same time: the drone turns diagonally over the top, like a corkscrew through the air.",
		steps = [
			"Climb a bit first.",
			"Throttle low and push the RIGHT STICK DIAGONALLY (e.g. forward and right).",
			"Let go once you're upright again and catch it with throttle.",
		],
		tip = "A flip and a roll right after each other also counts.",
		demo = [[0.6, 0.7, 0, 0, 0], [1.1, 0.15, 0, 0.75, 0.75], [0.8, 0.6, 0, 0, 0]],
	},
	{
		id = "rubiks_cube", title = "Rubik's Cube", level = 2, tricks = ["Rubik's Cube"], reps = 2, reward = 650,
		what = "Three quick quarter turns in a row on three different axes (roll, pitch, yaw), with tiny stops in between. The view clicks around like a Rubik's cube.",
		steps = [
			"Hover at height.",
			"RIGHT STICK short sideways: quarter roll. Stop.",
			"RIGHT STICK short forward or back: quarter pitch. Stop.",
			"LEFT STICK short sideways: quarter yaw. Stop.",
			"All within a second and a half, then upright and throttle.",
		],
		tip = "Short, hard taps. It's about the little stops between the moves.",
		demo = [[0.5, 0.6, 0, 0, 0], [0.23, 0.35, 0, 0, 1.0], [0.15, 0.35, 0, 0, 0], [0.23, 0.35, 0, 1.0, 0], [0.15, 0.35, 0, 0, 0], [0.23, 0.35, 1.0, 0, 0], [0.8, 0.6, 0, 0, 0]],
	},
]


static func get_lesson(id: String) -> Dictionary:
	for l in LESSONS:
		if l.id == id:
			return l
	return {}


## Schaal van maps die met je drone meeschalen (arena, Dojo, vrij vliegen, multiplayer).
## Bewust KLEINER dan de snelheidsverhouding tussen de drones (topsnelheid ongeveer
## whoop 46, 75mm 61, 3" 100, 5" 146 km/h): zo voelt een grotere drone ook echt sneller
## in de map. Met de oude schaal (5" = 6x) was een whoop relatief zelfs sneller dan een 5".
const TIER_SCALE := {1: 1.0, 2: 1.15, 3: 1.6, 4: 2.0}


static func arena_def(b: DroneBuild) -> Dictionary:
	return {
		id = "arena", name = "Trick Arena", tier = b.tier(), seed = 5, segments = 0,
		scale = TIER_SCALE.get(b.tier(), 1.0), indoor = false, theme = "concrete",
		goal = 0, par = 0.0, arena = true,
	}
